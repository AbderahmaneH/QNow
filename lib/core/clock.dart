import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Loads the timezone database once at startup.
void initializeTimeZones() => tz_data.initializeTimeZones();

/// Times shown and entered in the app are always in the BUSINESS timezone,
/// whatever the phone is set to: an owner travelling abroad still sees the
/// salon's local schedule. Appointments themselves are stored in UTC.
class BusinessClock {
  BusinessClock(String timezone) : location = _locationOrUtc(timezone);

  final tz.Location location;

  static tz.Location _locationOrUtc(String name) {
    try {
      return tz.getLocation(name);
    } on tz.LocationNotFoundException {
      return tz.UTC;
    }
  }

  static bool isValidTimezone(String name) {
    try {
      tz.getLocation(name);
      return true;
    } on tz.LocationNotFoundException {
      return false;
    }
  }

  static List<String> get allTimezones =>
      tz.timeZoneDatabase.locations.keys.where((n) => n.contains('/')).toList()..sort();

  tz.TZDateTime now() => tz.TZDateTime.now(location);

  tz.TZDateTime local(DateTime instant) => tz.TZDateTime.from(instant, location);

  /// Today's calendar date in the business timezone (time part is midnight).
  DateTime today() {
    final n = now();
    return DateTime(n.year, n.month, n.day);
  }

  /// The UTC instant at which a local calendar day starts. DST-safe: the day
  /// after a spring-forward night is still found by its date, not +24h.
  DateTime startOfDay(DateTime date) => tz.TZDateTime(location, date.year, date.month, date.day).toUtc();

  DateTime endOfDay(DateTime date) => tz.TZDateTime(location, date.year, date.month, date.day + 1).toUtc();

  /// A wall-clock time on a calendar day, as a UTC instant.
  DateTime at(DateTime date, int minutesOfDay) =>
      tz.TZDateTime(location, date.year, date.month, date.day, minutesOfDay ~/ 60, minutesOfDay % 60).toUtc();

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}

/// "HH:MM[:SS]" from Postgres `time` <-> minutes since midnight.
int parseTimeOfDay(String value) {
  final parts = value.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

String formatTimeOfDay(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
