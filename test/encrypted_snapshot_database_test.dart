import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:six_cash/data/local/encrypted_snapshot_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDirectory;
  late File databaseFile;
  late EncryptedSnapshotDatabase database;

  final keyA = List.filled(64, 'a').join();
  final keyB = List.filled(64, 'b').join();

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('buqsh-cache-test-');
    databaseFile = File('${tempDirectory.path}/snapshots.db');
    database = EncryptedSnapshotDatabase(
      databaseFile: databaseFile,
      encryptionKeyHex: keyA,
    );
  });

  tearDown(() async {
    await database.close();
    if (await tempDirectory.exists()) {
      await tempDirectory.delete(recursive: true);
    }
  });

  test('round-trips a snapshot without crossing user or role boundaries', () async {
    final syncedAt = DateTime.utc(2026, 11, 30, 12);
    await database.saveSnapshot(
      userId: 12,
      role: 'customer',
      snapshotKey: 'wallets',
      payload: {'wallets': <Map<String, Object>>[{'balance': 17.5}]},
      syncedAtUtc: syncedAt,
    );

    final customerSnapshot = await database.readSnapshot(
      userId: 12,
      role: 'customer',
      snapshotKey: 'wallets',
    );
    final otherUserSnapshot = await database.readSnapshot(
      userId: 13,
      role: 'customer',
      snapshotKey: 'wallets',
    );
    final otherRoleSnapshot = await database.readSnapshot(
      userId: 12,
      role: 'merchant',
      snapshotKey: 'wallets',
    );

    expect(customerSnapshot?.payload['wallets'], isNotEmpty);
    expect(customerSnapshot?.syncedAtUtc, syncedAt);
    expect(otherUserSnapshot, isNull);
    expect(otherRoleSnapshot, isNull);
  });

  test('database file does not expose a plain SQLite header', () async {
    await database.saveSnapshot(
      userId: 12,
      role: 'customer',
      snapshotKey: 'profile',
      payload: {'phone': 'private-value'},
    );

    final bytes = await databaseFile.readAsBytes();
    expect(bytes.length, greaterThan(16));
    expect(
      bytes.sublist(0, 16),
      isNot(equals(utf8.encode('SQLite format 3\u0000'))),
    );
    expect(utf8.decode(bytes, allowMalformed: true), isNot(contains('private-value')));
  });

  test('a wrong encryption key cannot read the existing snapshot database', () async {
    await database.saveSnapshot(
      userId: 12,
      role: 'customer',
      snapshotKey: 'profile',
      payload: {'phone': 'private-value'},
    );
    await database.close();

    final wrongKeyDatabase = EncryptedSnapshotDatabase(
      databaseFile: databaseFile,
      encryptionKeyHex: keyB,
    );
    addTearDown(wrongKeyDatabase.close);

    expect(wrongKeyDatabase.open(), throwsA(anything));
  });

  test('clearing one account role leaves other roles untouched', () async {
    await database.saveSnapshot(
      userId: 12,
      role: 'customer',
      snapshotKey: 'profile',
      payload: {'name': 'Customer'},
    );
    await database.saveSnapshot(
      userId: 12,
      role: 'merchant',
      snapshotKey: 'profile',
      payload: {'name': 'Merchant'},
    );

    await database.clearUserSnapshots(userId: 12, role: 'customer');

    expect(
      await database.readSnapshot(
        userId: 12,
        role: 'customer',
        snapshotKey: 'profile',
      ),
      isNull,
    );
    expect(
      (await database.readSnapshot(
        userId: 12,
        role: 'merchant',
        snapshotKey: 'profile',
      ))?.payload['name'],
      'Merchant',
    );
  });
}
