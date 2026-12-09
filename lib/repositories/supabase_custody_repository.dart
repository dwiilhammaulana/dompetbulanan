import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/custody_models.dart';
import 'custody_repository.dart';

class SupabaseCustodyRepository implements CustodyRepository {
  SupabaseCustodyRepository(this.client);

  static const _accountColumns = 'id,name,created_at';
  static const _entryColumns =
      'id,account_id,entry_type,amount,entry_date,note';
  static const _pageSize = 1000;

  final SupabaseClient client;

  String get _userId {
    final id = client.auth.currentUser?.id;
    if (id == null) throw StateError('Silakan masuk terlebih dahulu.');
    return id;
  }

  @override
  Future<List<CustodyAccount>> loadAccounts() async {
    final rows = await client
        .from('custody_accounts')
        .select(_accountColumns)
        .eq('user_id', _userId)
        .order('created_at', ascending: false);
    return rows
        .map(
          (row) => CustodyAccount(
            id: row['id'] as String,
            name: row['name'] as String,
            createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<List<CustodyEntry>> loadEntries() async {
    final entries = <CustodyEntry>[];
    var from = 0;
    while (true) {
      final rows = await client
          .from('custody_entries')
          .select(_entryColumns)
          .eq('user_id', _userId)
          .order('entry_date', ascending: false)
          .order('created_at', ascending: false)
          .range(from, from + _pageSize - 1);
      entries.addAll(
        rows.map(
          (row) => CustodyEntry(
            id: row['id'] as String,
            accountId: row['account_id'] as String,
            kind: _entryKind(row['entry_type'] as String),
            amount: (row['amount'] as num).toDouble(),
            date: DateTime.parse(row['entry_date'] as String),
            note: row['note'] as String? ?? '',
          ),
        ),
      );
      if (rows.length < _pageSize) break;
      from += _pageSize;
    }
    return List.unmodifiable(entries);
  }

  @override
  Future<void> addAccount(CustodyAccount account) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await client.from('custody_accounts').upsert({
      'id': account.id.isEmpty ? _newId('custody-account') : account.id,
      'user_id': _userId,
      'name': account.name.trim(),
      'created_at': now,
      'updated_at': now,
    }, onConflict: 'id');
  }

  @override
  Future<void> updateAccount(CustodyAccount account) async {
    await client
        .from('custody_accounts')
        .update({
          'name': account.name.trim(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', account.id)
        .eq('user_id', _userId);
  }

  @override
  Future<void> deleteAccount(String accountId) async {
    await client
        .from('custody_accounts')
        .delete()
        .eq('id', accountId)
        .eq('user_id', _userId);
  }

  @override
  Future<void> addEntry(CustodyEntry entry) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await client.from('custody_entries').upsert({
      'id': entry.id.isEmpty ? _newId('custody-entry') : entry.id,
      'user_id': _userId,
      'account_id': entry.accountId,
      'entry_type': entry.kind.databaseValue,
      'amount': entry.amount,
      'entry_date': _dateString(entry.date),
      'note': entry.note.trim(),
      'created_at': now,
      'updated_at': now,
    }, onConflict: 'id');
  }

  @override
  Future<void> updateEntry(CustodyEntry entry) async {
    await client
        .from('custody_entries')
        .update({
          'account_id': entry.accountId,
          'entry_type': entry.kind.databaseValue,
          'amount': entry.amount,
          'entry_date': _dateString(entry.date),
          'note': entry.note.trim(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', entry.id)
        .eq('user_id', _userId);
  }

  @override
  Future<void> deleteEntry(String entryId) async {
    await client
        .from('custody_entries')
        .delete()
        .eq('id', entryId)
        .eq('user_id', _userId);
  }

  CustodyEntryKind _entryKind(String value) => value == 'withdrawal'
      ? CustodyEntryKind.withdrawal
      : CustodyEntryKind.deposit;

  String _newId(String prefix) =>
      '$_userId-$prefix-${DateTime.now().microsecondsSinceEpoch}';

  String _dateString(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
