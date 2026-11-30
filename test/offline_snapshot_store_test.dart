import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:six_cash/data/local/offline_snapshot_store.dart';

class MemorySnapshotKeyStore implements SnapshotKeyStore {
  String? value;
  int writes = 0;

  @override
  Future<String?> readKey() async => value;

  @override
  Future<void> writeKey(String key) async {
    writes++;
    value = key;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('generates one 256-bit key and reuses its persisted value', () async {
    final keyStore = MemorySnapshotKeyStore();
    final manager = SnapshotEncryptionKeyManager(keyStore: keyStore);

    final firstKey = await manager.getOrCreateKey();
    final nextKey = await manager.getOrCreateKey();

    expect(firstKey, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(nextKey, firstKey);
    expect(keyStore.value, firstKey);
    expect(keyStore.writes, 1);
  });

  test(
    'does not access disk or secure key storage on unsupported platforms',
    () async {
      final keyStore = MemorySnapshotKeyStore();
      final tempDirectory = await Directory.systemTemp.createTemp(
        'buqsh-unsupported-cache-test-',
      );
      addTearDown(() => tempDirectory.delete(recursive: true));
      final store = EncryptedOfflineSnapshotStore(
        keyManager: SnapshotEncryptionKeyManager(keyStore: keyStore),
        directoryPathProvider: () async => tempDirectory.path,
        supportedOverride: false,
      );

      expect(store.isSupported, isFalse);
      expect(
        await store.readSnapshot(
          userId: 1,
          role: 'customer',
          snapshotKey: 'profile',
        ),
        isNull,
      );
      await store.saveSnapshot(
        userId: 1,
        role: 'customer',
        snapshotKey: 'profile',
        payload: {'name': 'Local only'},
      );

      expect(keyStore.writes, 0);
      expect(
        await File('${tempDirectory.path}/buqsh_offline_snapshots.db').exists(),
        isFalse,
      );
    },
  );

  test('persists snapshots through the encrypted store instance', () async {
    final keyStore = MemorySnapshotKeyStore();
    final tempDirectory = await Directory.systemTemp.createTemp(
      'buqsh-supported-cache-test-',
    );
    addTearDown(() => tempDirectory.delete(recursive: true));
    final syncedAt = DateTime.utc(2026, 11, 30, 12);

    EncryptedOfflineSnapshotStore createStore() =>
        EncryptedOfflineSnapshotStore(
          keyManager: SnapshotEncryptionKeyManager(keyStore: keyStore),
          directoryPathProvider: () async => tempDirectory.path,
          supportedOverride: true,
        );

    final firstStore = createStore();
    await firstStore.saveSnapshot(
      userId: 41,
      role: 'customer',
      snapshotKey: 'wallets',
      payload: {
        'wallets': [
          {'balance': 125.0},
        ],
      },
      syncedAtUtc: syncedAt,
    );
    await firstStore.close();

    final reopenedStore = createStore();
    addTearDown(reopenedStore.close);
    final snapshot = await reopenedStore.readSnapshot(
      userId: 41,
      role: 'customer',
      snapshotKey: 'wallets',
    );

    expect(snapshot?.payload['wallets'], isNotEmpty);
    expect(snapshot?.syncedAtUtc, syncedAt);
    expect(keyStore.writes, 1);
  });
}
