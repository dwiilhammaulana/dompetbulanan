import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/finance_period.dart';
import '../models/finance_models.dart';
import '../repositories/finance_repository.dart';

class MonthlyCashFlow {
  const MonthlyCashFlow({
    required this.month,
    required this.income,
    required this.expense,
  });

  final DateTime month;
  final double income;
  final double expense;
}

class FinanceController extends ChangeNotifier {
  FinanceController(this.repository) {
    if (repository is FinanceDataUpdates) {
      final updates = repository as FinanceDataUpdates;
      _dataSubscription = updates.dataUpdates.listen(_applyBackgroundData);
    }
  }

  final FinanceRepository repository;

  FinanceData? _data;
  bool _loading = true;
  bool _mutating = false;
  bool _disposed = false;
  String? _error;
  List<FinanceTransaction>? _cachedTransactionSource;
  List<FinanceTransaction> _transactionsNewest = const [];
  final Map<String, FinanceSummary> _summaryCache = {};
  final Map<String, List<FinanceTransaction>> _transactionQueryCache = {};
  List<FinanceCategory>? _cachedCategorySource;
  Map<String, FinanceCategory> _categoriesById = const {};
  Map<TransactionKind, List<FinanceCategory>> _categoriesByKind = const {};
  StreamSubscription<FinanceData>? _dataSubscription;

  FinanceData? get data => _data;
  bool get loading => _loading;
  bool get mutating => _mutating;
  String? get error => _error;

  WalletSettings get wallet => _data!.wallet;
  List<FinanceCategory> get categories => _data!.categories;
  List<FinanceTransaction> get transactions => _data!.transactions;

  Future<void> load() async {
    _loading = true;
    _error = null;
    _notify();
    try {
      _data = await repository.load();
    } catch (error) {
      _error = _friendlyError(error);
    } finally {
      _loading = false;
      _notify();
    }
  }

  FinancePeriod get currentPeriod =>
      FinancePeriod.cycleContaining(DateTime.now(), wallet.cycleStartDay);

  FinancePeriod get previousPeriod =>
      currentPeriod.previousCycle(wallet.cycleStartDay);

  FinanceSummary summaryFor(FinancePeriod period) {
    _ensureTransactionCache();
    final key =
        '${period.start.microsecondsSinceEpoch}:'
        '${period.end.microsecondsSinceEpoch}';
    return _summaryCache.putIfAbsent(
      key,
      () => FinanceSummary.fromTransactions(_transactionsNewest, period),
    );
  }

  FinanceSummary get currentSummary => summaryFor(currentPeriod);
  FinanceSummary get previousSummary => summaryFor(previousPeriod);

  double get walletBalance => currentSummary.net;

  double get remainingBudget => wallet.monthlyBudget - currentSummary.expense;

  double get budgetProgress {
    if (wallet.monthlyBudget <= 0) return 0;
    return (currentSummary.expense / wallet.monthlyBudget).clamp(0, 1.0);
  }

  FinanceCategory? categoryById(String id) {
    _ensureCategoryCache();
    return _categoriesById[id];
  }

  List<FinanceCategory> categoriesFor(TransactionKind kind) {
    _ensureCategoryCache();
    return _categoriesByKind[kind] ?? const [];
  }

  List<FinanceTransaction> get transactionsNewest {
    _ensureTransactionCache();
    return _transactionsNewest;
  }

  List<FinanceTransaction> transactionsFor(
    FinancePeriod period, {
    TransactionKind? kind,
  }) {
    _ensureTransactionCache();
    final key =
        '${period.start.microsecondsSinceEpoch}:'
        '${period.end.microsecondsSinceEpoch}:'
        '${kind?.name ?? 'all'}';
    return _transactionQueryCache.putIfAbsent(
      key,
      () => List.unmodifiable(
        _transactionsNewest.where(
          (transaction) =>
              period.contains(transaction.date) &&
              (kind == null || transaction.kind == kind),
        ),
      ),
    );
  }

  List<MonthlyCashFlow> monthlyCashFlow({
    int count = 6,
    DateTime? endingMonth,
  }) {
    final end = endingMonth ?? DateTime.now();
    return List.generate(count, (index) {
      final month = DateTime(end.year, end.month - (count - 1 - index));
      final summary = summaryFor(FinancePeriod.calendarMonth(month));
      return MonthlyCashFlow(
        month: month,
        income: summary.income,
        expense: summary.expense,
      );
    });
  }

  Future<String?> addTransaction({
    required TransactionKind kind,
    required double amount,
    required DateTime date,
    required FinanceCategory category,
    required String note,
  }) {
    final transaction = FinanceTransaction(
      id: _newLocalId('transaction'),
      walletId: wallet.id,
      categoryId: category.id,
      kind: kind,
      amount: amount,
      date: date,
      note: note,
    );
    return _optimisticMutate(
      nextData: _copyData(transactions: [transaction, ...transactions]),
      persist: () => repository.addTransaction(transaction),
    );
  }

  Future<String?> updateTransaction({
    required FinanceTransaction transaction,
    required TransactionKind kind,
    required double amount,
    required DateTime date,
    required FinanceCategory category,
    required String note,
  }) {
    final updated = FinanceTransaction(
      id: transaction.id,
      walletId: transaction.walletId,
      categoryId: category.id,
      kind: kind,
      amount: amount,
      date: date,
      note: note,
    );
    final updatedTransactions = [...transactions];
    final index = updatedTransactions.indexWhere(
      (item) => item.id == transaction.id,
    );
    if (index < 0) {
      return Future.value('Transaksi yang akan diubah tidak ditemukan.');
    }
    updatedTransactions[index] = updated;
    return _optimisticMutate(
      nextData: _copyData(transactions: updatedTransactions),
      persist: () => repository.updateTransaction(updated),
    );
  }

  Future<String?> deleteTransaction(String id) => _optimisticMutate(
    nextData: _copyData(
      transactions: transactions.where((item) => item.id != id).toList(),
    ),
    persist: () => repository.deleteTransaction(id),
  );

  Future<String?> saveWallet(WalletSettings settings) {
    final previousWallet = wallet;
    return _optimisticMutate(
      nextData: _copyData(
        wallet: settings,
        transactions: _withUpdatedCycleOpening(settings),
      ),
      persist: () =>
          repository.saveWallet(settings, previousWallet: previousWallet),
    );
  }

  Future<String?> addCategory({
    required String name,
    required TransactionKind kind,
    required String iconKey,
    required String colorHex,
  }) {
    final category = FinanceCategory(
      id: _newLocalId('category'),
      name: name,
      kind: kind,
      iconKey: iconKey,
      colorHex: colorHex,
    );
    return _optimisticMutate(
      nextData: _copyData(categories: [...categories, category]),
      persist: () => repository.addCategory(category),
    );
  }

  Future<String?> updateCategory({
    required FinanceCategory category,
    required String name,
    required TransactionKind kind,
    required String iconKey,
    required String colorHex,
  }) {
    if (category.kind != kind &&
        transactions.any((item) => item.categoryId == category.id)) {
      return Future.value(
        'Jenis kategori tidak dapat diubah karena sudah dipakai transaksi.',
      );
    }
    final updated = FinanceCategory(
      id: category.id,
      name: name,
      kind: kind,
      iconKey: iconKey,
      colorHex: colorHex,
      isDefault: category.isDefault,
    );
    final updatedCategories = [...categories];
    final index = updatedCategories.indexWhere(
      (item) => item.id == category.id,
    );
    if (index < 0) {
      return Future.value('Kategori yang akan diubah tidak ditemukan.');
    }
    updatedCategories[index] = updated;
    return _optimisticMutate(
      nextData: _copyData(categories: updatedCategories),
      persist: () => repository.updateCategory(updated),
    );
  }

  Future<String?> deleteCategory(String id) {
    if (transactions.any((item) => item.categoryId == id)) {
      return Future.value(
        'Kategori masih dipakai oleh transaksi dan belum dapat dihapus.',
      );
    }
    return _optimisticMutate(
      nextData: _copyData(
        categories: categories.where((item) => item.id != id).toList(),
      ),
      persist: () => repository.deleteCategory(id),
    );
  }

  FinanceData _copyData({
    WalletSettings? wallet,
    List<FinanceCategory>? categories,
    List<FinanceTransaction>? transactions,
  }) => FinanceData(
    wallet: wallet ?? this.wallet,
    categories: categories == null
        ? this.categories
        : List.unmodifiable(categories),
    transactions: transactions == null
        ? this.transactions
        : List.unmodifiable(transactions),
  );

  void _ensureTransactionCache() {
    final source = transactions;
    if (identical(source, _cachedTransactionSource)) return;
    _cachedTransactionSource = source;
    _transactionsNewest = List.unmodifiable(
      [...source]..sort((a, b) {
        final dateResult = b.date.compareTo(a.date);
        return dateResult != 0 ? dateResult : b.id.compareTo(a.id);
      }),
    );
    _summaryCache.clear();
    _transactionQueryCache.clear();
  }

  void _ensureCategoryCache() {
    final source = categories;
    if (identical(source, _cachedCategorySource)) return;
    _cachedCategorySource = source;
    _categoriesById = {for (final category in source) category.id: category};
    _categoriesByKind = {
      for (final kind in TransactionKind.values)
        kind: List.unmodifiable(
          source.where((category) => category.kind == kind),
        ),
    };
  }

  List<FinanceTransaction> _withUpdatedCycleOpening(WalletSettings settings) {
    final anchor = DateTime.now();
    final previousId = _cycleOpeningId(wallet, anchor);
    final nextId = _cycleOpeningId(settings, anchor);
    FinanceTransaction? previousOpening;
    for (final transaction in transactions) {
      if (transaction.id == previousId || transaction.id == nextId) {
        previousOpening = transaction;
        break;
      }
    }

    final updated = transactions
        .where((item) => item.id != previousId && item.id != nextId)
        .toList();
    if (settings.initialBalance <= 0) return updated;

    var categoryId = previousOpening?.categoryId;
    if (categoryId == null) {
      for (final category in categories) {
        if (category.kind == TransactionKind.income &&
            category.iconKey == 'salary') {
          categoryId = category.id;
          break;
        }
      }
    }
    categoryId ??= categories
        .firstWhere((item) => item.kind == TransactionKind.income)
        .id;
    updated.add(
      FinanceTransaction(
        id: nextId,
        walletId: settings.id,
        categoryId: categoryId,
        kind: TransactionKind.income,
        amount: settings.initialBalance,
        date: FinancePeriod.cycleContaining(
          anchor,
          settings.cycleStartDay,
        ).start,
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

  String _newLocalId(String prefix) =>
      '$prefix-${wallet.id}-${DateTime.now().microsecondsSinceEpoch}';

  Future<String?> _optimisticMutate({
    required FinanceData nextData,
    required Future<void> Function() persist,
  }) async {
    if (_mutating) return 'Tunggu proses sebelumnya selesai.';
    final previousData = _data;
    if (previousData == null) return 'Data belum selesai dimuat.';
    _mutating = true;
    _data = nextData;
    _notify();
    try {
      await persist();
      _error = null;
      return null;
    } catch (error) {
      _data = previousData;
      _notify();
      return _friendlyError(error);
    } finally {
      _mutating = false;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _applyBackgroundData(FinanceData data) {
    if (_disposed || _mutating) return;
    _data = data;
    _error = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _dataSubscription?.cancel();
    super.dispose();
  }

  String _friendlyError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '');
    final lowerMessage = message.toLowerCase();
    if (lowerMessage.contains('foreign key') || message.contains('23503')) {
      return 'Kategori masih dipakai oleh transaksi dan belum dapat dihapus.';
    }
    if (lowerMessage.contains('duplicate') ||
        lowerMessage.contains('unique constraint') ||
        message.contains('23505')) {
      return 'Nama kategori tersebut sudah ada.';
    }
    if (lowerMessage.contains('socketexception') ||
        lowerMessage.contains('failed host') ||
        lowerMessage.contains('timeoutexception') ||
        lowerMessage.contains('connection')) {
      return 'Tidak dapat terhubung ke internet. Periksa koneksi lalu coba lagi.';
    }
    return message.replaceFirst('Bad state: ', '');
  }
}
