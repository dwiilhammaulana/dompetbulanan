import 'package:dompet_bulanan/app.dart';
import 'package:dompet_bulanan/models/custody_models.dart';
import 'package:dompet_bulanan/models/finance_models.dart';
import 'package:dompet_bulanan/models/gold_models.dart';
import 'package:dompet_bulanan/repositories/custody_repository.dart';
import 'package:dompet_bulanan/repositories/finance_repository.dart';
import 'package:dompet_bulanan/repositories/gold_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('langsung membuka beranda tanpa login', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    tester.view.viewPadding = FakeViewPadding(
      bottom: 20 * tester.view.devicePixelRatio,
    );
    addTearDown(() async {
      tester.view.resetViewPadding();
      await tester.binding.setSurfaceSize(null);
    });
    await tester.pumpWidget(
      DompetBulananApp(
        repository: _FakeFinanceRepository(),
        custodyRepository: _FakeCustodyRepository(),
        goldRepository: _FakeGoldRepository(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Dompet Utama'), findsOneWidget);
    expect(find.text('Ringkasan'), findsOneWidget);
    expect(find.text('Masuk'), findsNothing);
    expect(find.textContaining('Supabase'), findsNothing);
    expect(
      tester.getSize(find.byKey(const Key('finance-bottom-bar'))).height,
      76,
    );

    await tester.tap(find.text('Transaksi'));
    await tester.pumpAndSettle();
    expect(find.text('Lihat laporan untuk periode ini'), findsOneWidget);
    expect(find.text('Makanan & Minuman'), findsOneWidget);

    await tester.tap(find.text('Makanan & Minuman'));
    await tester.pumpAndSettle();
    expect(find.text('Edit transaksi'), findsOneWidget);
    expect(find.text('35.000'), findsOneWidget);
    expect(find.text('Makan siang'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Makanan & Minuman'), findsOneWidget);

    await tester.tap(find.text('Anggaran'));
    await tester.pumpAndSettle();
    expect(find.text('Pemasukan Bersih'), findsOneWidget);

    await tester.tap(find.text('Akun'));
    await tester.pumpAndSettle();
    expect(find.text('Dompet bulanan'), findsOneWidget);
    expect(find.text('Uang titipan'), findsOneWidget);
    await tester.tap(find.text('Uang titipan'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada uang titipan'), findsOneWidget);
    expect(find.textContaining('tidak masuk ke saldo'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Tambah nama'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Budi');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Budi'), findsOneWidget);
    await tester.tap(find.text('Budi'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Uang masuk'));
    await tester.pumpAndSettle();
    final amountField = find.byType(TextFormField).first;
    expect(tester.widget<TextFormField>(amountField).controller!.text, '0');
    await tester.enterText(amountField, '1000000');
    await tester.pump();
    expect(
      tester.widget<TextFormField>(amountField).controller!.text,
      '1.000.000',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Rp 1.000.000'), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Tabungan emas'),
      220,
      scrollable: find.descendant(
        of: find.byKey(const PageStorageKey('settings-scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('Tabungan emas'));
    await tester.pumpAndSettle();
    expect(find.text('Total modal emas'), findsOneWidget);
    expect(find.text('Belum ada tabungan emas'), findsOneWidget);
    await tester.tap(
      find.widgetWithText(FilledButton, 'Tambah pembelian emas'),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('gold-weight-field')), '2');
    await tester.enterText(
      find.byKey(const Key('gold-price-field')),
      '2500000',
    );
    await tester.pump();
    expect(find.text('Rp 1.250.000 / gram'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan pembelian'));
    await tester.pumpAndSettle();
    expect(find.text('Rp 2.500.000'), findsWidgets);
    expect(find.text('Antam · 2 gram'), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Kelola'),
      300,
      scrollable: find.descendant(
        of: find.byKey(const PageStorageKey('settings-scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Kelola'), findsOneWidget);

    await tester.tap(find.text('Kelola'));
    await tester.pumpAndSettle();
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('KATEGORI BARU'), findsOneWidget);

    await tester.tap(find.text('KATEGORI BARU'));
    await tester.pumpAndSettle();
    expect(find.text('Kategori baru'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.edit_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Ikon'), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Tambah transaksi'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah transaksi'), findsOneWidget);
    expect(find.text('Pilih Kategori'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);

    final saveButton = find.widgetWithText(FilledButton, 'Simpan');
    final savePosition = tester.getTopLeft(saveButton).dy;
    final sevenPosition = tester.getTopLeft(find.text('7')).dy;
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -220),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(saveButton).dy, closeTo(savePosition, 0.1));
    expect(tester.getTopLeft(find.text('7')).dy, closeTo(sevenPosition, 0.1));

    await tester.ensureVisible(find.text('Tulis catatan'));
    await tester.tap(find.text('Tulis catatan'));
    await tester.pumpAndSettle();
    expect(find.text('Catatan'), findsOneWidget);
    final noteField = tester.widget<TextField>(find.byType(TextField));
    expect(noteField.focusNode?.hasFocus, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _FakeCustodyRepository implements CustodyRepository {
  final _accounts = <CustodyAccount>[];
  final _entries = <CustodyEntry>[];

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

class _FakeGoldRepository implements GoldRepository {
  final _purchases = <GoldPurchase>[];

  @override
  Future<List<GoldPurchase>> loadPurchases() async => [..._purchases];

  @override
  Future<void> addPurchase(GoldPurchase purchase) async {
    _purchases.add(purchase);
  }

  @override
  Future<void> updatePurchase(GoldPurchase purchase) async {
    final index = _purchases.indexWhere((item) => item.id == purchase.id);
    _purchases[index] = purchase;
  }

  @override
  Future<void> deletePurchase(String purchaseId) async {
    _purchases.removeWhere((item) => item.id == purchaseId);
  }
}

class _FakeFinanceRepository implements FinanceRepository {
  FinanceTransaction _transaction = FinanceTransaction(
    id: 'transaction-editable',
    walletId: 'wallet-local',
    categoryId: 'expense-food',
    kind: TransactionKind.expense,
    amount: 35000,
    date: DateTime.now(),
    note: 'Makan siang',
  );

  @override
  Future<FinanceData> load() async => FinanceData(
    wallet: const WalletSettings(
      id: 'wallet-local',
      name: 'Dompet Utama',
      currency: 'IDR',
      initialBalance: 0,
      monthlyBudget: 0,
      cycleStartDay: 1,
    ),
    categories: defaultCategories(),
    transactions: [_transaction],
  );

  @override
  Future<void> addCategory(FinanceCategory category) async {}

  @override
  Future<void> addTransaction(FinanceTransaction transaction) async {
    _transaction = transaction;
  }

  @override
  Future<void> updateTransaction(FinanceTransaction transaction) async {
    _transaction = transaction;
  }

  @override
  Future<void> updateCategory(FinanceCategory category) async {}

  @override
  Future<void> deleteCategory(String categoryId) async {}

  @override
  Future<void> deleteTransaction(String transactionId) async {}

  @override
  Future<void> saveWallet(
    WalletSettings wallet, {
    WalletSettings? previousWallet,
  }) async {}
}
