import 'dart:async';

import '../models/finance_models.dart';

abstract class FinanceRepository {
  Future<FinanceData> load();

  Future<void> saveWallet(
    WalletSettings wallet, {
    WalletSettings? previousWallet,
  });

  Future<void> addTransaction(FinanceTransaction transaction);

  Future<void> updateTransaction(FinanceTransaction transaction);

  Future<void> deleteTransaction(String transactionId);

  Future<void> addCategory(FinanceCategory category);

  Future<void> updateCategory(FinanceCategory category);

  Future<void> deleteCategory(String categoryId);
}

abstract interface class FinanceDataUpdates {
  Stream<FinanceData> get dataUpdates;
}
