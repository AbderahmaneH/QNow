import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/appointment.dart';
import '../models/enums.dart';

class AppointmentRepository {
  AppointmentRepository(this._client);

  final SupabaseClient _client;

  /// Appointments starting in [from, to) (UTC instants), in time order.
  Future<List<Appointment>> inRange(String businessId, DateTime from, DateTime to, {String? staffId}) async {
    var request = _client
        .from('appointments')
        .select(Appointment.select)
        .eq('business_id', businessId)
        .gte('start_at', from.toUtc().toIso8601String())
        .lt('start_at', to.toUtc().toIso8601String());
    if (staffId != null) request = request.eq('staff_id', staffId);
    final rows = await request.order('start_at');
    return rows.map(Appointment.fromJson).toList();
  }

  Future<Appointment> get(String id) async =>
      Appointment.fromJson(await _client.from('appointments').select(Appointment.select).eq('id', id).single());

  Future<List<Reminder>> messages(String appointmentId) async {
    final rows = await _client.from('reminders').select().eq('appointment_id', appointmentId).order('scheduled_for');
    return rows.map(Reminder.fromJson).toList();
  }

  /// Free start times for a service on local days [from, to] (inclusive).
  Future<List<Slot>> slots({
    required String businessId,
    required String serviceId,
    required DateTime from,
    required DateTime to,
    String? staffId,
    String? ignoreAppointmentId,
  }) async {
    final rows = await _client.rpc('get_available_slots', params: {
      'p_business_id': businessId,
      'p_service_id': serviceId,
      'p_from': _date(from),
      'p_to': _date(to),
      'p_staff_id': staffId,
      'p_ignore_appointment_id': ignoreAppointmentId,
    });
    return (rows as List).map((r) => Slot.fromJson(Map<String, dynamic>.from(r as Map))).toList();
  }

  Future<Appointment> book({
    required String businessId,
    required String serviceId,
    required String customerId,
    required DateTime startAt,
    String? staffId,
    String? internalNote,
    bool enforceAvailability = false,
  }) async {
    final row = await _client.rpc('book_appointment', params: {
      'p_business_id': businessId,
      'p_service_id': serviceId,
      'p_customer_id': customerId,
      'p_start_at': startAt.toUtc().toIso8601String(),
      'p_staff_id': staffId,
      'p_internal_note': (internalNote?.trim().isEmpty ?? true) ? null : internalNote!.trim(),
      'p_enforce_availability': enforceAvailability,
    });
    return get((row as Map)['id'] as String);
  }

  Future<Appointment> reschedule(String id, DateTime startAt, {String? staffId}) async {
    await _client.rpc('reschedule_appointment', params: {
      'p_appointment_id': id,
      'p_start_at': startAt.toUtc().toIso8601String(),
      'p_staff_id': staffId,
    });
    return get(id);
  }

  Future<Appointment> setStatus(String id, AppointmentStatus status, {String? reason}) async {
    await _client.from('appointments').update({
      'status': status.db,
      if (status == AppointmentStatus.cancelled) 'cancellation_reason': (reason?.trim().isEmpty ?? true) ? null : reason!.trim(),
    }).eq('id', id);
    return get(id);
  }

  Future<Appointment> setInternalNote(String id, String note) async {
    await _client.from('appointments').update({'internal_note': note.trim().isEmpty ? null : note.trim()}).eq('id', id);
    return get(id);
  }

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
