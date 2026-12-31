import 'package:flutter_test/flutter_test.dart';
import 'package:sportify_amateur/core/utils/api_error_messages.dart';

void main() {
  test('los errores crudos se traducen a mensajes legibles', () {
    expect(
      ApiErrorMessages.from(Exception('Unauthorized')),
      isNot(contains('Unauthorized')),
    );
  });
}
