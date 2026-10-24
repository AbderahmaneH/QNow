import 'countries.dart';

final _e164 = RegExp(r'^\+[1-9][0-9]{6,14}$');

/// Turns what someone types ("0551 23 45 67", "00213551234567",
/// "+213 551-23-45-67") into E.164 ("+213551234567"), which is what the
/// database accepts. Local numbers use the business country's calling code.
/// Returns null when the result is not a plausible number.
String? normalizePhone(String input, {String? countryCode}) {
  var digits = input.trim().replaceAll(RegExp(r'[\s\-.()/]'), '');
  if (digits.isEmpty) return null;
  if (digits.startsWith('00')) digits = '+${digits.substring(2)}';
  if (!digits.startsWith('+')) {
    final calling = countryByCode(countryCode)?.callingCode;
    if (calling == null) return null;
    // A leading 0 is the national trunk prefix (0551... in Algeria, 06... in France).
    digits = '+$calling${digits.startsWith('0') ? digits.substring(1) : digits}';
  }
  return _e164.hasMatch(digits) ? digits : null;
}

bool isValidE164(String value) => _e164.hasMatch(value);
