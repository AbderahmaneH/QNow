import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/errors.dart';
import '../../data/models/models.dart';
import '../../data/repositories/business_repository.dart';
import '../customer/customer_cubit.dart' show Flash;

class QueueDetailState extends Equatable {
  const QueueDetailState({
    this.queue,
    this.entries = const [],
    this.loading = true,
    this.busy = const {},
    this.flash,
    this.gone = false,
  });

  final ServiceQueue? queue;
  final List<QueueEntry> entries;
  final bool loading;
  final Set<String> busy;
  final Flash? flash;

  /// The queue was deleted (here or on another device).
  final bool gone;

  QueueDetailState copyWith({
    ServiceQueue? queue,
    List<QueueEntry>? entries,
    bool? loading,
    Set<String>? busy,
    Flash? flash,
    bool? gone,
  }) => QueueDetailState(
    queue: queue ?? this.queue,
    entries: entries ?? this.entries,
    loading: loading ?? this.loading,
    busy: busy ?? this.busy,
    flash: flash ?? this.flash,
    gone: gone ?? this.gone,
  );

  @override
  List<Object?> get props => [queue, entries, loading, busy, flash, gone];
}

/// One queue's live waiting list and the owner's actions on it.
class QueueDetailCubit extends Cubit<QueueDetailState> {
  QueueDetailCubit({required BusinessRepository repo, required String queueId, ServiceQueue? initial})
    : _repo = repo,
      _queueId = queueId,
      super(QueueDetailState(queue: initial));

  final BusinessRepository _repo;
  final String _queueId;
  StreamSubscription<void>? _live;
  Timer? _debounce;
  Timer? _clock;
  int _flashId = 0;

  Future<void> start() async {
    _live = _repo.watchQueue(_queueId).listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 250), refresh);
    });
    // Keeps "called 3 min ago" fresh and catches anything Realtime missed.
    _clock = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    await refresh();
  }

  void _flash({String? key, AppException? error}) => emit(
    state.copyWith(
      flash: Flash(++_flashId, key: key, error: error),
    ),
  );

  Future<void> refresh() async {
    try {
      final results = await Future.wait([_repo.queue(_queueId), _repo.activeEntries(_queueId)]);
      if (isClosed) return;
      final queue = results[0] as ServiceQueue?;
      if (queue == null) {
        emit(state.copyWith(gone: true, loading: false));
        return;
      }
      emit(state.copyWith(queue: queue, entries: results[1] as List<QueueEntry>, loading: false));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(loading: false));
    }
  }

  Future<void> _act(String busyId, Future<void> Function() action, {String? success}) async {
    if (state.busy.contains(busyId)) return;
    emit(state.copyWith(busy: {...state.busy, busyId}));
    try {
      await action();
      await refresh();
      if (success != null) _flash(key: success);
    } catch (e) {
      _flash(error: AppException.from(e));
      await refresh();
    } finally {
      if (!isClosed) emit(state.copyWith(busy: {...state.busy}..remove(busyId)));
    }
  }

  Future<void> call(QueueEntry e) => _act(
    e.id,
    () => _repo.callEntry(e.id),
    success: e.isWalkIn || !e.notify ? 'called_toast_walkin' : 'called_toast',
  );
  Future<void> callNext() => _act('next', () => _repo.callNext(_queueId), success: 'called_toast');
  Future<void> serve(QueueEntry e) => _act(e.id, () => _repo.serve(e.id), success: 'served_toast');
  Future<void> remove(QueueEntry e, {bool noShow = false}) =>
      _act(e.id, () => _repo.remove(e.id, noShow: noShow), success: noShow ? 'no_show_toast' : 'removed_toast');
  Future<void> addWalkIn(String name, String? phone) =>
      _act('walk-in', () => _repo.addWalkIn(_queueId, name, phone: phone), success: 'walk_in_added');

  @override
  Future<void> close() async {
    _debounce?.cancel();
    _clock?.cancel();
    await _live?.cancel();
    return super.close();
  }
}
