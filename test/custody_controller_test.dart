import 'dart:async';

import 'package:dompet_bulanan/models/custody_models.dart';
import 'package:dompet_bulanan/repositories/custody_repository.dart';
import 'package:dompet_bulanan/state/custody_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('saldo dan riwayat setiap pemilik tetap terpisah', () async {
    final repository = _MemoryCustodyRepository(
      accounts: [_account('andi'), _account('budi')],
      entries: [
        _entry('andi-in', 'andi', CustodyEntryKind.deposit, 200000),
        _entry('andi-out', 'andi', CustodyEntryKind.withdrawal, 50000),
        _entry('budi-in', 'budi', CustodyEntryKind.deposit, 80000),
      ],
    );
    final controller = CustodyController(repository);

    await controller.load();

    expect(controller.balanceFor('andi'), 150000);
    expect(controller.balanceFor('budi'), 80000);
    expect(controller.totalBalance, 230000);
    expect(controller.entriesFor('andi').length, 2);
    expect(controller.entriesFor('budi').single.id, 'budi-in');
  });

  test(
    'uang masuk dan keluar diperbarui optimistis tanpa refresh ganda',
    () async {
      final repository = _DelayedCustodyRepository(
        accounts: [_account('andi')],
        entries: [_entry('initial', 'andi', CustodyEntryKind.deposit, 100000)],
      );
      final controller = CustodyController(repository);
      await controller.load();
      var notifications = 0;
      controller.addListener(() => notifications++);

      final operation = controller.addEntry(
        accountId: 'andi',
        kind: CustodyEntryKind.withdrawal,
        amount: 40000,
        note: 'Dikembalikan',
      );

      expect(controller.balanceFor('andi'), 60000);
      expect(notifications, 1);
      repository.addCompleter.complete();
      expect(await operation, isNull);
      expect(notifications, 1);
    },
  );

  test('uang keluar tidak boleh melebihi saldo titipan', () async {
    final repository = _MemoryCustodyRepository(
      accounts: [_account('andi')],
      entries: [_entry('initial', 'andi', CustodyEntryKind.deposit, 50000)],
    );
    final controller = CustodyController(repository);
    await controller.load();

    final error = await controller.addEntry(
      accountId: 'andi',
      kind: CustodyEntryKind.withdrawal,
      amount: 75000,
      note: '',
    );

    expect(error, contains('melebihi saldo'));
    expect(controller.balanceFor('andi'), 50000);
    expect(repository.addEntryCount, 0);
  });

  test('perubahan optimistis dikembalikan ketika Supabase gagal', () async {
    final repository = _DelayedCustodyRepository(
      accounts: [_account('andi')],
      entries: [_entry('initial', 'andi', CustodyEntryKind.deposit, 100000)],
    );
    final controller = CustodyController(repository);
    await controller.load();

    final operation = controller.addEntry(
      accountId: 'andi',
      kind: CustodyEntryKind.withdrawal,
      amount: 25000,
      note: '',
    );
    expect(controller.balanceFor('andi'), 75000);

    repository.addCompleter.completeError(Exception('Koneksi gagal'));
    expect(await operation, 'Koneksi gagal');
    expect(controller.balanceFor('andi'), 100000);
    expect(controller.entriesFor('andi').length, 1);
  });
}

CustodyAccount _account(String id) => CustodyAccount(
  id: id,
  name: id[0].toUpperCase() + id.substring(1),
  createdAt: DateTime(2026, 12, 1),
);

CustodyEntry _entry(
  String id,
  String accountId,
  CustodyEntryKind kind,
  double amount,
) => CustodyEntry(
  id: id,
  accountId: accountId,
  kind: kind,
  amount: amount,
  date: DateTime(2026, 12, 1),
);

class _MemoryCustodyRepository implements CustodyRepository {
  _MemoryCustodyRepository({
    List<CustodyAccount> accounts = const [],
    List<CustodyEntry> entries = const [],
  }) : _accounts = [...accounts],
       _entries = [...entries];

  final List<CustodyAccount> _accounts;
  final List<CustodyEntry> _entries;
  var addEntryCount = 0;

  @override
  Future<List<CustodyAccount>> loadAccounts() async => [..._accounts];

  @override
  Future<List<CustodyEntry>> loadEntries() async => [..._entries];

  @override
  Future<void> addAccount(CustodyAccount account) async {
    _accounts.add(account);
  }

  @override
  Future<void> updateAccount(CustodyAccount account) async {
    final index = _accounts.indexWhere((item) => item.id == account.id);
    _accounts[index] = account;
  }

  @override
  Future<void> deleteAccount(String accountId) async {
    _accounts.removeWhere((item) => item.id == accountId);
    _entries.removeWhere((item) => item.accountId == accountId);
  }

  @override
  Future<void> addEntry(CustodyEntry entry) async {
    addEntryCount++;
    _entries.add(entry);
  }

  @override
  Future<void> updateEntry(CustodyEntry entry) async {
    final index = _entries.indexWhere((item) => item.id == entry.id);
    _entries[index] = entry;
  }

  @override
  Future<void> deleteEntry(String entryId) async {
    _entries.removeWhere((item) => item.id == entryId);
  }
}

class _DelayedCustodyRepository extends _MemoryCustodyRepository {
  _DelayedCustodyRepository({super.accounts, super.entries});

  final addCompleter = Completer<void>();

  @override
  Future<void> addEntry(CustodyEntry entry) async {
    addEntryCount++;
    await addCompleter.future;
    _entries.add(entry);
  }
}
