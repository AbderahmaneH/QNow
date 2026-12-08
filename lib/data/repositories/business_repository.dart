import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import '../models/models.dart';
import 'realtime.dart';

/// What a business owner does: manage queues and work the waiting list.
class BusinessRepository {
  BusinessRepository(this._client);
  final SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw AppException.from(e);
    }
  }

  Future<List<ServiceQueue>> queues(String businessId) => _guard(() async {
    final rows = await _client
        .from('queues')
        .select()
        .eq('business_id', businessId)
        .order('created_at', ascending: true);
    return rows.map(ServiceQueue.fromRow).toList();
  });

  Future<ServiceQueue?> queue(String queueId) => _guard(() async {
    final row = await _client.from('queues').select().eq('id', queueId).maybeSingle();
    return row == null ? null : ServiceQueue.fromRow(row);
  });

  /// People still in line, in order.
  Future<List<QueueEntry>> activeEntries(String queueId) => _guard(() async {
    final rows = await _client
        .from('queue_entries')
        .select()
        .eq('queue_id', queueId)
        .inFilter('status', ['waiting', 'called'])
        .order('ticket', ascending: true);
    return rows.map(QueueEntry.fromRow).toList();
  });

  Future<void> createQueue({
    required String businessId,
    required String name,
    String? description,
    required int maxSize,
    required int avgServiceMinutes,
  }) => _guard(() async {
    await _client.from('queues').insert({
      'business_id': businessId,
      'name': name.trim(),
      'description': (description?.trim().isEmpty ?? true) ? null : description!.trim(),
      'max_size': maxSize,
      'avg_service_minutes': avgServiceMinutes,
    });
  });

  Future<void> updateQueue(
    String queueId, {
    String? name,
    String? description,
    int? maxSize,
    int? avgServiceMinutes,
    bool? isActive,
  }) => _guard(() async {
    await _client
        .from('queues')
        .update({
          if (name != null) 'name': name.trim(),
          if (description != null) 'description': description.trim().isEmpty ? null : description.trim(),
          if (maxSize != null) 'max_size': maxSize,
          if (avgServiceMinutes != null) 'avg_service_minutes': avgServiceMinutes,
          if (isActive != null) 'is_active': isActive,
        })
        .eq('id', queueId);
  });

  Future<void> deleteQueue(String queueId) => _guard(() async {
    await _client.from('queues').delete().eq('id', queueId);
  });

  Future<void> addWalkIn(String queueId, String name, {String? phone}) => _guard(() async {
    await _client.rpc(
      'add_walk_in',
      params: {
        'p_queue_id': queueId,
        'p_name': name.trim(),
        'p_phone': (phone?.trim().isEmpty ?? true) ? null : phone!.trim(),
      },
    );
  });

  Future<void> callEntry(String entryId) =>
      _guard(() async => _client.rpc('call_entry', params: {'p_entry_id': entryId}));

  Future<void> callNext(String queueId) =>
      _guard(() async => _client.rpc('call_next', params: {'p_queue_id': queueId}));

  Future<void> serve(String entryId) => _guard(() async => _client.rpc('serve_entry', params: {'p_entry_id': entryId}));

  Future<void> remove(String entryId, {bool noShow = false}) =>
      _guard(() async => _client.rpc('remove_entry', params: {'p_entry_id': entryId, 'p_no_show': noShow}));

  Future<int> closeQueue(String queueId) => _guard(() async {
    final released = await _client.rpc('close_queue', params: {'p_queue_id': queueId});
    return (released as num?)?.toInt() ?? 0;
  });

  Stream<void> watchQueues(String businessId) => realtimeTicks(_client, 'business', (channel, ping) {
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'queues',
      filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'business_id', value: businessId),
      callback: (_) => ping(),
    );
  });

  Stream<void> watchQueue(String queueId) => realtimeTicks(_client, 'queue', (channel, ping) {
    channel
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'queue_entries',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'queue_id', value: queueId),
        callback: (_) => ping(),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'queues',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: queueId),
        callback: (_) => ping(),
      );
  });
}
