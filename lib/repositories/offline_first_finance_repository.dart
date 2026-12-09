import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/finance_period.dart';
import '../models/finance_models.dart';
import '../offline/offline_store.dart';
import '../offline/offline_sync.dart';
import 'finance_repository.dart';

class OfflineFirstFinanceRepository
    implements FinanceRepository, FinanceDataUpdates, OfflineSynchronizer {
  OfflineFirstFinanceRepository({
    required this.remote,
    required this.store,
    required this.currentUserId,
  });

  static const _scope = 'finance';
  static const _networkTimeout = Duration(seconds: 8);

  final FinanceRepository remote;
  final OfflineStore store;
  final String? Function() currentUserId;
  final StreamController<FinanceData> _updates =
      StreamController<FinanceData>.broadcast();

  FinanceData? _memory;
  String? _memoryUserId;
  bool _syncing = false;
  int _revision = 0;

  @override
  Stream<FinanceData> get dataUpdates => _updates.stream;

  @override
  Future<FinanceData> load() async {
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
      final data = await _decodeData(cached);
      _memory = data;
      unawaited(synchronize(refresh: true));
      return data;
    }

    final data = await remote.load().timeout(_networkTimeout);
    _memory = data;
    await store.writeSnapshot(userId, _scope, await _encodeData(data));
    return data;
  }

  @override
  Future<void> saveWallet(
    WalletSettings wallet, {
    WalletSettings? previousWallet,
  }) => _queue(
    action: 'save_wallet',
    payload: {
      'wallet': wallet.toLocalMap(),
      if (previousWallet != null)
        'previous_wallet': previousWallet.toLocalMap(),
    },
    mutate: (data) {
      final previous = previousWallet ?? data.wallet;
      return FinanceData(
        wallet: wallet,
        categories: data.categories,
        transactions: _withUpdatedCycleOpening(
          data,
          previous: previous,
          next: wallet,
        ),
      );
    },
  );

  @override
  Future<void> addTransaction(FinanceTransaction transaction) => _queue(
    action: 'add_transaction',
    payload: transaction.toLocalMap(),
    mutate: (data) => FinanceData(
      wallet: data.wallet,
      categories: data.categories,
      transactions: [transaction, ...data.transactions],
    ),
  );

  @override
  Future<void> updateTransaction(FinanceTransaction transaction) => _queue(
    action: 'update_transaction',
    payload: transaction.toLocalMap(),
    mutate: (data) => FinanceData(
      wallet: data.wallet,
      categories: data.categories,
      transactions: [
        for (final item in data.transactions)
          if (item.id == transaction.id) transaction else item,
      ],
    ),
  );

  @override
  Future<void> deleteTransaction(String transactionId) => _queue(
    action: 'delete_transaction',
    payload: {'id': transactionId},
    mutate: (data) => FinanceData(
      wallet: data.wallet,
      categories: data.categories,
      transactions: data.transactions
          .where((item) => item.id != transactionId)
          .toList(growable: false),
    ),
  );

  @override
  Future<void> addCategory(FinanceCategory category) => _queue(
    action: 'add_category',
    payload: category.toLocalMap(),
    mutate: (data) => FinanceData(
      wallet: data.wallet,
      categories: [...data.categories, category],
      transactions: data.transactions,
    ),
  );

  @override
  Future<void> updateCategory(FinanceCategory category) => _queue(
    action: 'update_category',
    payload: category.toLocalMap(),
    mutate: (data) => FinanceData(
      wallet: data.wallet,
      categories: [
        for (final item in data.categories)
          if (item.id == category.id) category else item,
      ],
      transactions: data.transactions,
    ),
  );

  @override
  Future<void> deleteCategory(String categoryId) => _queue(
    action: 'delete_category',
    payload: {'id': categoryId},
    mutate: (data) => FinanceData(
      wallet: data.wallet,
      categories: data.categories
          .where((item) => item.id != categoryId)
          .toList(growable: false),
      transactions: data.transactions,
    ),
  );

  Future<void> _queue({
    required String action,
    required Map<String, dynamic> payload,
    required FinanceData Function(FinanceData data) mutate,
  }) async {
    final userId = _requireUserId();
    final current = await _currentData();
    final next = mutate(current);
    final previous = _memory;
    _memory = next;
    _revision++;
    try {
      final snapshot = await _encodeData(next);
      await store.writeSnapshotAndEnqueue(
        userId: userId,
        scope: _scope,
        snapshot: snapshot,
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

  Future<FinanceData> _currentData() async {
    final memory = _memory;
    if (memory != null) return memory;
    return load();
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
          final remoteData = await remote.load().timeout(_networkTimeout);
          if (startRevision == _revision) {
            final remoteSnapshot = await _encodeData(remoteData);
            final cachedSnapshot = await store.readSnapshot(userId, _scope);
            if (remoteSnapshot != cachedSnapshot) {
              _memory = remoteData;
              _memoryUserId = userId;
              await store.writeSnapshot(userId, _scope, remoteSnapshot);
              if (!_updates.isClosed) _updates.add(remoteData);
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
    final payload = operation.payload;
    switch (operation.action) {
      case 'save_wallet':
        return remote.saveWallet(
          WalletSettings.fromMap(_map(payload['wallet'])),
          previousWallet: payload['previous_wallet'] == null
              ? null
              : WalletSettings.fromMap(_map(payload['previous_wallet'])),
        );
      case 'add_transaction':
        return remote.addTransaction(FinanceTransaction.fromMap(payload));
      case 'update_transaction':
        return remote.updateTransaction(FinanceTransaction.fromMap(payload));
      case 'delete_transaction':
        return remote.deleteTransaction(payload['id'] as String);
      case 'add_category':
        return remote.addCategory(FinanceCategory.fromMap(payload));
      case 'update_category':
        return remote.updateCategory(FinanceCategory.fromMap(payload));
      case 'delete_category':
        return remote.deleteCategory(payload['id'] as String);
      default:
        throw StateError('Operasi sinkronisasi tidak dikenali.');
    }
  }

  String _requireUserId() {
    final userId = currentUserId();
    if (userId == null) throw StateError('Silakan masuk terlebih dahulu.');
    return userId;
  }

  Future<String> _encodeData(FinanceData data) {
    if (data.transactions.length < 150) {
      return Future.value(_encodeFinanceData(data));
    }
    return compute(_encodeFinanceData, data);
  }

  Future<FinanceData> _decodeData(String source) {
    if (source.length < 64 * 1024) {
      return Future.value(_decodeFinanceData(source));
    }
    return compute(_decodeFinanceData, source);
  }

  List<FinanceTransaction> _withUpdatedCycleOpening(
    FinanceData data, {
    required WalletSettings previous,
    required WalletSettings next,
  }) {
    final anchor = DateTime.now();
    final previousId = _cycleOpeningId(previous, anchor);
    final nextId = _cycleOpeningId(next, anchor);
    FinanceTransaction? previousOpening;
    for (final transaction in data.transactions) {
      if (transaction.id == previousId || transaction.id == nextId) {
        previousOpening = transaction;
        break;
      }
    }
    final updated = data.transactions
        .where((item) => item.id != previousId && item.id != nextId)
        .toList();
    if (next.initialBalance <= 0) return updated;

    var categoryId = previousOpening?.categoryId;
    categoryId ??= data.categories
        .firstWhere(
          (item) =>
              item.kind == TransactionKind.income && item.iconKey == 'salary',
          orElse: () => data.categories.firstWhere(
            (item) => item.kind == TransactionKind.income,
          ),
        )
        .id;
    updated.add(
      FinanceTransaction(
        id: nextId,
        walletId: next.id,
        categoryId: categoryId,
        kind: TransactionKind.income,
        amount: next.initialBalance,
        date: FinancePeriod.cycleContaining(anchor, next.cycleStartDay).start,
        note: 'Saldo awal siklus',
      ),
    );
    return updated;
  }

  String _cycleOpeningId(WalletSettings settings, DateTime anchor) {
    final start = FinancePeriod.cycleContaining(
      anchor,
      settings.cycleStartDay,
    ).start;
    final date =
        '${start.year.toString().padLeft(4, '0')}-'
        '${start.month.toString().padLeft(2, '0')}-'
        '${start.day.toString().padLeft(2, '0')}';
    return 'cycle-income-${settings.id}-$date';
  }
}

String _encodeFinanceData(FinanceData data) => jsonEncode({
  'wallet': data.wallet.toLocalMap(),
  'categories': data.categories.map((item) => item.toLocalMap()).toList(),
  'transactions': data.transactions.map((item) => item.toLocalMap()).toList(),
});

FinanceData _decodeFinanceData(String source) {
  final map = _map(jsonDecode(source));
  return FinanceData(
    wallet: WalletSettings.fromMap(_map(map['wallet'])),
    categories: (map['categories'] as List)
        .map((item) => FinanceCategory.fromMap(_map(item)))
        .toList(growable: false),
    transactions: (map['transactions'] as List)
        .map((item) => FinanceTransaction.fromMap(_map(item)))
        .toList(growable: false),
  );
}

Map<String, dynamic> _map(Object? value) =>
    Map<String, dynamic>.from(value! as Map);
