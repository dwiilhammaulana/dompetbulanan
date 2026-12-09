import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/finance_period.dart';
import '../models/finance_models.dart';
import 'finance_repository.dart';

class SupabaseFinanceRepository implements FinanceRepository {
  SupabaseFinanceRepository(this.client);

  static const _walletColumns =
      'id,name,currency,initial_balance,monthly_budget,cycle_start_day';
  static const _categoryColumns =
      'id,name,transaction_type,icon_key,color_hex,is_default';
  static const _transactionColumns =
      'id,wallet_id,category_id,transaction_type,amount,transaction_date,note';
  static const _pageSize = 1000;

  final SupabaseClient client;

  String get _userId {
    final id = client.auth.currentUser?.id;
    if (id == null) throw StateError('Silakan masuk terlebih dahulu.');
    return id;
  }

  String get _walletId => '$_userId-wallet';

  @override
  Future<FinanceData> load() async {
    await _ensureDefaults();
    final walletMap = await client
        .from('wallets')
        .select(_walletColumns)
        .eq('user_id', _userId)
        .single();
    final wallet = WalletSettings.fromMap(walletMap);
    await _syncCycleIncome(wallet);

    final results = await Future.wait<List<Map<String, dynamic>>>([
      client
          .from('categories')
          .select(_categoryColumns)
          .eq('user_id', _userId)
          .order('created_at'),
      _loadAllTransactions(),
    ]);
    final categoryRows = results[0];
    final transactionRows = results[1];

    return FinanceData(
      wallet: wallet,
      categories: categoryRows.map(FinanceCategory.fromMap).toList(),
      transactions: transactionRows.map(FinanceTransaction.fromMap).toList(),
    );
  }

  Future<List<Map<String, dynamic>>> _loadAllTransactions() async {
    final result = <Map<String, dynamic>>[];
    var from = 0;
    while (true) {
      final page = await client
          .from('transactions')
          .select(_transactionColumns)
          .eq('user_id', _userId)
          .order('transaction_date', ascending: false)
          .order('created_at', ascending: false)
          .range(from, from + _pageSize - 1);
      result.addAll(page);
      if (page.length < _pageSize) break;
      from += _pageSize;
    }
    return result;
  }

  Future<void> _ensureDefaults() async {
    final now = DateTime.now().toUtc().toIso8601String();
    await client
        .from('wallets')
        .upsert(
          {
            'id': _walletId,
            'user_id': _userId,
            'name': 'Dompet Utama',
            'currency': 'IDR',
            'initial_balance': 0,
            'monthly_budget': 0,
            'cycle_start_day': 1,
            'created_at': now,
            'updated_at': now,
          },
          onConflict: 'id',
          ignoreDuplicates: true,
        );

    final defaults = defaultCategories();
    final defaultIds = defaults
        .map((category) => _categoryId(category.id))
        .toList(growable: false);
    final rows = await client
        .from('categories')
        .select('id')
        .eq('user_id', _userId)
        .inFilter('id', defaultIds);
    final existingIds = rows.map((row) => row['id'] as String).toSet();
    final missing = defaults
        .map(
          (category) => {
            ...category.toLocalMap(),
            'id': _categoryId(category.id),
            'user_id': _userId,
            'is_default': true,
            'created_at': now,
          },
        )
        .where((category) => !existingIds.contains(category['id']))
        .toList();
    if (missing.isNotEmpty) await client.from('categories').insert(missing);
  }

  String _categoryId(String localId) => '$_userId-$localId';

  @override
  Future<void> saveWallet(
    WalletSettings wallet, {
    WalletSettings? previousWallet,
  }) async {
    if (previousWallet == null) {
      final previousMap = await client
          .from('wallets')
          .select(_walletColumns)
          .eq('id', wallet.id)
          .eq('user_id', _userId)
          .maybeSingle();
      previousWallet = previousMap == null
          ? null
          : WalletSettings.fromMap(previousMap);
    }
    await Future.wait<void>([
      _updateWallet(wallet),
      _syncCycleIncome(wallet, previousWallet: previousWallet),
    ]);
  }

  Future<void> _updateWallet(WalletSettings wallet) async {
    await client
        .from('wallets')
        .update({
          'name': wallet.name,
          'currency': wallet.currency,
          'initial_balance': wallet.initialBalance,
          'monthly_budget': wallet.monthlyBudget,
          'cycle_start_day': wallet.cycleStartDay,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', wallet.id)
        .eq('user_id', _userId);
  }

  Future<void> _syncCycleIncome(
    WalletSettings wallet, {
    WalletSettings? previousWallet,
  }) async {
    final period = FinancePeriod.cycleContaining(
      DateTime.now(),
      wallet.cycleStartDay,
    );
    final date = _dateString(period.start);
    final id = 'cycle-income-${wallet.id}-$date';
    final previousId = previousWallet == null
        ? null
        : 'cycle-income-${wallet.id}-${_dateString(FinancePeriod.cycleContaining(DateTime.now(), previousWallet.cycleStartDay).start)}';
    if (wallet.initialBalance <= 0) {
      if (previousWallet == null) return;
      final ids = {id, ?previousId}.toList();
      await client
          .from('transactions')
          .delete()
          .eq('user_id', _userId)
          .inFilter('id', ids);
      return;
    }

    final values = {
      'id': id,
      'user_id': _userId,
      'wallet_id': wallet.id,
      'category_id': _categoryId('income-salary'),
      'transaction_type': TransactionKind.income.databaseValue,
      'amount': wallet.initialBalance,
      'transaction_date': date,
      'note': 'Saldo awal siklus',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    final upsert = client.from('transactions').upsert(values, onConflict: 'id');
    if (previousId == null || previousId == id) {
      await upsert;
      return;
    }
    await Future.wait([
      upsert,
      client
          .from('transactions')
          .delete()
          .eq('id', previousId)
          .eq('user_id', _userId),
    ]);
  }

  @override
  Future<void> addTransaction(FinanceTransaction transaction) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await client.from('transactions').upsert({
      'id': transaction.id.isEmpty ? _newId('transaction') : transaction.id,
      'user_id': _userId,
      'wallet_id': transaction.walletId,
      'category_id': transaction.categoryId,
      'transaction_type': transaction.kind.databaseValue,
      'amount': transaction.amount,
      'transaction_date': _dateString(transaction.date),
      'note': transaction.note.trim(),
      'created_at': now,
      'updated_at': now,
    }, onConflict: 'id');
  }

  @override
  Future<void> updateTransaction(FinanceTransaction transaction) async {
    await client
        .from('transactions')
        .update({
          'wallet_id': transaction.walletId,
          'category_id': transaction.categoryId,
          'transaction_type': transaction.kind.databaseValue,
          'amount': transaction.amount,
          'transaction_date': _dateString(transaction.date),
          'note': transaction.note.trim(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', transaction.id)
        .eq('user_id', _userId);
  }

  @override
  Future<void> deleteTransaction(String transactionId) async {
    await client
        .from('transactions')
        .delete()
        .eq('id', transactionId)
        .eq('user_id', _userId);
  }

  @override
  Future<void> addCategory(FinanceCategory category) async {
    await client.from('categories').upsert({
      'id': category.id.isEmpty ? _newId('category') : category.id,
      'user_id': _userId,
      'name': category.name.trim(),
      'transaction_type': category.kind.databaseValue,
      'icon_key': category.iconKey,
      'color_hex': category.colorHex,
      'is_default': false,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'id');
  }

  @override
  Future<void> updateCategory(FinanceCategory category) async {
    await client
        .from('categories')
        .update({
          'name': category.name.trim(),
          'transaction_type': category.kind.databaseValue,
          'icon_key': category.iconKey,
          'color_hex': category.colorHex,
        })
        .eq('id', category.id)
        .eq('user_id', _userId);
  }

  @override
  Future<void> deleteCategory(String categoryId) async {
    await client
        .from('categories')
        .delete()
        .eq('id', categoryId)
        .eq('user_id', _userId);
  }

  String _newId(String prefix) =>
      '$_userId-$prefix-${DateTime.now().microsecondsSinceEpoch}';

  String _dateString(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
