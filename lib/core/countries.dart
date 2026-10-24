/// Countries offered at signup, with sensible defaults. Anything else can be
/// set by picking a timezone and currency by hand.
class CountryInfo {
  const CountryInfo(this.code, this.timezone, this.currency, this.callingCode, this.names);

  final String code;
  final String timezone;
  final String currency;
  final String callingCode;
  final Map<String, String> names;

  String name(String languageCode) => names[languageCode] ?? names['en']!;

  /// Algeria's working week runs Saturday to Thursday; most places Monday to Saturday.
  List<int> get defaultOpenWeekdays => const {'DZ', 'SA', 'EG', 'QA'}.contains(code)
      ? const [6, 0, 1, 2, 3, 4]
      : const [1, 2, 3, 4, 5, 6];
}

const countries = <CountryInfo>[
  CountryInfo('DZ', 'Africa/Algiers', 'DZD', '213', {'en': 'Algeria', 'fr': 'Algérie', 'ar': 'الجزائر'}),
  CountryInfo('MA', 'Africa/Casablanca', 'MAD', '212', {'en': 'Morocco', 'fr': 'Maroc', 'ar': 'المغرب'}),
  CountryInfo('TN', 'Africa/Tunis', 'TND', '216', {'en': 'Tunisia', 'fr': 'Tunisie', 'ar': 'تونس'}),
  CountryInfo('FR', 'Europe/Paris', 'EUR', '33', {'en': 'France', 'fr': 'France', 'ar': 'فرنسا'}),
  CountryInfo('BE', 'Europe/Brussels', 'EUR', '32', {'en': 'Belgium', 'fr': 'Belgique', 'ar': 'بلجيكا'}),
  CountryInfo('CH', 'Europe/Zurich', 'CHF', '41', {'en': 'Switzerland', 'fr': 'Suisse', 'ar': 'سويسرا'}),
  CountryInfo('CA', 'America/Toronto', 'CAD', '1', {'en': 'Canada', 'fr': 'Canada', 'ar': 'كندا'}),
  CountryInfo('US', 'America/New_York', 'USD', '1', {'en': 'United States', 'fr': 'États-Unis', 'ar': 'الولايات المتحدة'}),
  CountryInfo('GB', 'Europe/London', 'GBP', '44', {'en': 'United Kingdom', 'fr': 'Royaume-Uni', 'ar': 'المملكة المتحدة'}),
  CountryInfo('EG', 'Africa/Cairo', 'EGP', '20', {'en': 'Egypt', 'fr': 'Égypte', 'ar': 'مصر'}),
  CountryInfo('SA', 'Asia/Riyadh', 'SAR', '966', {'en': 'Saudi Arabia', 'fr': 'Arabie saoudite', 'ar': 'السعودية'}),
  CountryInfo('AE', 'Asia/Dubai', 'AED', '971', {'en': 'United Arab Emirates', 'fr': 'Émirats arabes unis', 'ar': 'الإمارات'}),
  CountryInfo('QA', 'Asia/Qatar', 'QAR', '974', {'en': 'Qatar', 'fr': 'Qatar', 'ar': 'قطر'}),
  CountryInfo('LB', 'Asia/Beirut', 'USD', '961', {'en': 'Lebanon', 'fr': 'Liban', 'ar': 'لبنان'}),
  CountryInfo('SN', 'Africa/Dakar', 'XOF', '221', {'en': 'Senegal', 'fr': 'Sénégal', 'ar': 'السنغال'}),
  CountryInfo('CI', 'Africa/Abidjan', 'XOF', '225', {'en': 'Côte d’Ivoire', 'fr': 'Côte d’Ivoire', 'ar': 'ساحل العاج'}),
];

CountryInfo? countryByCode(String? code) {
  for (final c in countries) {
    if (c.code == code?.toUpperCase()) return c;
  }
  return null;
}

/// Currencies offered in settings (ISO 4217).
const currencies = ['DZD', 'MAD', 'TND', 'EUR', 'CHF', 'CAD', 'USD', 'GBP', 'EGP', 'SAR', 'AED', 'QAR', 'XOF'];
