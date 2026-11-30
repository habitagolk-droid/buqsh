import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

class OfflineSnapshot {
  const OfflineSnapshot({
    required this.payload,
    required this.syncedAtUtc,
  });

  final Map<String, dynamic> payload;
  final DateTime syncedAtUtc;
}

/// Small encrypted cache for server snapshots only. It is not a financial
/// ledger and must never be used to authorize or execute a transaction.
class EncryptedSnapshotDatabase {
  EncryptedSnapshotDatabase({
    required File databaseFile,
    required String encryptionKeyHex,
  })  : _databaseFile = databaseFile,
        _encryptionKeyHex = encryptionKeyHex {
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(encryptionKeyHex)) {
      throw ArgumentError.value(
        encryptionKeyHex,
        'encryptionKeyHex',
        'Expected a 256-bit key encoded as 64 hexadecimal characters.',
      );
    }
  }

  final File _databaseFile;
  final String _encryptionKeyHex;
  Database? _database;

  Future<void> open() async {
    if (_database != null) return;
    await _databaseFile.parent.create(recursive: true);

    final database = sqlite3.open(_databaseFile.path);
    try {
      if (database.select('PRAGMA cipher;').isEmpty) {
        throw StateError('SQLite encryption support is unavailable.');
      }
      database.execute("PRAGMA cipher = 'sqlcipher';");
      database.execute('PRAGMA key = "x\'$_encryptionKeyHex\'";');
      // Force key validation before creating or reading any application table.
      database.select('SELECT count(*) FROM sqlite_master;');
      database.execute('PRAGMA secure_delete = ON;');
      database.execute('''
        CREATE TABLE IF NOT EXISTS offline_snapshots (
          user_id INTEGER NOT NULL CHECK (user_id > 0),
          role TEXT NOT NULL,
          snapshot_key TEXT NOT NULL,
          payload_json TEXT NOT NULL,
          synced_at_utc_ms INTEGER NOT NULL,
          schema_version INTEGER NOT NULL,
          PRIMARY KEY (user_id, role, snapshot_key)
        ) WITHOUT ROWID;
      ''');
      _database = database;
    } catch (_) {
      database.close();
      rethrow;
    }
  }

  Future<void> saveSnapshot({
    required int userId,
    required String role,
    required String snapshotKey,
    required Map<String, dynamic> payload,
    DateTime? syncedAtUtc,
  }) async {
    _validateScope(userId, role, snapshotKey);
    await open();
    _database!.execute(
      '''
      INSERT INTO offline_snapshots (
        user_id, role, snapshot_key, payload_json, synced_at_utc_ms,
        schema_version
      ) VALUES (?, ?, ?, ?, ?, 1)
      ON CONFLICT(user_id, role, snapshot_key) DO UPDATE SET
        payload_json = excluded.payload_json,
        synced_at_utc_ms = excluded.synced_at_utc_ms,
        schema_version = excluded.schema_version;
      ''',
      [
        userId,
        role,
        snapshotKey,
        jsonEncode(payload),
        (syncedAtUtc ?? DateTime.now().toUtc()).toUtc().millisecondsSinceEpoch,
      ],
    );
  }

  Future<OfflineSnapshot?> readSnapshot({
    required int userId,
    required String role,
    required String snapshotKey,
  }) async {
    _validateScope(userId, role, snapshotKey);
    await open();
    final rows = _database!.select(
      '''
      SELECT payload_json, synced_at_utc_ms
      FROM offline_snapshots
      WHERE user_id = ? AND role = ? AND snapshot_key = ?
      LIMIT 1;
      ''',
      [userId, role, snapshotKey],
    );
    if (rows.isEmpty) return null;

    final decoded = jsonDecode(rows.first['payload_json'] as String);
    if (decoded is! Map) {
      throw const FormatException('Snapshot payload is not a JSON object.');
    }
    return OfflineSnapshot(
      payload: Map<String, dynamic>.from(decoded),
      syncedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        rows.first['synced_at_utc_ms'] as int,
        isUtc: true,
      ),
    );
  }

  Future<void> clearUserSnapshots({
    required int userId,
    required String role,
  }) async {
    _validateScope(userId, role, 'all');
    await open();
    _database!.execute(
      'DELETE FROM offline_snapshots WHERE user_id = ? AND role = ?;',
      [userId, role],
    );
  }

  Future<void> close() async {
    _database?.close();
    _database = null;
  }

  void _validateScope(int userId, String role, String snapshotKey) {
    if (userId <= 0) throw ArgumentError.value(userId, 'userId');
    if (role.trim().isEmpty) throw ArgumentError.value(role, 'role');
    if (snapshotKey.trim().isEmpty) {
      throw ArgumentError.value(snapshotKey, 'snapshotKey');
    }
  }
}
