import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/errors.dart';
import '../../data/models/models.dart';
import '../../data/repositories/customer_repository.dart';
import '../../services/location_service.dart';

enum LocationStatus { unknown, locating, ready, denied, off }

/// A one-off message for the UI (snackbar): an l10n key, or an error.
class Flash extends Equatable {
  const Flash(this.id, {this.key, this.error});
  final int id;
  final String? key;
  final AppException? error;
  @override
  List<Object?> get props => [id];
}

class CustomerState extends Equatable {
  const CustomerState({
    this.entries = const [],
    this.browse = const [],
    this.entriesLoading = true,
    this.browseLoading = true,
    this.search = '',
    this.location,
    this.locationStatus = LocationStatus.unknown,
    this.busy = const {},
    this.flash,
  });

  final List<MyEntry> entries;
  final List<BrowseItem> browse;
  final bool entriesLoading;
  final bool browseLoading;
  final String search;
  final GeoPoint? location;
  final LocationStatus locationStatus;

  /// Queue or entry ids with an action in flight.
  final Set<String> busy;
  final Flash? flash;

  bool isJoined(String queueId) => entries.any((e) => e.queueId == queueId);

  CustomerState copyWith({
    List<MyEntry>? entries,
    List<BrowseItem>? browse,
    bool? entriesLoading,
    bool? browseLoading,
    String? search,
    GeoPoint? location,
    LocationStatus? locationStatus,
    Set<String>? busy,
    Flash? flash,
  }) => CustomerState(
    entries: entries ?? this.entries,
    browse: browse ?? this.browse,
    entriesLoading: entriesLoading ?? this.entriesLoading,
    browseLoading: browseLoading ?? this.browseLoading,
    search: search ?? this.search,
    location: location ?? this.location,
    locationStatus: locationStatus ?? this.locationStatus,
    busy: busy ?? this.busy,
    flash: flash ?? this.flash,
  );

  @override
  List<Object?> get props => [
    entries,
    browse,
    entriesLoading,
    browseLoading,
    search,
    location?.lat,
    location?.lng,
    locationStatus,
    busy,
    flash,
  ];
}

class CustomerCubit extends Cubit<CustomerState> {
  CustomerCubit({required CustomerRepository repo, required LocationService location, required String userId})
    : _repo = repo,
      _location = location,
      _userId = userId,
      super(const CustomerState());

  final CustomerRepository _repo;
  final LocationService _location;
  final String _userId;

  StreamSubscription<void>? _live;
  String _liveKey = '';
  Timer? _poll;
  Timer? _debounce;
  Timer? _searchDebounce;
  int _flashId = 0;

  Future<void> start() async {
    // Realtime carries most changes; this catches anything missed (and keeps map counts fresh).
    _poll = Timer.periodic(const Duration(seconds: 30), (t) {
      refreshEntries(silent: true);
      if (t.tick.isEven) refreshBrowse(silent: true);
    });
    await Future.wait([refreshEntries(), _locateAndBrowse()]);
  }

  void _flash({String? key, AppException? error}) => emit(
    state.copyWith(
      flash: Flash(++_flashId, key: key, error: error),
    ),
  );

  Future<void> refreshEntries({bool silent = false}) async {
    if (!silent) emit(state.copyWith(entriesLoading: true));
    try {
      final entries = await _repo.myEntries();
      if (isClosed) return;
      emit(state.copyWith(entries: entries, entriesLoading: false));
      _resubscribe(entries.map((e) => e.queueId).toList()..sort());
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(entriesLoading: false));
      if (!silent) _flash(error: AppException.from(e));
    }
  }

  void _resubscribe(List<String> queueIds) {
    final key = queueIds.join(',');
    if (key == _liveKey && _live != null) return;
    _liveKey = key;
    _live?.cancel();
    _live = _repo.watch(_userId, queueIds).listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 350), () => refreshEntries(silent: true));
    });
  }

  Future<void> _locateAndBrowse() async {
    await locate(silent: true);
    await refreshBrowse();
  }

  Future<void> locate({bool silent = false}) async {
    emit(state.copyWith(locationStatus: LocationStatus.locating));
    try {
      final p = await _location.current();
      if (!isClosed) emit(state.copyWith(location: p, locationStatus: LocationStatus.ready));
    } on AppException catch (e) {
      if (isClosed) return;
      emit(state.copyWith(locationStatus: e.code == 'location_off' ? LocationStatus.off : LocationStatus.denied));
      if (!silent) _flash(error: e);
    } catch (_) {
      if (!isClosed) emit(state.copyWith(locationStatus: LocationStatus.denied));
    }
  }

  Future<void> refreshBrowse({bool silent = false}) async {
    if (!silent) emit(state.copyWith(browseLoading: true));
    try {
      final items = await _repo.browse(
        lat: state.location?.lat,
        lng: state.location?.lng,
        radiusKm: state.search.isEmpty ? 50 : 500,
        search: state.search,
      );
      if (!isClosed) emit(state.copyWith(browse: items, browseLoading: false));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(browseLoading: false));
      if (!silent) _flash(error: AppException.from(e));
    }
  }

  void setSearch(String text) {
    emit(state.copyWith(search: text));
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), refreshBrowse);
  }

  Future<void> refreshAll() => Future.wait([refreshEntries(silent: true), refreshBrowse(silent: true)]);

  Future<bool> join(String queueId) async {
    if (state.busy.contains(queueId)) return false;
    emit(state.copyWith(busy: {...state.busy, queueId}));
    try {
      await _repo.join(queueId);
      await Future.wait([refreshEntries(silent: true), refreshBrowse(silent: true)]);
      _flash(key: 'joined_toast');
      return true;
    } catch (e) {
      _flash(error: AppException.from(e));
      return false;
    } finally {
      if (!isClosed) emit(state.copyWith(busy: {...state.busy}..remove(queueId)));
    }
  }

  Future<void> leave(String entryId) async {
    emit(state.copyWith(busy: {...state.busy, entryId}));
    try {
      await _repo.leave(entryId);
      emit(state.copyWith(entries: state.entries.where((e) => e.entryId != entryId).toList()));
      _flash(key: 'left_toast');
      await Future.wait([refreshEntries(silent: true), refreshBrowse(silent: true)]);
    } catch (e) {
      _flash(error: AppException.from(e));
    } finally {
      if (!isClosed) emit(state.copyWith(busy: {...state.busy}..remove(entryId)));
    }
  }

  Future<void> setNotify(String entryId, bool notify) async {
    emit(
      state.copyWith(entries: [for (final e in state.entries) e.entryId == entryId ? e.copyWith(notify: notify) : e]),
    );
    try {
      await _repo.setNotify(entryId, notify);
    } catch (e) {
      _flash(error: AppException.from(e));
      await refreshEntries(silent: true);
    }
  }

  @override
  Future<void> close() async {
    _poll?.cancel();
    _debounce?.cancel();
    _searchDebounce?.cancel();
    await _live?.cancel();
    return super.close();
  }
}
