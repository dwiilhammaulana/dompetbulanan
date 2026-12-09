import 'package:dompet_bulanan/app.dart';
import 'package:dompet_bulanan/models/custody_models.dart';
import 'package:dompet_bulanan/models/finance_models.dart';
import 'package:dompet_bulanan/models/gold_models.dart';
import 'package:dompet_bulanan/repositories/custody_repository.dart';
import 'package:dompet_bulanan/repositories/finance_repository.dart';
import 'package:dompet_bulanan/repositories/gold_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('scroll riwayat besar tetap responsif', (tester) async {
    await tester.pumpWidget(
      DompetBulananApp(
        repository: _LargeFinanceRepository(),
        custodyRepository: _EmptyCustodyRepository(),
        goldRepository: _EmptyGoldRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transaksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filter riwayat'));
    await tester.pumpAndSettle();
    final allTime = find.widgetWithText(
      CheckedPopupMenuItem<String>,
      'Semua waktu',
    );
    await tester.ensureVisible(allTime);
    await tester.tap(allTime);
    await tester.pumpAndSettle();

    final scrollView = find.byType(CustomScrollView);
    expect(scrollView, findsOneWidget);

    // Pemanasan mengeluarkan biaya kompilasi shader pertama dari pengukuran.
    await tester.fling(scrollView, const Offset(0, -900), 2600);
    await tester.pumpAndSettle();
    await tester.fling(scrollView, const Offset(0, 900), 2600);
    await tester.pumpAndSettle();

    await binding.traceAction(() async {
      for (var index = 0; index < 3; index++) {
        await tester.fling(scrollView, const Offset(0, -1500), 3200);
        await tester.pumpAndSettle();
      }
    }, reportKey: 'transaction_scroll');

    await tester.tap(find.text('Anggaran'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ringkasan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transaksi'));
    await tester.pumpAndSettle();

    await binding.traceAction(() async {
      await tester.tap(find.text('Anggaran'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ringkasan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Transaksi'));
      await tester.pumpAndSettle();
    }, reportKey: 'page_navigation');
  });
}

class _LargeFinanceRepository implements FinanceRepository {
  _LargeFinanceRepository()
    : _transactions = List.generate(2400, (index) {
        final kind = index % 5 == 0
            ? TransactionKind.income
            : TransactionKind.expense;
        return FinanceTransaction(
          id: 'performance-$index',
          walletId: 'wallet-performance',
          categoryId: kind == TransactionKind.income
              ? 'income-salary'
              : 'expense-food',
          kind: kind,
          amount: 10000 + (index % 90) * 1000,
          date: DateTime.now().subtract(Duration(days: index % 720)),
          note: 'Transaksi performa $index',
        );
      });

  final List<FinanceTransaction> _transactions;

  @override
  Future<FinanceData> load() async => FinanceData(
    wallet: const WalletSettings(
      id: 'wallet-performance',
      name: 'Dompet Uji',
      currency: 'IDR',
      initialBalance: 5000000,
      monthlyBudget: 3000000,
      cycleStartDay: 28,
    ),
    categories: defaultCategories(),
    transactions: List.unmodifiable(_transactions),
  );

  @override
  Future<void> addCategory(FinanceCategory category) async {}

  @override
  Future<void> addTransaction(FinanceTransaction transaction) async {}

  @override
  Future<void> deleteCategory(String categoryId) async {}

  @override
  Future<void> deleteTransaction(String transactionId) async {}

  @override
  Future<void> saveWallet(
    WalletSettings wallet, {
    WalletSettings? previousWallet,
  }) async {}

  @override
  Future<void> updateCategory(FinanceCategory category) async {}

  @override
  Future<void> updateTransaction(FinanceTransaction transaction) async {}
}

class _EmptyCustodyRepository implements CustodyRepository {
  @override
  Future<void> addAccount(CustodyAccount account) async {}

  @override
  Future<void> addEntry(CustodyEntry entry) async {}

  @override
  Future<void> deleteAccount(String accountId) async {}

  @override
  Future<void> deleteEntry(String entryId) async {}

  @override
  Future<List<CustodyAccount>> loadAccounts() async => const [];

  @override
  Future<List<CustodyEntry>> loadEntries() async => const [];

  @override
  Future<void> updateAccount(CustodyAccount account) async {}

  @override
  Future<void> updateEntry(CustodyEntry entry) async {}
}

class _EmptyGoldRepository implements GoldRepository {
  @override
  Future<void> addPurchase(GoldPurchase purchase) async {}

  @override
  Future<void> deletePurchase(String purchaseId) async {}

  @override
  Future<List<GoldPurchase>> loadPurchases() async => const [];

  @override
  Future<void> updatePurchase(GoldPurchase purchase) async {}
}
