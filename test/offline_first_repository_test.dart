import 'dart:io';

import 'package:dompet_bulanan/models/custody_models.dart';
import 'package:dompet_bulanan/models/finance_models.dart';
import 'package:dompet_bulanan/models/gold_models.dart';
import 'package:dompet_bulanan/offline/offline_store.dart';
import 'package:dompet_bulanan/repositories/custody_repository.dart';
import 'package:dompet_bulanan/repositories/finance_repository.dart';
import 'package:dompet_bulanan/repositories/gold_repository.dart';
import 'package:dompet_bulanan/repositories/offline_first_custody_repository.dart';
import 'package:dompet_bulanan/repositories/offline_first_finance_repository.dart';
import 'package:dompet_bulanan/repositories/offline_first_gold_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test(
    'data dapat dibuka offline dan perubahan tersinkron tanpa duplikasi',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'dompet-offline-test-',
      );
      final store = OfflineStore(
        databaseFactoryFfi,
        databasePath: '${directory.path}${Platform.pathSeparator}offline.db',
      );
      addTearDown(() async {
        await store.close();
        await directory.delete(recursive: true);
      });

      const userId = 'user-1';
      final remote = _SwitchableFinanceRepository();
      final firstSession = OfflineFirstFinanceRepository(
        remote: remote,
        store: store,
        currentUserId: () => userId,
      );

      final onlineData = await firstSession.load();
      expect(onlineData.wallet.id, 'wallet-1');

      remote.online = false;
      final offlineSession = OfflineFirstFinanceRepository(
        remote: remote,
        store: store,
        currentUserId: () => userId,
      );
      final cachedData = await offlineSession.load();
      expect(cachedData.categories, isNotEmpty);

      final transaction = FinanceTransaction(
        id: 'offline-transaction',
        walletId: 'wallet-1',
        categoryId: 'expense-food',
        kind: TransactionKind.expense,
        amount: 45000,
        date: DateTime(2026, 12, 7),
        note: 'Disimpan tanpa internet',
      );
      await offlineSession.addTransaction(transaction);

      expect(await offlineSession.hasPending(), isTrue);
      expect(
        (await offlineSession.load()).transactions.map((item) => item.id),
        contains(transaction.id),
      );
      expect(remote.transactions, isEmpty);

      await Future<void>.delayed(const Duration(milliseconds: 30));
      remote.online = true;
      expect(await offlineSession.synchronize(), isTrue);
      expect(await offlineSession.hasPending(), isFalse);
      expect(remote.transactions.single.id, transaction.id);

      expect(await offlineSession.synchronize(), isTrue);
      expect(remote.transactions, hasLength(1));
    },
  );

  test('cache dan antrean setiap pengguna tetap terpisah', () async {
    final directory = await Directory.systemTemp.createTemp(
      'dompet-user-cache-test-',
    );
    final store = OfflineStore(
      databaseFactoryFfi,
      databasePath: '${directory.path}${Platform.pathSeparator}offline.db',
    );
    addTearDown(() async {
      await store.close();
      await directory.delete(recursive: true);
    });

    await store.writeSnapshot('user-a', 'finance', 'snapshot-a');
    await store.writeSnapshot('user-b', 'finance', 'snapshot-b');
    await store.writeSnapshotAndEnqueue(
      userId: 'user-a',
      scope: 'finance',
      snapshot: 'snapshot-a-baru',
      operationId: 'operation-a',
      action: 'test',
      payload: const {'id': 'a'},
    );

    expect(await store.readSnapshot('user-a', 'finance'), 'snapshot-a-baru');
    expect(await store.readSnapshot('user-b', 'finance'), 'snapshot-b');
    expect(await store.hasPending('user-a'), isTrue);
    expect(await store.hasPending('user-b'), isFalse);
  });

  test('cache besar dapat diproses di latar dan dibuka kembali', () async {
    final directory = await Directory.systemTemp.createTemp(
      'dompet-large-cache-test-',
    );
    final store = OfflineStore(
      databaseFactoryFfi,
      databasePath: '${directory.path}${Platform.pathSeparator}offline.db',
    );
    addTearDown(() async {
      await store.close();
      await directory.delete(recursive: true);
    });

    const userId = 'user-large-cache';
    final remote = _SwitchableFinanceRepository();
    remote.transactions.addAll(
      List.generate(
        220,
        (index) => FinanceTransaction(
          id: 'transaction-$index',
          walletId: 'wallet-1',
          categoryId: 'expense-food',
          kind: TransactionKind.expense,
          amount: 1000 + index.toDouble(),
          date: DateTime(2026, 12, (index % 28) + 1),
        ),
      ),
    );
    final onlineSession = OfflineFirstFinanceRepository(
      remote: remote,
      store: store,
      currentUserId: () => userId,
    );
    expect((await onlineSession.load()).transactions, hasLength(220));

    remote.online = false;
    final offlineSession = OfflineFirstFinanceRepository(
      remote: remote,
      store: store,
      currentUserId: () => userId,
    );
    expect((await offlineSession.load()).transactions, hasLength(220));
    await Future<void>.delayed(const Duration(milliseconds: 30));
  });

  test('uang titipan yang dibuat offline ikut tersinkron', () async {
    final directory = await Directory.systemTemp.createTemp(
      'dompet-custody-offline-test-',
    );
    final store = OfflineStore(
      databaseFactoryFfi,
      databasePath: '${directory.path}${Platform.pathSeparator}offline.db',
    );
    addTearDown(() async {
      await store.close();
      await directory.delete(recursive: true);
    });

    const userId = 'user-custody';
    final remote = _SwitchableCustodyRepository();
    final onlineSession = OfflineFirstCustodyRepository(
      remote: remote,
      store: store,
      currentUserId: () => userId,
    );
    await onlineSession.loadAccounts();

    remote.online = false;
    final offlineSession = OfflineFirstCustodyRepository(
      remote: remote,
      store: store,
      currentUserId: () => userId,
    );
    expect(await offlineSession.loadAccounts(), isEmpty);
    final account = CustodyAccount(
      id: 'custody-offline',
      name: 'Titipan Andi',
      createdAt: DateTime(2026, 12, 7),
    );
    await offlineSession.addAccount(account);

    expect(await offlineSession.hasPending(), isTrue);
    expect(
      (await offlineSession.loadAccounts()).map((item) => item.id),
      contains(account.id),
    );

    await Future<void>.delayed(const Duration(milliseconds: 30));
    remote.online = true;
    expect(await offlineSession.synchronize(), isTrue);
    expect(await offlineSession.hasPending(), isFalse);
    expect(remote.accounts.single.id, account.id);
  });

  test('pembelian emas yang dibuat offline ikut tersinkron', () async {
    final directory = await Directory.systemTemp.createTemp(
      'dompet-gold-offline-test-',
    );
    final store = OfflineStore(
      databaseFactoryFfi,
      databasePath: '${directory.path}${Platform.pathSeparator}offline.db',
    );
    addTearDown(() async {
      await store.close();
      await directory.delete(recursive: true);
    });

    const userId = 'user-gold';
    final remote = _SwitchableGoldRepository();
    final onlineSession = OfflineFirstGoldRepository(
      remote: remote,
      store: store,
      currentUserId: () => userId,
    );
    expect(await onlineSession.loadPurchases(), isEmpty);

    remote.online = false;
    final offlineSession = OfflineFirstGoldRepository(
      remote: remote,
      store: store,
      currentUserId: () => userId,
    );
    final purchase = GoldPurchase(
      id: 'gold-offline',
      productType: GoldProductType.antam,
      weightGrams: 2,
      totalPrice: 2500000,
      purchaseDate: DateTime(2026, 12, 9),
    );
    await offlineSession.addPurchase(purchase);

    expect(await offlineSession.hasPending(), isTrue);
    expect((await offlineSession.loadPurchases()).single.id, purchase.id);

    await Future<void>.delayed(const Duration(milliseconds: 30));
    remote.online = true;
    expect(await offlineSession.synchronize(), isTrue);
    expect(await offlineSession.hasPending(), isFalse);
    expect(remote.purchases.single.id, purchase.id);
  });
}

class _SwitchableFinanceRepository implements FinanceRepository {
  bool online = true;
  WalletSettings wallet = const WalletSettings(
    id: 'wallet-1',
    name: 'Dompet Utama',
    currency: 'IDR',
    initialBalance: 0,
    monthlyBudget: 1000000,
    cycleStartDay: 28,
  );
  final List<FinanceCategory> categories = [...defaultCategories()];
  final List<FinanceTransaction> transactions = [];

  void _requireOnline() {
    if (!online) throw Exception('SocketException: jaringan terputus');
  }

  @override
  Future<FinanceData> load() async {
    _requireOnline();
    return FinanceData(
      wallet: wallet,
      categories: [...categories],
      transactions: [...transactions],
    );
  }

  @override
  Future<void> saveWallet(
    WalletSettings value, {
    WalletSettings? previousWallet,
  }) async {
    _requireOnline();
    wallet = value;
  }

  @override
  Future<void> addTransaction(FinanceTransaction transaction) async {
    _requireOnline();
    transactions.removeWhere((item) => item.id == transaction.id);
    transactions.add(transaction);
  }

  @override
  Future<void> updateTransaction(FinanceTransaction transaction) async {
    _requireOnline();
    transactions.removeWhere((item) => item.id == transaction.id);
    transactions.add(transaction);
  }

  @override
  Future<void> deleteTransaction(String transactionId) async {
    _requireOnline();
    transactions.removeWhere((item) => item.id == transactionId);
  }

  @override
  Future<void> addCategory(FinanceCategory category) async {
    _requireOnline();
    categories.removeWhere((item) => item.id == category.id);
    categories.add(category);
  }

  @override
  Future<void> updateCategory(FinanceCategory category) async {
    _requireOnline();
    categories.removeWhere((item) => item.id == category.id);
    categories.add(category);
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    _requireOnline();
    categories.removeWhere((item) => item.id == categoryId);
  }
}

class _SwitchableCustodyRepository implements CustodyRepository {
  bool online = true;
  final List<CustodyAccount> accounts = [];
  final List<CustodyEntry> entries = [];

  void _requireOnline() {
    if (!online) throw Exception('SocketException: jaringan terputus');
  }

  @override
  Future<List<CustodyAccount>> loadAccounts() async {
    _requireOnline();
    return [...accounts];
  }

  @override
  Future<List<CustodyEntry>> loadEntries() async {
    _requireOnline();
    return [...entries];
  }

  @override
  Future<void> addAccount(CustodyAccount account) async {
    _requireOnline();
    accounts.removeWhere((item) => item.id == account.id);
    accounts.add(account);
  }

  @override
  Future<void> updateAccount(CustodyAccount account) async {
    await addAccount(account);
  }

  @override
  Future<void> deleteAccount(String accountId) async {
    _requireOnline();
    accounts.removeWhere((item) => item.id == accountId);
    entries.removeWhere((item) => item.accountId == accountId);
  }

  @override
  Future<void> addEntry(CustodyEntry entry) async {
    _requireOnline();
    entries.removeWhere((item) => item.id == entry.id);
    entries.add(entry);
  }

  @override
  Future<void> updateEntry(CustodyEntry entry) async {
    await addEntry(entry);
  }

  @override
  Future<void> deleteEntry(String entryId) async {
    _requireOnline();
    entries.removeWhere((item) => item.id == entryId);
  }
}

class _SwitchableGoldRepository implements GoldRepository {
  bool online = true;
  final List<GoldPurchase> purchases = [];

  void _requireOnline() {
    if (!online) throw Exception('SocketException: jaringan terputus');
  }

  @override
  Future<List<GoldPurchase>> loadPurchases() async {
    _requireOnline();
    return [...purchases];
  }

  @override
  Future<void> addPurchase(GoldPurchase purchase) async {
    _requireOnline();
    purchases.removeWhere((item) => item.id == purchase.id);
    purchases.add(purchase);
  }

  @override
  Future<void> updatePurchase(GoldPurchase purchase) async {
    await addPurchase(purchase);
  }

  @override
  Future<void> deletePurchase(String purchaseId) async {
    _requireOnline();
    purchases.removeWhere((item) => item.id == purchaseId);
  }
}
