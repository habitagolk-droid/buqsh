import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:six_cash/data/api/api_client.dart';
import 'package:six_cash/features/transaction_money/domain/reposotories/transaction_repo.dart';
import 'package:six_cash/util/app_constants.dart';

class _NoRequestApiClient implements ApiClient {
  int postCalls = 0;

  @override
  Future<Response> postData(
    String uri,
    dynamic body, {
    Map<String, String>? headers,
    bool sensitive = false,
  }) async {
    postCalls++;
    return Response(statusCode: 200);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'disabled SMS transfers return 503 without making an API request',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final apiClient = _NoRequestApiClient();
      final repository = TransactionRepo(
        apiClient: apiClient,
        sharedPreferences: preferences,
      );

      expect(AppConstants.smsTransfersEnabled, isFalse);
      final response = await repository.createSmsTransferApi(
        phoneNumber: '+967700000000',
        amount: 1,
        currencyCode: 'YER',
        idempotencyKey: 'test-reference-1',
      );

      expect(response.statusCode, 503);
      expect(apiClient.postCalls, 0);
    },
  );
}
