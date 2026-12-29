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
  test('Other is reserved for explicitly international phone numbers', () {
    expect(detectMobileOperator('+65 91830756'), 'Other');
    expect(detectMobileOperator('0091 9876543210'), 'Other');
    expect(detectMobileOperator('+959712345678'), 'ATOM');
    expect(detectMobileOperator('0095 9712345678'), 'ATOM');
    expect(detectMobileOperator('09123456789'), '');
    expect(detectMobileOperator('123456789'), '');
  });
  test('separates Myanmar phone formats from foreign phone formats', () {
    expect(detectPhoneCountry('09212345678'), 'Myanmar');
    expect(detectPhoneCountry('09312345678'), 'Myanmar');
    expect(detectPhoneCountry('09412345678'), 'Myanmar');
    expect(detectPhoneCountry('09512345678'), 'Myanmar');
    expect(detectPhoneCountry('09812345678'), 'Myanmar');
    expect(detectPhoneCountry('+959712345678'), 'Myanmar');
    expect(detectPhoneCountry('959712345678'), 'Myanmar');
    expect(detectPhoneCountry('+65 91830756'), 'Foreign');
    expect(detectPhoneCountry('+1 202-555-0100'), 'Foreign');
    expect(detectPhoneCountry('959'), '');
    expect(detectPhoneCountry('abc+65 91830756'), '');
    expect(detectPhoneCountry('6591830756'), '');
    expect(detectPhoneCountry(''), '');
  });
}
