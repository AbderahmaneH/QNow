import 'package:supabase_flutter/supabase_flutter.dart';

/// FCM registration tokens, so owners and staff get pushed about online bookings.
class DeviceRepository {
  DeviceRepository(this._client);

  final SupabaseClient _client;

  Future<void> register(String token, String platform) =>
      _client.rpc('register_device', params: {'p_token': token, 'p_platform': platform});

  Future<void> unregister(String token) => _client.rpc('unregister_device', params: {'p_token': token});
}
