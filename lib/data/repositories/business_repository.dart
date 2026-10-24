import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/billing.dart';
import '../models/business.dart';
import '../models/catalog.dart';
import '../models/enums.dart';

class NewBusiness {
  const NewBusiness({
    required this.name,
    required this.type,
    required this.timezone,
    required this.currency,
    required this.countryCode,
    required this.language,
    required this.hours,
    this.phone,
    this.addressLine,
    this.city,
  });

  final String name;
  final BusinessType type;
  final String timezone;
  final String currency;
  final String countryCode;
  final String language;
  final String? phone;
  final String? addressLine;
  final String? city;
  final List<WeeklyRange> hours;
}

class BusinessRepository {
  BusinessRepository(this._client);

  final SupabaseClient _client;

  String get _userId => _client.auth.currentUser!.id;

  /// The businesses the current user belongs to, oldest first.
  Future<List<Membership>> memberships() async {
    final rows = await _client
        .from('memberships')
        .select('id, role, business:businesses(*)')
        .eq('user_id', _userId)
        .order('created_at');
    return rows
        .where((r) => r['business'] != null && (r['business'] as Map)['deleted_at'] == null)
        .map(Membership.fromJson)
        .toList();
  }

  Future<Business> createBusiness(NewBusiness input) async {
    final row = await _client.rpc('create_business', params: {
      'p_name': input.name.trim(),
      'p_business_type': input.type.db,
      'p_timezone': input.timezone,
      'p_currency': input.currency,
      'p_country_code': input.countryCode,
      'p_language': input.language,
      'p_phone': input.phone,
      'p_address_line': input.addressLine,
      'p_city': input.city,
      'p_hours': [for (final h in input.hours) h.toJson(start: 'opens_at', end: 'closes_at')],
    });
    return Business.fromJson(Map<String, dynamic>.from(row as Map));
  }

  Future<Business> update(Business business) async {
    final row =
        await _client.from('businesses').update(business.toUpdateJson()).eq('id', business.id).select().single();
    return Business.fromJson(row);
  }

  Future<DashboardStats> dashboardStats(String businessId, {int days = 30}) async {
    final json = await _client.rpc('get_dashboard_stats', params: {'p_business_id': businessId, 'p_days': days});
    return DashboardStats.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<Subscription?> subscription(String businessId) async {
    final row =
        await _client.from('subscriptions').select('*, plan:plans(*)').eq('business_id', businessId).maybeSingle();
    return row == null ? null : Subscription.fromJson(row);
  }

  Future<Usage> usage(String businessId, DateTime monthStart) async {
    final row = await _client
        .from('usage_counters')
        .select('appointments_count, messages_count')
        .eq('business_id', businessId)
        .eq('period_start', _date(monthStart))
        .maybeSingle();
    return Usage(
      appointments: (row?['appointments_count'] as num?)?.toInt() ?? 0,
      messages: (row?['messages_count'] as num?)?.toInt() ?? 0,
    );
  }

  Future<List<WeeklyRange>> openingHours(String businessId) async {
    final rows = await _client
        .from('business_hours')
        .select('weekday, opens_at, closes_at')
        .eq('business_id', businessId)
        .order('weekday')
        .order('opens_at');
    return rows.map((r) => WeeklyRange.fromJson(r, start: 'opens_at', end: 'closes_at')).toList();
  }

  Future<void> setOpeningHours(String businessId, List<WeeklyRange> hours) => _client.rpc('set_business_hours',
      params: {'p_business_id': businessId, 'p_hours': [for (final h in hours) h.toJson(start: 'opens_at', end: 'closes_at')]});

  Future<List<Closure>> upcomingClosures(String businessId, DateTime today) async {
    final rows = await _client
        .from('business_closures')
        .select()
        .eq('business_id', businessId)
        .gte('ends_on', _date(today))
        .order('starts_on');
    return rows.map(Closure.fromJson).toList();
  }

  Future<void> addClosure(String businessId, DateTime from, DateTime to, String? reason) =>
      _client.from('business_closures').insert({
        'business_id': businessId,
        'starts_on': _date(from),
        'ends_on': _date(to),
        'reason': (reason?.trim().isEmpty ?? true) ? null : reason!.trim(),
      });

  Future<void> deleteClosure(String id) => _client.from('business_closures').delete().eq('id', id);

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
