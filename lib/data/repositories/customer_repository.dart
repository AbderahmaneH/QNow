import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import '../models/models.dart';
import 'realtime.dart';

/// What a customer does: browse, join, leave, follow their place in line.
class CustomerRepository {
  CustomerRepository(this._client);
  final SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw AppException.from(e);
    }
  }

  Future<List<BrowseItem>> browse({double? lat, double? lng, double radiusKm = 50, String? search}) => _guard(() async {
    final rows =
        await _client.rpc(
              'browse_queues',
              params: {
                'p_lat': lat,
                'p_lng': lng,
                'p_radius_km': radiusKm,
                'p_search': (search?.trim().isEmpty ?? true) ? null : search!.trim(),
                'p_limit': 150,
              },
            )
            as List<dynamic>;
    return rows.map((r) => BrowseItem.fromRow(Map<String, dynamic>.from(r as Map))).toList();
  });

  Future<List<MyEntry>> myEntries() => _guard(() async {
    final rows = await _client.rpc('my_entries') as List<dynamic>;
    return rows.map((r) => MyEntry.fromRow(Map<String, dynamic>.from(r as Map))).toList();
  });

  Future<void> join(String queueId) => _guard(() async {
    await _client.rpc('join_queue', params: {'p_queue_id': queueId});
  });

  Future<void> leave(String entryId) => _guard(() async {
    await _client.rpc('leave_queue', params: {'p_entry_id': entryId});
  });

  Future<void> setNotify(String entryId, bool notify) => _guard(() async {
    await _client.rpc('set_entry_notify', params: {'p_entry_id': entryId, 'p_notify': notify});
  });

  /// Ticks when one of my entries changes or one of [queueIds] moves.
  Stream<void> watch(String userId, List<String> queueIds) => realtimeTicks(_client, 'customer', (channel, ping) {
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'queue_entries',
      filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: userId),
      callback: (_) => ping(),
    );
    if (queueIds.isNotEmpty) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'queues',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.inFilter, column: 'id', value: queueIds),
        callback: (_) => ping(),
      );
    }
  });
}
