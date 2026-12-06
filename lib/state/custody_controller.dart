import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/custody_models.dart';
import '../repositories/custody_repository.dart';

class CustodyController extends ChangeNotifier {
  CustodyController(this.repository);

  final CustodyRepository repository;
  final Random _random = Random.secure();

  bool _loading = true;
  bool _mutating = false;
  bool _disposed = false;
  String? _error;
  List<CustodyAccount> _accounts = const [];
  List<CustodyEntry> _entries = const [];
  Map<String, CustodyAccount> _accountsById = const {};
  Map<String, List<CustodyEntry>> _entriesByAccount = const {};
  Map<String, double> _balancesByAccount = const {};

  bool get loading => _loading;
  String? get error => _error;
  List<CustodyAccount> get accounts => _accounts;
  double get totalBalance => _balancesByAccount.values.fold(0, (a, b) => a + b);

  CustodyAccount? accountById(String id) => _accountsById[id];

  List<CustodyEntry> entriesFor(String accountId) =>
      _entriesByAccount[accountId] ?? const [];

  double balanceFor(String accountId) => _balancesByAccount[accountId] ?? 0;

  Future<void> load() async {
    _loading = true;
    _error = null;
    _notify();
    try {
      final results = await Future.wait([
        repository.loadAccounts(),
        repository.loadEntries(),
      ]);
      _setData(
        accounts: results[0] as List<CustodyAccount>,
        entries: results[1] as List<CustodyEntry>,
      );
    } catch (error) {
      _error = _friendlyError(error);
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<String?> addAccount(String name) {
    final cleaned = name.trim();
    if (cleaned.isEmpty) return Future.value('Nama wajib diisi.');
    final account = CustodyAccount(
      id: _newId('account'),
      name: cleaned,
      createdAt: DateTime.now(),
    );
    return _optimisticMutate(
      nextAccounts: [account, ..._accounts],
      nextEntries: _entries,
      persist: () => repository.addAccount(account),
    );
  }

  Future<String?> updateAccount(CustodyAccount account, String name) {
    final cleaned = name.trim();
    if (cleaned.isEmpty) return Future.value('Nama wajib diisi.');
    final updated = account.copyWith(name: cleaned);
    return _optimisticMutate(
      nextAccounts: [
        for (final item in _accounts)
          if (item.id == account.id) updated else item,
      ],
      nextEntries: _entries,
      persist: () => repository.updateAccount(updated),
    );
  }

  Future<String?> deleteAccount(String accountId) => _optimisticMutate(
    nextAccounts: _accounts
        .where((item) => item.id != accountId)
        .toList(growable: false),
    nextEntries: _entries
        .where((item) => item.accountId != accountId)
        .toList(growable: false),
    persist: () => repository.deleteAccount(accountId),
  );

  Future<String?> addEntry({
    required String accountId,
    required CustodyEntryKind kind,
    required double amount,
    required String note,
  }) {
    final validation = _validateAmount(
      accountId: accountId,
      kind: kind,
      amount: amount,
    );
    if (validation != null) return Future.value(validation);
    final entry = CustodyEntry(
      id: _newId('entry'),
      accountId: accountId,
      kind: kind,
      amount: amount,
      date: DateTime.now(),
      note: note.trim(),
    );
    return _optimisticMutate(
      nextAccounts: _accounts,
      nextEntries: [entry, ..._entries],
      persist: () => repository.addEntry(entry),
    );
  }

  Future<String?> updateEntry({
    required CustodyEntry entry,
    required CustodyEntryKind kind,
    required double amount,
    required String note,
  }) {
    final validation = _validateAmount(
      accountId: entry.accountId,
      kind: kind,
      amount: amount,
      replacing: entry,
    );
    if (validation != null) return Future.value(validation);
    final updated = entry.copyWith(
      kind: kind,
      amount: amount,
      note: note.trim(),
    );
    return _optimisticMutate(
      nextAccounts: _accounts,
      nextEntries: [
        for (final item in _entries)
          if (item.id == entry.id) updated else item,
      ],
      persist: () => repository.updateEntry(updated),
    );
  }

  Future<String?> deleteEntry(String entryId) => _optimisticMutate(
    nextAccounts: _accounts,
    nextEntries: _entries
        .where((item) => item.id != entryId)
        .toList(growable: false),
    persist: () => repository.deleteEntry(entryId),
  );

  String? _validateAmount({
    required String accountId,
    required CustodyEntryKind kind,
    required double amount,
    CustodyEntry? replacing,
  }) {
    if (amount <= 0) return 'Nominal harus lebih dari nol.';
    if (kind != CustodyEntryKind.withdrawal) return null;
    var available = balanceFor(accountId);
    if (replacing != null) {
      available -= replacing.kind == CustodyEntryKind.deposit
          ? replacing.amount
          : -replacing.amount;
    }
    if (amount > available) {
      return 'Uang keluar melebihi saldo titipan yang tersedia.';
    }
    return null;
  }

  Future<String?> _optimisticMutate({
    required List<CustodyAccount> nextAccounts,
    required List<CustodyEntry> nextEntries,
    required Future<void> Function() persist,
  }) async {
    if (_mutating) return 'Tunggu proses sebelumnya selesai.';
    final previousAccounts = _accounts;
    final previousEntries = _entries;
    _mutating = true;
    _setData(accounts: nextAccounts, entries: nextEntries);
    _notify();
    try {
      await persist();
      _error = null;
      return null;
    } catch (error) {
      _setData(accounts: previousAccounts, entries: previousEntries);
      _notify();
      return _friendlyError(error);
    } finally {
      _mutating = false;
    }
  }

  void _setData({
    required List<CustodyAccount> accounts,
    required List<CustodyEntry> entries,
  }) {
    final sortedEntries = List<CustodyEntry>.of(entries)..sort(_compareEntries);
    _accounts = List<CustodyAccount>.unmodifiable(accounts);
    _entries = List<CustodyEntry>.unmodifiable(sortedEntries);
    _accountsById = {for (final account in _accounts) account.id: account};

    final grouped = <String, List<CustodyEntry>>{};
    final balances = <String, double>{};
    for (final entry in _entries) {
      grouped.putIfAbsent(entry.accountId, () => []).add(entry);
      balances.update(
        entry.accountId,
        (value) => value + _signedAmount(entry),
        ifAbsent: () => _signedAmount(entry),
      );
    }
    _entriesByAccount = {
      for (final item in grouped.entries)
        item.key: List.unmodifiable(item.value),
    };
    _balancesByAccount = Map.unmodifiable(balances);
  }

  int _compareEntries(CustodyEntry a, CustodyEntry b) {
    final dateResult = b.date.compareTo(a.date);
    return dateResult != 0 ? dateResult : b.id.compareTo(a.id);
  }

  double _signedAmount(CustodyEntry entry) =>
      entry.kind == CustodyEntryKind.deposit ? entry.amount : -entry.amount;

  String _newId(String kind) =>
      'custody-$kind-${DateTime.now().microsecondsSinceEpoch}-'
      '${_random.nextInt(0x7fffffff).toRadixString(36)}';

  String _friendlyError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '');
    final lower = message.toLowerCase();
    if (message.contains('PGRST205') ||
        lower.contains('custody_accounts') && lower.contains('schema cache')) {
      return 'Penyimpanan Uang Titipan belum diaktifkan di Supabase.';
    }
    if (lower.contains('socketexception') || lower.contains('failed host')) {
      return 'Tidak dapat terhubung ke internet. Periksa koneksi lalu coba lagi.';
    }
    if (message.contains('23503')) {
      return 'Data titipan sudah berubah. Muat ulang lalu coba lagi.';
    }
    return message.replaceFirst('Bad state: ', '');
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
