import '../models/custody_models.dart';

abstract class CustodyRepository {
  Future<List<CustodyAccount>> loadAccounts();

  Future<List<CustodyEntry>> loadEntries();

  Future<void> addAccount(CustodyAccount account);

  Future<void> updateAccount(CustodyAccount account);

  Future<void> deleteAccount(String accountId);

  Future<void> addEntry(CustodyEntry entry);

  Future<void> updateEntry(CustodyEntry entry);

  Future<void> deleteEntry(String entryId);
}
