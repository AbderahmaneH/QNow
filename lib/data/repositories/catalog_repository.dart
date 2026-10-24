import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalog.dart';
import '../models/enums.dart';

/// Services, team members and their schedules.
class CatalogRepository {
  CatalogRepository(this._client);

  final SupabaseClient _client;

  Future<List<Service>> services(String businessId) async {
    final rows = await _client
        .from('services')
        .select('*, staff_services(staff_id)')
        .eq('business_id', businessId)
        .isFilter('deleted_at', null)
        .order('sort_order')
        .order('name');
    return rows.map(Service.fromJson).toList();
  }

  /// Creates or updates a service, then sets who performs it.
  Future<void> saveService(String businessId, Service service, {String? id, required List<String> staffIds}) async {
    final saved = id == null
        ? await _client.from('services').insert(service.toJson(businessId)).select('id').single()
        : await _client.from('services').update(service.toJson(businessId)).eq('id', id).select('id').single();
    await _client.rpc('set_service_staff', params: {'p_service_id': saved['id'], 'p_staff_ids': staffIds});
  }

  Future<void> removeService(String id) =>
      _client.from('services').update({'deleted_at': DateTime.now().toUtc().toIso8601String()}).eq('id', id);

  Future<List<Staff>> staff(String businessId) async {
    final rows = await _client
        .from('staff')
        .select('*, staff_services(service_id)')
        .eq('business_id', businessId)
        .isFilter('deleted_at', null)
        .order('sort_order')
        .order('display_name');
    return rows.map(Staff.fromJson).toList();
  }

  /// Creates or updates a team member, then sets their services. Returns the id.
  Future<String> saveStaff(String businessId, Staff staff, {String? id, required List<String> serviceIds}) async {
    final saved = id == null
        ? await _client.from('staff').insert(staff.toJson(businessId)).select('id').single()
        : await _client.from('staff').update(staff.toJson(businessId)).eq('id', id).select('id').single();
    final staffId = saved['id'] as String;
    await _client.rpc('set_staff_services', params: {'p_staff_id': staffId, 'p_service_ids': serviceIds});
    return staffId;
  }

  Future<void> removeStaff(String id) =>
      _client.from('staff').update({'deleted_at': DateTime.now().toUtc().toIso8601String()}).eq('id', id);

  Future<({List<WeeklyRange> hours, List<WeeklyRange> breaks})> staffSchedule(String staffId) async {
    final results = await Future.wait([
      _client.from('staff_hours').select('weekday, starts_at, ends_at').eq('staff_id', staffId).order('weekday'),
      _client.from('staff_breaks').select('weekday, starts_at, ends_at, label').eq('staff_id', staffId).order('weekday'),
    ]);
    return (
      hours: results[0].map(WeeklyRange.fromJson).toList(),
      breaks: results[1].map(WeeklyRange.fromJson).toList(),
    );
  }

  Future<void> setStaffSchedule(String staffId, List<WeeklyRange> hours, List<WeeklyRange> breaks) =>
      _client.rpc('set_staff_schedule', params: {
        'p_staff_id': staffId,
        'p_hours': [for (final h in hours) h.toJson()],
        'p_breaks': [for (final b in breaks) b.toJson()],
      });

  Future<List<TimeOff>> upcomingTimeOff(String staffId) async {
    final rows = await _client
        .from('staff_time_off')
        .select()
        .eq('staff_id', staffId)
        .gte('ends_at', DateTime.now().toUtc().toIso8601String())
        .order('starts_at');
    return rows.map(TimeOff.fromJson).toList();
  }

  Future<void> addTimeOff(String businessId, String staffId, DateTime startsAt, DateTime endsAt, String? reason) =>
      _client.from('staff_time_off').insert({
        'business_id': businessId,
        'staff_id': staffId,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'ends_at': endsAt.toUtc().toIso8601String(),
        'reason': (reason?.trim().isEmpty ?? true) ? null : reason!.trim(),
      });

  Future<void> deleteTimeOff(String id) => _client.from('staff_time_off').delete().eq('id', id);

  Future<List<Invitation>> openInvitations(String businessId) async {
    final rows =
        await _client.from('invitations').select().eq('business_id', businessId).isFilter('accepted_at', null);
    return rows.map(Invitation.fromJson).toList();
  }

  Future<void> invite(String businessId, String email, {String? staffId, MemberRole role = MemberRole.staff}) =>
      _client.from('invitations').insert({
        'business_id': businessId,
        'email': email.trim().toLowerCase(),
        'staff_id': staffId,
        'role': role.db,
      });

  Future<void> deleteInvitation(String id) => _client.from('invitations').delete().eq('id', id);

  /// Takes app access away from a team member (their staff record stays).
  Future<void> revokeAccess(String businessId, String userId) =>
      _client.from('memberships').delete().eq('business_id', businessId).eq('user_id', userId);
}
