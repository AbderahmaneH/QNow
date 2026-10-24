/// Enums mirroring the Postgres enum types. Database values are snake_case
/// ('no_show'); Dart names are camelCase (noShow).
enum BusinessType { barber, salon, clinic, tutor, mechanic, other }

enum MemberRole { owner, staff }

enum AppointmentStatus { pending, confirmed, cancelled, completed, noShow }

enum AppointmentSource { app, public }

enum ReminderChannel { sms, whatsapp, email, push, none }

enum MessageStatus { queued, sending, sent, delivered, failed, cancelled }

enum MessageKind {
  bookingConfirmed,
  bookingReceived,
  reminder,
  rescheduled,
  cancelled,
  staffNewBooking,
  staffCancelled,
  staffRescheduled,
}

enum SubscriptionStatus { trialing, active, pastDue, cancelled, expired }

extension DbEnum on Enum {
  /// The value as stored in the database.
  String get db => name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');
}

T enumFromDb<T extends Enum>(List<T> values, String? value, T fallback) {
  for (final v in values) {
    if (v.db == value) return v;
  }
  return fallback;
}

extension AppointmentStatusX on AppointmentStatus {
  /// Still holds its slot in the calendar.
  bool get isActive => this == AppointmentStatus.pending || this == AppointmentStatus.confirmed;
}

/// Channels a customer can choose (customers have no app, so no push).
const customerChannels = [ReminderChannel.whatsapp, ReminderChannel.sms, ReminderChannel.email, ReminderChannel.none];
