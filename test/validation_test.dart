import 'package:flutter_test/flutter_test.dart';
import 'package:sms_forwarder/validation.dart';

void main() {
  test(
    'validates international and local phone numbers without accepting text',
    () {
      expect(validPhone('+959123456789'), isTrue);
      expect(validPhone('09 123-4567'), isTrue);
      expect(validPhone('hello1234567'), isFalse);
      expect(validPhone('123'), isFalse);
      expect(validPhone('++9591234567'), isFalse);
    },
  );
  test('normalizes Myanmar source numbers for SMS', () {
    expect(normalizeSmsPhone('9784037669'), '09784037669');
    expect(normalizeSmsPhone('979016250'), '0979016250');
    expect(normalizeSmsPhone('0951234567'), '0951234567');
    expect(normalizeSmsPhone('959793055106'), '+959793055106');
    expect(normalizeSmsPhone('+65 91830756'), '+6591830756');
  });
  test('detects common Myanmar mobile operators from phone prefixes', () {
    expect(detectMobileOperator('09784037669'), 'ATOM');
    expect(detectMobileOperator('09961234567'), 'U9');
    expect(detectMobileOperator('09661234567'), 'Mytel');
    expect(detectMobileOperator('09691234567'), 'Mytel');
    expect(detectMobileOperator('09401234567'), 'MPT');
    expect(detectMobileOperator('09201234567'), 'MPT');
    expect(detectMobileOperator('09501234567'), 'MPT');
    expect(detectMobileOperator('09801234567'), 'MPT');
  });
}
