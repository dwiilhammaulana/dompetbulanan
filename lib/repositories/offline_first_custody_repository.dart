import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/custody_models.dart';
import '../offline/offline_store.dart';
import '../offline/offline_sync.dart';
import 'custody_repository.dart';

class OfflineFirstCustodyRepository
    implements CustodyRepository, OfflineSynchronizer {
  OfflineFirstCustodyRepository({
    required this.remote,
    required this.store,
    required this.currentUserId,
  });

  static const _scope = 'custody';
  static const _networkTimeout = Duration(seconds: 8);

  final CustodyRepository remote;
  final OfflineStore store;
  final String? Function() currentUserId;

  _CustodySnapshot? _memory;
  String? _memoryUserId;
  Future<_CustodySnapshot>? _loadingSnapshot;
  bool _syncing = false;
  int _revision = 0;

  @override
  Future<List<CustodyAccount>> loadAccounts() async =>
      List.unmodifiable((await _loadSnapshot()).accounts);

  @override
  Future<List<CustodyEntry>> loadEntries() async =>
      List.unmodifiable((await _loadSnapshot()).entries);

  Future<_CustodySnapshot> _loadSnapshot() {
    final inProgress = _loadingSnapshot;
    if (inProgress != null) return inProgress;
    final future = _loadSnapshotInternal();
    _loadingSnapshot = future;
    return future.whenComplete(() => _loadingSnapshot = null);
  }

  Future<_CustodySnapshot> _loadSnapshotInternal() async {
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
      final snapshot = await _decodeSnapshot(cached);
      _memory = snapshot;
      unawaited(synchronize(refresh: true));
      return snapshot;
    }
    final snapshot = await _loadRemote().timeout(_networkTimeout);
    _memory = snapshot;
    await store.writeSnapshot(userId, _scope, await _encodeSnapshot(snapshot));
    return snapshot;
  }

  @override
  Future<void> addAccount(CustodyAccount account) => _queue(
    action: 'add_account',
    payload: _accountMap(account),
    mutate: (data) => _CustodySnapshot(
      accounts: [account, ...data.accounts],
      entries: data.entries,
    ),
  );

  @override
  Future<void> updateAccount(CustodyAccount account) => _queue(
    action: 'update_account',
    payload: _accountMap(account),
    mutate: (data) => _CustodySnapshot(
      accounts: [
        for (final item in data.accounts)
          if (item.id == account.id) account else item,
      ],
      entries: data.entries,
    ),
  );

  @override
  Future<void> deleteAccount(String accountId) => _queue(
    action: 'delete_account',
    payload: {'id': accountId},
    mutate: (data) => _CustodySnapshot(
      accounts: data.accounts
          .where((item) => item.id != accountId)
          .toList(growable: false),
      entries: data.entries
          .where((item) => item.accountId != accountId)
          .toList(growable: false),
    ),
  );

  @override
  Future<void> addEntry(CustodyEntry entry) => _queue(
    action: 'add_entry',
    payload: _entryMap(entry),
    mutate: (data) => _CustodySnapshot(
      accounts: data.accounts,
      entries: [entry, ...data.entries],
    ),
  );

  @override
  Future<void> updateEntry(CustodyEntry entry) => _queue(
    action: 'update_entry',
    payload: _entryMap(entry),
    mutate: (data) => _CustodySnapshot(
      accounts: data.accounts,
      entries: [
        for (final item in data.entries)
          if (item.id == entry.id) entry else item,
      ],
    ),
  );

  @override
  Future<void> deleteEntry(String entryId) => _queue(
    action: 'delete_entry',
    payload: {'id': entryId},
    mutate: (data) => _CustodySnapshot(
      accounts: data.accounts,
      entries: data.entries
          .where((item) => item.id != entryId)
          .toList(growable: false),
    ),
  );

  Future<void> _queue({
    required String action,
    required Map<String, dynamic> payload,
    required _CustodySnapshot Function(_CustodySnapshot data) mutate,
  }) async {
    final userId = _requireUserId();
    final current = await _loadSnapshot();
    final next = mutate(current);
    final previous = _memory;
    _memory = next;
    _revision++;
    try {
      final snapshot = await _encodeSnapshot(next);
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
          final remoteSnapshot = await _loadRemote().timeout(_networkTimeout);
          if (startRevision == _revision) {
            final encodedSnapshot = await _encodeSnapshot(remoteSnapshot);
            final cachedSnapshot = await store.readSnapshot(userId, _scope);
            if (encodedSnapshot != cachedSnapshot) {
              _memory = remoteSnapshot;
              _memoryUserId = userId;
              await store.writeSnapshot(userId, _scope, encodedSnapshot);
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

  Future<_CustodySnapshot> _loadRemote() async {
    final results = await Future.wait([
      remote.loadAccounts(),
      remote.loadEntries(),
    ]);
    return _CustodySnapshot(
      accounts: results[0] as List<CustodyAccount>,
      entries: results[1] as List<CustodyEntry>,
    );
  }

  Future<void> _dispatch(OfflineOperation operation) {
    final payload = operation.payload;
    switch (operation.action) {
      case 'add_account':
        return remote.addAccount(CustodyAccount.fromMap(payload));
      case 'update_account':
        return remote.updateAccount(CustodyAccount.fromMap(payload));
      case 'delete_account':
        return remote.deleteAccount(payload['id'] as String);
      case 'add_entry':
        return remote.addEntry(CustodyEntry.fromMap(payload));
      case 'update_entry':
        return remote.updateEntry(CustodyEntry.fromMap(payload));
      case 'delete_entry':
        return remote.deleteEntry(payload['id'] as String);
      default:
        throw StateError('Operasi sinkronisasi titipan tidak dikenali.');
    }
  }

  String _requireUserId() {
    final userId = currentUserId();
    if (userId == null) throw StateError('Silakan masuk terlebih dahulu.');
    return userId;
  }

  Future<String> _encodeSnapshot(_CustodySnapshot data) {
    if (data.entries.length < 150) {
      return Future.value(_encodeCustodySnapshot(data));
    }
    return compute(_encodeCustodySnapshot, data);
  }

  Future<_CustodySnapshot> _decodeSnapshot(String source) {
    if (source.length < 64 * 1024) {
      return Future.value(_decodeCustodySnapshot(source));
    }
    return compute(_decodeCustodySnapshot, source);
  }

  Map<String, dynamic> _accountMap(CustodyAccount account) => {
    'id': account.id,
    'name': account.name,
    'created_at': account.createdAt.toUtc().toIso8601String(),
  };

  Map<String, dynamic> _entryMap(CustodyEntry entry) => {
    'id': entry.id,
    'account_id': entry.accountId,
    'entry_type': entry.kind.databaseValue,
    'amount': entry.amount,
    'entry_date':
        '${entry.date.year.toString().padLeft(4, '0')}-'
        '${entry.date.month.toString().padLeft(2, '0')}-'
        '${entry.date.day.toString().padLeft(2, '0')}',
    'note': entry.note,
  };
}

class _CustodySnapshot {
  const _CustodySnapshot({required this.accounts, required this.entries});

  final List<CustodyAccount> accounts;
  final List<CustodyEntry> entries;
}

String _encodeCustodySnapshot(_CustodySnapshot data) => jsonEncode({
  'accounts': data.accounts.map(_accountToMap).toList(),
  'entries': data.entries.map(_entryToMap).toList(),
});

_CustodySnapshot _decodeCustodySnapshot(String source) {
  final map = _map(jsonDecode(source));
  return _CustodySnapshot(
    accounts: (map['accounts'] as List)
        .map((item) => CustodyAccount.fromMap(_map(item)))
        .toList(growable: false),
    entries: (map['entries'] as List)
        .map((item) => CustodyEntry.fromMap(_map(item)))
        .toList(growable: false),
  );
}

Map<String, dynamic> _accountToMap(CustodyAccount account) => {
  'id': account.id,
  'name': account.name,
  'created_at': account.createdAt.toUtc().toIso8601String(),
};

Map<String, dynamic> _entryToMap(CustodyEntry entry) => {
  'id': entry.id,
  'account_id': entry.accountId,
  'entry_type': entry.kind.databaseValue,
  'amount': entry.amount,
  'entry_date':
      '${entry.date.year.toString().padLeft(4, '0')}-'
      '${entry.date.month.toString().padLeft(2, '0')}-'
      '${entry.date.day.toString().padLeft(2, '0')}',
  'note': entry.note,
};

Map<String, dynamic> _map(Object? value) =>
    Map<String, dynamic>.from(value! as Map);
