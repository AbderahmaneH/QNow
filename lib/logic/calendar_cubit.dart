import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/clock.dart';
import '../data/models/appointment.dart';
import '../data/models/business.dart';
import '../data/models/enums.dart';
import '../data/repositories/appointment_repository.dart';

class CalendarState extends Equatable {
  const CalendarState({
    required this.day,
    this.staffId,
    this.appointments = const [],
    this.loading = true,
    this.error,
  });

  /// The local calendar day shown (business timezone).
  final DateTime day;

  /// null = everyone.
  final String? staffId;
  final List<Appointment> appointments;
  final bool loading;
  final Object? error;

  CalendarState copyWith({
    DateTime? day,
    String? Function()? staffId,
    List<Appointment>? appointments,
    bool? loading,
    Object? Function()? error,
  }) =>
      CalendarState(
        day: day ?? this.day,
        staffId: staffId != null ? staffId() : this.staffId,
        appointments: appointments ?? this.appointments,
        loading: loading ?? this.loading,
        error: error != null ? error() : this.error,
      );

  @override
  List<Object?> get props => [day, staffId, appointments, loading, error?.toString()];
}

class CalendarCubit extends Cubit<CalendarState> {
  CalendarCubit({required this.business, required AppointmentRepository appointments})
      : _appointments = appointments,
        clock = BusinessClock(business.timezone),
        super(CalendarState(day: BusinessClock(business.timezone).today()));

  final Business business;
  final BusinessClock clock;
  final AppointmentRepository _appointments;
  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final list = await _appointments.inRange(
        business.id,
        clock.startOfDay(state.day),
        clock.endOfDay(state.day),
        staffId: state.staffId,
      );
      // A slower earlier request must not overwrite a newer day.
      if (request != _request) return;
      emit(state.copyWith(appointments: list, loading: false));
    } catch (error) {
      if (request != _request) return;
      emit(state.copyWith(loading: false, error: () => error));
    }
  }

  Future<void> goTo(DateTime day) {
    emit(state.copyWith(day: BusinessClock.dateOnly(day)));
    return load();
  }

  Future<void> nextDay() => goTo(DateTime(state.day.year, state.day.month, state.day.day + 1));

  Future<void> previousDay() => goTo(DateTime(state.day.year, state.day.month, state.day.day - 1));

  Future<void> today() => goTo(clock.today());

  Future<void> filterStaff(String? staffId) {
    emit(state.copyWith(staffId: () => staffId));
    return load();
  }

  /// Applies a status change and updates the list in place. Throws on failure
  /// so the caller can show the reason.
  Future<Appointment> changeStatus(Appointment appointment, AppointmentStatus status, {String? reason}) async {
    final updated = await _appointments.setStatus(appointment.id, status, reason: reason);
    replace(updated);
    return updated;
  }

  void replace(Appointment updated) {
    final inDay = !updated.startAt.isBefore(clock.startOfDay(state.day)) &&
        updated.startAt.isBefore(clock.endOfDay(state.day));
    final list = [
      for (final a in state.appointments)
        if (a.id != updated.id) a,
      if (inDay && (state.staffId == null || state.staffId == updated.staffId)) updated,
    ]..sort((a, b) => a.startAt.compareTo(b.startAt));
    emit(state.copyWith(appointments: list));
  }
}
