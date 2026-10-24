import 'package:equatable/equatable.dart';

import 'enums.dart';

/// An appointment with the names needed to show it (embedded by PostgREST).
class Appointment extends Equatable {
  const Appointment({
    required this.id,
    required this.status,
    required this.source,
    required this.startAt,
    required this.endAt,
    required this.staffId,
    required this.serviceId,
    required this.customerId,
    required this.priceCents,
    required this.currency,
    this.staffName = '',
    this.staffColor,
    this.serviceName = '',
    this.customerName = '',
    this.customerPhone,
    this.customerEmail,
    this.customerNote,
    this.internalNote,
    this.customerConfirmedAt,
    this.cancellationReason,
    this.cancelledBy,
  });

  final String id;
  final AppointmentStatus status;
  final AppointmentSource source;
  final DateTime startAt;
  final DateTime endAt;
  final String staffId;
  final String serviceId;
  final String customerId;
  final int priceCents;
  final String currency;
  final String staffName;
  final String? staffColor;
  final String serviceName;
  final String customerName;
  final String? customerPhone;
  final String? customerEmail;
  final String? customerNote;
  final String? internalNote;
  final DateTime? customerConfirmedAt;
  final String? cancellationReason;
  final String? cancelledBy;

  /// The PostgREST select that fills every field above.
  static const select = '*, customer:customers(id, full_name, phone, email), '
      'service:services(id, name), staff:staff(id, display_name, color)';

  Duration get duration => endAt.difference(startAt);

  factory Appointment.fromJson(Map<String, dynamic> j) {
    final customer = j['customer'] as Map<String, dynamic>?;
    final service = j['service'] as Map<String, dynamic>?;
    final staff = j['staff'] as Map<String, dynamic>?;
    return Appointment(
      id: j['id'] as String,
      status: enumFromDb(AppointmentStatus.values, j['status'] as String?, AppointmentStatus.pending),
      source: enumFromDb(AppointmentSource.values, j['source'] as String?, AppointmentSource.app),
      startAt: DateTime.parse(j['start_at'] as String),
      endAt: DateTime.parse(j['end_at'] as String),
      staffId: j['staff_id'] as String,
      serviceId: j['service_id'] as String,
      customerId: j['customer_id'] as String,
      priceCents: (j['price_cents'] as num?)?.toInt() ?? 0,
      currency: j['currency'] as String? ?? '',
      staffName: staff?['display_name'] as String? ?? '',
      staffColor: staff?['color'] as String?,
      serviceName: service?['name'] as String? ?? '',
      customerName: customer?['full_name'] as String? ?? '',
      customerPhone: customer?['phone'] as String?,
      customerEmail: customer?['email'] as String?,
      customerNote: j['customer_note'] as String?,
      internalNote: j['internal_note'] as String?,
      customerConfirmedAt:
          j['customer_confirmed_at'] == null ? null : DateTime.parse(j['customer_confirmed_at'] as String),
      cancellationReason: j['cancellation_reason'] as String?,
      cancelledBy: j['cancelled_by'] as String?,
    );
  }

  @override
  List<Object?> get props => [id, status, startAt, endAt, staffId, serviceId, customerId, internalNote,
        customerConfirmedAt, cancellationReason];
}

/// A free start time from get_available_slots.
class Slot extends Equatable {
  const Slot({required this.staffId, required this.startAt, required this.endAt});

  final String staffId;
  final DateTime startAt;
  final DateTime endAt;

  factory Slot.fromJson(Map<String, dynamic> j) => Slot(
        staffId: j['staff_id'] as String,
        startAt: DateTime.parse(j['start_at'] as String),
        endAt: DateTime.parse(j['end_at'] as String),
      );

  @override
  List<Object?> get props => [staffId, startAt, endAt];
}

/// One start time per instant, keeping the first staff member returned (the
/// server orders slots by time, then staff), for "anyone available".
List<Slot> distinctByTime(List<Slot> slots) {
  final seen = <int>{};
  return [
    for (final s in slots)
      if (seen.add(s.startAt.millisecondsSinceEpoch)) s,
  ];
}

/// An outbound message about an appointment.
class Reminder extends Equatable {
  const Reminder({
    required this.id,
    required this.kind,
    required this.channel,
    required this.status,
    required this.scheduledFor,
    this.offsetMinutes,
    this.attempts = 0,
    this.lastError,
  });

  final String id;
  final MessageKind kind;
  final ReminderChannel channel;
  final MessageStatus status;
  final DateTime scheduledFor;
  final int? offsetMinutes;
  final int attempts;
  final String? lastError;

  factory Reminder.fromJson(Map<String, dynamic> j) => Reminder(
        id: j['id'] as String,
        kind: enumFromDb(MessageKind.values, j['kind'] as String?, MessageKind.reminder),
        channel: enumFromDb(ReminderChannel.values, j['channel'] as String?, ReminderChannel.sms),
        status: enumFromDb(MessageStatus.values, j['status'] as String?, MessageStatus.queued),
        scheduledFor: DateTime.parse(j['scheduled_for'] as String),
        offsetMinutes: (j['offset_minutes'] as num?)?.toInt(),
        attempts: (j['attempts'] as num?)?.toInt() ?? 0,
        lastError: j['last_error'] as String?,
      );

  @override
  List<Object?> get props => [id, kind, channel, status, scheduledFor, offsetMinutes, attempts, lastError];
}
