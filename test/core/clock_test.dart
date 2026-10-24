import 'package:booking_app/core/clock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(initializeTimeZones);

  group('BusinessClock', () {
    test('a local day maps to the right UTC instants (Algiers, UTC+1, no DST)', () {
      final clock = BusinessClock('Africa/Algiers');
      final day = DateTime(2027, 7, 1);
      expect(clock.startOfDay(day), DateTime.utc(2027, 6, 30, 23));
      expect(clock.endOfDay(day), DateTime.utc(2027, 7, 1, 23));
      expect(clock.at(day, 9 * 60), DateTime.utc(2027, 7, 1, 8));
    });

    test('the spring-forward day in Paris lasts 23 hours', () {
      final clock = BusinessClock('Europe/Paris');
      final day = DateTime(2027, 3, 28);
      expect(clock.startOfDay(day), DateTime.utc(2027, 3, 27, 23));
      expect(clock.endOfDay(day), DateTime.utc(2027, 3, 28, 22));
      expect(clock.endOfDay(day).difference(clock.startOfDay(day)), const Duration(hours: 23));
      // 09:00 local is 08:00 UTC the day before and 07:00 UTC that day.
      expect(clock.at(DateTime(2027, 3, 27), 9 * 60), DateTime.utc(2027, 3, 27, 8));
      expect(clock.at(day, 9 * 60), DateTime.utc(2027, 3, 28, 7));
    });

    test('the fall-back day in Paris lasts 25 hours', () {
      final clock = BusinessClock('Europe/Paris');
      final day = DateTime(2027, 10, 31);
      expect(clock.endOfDay(day).difference(clock.startOfDay(day)), const Duration(hours: 25));
      expect(clock.at(day, 9 * 60), DateTime.utc(2027, 10, 31, 8));
    });

    test('shows instants in the business timezone, not the device one', () {
      final clock = BusinessClock('Africa/Algiers');
      final local = clock.local(DateTime.utc(2027, 1, 12, 23, 30));
      expect([local.day, local.hour, local.minute], [13, 0, 30]);
    });

    test('an unknown timezone falls back to UTC instead of crashing', () {
      expect(BusinessClock.isValidTimezone('Mars/Olympus'), isFalse);
      expect(BusinessClock('Mars/Olympus').at(DateTime(2027, 1, 1), 60), DateTime.utc(2027, 1, 1, 1));
    });
  });

  test('time of day conversions', () {
    expect(parseTimeOfDay('09:30:00'), 570);
    expect(parseTimeOfDay('18:00'), 1080);
    expect(formatTimeOfDay(570), '09:30');
    expect(formatTimeOfDay(0), '00:00');
  });
}
