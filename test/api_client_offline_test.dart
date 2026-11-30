import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:six_cash/data/api/api_client.dart';
import 'package:six_cash/services/fcm_service.dart';
import 'package:six_cash/util/app_constants.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ApiClient offline session', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        AppConstants.offlineSession: true,
      });
    });

    test(
      'GET returns a read-only response before attempting the network',
      () async {
        final preferences = await SharedPreferences.getInstance();
        final apiClient = ApiClient(
          appBaseUrl: 'http://127.0.0.1:1',
          sharedPreferences: preferences,
          deiceInfo: BaseDeviceInfo({'isPhysicalDevice': false}),
          uniqueId: 'offline-test-device',
        );

        final response = await apiClient.getData('/offline-test');

        expect(response.statusCode, 423);
      },
    );
  });

  group('FCM offline session', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        AppConstants.offlineSession: true,
      });
    });

    test('does not sync or clear FCM with the backend', () async {
      expect(await FcmService.syncForRole(UserRole.customer), isFalse);
      expect(await FcmService.clearForRole(UserRole.customer), isFalse);
    });
  });
}
