import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/appointment.dart';
import '../models/customer.dart';

class CustomerRepository {
  CustomerRepository(this._client);

  final SupabaseClient _client;

  /// Customers matching a name or phone fragment, alphabetically.
  Future<List<Customer>> search(String businessId, String query, {int limit = 50}) async {
    var request = _client.from('customers').select().eq('business_id', businessId).isFilter('deleted_at', null);
    // PostgREST filter syntax uses , ( ) as separators: keep them out of the term.
    final term = query.trim().replaceAll(RegExp(r'[,()*%\\]'), ' ').trim();
    if (term.isNotEmpty) {
      // Phones are stored as +213551...; someone typing "0551 23" means "55123".
      final digits = term.replaceAll(RegExp(r'[\s\-.+]'), '');
      final phoneTerm = RegExp(r'^\d+$').hasMatch(digits) ? digits.replaceFirst(RegExp('^0+'), '') : term;
      request = request.or('full_name.ilike.*$term*,phone.ilike.*$phoneTerm*,email.ilike.*$term*');
    }
    final rows = await request.order('full_name').limit(limit);
    return rows.map(Customer.fromJson).toList();
  }

  Future<Customer> create(String businessId, Customer customer) async {
    final row =
        await _client.from('customers').insert({...customer.toJson(), 'business_id': businessId}).select().single();
    return Customer.fromJson(row);
  }

  Future<Customer> update(Customer customer) async {
    final row = await _client.from('customers').update(customer.toJson()).eq('id', customer.id).select().single();
    return Customer.fromJson(row);
  }

  Future<void> remove(String id) =>
      _client.from('customers').update({'deleted_at': DateTime.now().toUtc().toIso8601String()}).eq('id', id);

  Future<List<Appointment>> appointments(String customerId) async {
    final rows = await _client
        .from('appointments')
        .select(Appointment.select)
        .eq('customer_id', customerId)
        .order('start_at', ascending: false)
        .limit(100);
    return rows.map(Appointment.fromJson).toList();
  }
}
