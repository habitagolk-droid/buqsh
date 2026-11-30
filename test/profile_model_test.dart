import 'package:flutter_test/flutter_test.dart';
import 'package:six_cash/features/setting/domain/enums/kyc_verificaiton.dart';
import 'package:six_cash/features/setting/domain/models/profile_model.dart';

void main() {
  test('parses nullable profile fields and string-encoded numbers safely', () {
    final profile = ProfileModel.fromJson({
      'data': {
        'id': '42',
        'f_name': 'Test',
        'balance': null,
        'pending_balance': '12.75',
        'pending_withdraw_count': '3',
        'two_factor': '1',
        'is_kyc_verified': '1',
        'transaction_limits': {
          'daily_add_money_count': '4',
          'daily_add_money_amount': '200.50',
        },
      },
    });

    expect(profile.id, 42);
    expect(profile.fName, 'Test');
    expect(profile.balance, isNull);
    expect(profile.pendingBalance, 12.75);
    expect(profile.pendingWithdrawCount, 3);
    expect(profile.twoFactor, isTrue);
    expect(profile.kycStatus, KycVerification.approve);
    expect(profile.transactionLimits?.dailyAddMoneyCount, 4);
    expect(profile.transactionLimits?.dailyAddMoneyAmount, 200.5);
    expect(profile.transactionLimits?.monthlySendMoneyCount, isNull);
  });

  test(
    'serializes a profile snapshot without FCM token and round-trips it',
    () {
      final profile = ProfileModel.fromJson({
        'id': 7,
        'f_name': 'Demo',
        'l_name': 'Customer',
        'fcm_token': 'must-not-be-cached',
        'balance': '50.25',
        'transaction_limits': <String, dynamic>{},
      });

      final snapshot = profile.toOfflineSnapshotJson();
      expect(snapshot.containsKey('fcm_token'), isFalse);

      final restored = ProfileModel.fromJson(snapshot);
      expect(restored.id, 7);
      expect(restored.fName, 'Demo');
      expect(restored.lName, 'Customer');
      expect(restored.balance, 50.25);
      expect(restored.transactionLimits, isNotNull);
    },
  );
}
