import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:six_cash/data/local/encrypted_snapshot_database.dart';

abstract interface class SnapshotKeyStore {
  Future<String?> readKey();
  Future<void> writeKey(String key);
}

class FlutterSecureSnapshotKeyStore implements SnapshotKeyStore {
  FlutterSecureSnapshotKeyStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _storageKey = 'buqsh_offline_snapshot_encryption_key_v1';
  static const _androidOptions = AndroidOptions(
    encryptedSharedPreferences: true,
    resetOnError: false,
  );
  static const _iosOptions = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
    synchronizable: false,
  );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readKey() => _storage.read(
    key: _storageKey,
    aOptions: _androidOptions,
    iOptions: _iosOptions,
  );

  @override
  Future<void> writeKey(String key) => _storage.write(
    key: _storageKey,
    value: key,
    aOptions: _androidOptions,
    iOptions: _iosOptions,
  );
}

class SnapshotEncryptionKeyManager {
  SnapshotEncryptionKeyManager({
    required SnapshotKeyStore keyStore,
    Random? random,
  }) : _keyStore = keyStore,
       _random = random ?? Random.secure();

  final SnapshotKeyStore _keyStore;
  final Random _random;

  Future<String> getOrCreateKey() async {
    final existing = await _keyStore.readKey();
    if (existing != null && _isValidKey(existing)) return existing;

    final bytes = List<int>.generate(32, (_) => _random.nextInt(256));
    final key = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    await _keyStore.writeKey(key);

    final persisted = await _keyStore.readKey();
    if (persisted != key) {
      throw StateError(
        'Failed to persist the offline snapshot encryption key.',
      );
    }
    return key;
  }

  bool _isValidKey(String value) =>
      RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(value);
}

abstract interface class OfflineSnapshotStore {
  bool get isSupported;

  Future<OfflineSnapshot?> readSnapshot({
    required int userId,
    required String role,
    required String snapshotKey,
  });

  Future<void> saveSnapshot({
    required int userId,
    required String role,
    required String snapshotKey,
    required Map<String, dynamic> payload,
    DateTime? syncedAtUtc,
  });

  Future<void> clearUserSnapshots({required int userId, required String role});
}

class EncryptedOfflineSnapshotStore implements OfflineSnapshotStore {
  EncryptedOfflineSnapshotStore({
    required SnapshotEncryptionKeyManager keyManager,
    Future<String> Function()? directoryPathProvider,
    bool? supportedOverride,
  }) : _keyManager = keyManager,
       _directoryPathProvider = directoryPathProvider ?? _defaultDirectoryPath,
       _supportedOverride = supportedOverride;

  final SnapshotEncryptionKeyManager _keyManager;
  final Future<String> Function() _directoryPathProvider;
  final bool? _supportedOverride;
  EncryptedSnapshotDatabase? _database;
  Future<EncryptedSnapshotDatabase>? _databaseFuture;

  @override
  bool get isSupported =>
      _supportedOverride ??
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS));

  static Future<String> _defaultDirectoryPath() async =>
      (await getApplicationSupportDirectory()).path;

  Future<EncryptedSnapshotDatabase> _openDatabase() {
    if (!isSupported) {
      throw UnsupportedError(
        'Offline snapshots are supported on Android/iOS only.',
      );
    }
    if (_database != null) return Future.value(_database);
    return _databaseFuture ??= _createDatabase();
  }

  Future<EncryptedSnapshotDatabase> _createDatabase() async {
    try {
      final directory = await _directoryPathProvider();
      final key = await _keyManager.getOrCreateKey();
      final database = EncryptedSnapshotDatabase(
        databaseFile: _snapshotFile(directory),
        encryptionKeyHex: key,
      );
      await database.open();
      _database = database;
      return database;
    } catch (_) {
      _databaseFuture = null;
      rethrow;
    }
  }

  // Keep file construction in one place and avoid persisting anything in cache/temp dirs.
  File _snapshotFile(String directory) =>
      File('$directory/buqsh_offline_snapshots.db');

  @override
  Future<OfflineSnapshot?> readSnapshot({
    required int userId,
    required String role,
    required String snapshotKey,
  }) async {
    if (!isSupported) return null;
    return (await _openDatabase()).readSnapshot(
      userId: userId,
      role: role,
      snapshotKey: snapshotKey,
    );
  }

  @override
  Future<void> saveSnapshot({
    required int userId,
    required String role,
    required String snapshotKey,
    required Map<String, dynamic> payload,
    DateTime? syncedAtUtc,
  }) async {
    if (!isSupported) return;
    await (await _openDatabase()).saveSnapshot(
      userId: userId,
      role: role,
      snapshotKey: snapshotKey,
      payload: payload,
      syncedAtUtc: syncedAtUtc,
    );
  }

  @override
  Future<void> clearUserSnapshots({
    required int userId,
    required String role,
  }) async {
    if (!isSupported) return;
    await (await _openDatabase()).clearUserSnapshots(
      userId: userId,
      role: role,
    );
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
    _databaseFuture = null;
  }
}
