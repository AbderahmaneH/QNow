import 'package:booking_app/core/phone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizePhone', () {
    test('turns local numbers into E.164 with the business country code', () {
      expect(normalizePhone('0551 23 45 67', countryCode: 'DZ'), '+213551234567');
      expect(normalizePhone('06 12 34 56 78', countryCode: 'FR'), '+33612345678');
      expect(normalizePhone('0661-23-45-67', countryCode: 'dz'), '+213661234567');
    });

    test('keeps international numbers whatever the business country', () {
      expect(normalizePhone('+33 6 12 34 56 78', countryCode: 'DZ'), '+33612345678');
      expect(normalizePhone('00213 551 23 45 67', countryCode: 'FR'), '+213551234567');
    });

    test('rejects what cannot be a phone number', () {
      expect(normalizePhone('', countryCode: 'DZ'), isNull);
      expect(normalizePhone('12', countryCode: 'DZ'), isNull);
      expect(normalizePhone('call me', countryCode: 'DZ'), isNull);
      expect(normalizePhone('0551234567', countryCode: null), isNull, reason: 'local number without a country');
    });

    test('isValidE164 matches the database domain', () {
      expect(isValidE164('+213551234567'), isTrue);
      expect(isValidE164('0551234567'), isFalse);
      expect(isValidE164('+0123456789'), isFalse);
    });
  });
}
