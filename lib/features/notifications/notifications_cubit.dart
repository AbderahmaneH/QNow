import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/models.dart';
import '../../data/repositories/notification_repository.dart';
import '../../services/push_service.dart';

class NotificationsState extends Equatable {
  const NotificationsState({this.items = const [], this.loading = true, this.latest, this.permission});

  final List<AppNotification> items;
  final bool loading;

  /// The newest notification that arrived while the app was open (for the banner).
  final AppNotification? latest;

  /// Whether the OS allows notifications (null until checked).
  final bool? permission;

  int get unread => items.where((n) => !n.isRead).length;

  NotificationsState copyWith({
    List<AppNotification>? items,
    bool? loading,
    AppNotification? latest,
    bool? permission,
  }) => NotificationsState(
    items: items ?? this.items,
    loading: loading ?? this.loading,
    latest: latest ?? this.latest,
    permission: permission ?? this.permission,
  );

  @override
  List<Object?> get props => [items, loading, latest?.id, permission];
}

/// The inbox, live. Also the fallback delivery path for system notifications
/// while the app is running (see PushService).
class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit({required NotificationRepository repo, required PushService push, required String userId})
    : _repo = repo,
      _push = push,
      _userId = userId,
      super(const NotificationsState());

  final NotificationRepository _repo;
  final PushService _push;
  final String _userId;
  StreamSubscription<AppNotification>? _sub;

  Future<void> start() async {
    _sub = _repo.watch(_userId).listen(_arrived);
    await Future.wait([refresh(), checkPermission()]);
  }

  Future<void> refresh() async {
    try {
      final items = await _repo.recent();
      if (!isClosed) emit(state.copyWith(items: items, loading: false));
    } catch (_) {
      if (!isClosed) emit(state.copyWith(loading: false));
    }
  }

  Future<void> checkPermission() async {
    final ok = await _push.enabled();
    if (!isClosed) emit(state.copyWith(permission: ok));
  }

  Future<bool> requestPermission() async {
    final ok = await _push.requestPermission();
    if (!isClosed) emit(state.copyWith(permission: ok));
    return ok;
  }

  void _arrived(AppNotification n) {
    if (state.items.any((i) => i.id == n.id)) return;
    emit(state.copyWith(items: [n, ...state.items], latest: n));
    // In the foreground, urgent alerts also pop as a heads-up notification.
    // In the background, FCM shows them; without FCM, we do.
    final foreground = _push.appInForeground;
    if ((foreground && n.isUrgent) || (!foreground && !_push.fcmAvailable)) {
      _push.show(n);
    }
  }

  Future<void> markAllRead() async {
    if (state.unread == 0) return;
    emit(state.copyWith(items: [for (final n in state.items) n.isRead ? n : n.markRead()]));
    try {
      await _repo.markAllRead();
    } catch (_) {
      /* retried on next refresh */
    }
  }

  Future<void> clearAll() async {
    emit(state.copyWith(items: const []));
    try {
      await _repo.clearAll();
    } catch (_) {
      await refresh();
    }
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}

/// A route that keeps the signed-in user's inbox available. Pushed pages are
/// siblings of the home route, so they don't inherit its providers.
MaterialPageRoute<T> routeWithInbox<T>(BuildContext context, Widget page) {
  NotificationsCubit? inbox;
  try {
    inbox = context.read<NotificationsCubit>();
  } catch (_) {}
  return MaterialPageRoute<T>(
    builder: (_) => inbox == null ? page : BlocProvider.value(value: inbox, child: page),
  );
}
