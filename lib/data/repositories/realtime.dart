import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Wraps a Realtime channel in a stream of "something changed" ticks.
/// Listening opens the channel; cancelling closes it.
Stream<void> realtimeTicks(
  SupabaseClient client,
  String name,
  void Function(RealtimeChannel channel, void Function() ping) configure,
) {
  RealtimeChannel? channel;
  late final StreamController<void> controller;
  controller = StreamController<void>(
    onListen: () {
      channel = client.channel('$name:${DateTime.now().microsecondsSinceEpoch}');
      configure(channel!, () {
        if (!controller.isClosed) controller.add(null);
      });
      channel!.subscribe((status, error) {
        // Re-subscribing after a drop delivers a tick so callers refetch.
        if (status == RealtimeSubscribeStatus.subscribed && !controller.isClosed) controller.add(null);
      });
    },
    onCancel: () async {
      final c = channel;
      channel = null;
      if (c != null) await client.removeChannel(c);
    },
  );
  return controller.stream;
}
