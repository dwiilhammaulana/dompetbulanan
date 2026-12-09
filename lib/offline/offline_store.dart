import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class OfflineOperation {
  const OfflineOperation({
    required this.sequence,
    required this.id,
    required this.userId,
    required this.scope,
    required this.action,
    required this.payload,
  });

  final int sequence;
  final String id;
  final String userId;
  final String scope;
  final String action;
  final Map<String, dynamic> payload;

  factory OfflineOperation.fromRow(Map<String, Object?> row) =>
      OfflineOperation(
        sequence: row['sequence'] as int,
        id: row['id'] as String,
        userId: row['user_id'] as String,
        scope: row['scope'] as String,
        action: row['action'] as String,
        payload: Map<String, dynamic>.from(
          jsonDecode(row['payload'] as String) as Map,
        ),
      );
}

class OfflineStore {
  OfflineStore(this._factory, {this.databasePath});

  factory OfflineStore.forCurrentPlatform() =>
      OfflineStore(databaseFactorySqflitePlugin);

  static const _databaseName = 'dompet_bulanan_offline.db';

  final DatabaseFactory _factory;
  final String? databasePath;
  Database? _database;
  Future<Database>? _openingDatabase;

  Future<Database> get _db {
    final existing = _database;
    if (existing != null) return Future.value(existing);
    return _openingDatabase ??= _openDatabase();
  }

  Future<Database> _openDatabase() async {
    final resolvedPath =
        databasePath ??
        path.join(await _factory.getDatabasesPath(), _databaseName);
    try {
      final database = await _factory.openDatabase(
        resolvedPath,
        options: OpenDatabaseOptions(
          version: 1,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: (db, version) async {
            await db.execute('''
            CREATE TABLE snapshots (
              user_id TEXT NOT NULL,
              scope TEXT NOT NULL,
              payload TEXT NOT NULL,
              updated_at INTEGER NOT NULL,
              PRIMARY KEY (user_id, scope)
            )
          ''');
            await db.execute('''
            CREATE TABLE outbox (
              sequence INTEGER PRIMARY KEY AUTOINCREMENT,
              id TEXT NOT NULL UNIQUE,
              user_id TEXT NOT NULL,
              scope TEXT NOT NULL,
              action TEXT NOT NULL,
              payload TEXT NOT NULL,
              created_at INTEGER NOT NULL
            )
          ''');
            await db.execute('''
            CREATE INDEX outbox_user_scope_sequence_idx
            ON outbox(user_id, scope, sequence)
          ''');
          },
        ),
      );
      _database = database;
      return database;
    } finally {
      _openingDatabase = null;
    }
  }

  Future<String?> readSnapshot(String userId, String scope) async {
    final rows = await (await _db).query(
      'snapshots',
      columns: ['payload'],
      where: 'user_id = ? AND scope = ?',
      whereArgs: [userId, scope],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.single['payload'] as String;
  }

  Future<void> writeSnapshot(
    String userId,
    String scope,
    String payload,
  ) async {
    await (await _db).insert('snapshots', {
      'user_id': userId,
      'scope': scope,
      'payload': payload,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> writeSnapshotAndEnqueue({
    required String userId,
    required String scope,
    required String snapshot,
    required String operationId,
    required String action,
    required Map<String, dynamic> payload,
  }) async {
    final db = await _db;
    await db.transaction((transaction) async {
      await transaction.insert('snapshots', {
        'user_id': userId,
        'scope': scope,
        'payload': snapshot,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await transaction.insert('outbox', {
        'id': operationId,
        'user_id': userId,
        'scope': scope,
        'action': action,
        'payload': jsonEncode(payload),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  Future<List<OfflineOperation>> pendingOperations(
    String userId,
    String scope,
  ) async {
    final rows = await (await _db).query(
      'outbox',
      where: 'user_id = ? AND scope = ?',
      whereArgs: [userId, scope],
      orderBy: 'sequence ASC',
    );
    return rows.map(OfflineOperation.fromRow).toList(growable: false);
  }

  Future<bool> hasPending(String userId, {String? scope}) async {
    final rows = await (await _db).query(
      'outbox',
      columns: ['sequence'],
      where: scope == null ? 'user_id = ?' : 'user_id = ? AND scope = ?',
      whereArgs: scope == null ? [userId] : [userId, scope],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> completeOperation(String operationId) async {
    await (await _db).delete(
      'outbox',
      where: 'id = ?',
      whereArgs: [operationId],
    );
  }

  Future<void> close() async {
    final database = _database ?? await _openingDatabase;
    _database = null;
    _openingDatabase = null;
    await database?.close();
  }
}
