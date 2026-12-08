import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import '../models/models.dart';

/// The in-app inbox and this device's push token.
class NotificationRepository {
  NotificationRepository(this._client);
  final SupabaseClient _client;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw AppException.from(e);
    }
  }

  Future<List<AppNotification>> recent({int limit = 50}) => _guard(() async {
    final rows = await _client
        .from('notifications')
        .select('id, kind, title, body, data, read_at, created_at')
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(AppNotification.fromRow).toList();
  });

  Future<void> markRead(int id) => _guard(() async {
    await _client.from('notifications').update({'read_at': DateTime.now().toUtc().toIso8601String()}).eq('id', id);
  });

  Future<void> markAllRead() => _guard(() async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .isFilter('read_at', null);
  });

  Future<void> clearAll() => _guard(() async {
    await _client.from('notifications').delete().gte('id', 0);
  });

  Future<void> registerToken(String token, String platform) => _guard(() async {
    await _client.rpc('register_device_token', params: {'p_token': token, 'p_platform': platform});
  });

  Future<void> unregisterToken(String token) => _guard(() async {
    await _client.rpc('unregister_device_token', params: {'p_token': token});
  });

  /// New notifications for [userId], as they are created.
  Stream<AppNotification> watch(String userId) {
    RealtimeChannel? channel;
    late final StreamController<AppNotification> controller;
    controller = StreamController<AppNotification>(
      onListen: () {
        channel = _client
            .channel('inbox:${DateTime.now().microsecondsSinceEpoch}')
            .onPostgresChanges(
              event: PostgresChangeEvent.insert,
              schema: 'public',
              table: 'notifications',
              filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: userId),
              callback: (payload) {
                if (controller.isClosed) return;
                try {
                  controller.add(AppNotification.fromRow(payload.newRecord));
                } catch (_) {
                  /* malformed payload: ignore */
                }
              },
            )
            .subscribe();
      },
      onCancel: () async {
        final c = channel;
        channel = null;
        if (c != null) await _client.removeChannel(c);
      },
    );
    return controller.stream;
  }
}
