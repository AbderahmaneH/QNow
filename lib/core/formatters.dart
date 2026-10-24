import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';

/// Locale for dates and numbers: language plus the business country when
/// intl knows that combination (fr_DZ, ar_DZ use Latin digits), else the
/// language alone.
String formatLocale(Locale locale, [String? country]) {
  if (country != null && country.isNotEmpty) {
    final combined = '${locale.languageCode}_${country.toUpperCase()}';
    if (DateFormat.localeExists(combined)) return combined;
  }
  return locale.languageCode;
}

class Formats {
  Formats(this.locale, {this.country});

  factory Formats.of(BuildContext context, {String? country}) =>
      Formats(Localizations.localeOf(context), country: country);

  final Locale locale;
  final String? country;

  String get _tag => formatLocale(locale, country);

  /// 14:30
  String time(DateTime localTime) => DateFormat.Hm(_tag).format(localTime);

  /// Tue 27 Oct
  String day(DateTime date) => DateFormat.MMMEd(_tag).format(date);

  /// Tuesday 27 October
  String longDay(DateTime date) => DateFormat.MMMMEEEEd(_tag).format(date);

  /// Tuesday (a weekday from its number, 0 = Sunday as in the database)
  String weekday(int weekday) {
    // 2023-01-01 was a Sunday.
    return DateFormat.EEEE(_tag).format(DateTime(2023, 1, 1 + weekday));
  }

  String shortWeekday(int weekday) => DateFormat.E(_tag).format(DateTime(2023, 1, 1 + weekday));

  /// 27/10/2026
  String date(DateTime date) => DateFormat.yMd(_tag).format(date);

  /// Money in minor units. Whole amounts show without decimals.
  String money(int cents, String currency) {
    final format = NumberFormat.currency(
      locale: _tag,
      name: currency,
      symbol: NumberFormat.simpleCurrency(locale: _tag, name: currency).currencySymbol,
      decimalDigits: cents % 100 == 0 ? 0 : 2,
    );
    return format.format(cents / 100);
  }

  String percent(double ratio) => NumberFormat.percentPattern(_tag).format(ratio);
}

/// "45 min", "1 hour", "1 h 30" using the app's translations.
String formatDuration(int minutes, AppLocalizations l10n) {
  if (minutes < 60) return l10n.minutesValue(minutes);
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (rest == 0) return l10n.hoursValue(hours);
  return '${l10n.hoursValue(hours)} ${l10n.minutesValue(rest)}';
}

/// Offsets such as reminder times: 1440 -> "1 day", 120 -> "2 hours".
String formatOffset(int minutes, AppLocalizations l10n) {
  if (minutes >= 1440 && minutes % 1440 == 0) return l10n.daysValue(minutes ~/ 1440);
  return formatDuration(minutes, l10n);
}
