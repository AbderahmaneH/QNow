import 'package:booking_app/data/models/appointment.dart';
import 'package:booking_app/data/models/billing.dart';
import 'package:booking_app/data/models/business.dart';
import 'package:booking_app/data/models/catalog.dart';
import 'package:booking_app/data/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> businessJson() => {
      'id': 'b1',
      'slug': 'salon-karim',
      'name': 'Salon Karim',
      'business_type': 'barber',
      'country_code': 'DZ',
      'timezone': 'Africa/Algiers',
      'currency': 'DZD',
      'default_language': 'fr',
      'reminder_offsets_minutes': [1440, 120],
      'default_reminder_channel': 'whatsapp',
      'latitude': 36.77,
      'longitude': 3.057,
    };

void main() {
  test('enums map to the database spelling', () {
    expect(AppointmentStatus.noShow.db, 'no_show');
    expect(MessageKind.staffNewBooking.db, 'staff_new_booking');
    expect(enumFromDb(AppointmentStatus.values, 'no_show', AppointmentStatus.pending), AppointmentStatus.noShow);
    expect(enumFromDb(BusinessType.values, 'unknown', BusinessType.other), BusinessType.other);
  });

  test('business round-trips the columns owners may edit', () {
    final b = Business.fromJson(businessJson());
    expect(b.type, BusinessType.barber);
    expect(b.defaultReminderChannel, ReminderChannel.whatsapp);
    final json = b.copyWith(description: '  ', phone: '+213550000001').toUpdateJson();
    expect(json['business_type'], 'barber');
    expect(json['description'], isNull, reason: 'blank text is stored as null');
    expect(json['phone'], '+213550000001');
    expect(json['reminder_offsets_minutes'], [1440, 120]);
    expect(json.containsKey('id'), isFalse, reason: 'ids are never updated');
  });

  test('appointments read the embedded customer, service and staff', () {
    final a = Appointment.fromJson({
      'id': 'a1',
      'status': 'no_show',
      'source': 'public',
      'start_at': '2027-01-12T08:30:00+00:00',
      'end_at': '2027-01-12T09:00:00+00:00',
      'staff_id': 's1',
      'service_id': 'v1',
      'customer_id': 'c1',
      'price_cents': 80000,
      'currency': 'DZD',
      'customer': {'id': 'c1', 'full_name': 'Mehdi', 'phone': '+213550100001'},
      'service': {'id': 'v1', 'name': 'Coupe'},
      'staff': {'id': 's1', 'display_name': 'Amine', 'color': '#2E86AB'},
    });
    expect(a.status, AppointmentStatus.noShow);
    expect(a.status.isActive, isFalse);
    expect(a.source, AppointmentSource.public);
    expect([a.customerName, a.serviceName, a.staffName], ['Mehdi', 'Coupe', 'Amine']);
    expect(a.duration, const Duration(minutes: 30));
  });

  test('"anyone available" shows each start time once', () {
    final t = DateTime.utc(2027, 1, 12, 9);
    final slots = [
      Slot(staffId: 'b', startAt: t, endAt: t.add(const Duration(minutes: 30))),
      Slot(staffId: 'a', startAt: t, endAt: t.add(const Duration(minutes: 30))),
      Slot(staffId: 'a', startAt: t.add(const Duration(minutes: 30)), endAt: t.add(const Duration(hours: 1))),
    ];
    expect(distinctByTime(slots).map((s) => s.staffId), ['b', 'a']);
  });

  test('overlapping weekly ranges are detected like the database does', () {
    const nine = 9 * 60, twelve = 12 * 60, two = 14 * 60;
    expect(
      hasOverlaps(const [
        WeeklyRange(weekday: 1, startMinutes: nine, endMinutes: twelve),
        WeeklyRange(weekday: 1, startMinutes: two, endMinutes: 18 * 60),
        WeeklyRange(weekday: 2, startMinutes: nine, endMinutes: 18 * 60),
      ]),
      isFalse,
    );
    expect(
      hasOverlaps(const [
        WeeklyRange(weekday: 1, startMinutes: nine, endMinutes: twelve),
        WeeklyRange(weekday: 1, startMinutes: 11 * 60, endMinutes: two),
      ]),
      isTrue,
    );
    // Touching ranges are fine: [09:00, 12:00) then [12:00, 14:00).
    expect(
      hasOverlaps(const [
        WeeklyRange(weekday: 1, startMinutes: nine, endMinutes: twelve),
        WeeklyRange(weekday: 1, startMinutes: twelve, endMinutes: two),
      ]),
      isFalse,
    );
    expect(WeeklyRange.fromJson({'weekday': 1, 'opens_at': '09:00:00', 'closes_at': '18:00:00'}, start: 'opens_at', end: 'closes_at').startMinutes, nine);
  });

  test('subscription rules mirror the database', () {
    const plan = Plan(id: 'trial', name: 'Free trial');
    final now = DateTime.utc(2027, 1, 10);
    expect(Subscription(status: SubscriptionStatus.trialing, plan: plan, trialEndsAt: DateTime.utc(2027, 1, 20)).canOperate(now), isTrue);
    expect(Subscription(status: SubscriptionStatus.trialing, plan: plan, trialEndsAt: DateTime.utc(2027, 1, 5)).canOperate(now), isFalse);
    // Paid plans keep working for 7 days after the renewal date.
    expect(Subscription(status: SubscriptionStatus.active, plan: plan, currentPeriodEnd: DateTime.utc(2027, 1, 5)).canOperate(now), isTrue);
    expect(Subscription(status: SubscriptionStatus.active, plan: plan, currentPeriodEnd: DateTime.utc(2027, 1, 1)).canOperate(now), isFalse);
    expect(const Subscription(status: SubscriptionStatus.cancelled, plan: plan).canOperate(now), isFalse);
  });

  test('dashboard stats tolerate missing figures', () {
    final s = DashboardStats.fromJson({'currency': 'DZD', 'today_total': 4, 'no_show_rate': null});
    expect(s.todayTotal, 4);
    expect(s.noShowRate, isNull);
    expect(s.periodRevenueCents, 0);
  });
}
