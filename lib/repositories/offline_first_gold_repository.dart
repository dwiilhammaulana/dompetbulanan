import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/gold_models.dart';
import '../offline/offline_store.dart';
import '../offline/offline_sync.dart';
import 'gold_repository.dart';

class OfflineFirstGoldRepository
    implements GoldRepository, OfflineSynchronizer {
  OfflineFirstGoldRepository({
    required this.remote,
    required this.store,
    required this.currentUserId,
  });

  static const _scope = 'gold_savings';
  static const _networkTimeout = Duration(seconds: 8);

  final GoldRepository remote;
  final OfflineStore store;
  final String? Function() currentUserId;

  List<GoldPurchase>? _memory;
  String? _memoryUserId;
  Future<List<GoldPurchase>>? _loadingSnapshot;
  bool _syncing = false;
  int _revision = 0;

  @override
  Future<List<GoldPurchase>> loadPurchases() async =>
      List.unmodifiable(await _loadSnapshot());

  Future<List<GoldPurchase>> _loadSnapshot() {
    final inProgress = _loadingSnapshot;
    if (inProgress != null) return inProgress;
    final future = _loadSnapshotInternal();
    _loadingSnapshot = future;
    return future.whenComplete(() => _loadingSnapshot = null);
  }

  Future<List<GoldPurchase>> _loadSnapshotInternal() async {
    final userId = _requireUserId();
    if (_memoryUserId != userId) {
      _memoryUserId = userId;
      _memory = null;
      _revision = 0;
    }
    final memory = _memory;
    if (memory != null) {
      unawaited(synchronize(refresh: true));
      return memory;
    }
    final cached = await store.readSnapshot(userId, _scope);
    if (cached != null) {
      final purchases = await _decodeSnapshot(cached);
      _memory = purchases;
      unawaited(synchronize(refresh: true));
      return purchases;
    }
    final purchases = await remote.loadPurchases().timeout(_networkTimeout);
    _memory = purchases;
    await store.writeSnapshot(userId, _scope, await _encodeSnapshot(purchases));
    return purchases;
  }

  @override
  Future<void> addPurchase(GoldPurchase purchase) => _queue(
    action: 'add_purchase',
    payload: _purchaseMap(purchase),
    mutate: (items) => [purchase, ...items],
  );

  @override
  Future<void> updatePurchase(GoldPurchase purchase) => _queue(
    action: 'update_purchase',
    payload: _purchaseMap(purchase),
    mutate: (items) => [
      for (final item in items)
        if (item.id == purchase.id) purchase else item,
    ],
  );

  @override
  Future<void> deletePurchase(String purchaseId) => _queue(
    action: 'delete_purchase',
    payload: {'id': purchaseId},
    mutate: (items) =>
        items.where((item) => item.id != purchaseId).toList(growable: false),
  );

  Future<void> _queue({
    required String action,
    required Map<String, dynamic> payload,
    required List<GoldPurchase> Function(List<GoldPurchase> items) mutate,
  }) async {
    final userId = _requireUserId();
    final previous = await _loadSnapshot();
    final next = List<GoldPurchase>.unmodifiable(mutate(previous));
    _memory = next;
    _revision++;
    try {
      await store.writeSnapshotAndEnqueue(
        userId: userId,
        scope: _scope,
        snapshot: await _encodeSnapshot(next),
        operationId: newOfflineOperationId(_scope),
        action: action,
        payload: payload,
      );
    } catch (_) {
      _memory = previous;
      _revision++;
      rethrow;
    }
    unawaited(synchronize());
  }

  @override
  Future<bool> hasPending() async {
    final userId = currentUserId();
    if (userId == null) return false;
    return store.hasPending(userId, scope: _scope);
  }

  @override
  Future<bool> synchronize({bool refresh = false}) async {
    if (_syncing) return false;
    final userId = currentUserId();
    if (userId == null) return false;
    _syncing = true;
    final startRevision = _revision;
    try {
      final operations = await store.pendingOperations(userId, _scope);
      for (final operation in operations) {
        try {
          await _dispatch(operation).timeout(_networkTimeout);
          await store.completeOperation(operation.id);
        } catch (_) {
          return false;
        }
      }

      if (refresh && !await store.hasPending(userId, scope: _scope)) {
        try {
          final remotePurchases = await remote.loadPurchases().timeout(
            _networkTimeout,
          );
          if (startRevision == _revision) {
            final encoded = await _encodeSnapshot(remotePurchases);
            final cached = await store.readSnapshot(userId, _scope);
            if (encoded != cached) {
              _memory = remotePurchases;
              _memoryUserId = userId;
              await store.writeSnapshot(userId, _scope, encoded);
            }
          }
        } catch (_) {
          return false;
        }
      }
      return !await store.hasPending(userId, scope: _scope);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _dispatch(OfflineOperation operation) {
    switch (operation.action) {
      case 'add_purchase':
        return remote.addPurchase(GoldPurchase.fromMap(operation.payload));
      case 'update_purchase':
        return remote.updatePurchase(GoldPurchase.fromMap(operation.payload));
      case 'delete_purchase':
        return remote.deletePurchase(operation.payload['id'] as String);
      default:
        throw StateError('Operasi sinkronisasi tabungan emas tidak dikenali.');
    }
  }

  String _requireUserId() {
    final userId = currentUserId();
    if (userId == null) throw StateError('Silakan masuk terlebih dahulu.');
    return userId;
  }

  Future<String> _encodeSnapshot(List<GoldPurchase> purchases) {
    if (purchases.length < 150) {
      return Future.value(_encodeGoldSnapshot(purchases));
    }
    return compute(_encodeGoldSnapshot, purchases);
  }

  Future<List<GoldPurchase>> _decodeSnapshot(String source) {
    if (source.length < 64 * 1024) {
      return Future.value(_decodeGoldSnapshot(source));
    }
    return compute(_decodeGoldSnapshot, source);
  }
}

Map<String, dynamic> _purchaseMap(GoldPurchase purchase) => {
  'id': purchase.id,
  'product_type': purchase.productType.databaseValue,
  'weight_grams': purchase.weightGrams,
  'total_price': purchase.totalPrice,
  'purchase_date': _dateString(purchase.purchaseDate),
};

String _dateString(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String _encodeGoldSnapshot(List<GoldPurchase> purchases) =>
    jsonEncode(purchases.map(_purchaseMap).toList());

List<GoldPurchase> _decodeGoldSnapshot(String source) =>
    (jsonDecode(source) as List)
        .map(
          (item) =>
              GoldPurchase.fromMap(Map<String, dynamic>.from(item as Map)),
        )
        .toList(growable: false);
