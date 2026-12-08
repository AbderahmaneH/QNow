import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/errors.dart';
import '../../data/models/models.dart';
import '../../data/repositories/business_repository.dart';
import '../customer/customer_cubit.dart' show Flash;

class BusinessState extends Equatable {
  const BusinessState({this.queues = const [], this.loading = true, this.flash});

  final List<ServiceQueue> queues;
  final bool loading;
  final Flash? flash;

  int get totalWaiting => queues.fold(0, (s, q) => s + q.waitingCount);
  int get servedToday => queues.fold(0, (s, q) => s + q.servedToday);

  BusinessState copyWith({List<ServiceQueue>? queues, bool? loading, Flash? flash}) =>
      BusinessState(queues: queues ?? this.queues, loading: loading ?? this.loading, flash: flash ?? this.flash);

  @override
  List<Object?> get props => [queues, loading, flash];
}

/// The owner's queues with their live numbers.
class BusinessCubit extends Cubit<BusinessState> {
  BusinessCubit({required BusinessRepository repo, required String businessId})
    : _repo = repo,
      _businessId = businessId,
      super(const BusinessState());

  final BusinessRepository _repo;
  final String _businessId;
  StreamSubscription<void>? _live;
  Timer? _debounce;
  Timer? _poll;
  int _flashId = 0;

  BusinessRepository get repo => _repo;

  Future<void> start() async {
    _live = _repo.watchQueues(_businessId).listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 300), () => refresh(silent: true));
    });
    _poll = Timer.periodic(const Duration(seconds: 45), (_) => refresh(silent: true));
    await refresh();
  }

  void _flash({String? key, AppException? error}) => emit(
    state.copyWith(
      flash: Flash(++_flashId, key: key, error: error),
    ),
  );

  Future<void> refresh({bool silent = false}) async {
    try {
      final queues = await _repo.queues(_businessId);
      if (!isClosed) emit(state.copyWith(queues: queues, loading: false));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(loading: false));
      if (!silent) _flash(error: AppException.from(e));
    }
  }

  Future<bool> _run(Future<void> Function() action, {String? success}) async {
    try {
      await action();
      await refresh(silent: true);
      if (success != null) _flash(key: success);
      return true;
    } catch (e) {
      _flash(error: AppException.from(e));
      return false;
    }
  }

  Future<bool> create({required String name, String? description, required int maxSize, required int minutes}) => _run(
    () => _repo.createQueue(
      businessId: _businessId,
      name: name,
      description: description,
      maxSize: maxSize,
      avgServiceMinutes: minutes,
    ),
    success: 'queue_created',
  );

  Future<bool> update(
    String id, {
    required String name,
    String? description,
    required int maxSize,
    required int minutes,
  }) => _run(
    () =>
        _repo.updateQueue(id, name: name, description: description ?? '', maxSize: maxSize, avgServiceMinutes: minutes),
    success: 'queue_saved',
  );

  Future<bool> setActive(String id, bool active) =>
      _run(() => _repo.updateQueue(id, isActive: active), success: active ? 'queue_resumed' : 'queue_paused_toast');

  Future<bool> delete(String id) => _run(() => _repo.deleteQueue(id), success: 'queue_deleted');

  Future<bool> closeQueue(String id) => _run(() => _repo.closeQueue(id), success: 'queue_closed_toast');

  @override
  Future<void> close() async {
    _debounce?.cancel();
    _poll?.cancel();
    await _live?.cancel();
    return super.close();
  }
}
