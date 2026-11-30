import 'package:flutter_test/flutter_test.dart';
import 'package:six_cash/main.dart';

void main() {
  test('MyApp preserves startup language data and notification route ID', () {
    final languages = <String, Map<String, String>>{
      'en': {'hello': 'Hello'},
    };
    const orderId = 42;

    final app = MyApp(languages: languages, orderID: orderId);

    expect(app.languages, same(languages));
    expect(app.orderID, orderId);
  });
}
