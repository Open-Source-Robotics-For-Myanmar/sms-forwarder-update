import 'package:flutter_test/flutter_test.dart';
import 'package:sms_forwarder/validation.dart';

void main() {
  test('validates international and local phone numbers without accepting text', () {
    expect(validPhone('+959123456789'), isTrue);
    expect(validPhone('09 123-4567'), isTrue);
    expect(validPhone('hello1234567'), isFalse);
    expect(validPhone('123'), isFalse);
    expect(validPhone('++9591234567'), isFalse);
  });
}
