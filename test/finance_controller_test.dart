import 'dart:async';

import 'package:dompet_bulanan/core/finance_period.dart';
import 'package:dompet_bulanan/models/finance_models.dart';
import 'package:dompet_bulanan/repositories/finance_repository.dart';
import 'package:dompet_bulanan/state/finance_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hapus langsung terlihat tanpa memuat ulang seluruh data', () async {
    final repository = _DelayedRepository();
    final controller = FinanceController(repository);
    await controller.load();
    var notifications = 0;
    controller.addListener(() => notifications++);

    final operation = controller.deleteTransaction('transaction-1');

    expect(controller.transactions, isEmpty);
    expect(repository.loadCount, 1);
    expect(notifications, 1);

    repository.deleteCompleter.complete();
    expect(await operation, isNull);
    expect(repository.loadCount, 1);
    expect(notifications, 1);
  });

  test('perubahan optimistis dikembalikan saat penyimpanan gagal', () async {
    final repository = _DelayedRepository();
    final controller = FinanceController(repository);
    await controller.load();

    final operation = controller.deleteTransaction('transaction-1');
    expect(controller.transactions, isEmpty);

    repository.deleteCompleter.completeError(Exception('Koneksi gagal'));
    expect(await operation, 'Koneksi gagal');
    expect(controller.transactions.single.id, 'transaction-1');
    expect(repository.loadCount, 1);
  });

  test(
    'perubahan siklus mempertahankan transaksi dan memperbarui saldo awal',
    () async {
      final repository = _MemoryRepository();
      final controller = FinanceController(repository);
      await controller.load();
      final manualTransaction = controller.transactions.single;
      final settings = controller.wallet.copyWith(
        initialBalance: 750000,
        cycleStartDay: 28,
      );

      expect(await controller.saveWallet(settings), isNull);

      expect(
        controller.transactions.any((item) => item.id == manualTransaction.id),
        isTrue,
      );
      final opening = controller.transactions.singleWhere(
        (item) => item.id.startsWith('cycle-income-'),
      );
      expect(opening.amount, 750000);
      expect(
        opening.date,
        FinancePeriod.cycleContaining(DateTime.now(), 28).start,
      );
    },
  );

  test('seluruh isi transaksi dapat diubah', () async {
    final repository = _MemoryRepository();
    final controller = FinanceController(repository);
    await controller.load();
    final transaction = controller.transactions.single;
    final incomeCategory = controller
        .categoriesFor(TransactionKind.income)
        .first;
    final newDate = DateTime(2026, 10, 7);

    expect(
      await controller.updateTransaction(
        transaction: transaction,
        kind: TransactionKind.income,
        amount: 125000,
        date: newDate,
        category: incomeCategory,
        note: 'Bonus proyek',
      ),
      isNull,
    );

    final updated = controller.transactions.single;
    expect(updated.kind, TransactionKind.income);
    expect(updated.amount, 125000);
    expect(updated.date, newDate);
    expect(updated.categoryId, incomeCategory.id);
    expect(updated.note, 'Bonus proyek');
  });

  test('kategori kustom dapat ditambah dan diedit', () async {
    final repository = _MemoryRepository();
    final controller = FinanceController(repository);
    await controller.load();

    expect(
      await controller.addCategory(
        name: 'Hobi',
        kind: TransactionKind.expense,
        iconKey: 'game',
        colorHex: '#9867C5',
      ),
      isNull,
    );
    final category = controller.categories.singleWhere(
      (item) => item.name == 'Hobi',
    );
    expect(
      await controller.updateCategory(
        category: category,
        name: 'Hobi & Hiburan',
        kind: TransactionKind.expense,
        iconKey: 'movie',
        colorHex: '#4298E1',
      ),
      isNull,
    );

    final updated = controller.categoryById(category.id)!;
    expect(updated.name, 'Hobi & Hiburan');
    expect(updated.iconKey, 'movie');
    expect(updated.colorHex, '#4298E1');
  });

  test('jenis kategori yang sudah dipakai tidak dapat diubah', () async {
    final repository = _MemoryRepository();
    final controller = FinanceController(repository);
    await controller.load();
    final usedCategory = controller.categoryById('expense-food')!;

    final result = await controller.updateCategory(
      category: usedCategory,
      name: usedCategory.name,
      kind: TransactionKind.income,
      iconKey: usedCategory.iconKey,
      colorHex: usedCategory.colorHex,
    );

    expect(result, contains('sudah dipakai transaksi'));
    expect(controller.categoryById(usedCategory.id)!.kind, usedCategory.kind);
  });

  test('transaksi terbaru dan ringkasan dihitung konsisten', () async {
    final repository = _MemoryRepository(
      transactions: [
        _transaction(id: 'older', amount: 10000, dayOffset: -2),
        _transaction(id: 'newer', amount: 25000, dayOffset: -1),
      ],
    );
    final controller = FinanceController(repository);
    await controller.load();
    final period = FinancePeriod(
      start: DateTime.now().subtract(const Duration(days: 5)),
      end: DateTime.now().add(const Duration(days: 1)),
    );

    expect(controller.transactionsNewest.map((item) => item.id), [
      'newer',
      'older',
    ]);
    expect(controller.summaryFor(period).expense, 35000);
    expect(controller.summaryFor(period).expense, 35000);
  });

  test('hasil filter periode digunakan ulang sampai data berubah', () async {
    final repository = _MemoryRepository();
    final controller = FinanceController(repository);
    await controller.load();
    final period = FinancePeriod(
      start: DateTime.now().subtract(const Duration(days: 2)),
      end: DateTime.now().add(const Duration(days: 2)),
    );

    final first = controller.transactionsFor(period);
    final second = controller.transactionsFor(period);
    expect(identical(first, second), isTrue);

    final category = controller.categoriesFor(TransactionKind.expense).first;
    await controller.addTransaction(
      kind: TransactionKind.expense,
      amount: 12000,
      date: DateTime.now(),
      category: category,
      note: '',
    );
    final afterMutation = controller.transactionsFor(period);
    expect(identical(first, afterMutation), isFalse);
    expect(afterMutation, hasLength(first.length + 1));
  });
}

FinanceTransaction _transaction({
  required String id,
  required double amount,
  int dayOffset = 0,
}) => FinanceTransaction(
  id: id,
  walletId: 'wallet-1',
  categoryId: 'expense-food',
  kind: TransactionKind.expense,
  amount: amount,
  date: DateTime.now().add(Duration(days: dayOffset)),
  note: 'Transaksi',
);

class _DelayedRepository implements FinanceRepository {
  final deleteCompleter = Completer<void>();
  var loadCount = 0;

  @override
  Future<FinanceData> load() async {
    loadCount++;
    return FinanceData(
      wallet: const WalletSettings(
        id: 'wallet-1',
        name: 'Dompet Utama',
        currency: 'IDR',
        initialBalance: 0,
        monthlyBudget: 0,
        cycleStartDay: 1,
      ),
      categories: defaultCategories(),
      transactions: [
        FinanceTransaction(
          id: 'transaction-1',
          walletId: 'wallet-1',
          categoryId: 'expense-food',
          kind: TransactionKind.expense,
          amount: 25000,
          date: DateTime(2026, 11, 15),
          note: 'Makan siang',
        ),
      ],
    );
  }

  @override
  Future<void> addCategory(FinanceCategory category) async {}

  @override
  Future<void> addTransaction(FinanceTransaction transaction) async {}

  @override
  Future<void> deleteCategory(String categoryId) async {}

  @override
  Future<void> deleteTransaction(String transactionId) =>
      deleteCompleter.future;

  @override
  Future<void> saveWallet(
    WalletSettings wallet, {
    WalletSettings? previousWallet,
  }) async {}

  @override
  Future<void> updateTransaction(FinanceTransaction transaction) async {}

  @override
  Future<void> updateCategory(FinanceCategory category) async {}
}

class _MemoryRepository implements FinanceRepository {
  _MemoryRepository({List<FinanceTransaction>? transactions})
    : _transactions =
          transactions ?? [_transaction(id: 'manual-1', amount: 25000)];

  WalletSettings _wallet = const WalletSettings(
    id: 'wallet-1',
    name: 'Dompet Utama',
    currency: 'IDR',
    initialBalance: 0,
    monthlyBudget: 1000000,
    cycleStartDay: 1,
  );
  final List<FinanceCategory> _categories = [...defaultCategories()];
  final List<FinanceTransaction> _transactions;

  @override
  Future<FinanceData> load() async => FinanceData(
    wallet: _wallet,
    categories: [..._categories],
    transactions: [..._transactions],
  );

  @override
  Future<void> saveWallet(
    WalletSettings wallet, {
    WalletSettings? previousWallet,
  }) async {
    _wallet = wallet;
  }

  @override
  Future<void> addTransaction(FinanceTransaction transaction) async {
    _transactions.add(transaction);
  }

  @override
  Future<void> updateTransaction(FinanceTransaction transaction) async {
    final index = _transactions.indexWhere((item) => item.id == transaction.id);
    _transactions[index] = transaction;
  }

  @override
  Future<void> deleteTransaction(String transactionId) async {
    _transactions.removeWhere((item) => item.id == transactionId);
  }

  @override
  Future<void> addCategory(FinanceCategory category) async {
    _categories.add(category);
  }

  @override
  Future<void> updateCategory(FinanceCategory category) async {
    final index = _categories.indexWhere((item) => item.id == category.id);
    _categories[index] = category;
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    _categories.removeWhere((item) => item.id == categoryId);
  }
}
