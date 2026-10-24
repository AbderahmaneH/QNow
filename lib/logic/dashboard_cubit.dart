import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/clock.dart';
import '../data/models/appointment.dart';
import '../data/models/billing.dart';
import '../data/models/business.dart';
import '../data/repositories/appointment_repository.dart';
import '../data/repositories/business_repository.dart';

class DashboardState extends Equatable {
  const DashboardState({this.loading = true, this.stats, this.today = const [], this.subscription, this.error});

  final bool loading;
  final DashboardStats? stats;
  final List<Appointment> today;
  final Subscription? subscription;
  final Object? error;

  @override
  List<Object?> get props => [loading, stats, today, subscription, error?.toString()];
}

class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit({
    required this.business,
    required BusinessRepository businesses,
    required AppointmentRepository appointments,
  })  : _businesses = businesses,
        _appointments = appointments,
        _clock = BusinessClock(business.timezone),
        super(const DashboardState());

  final Business business;
  final BusinessRepository _businesses;
  final AppointmentRepository _appointments;
  final BusinessClock _clock;

  Future<void> load() async {
    emit(DashboardState(loading: true, stats: state.stats, today: state.today, subscription: state.subscription));
    try {
      final today = _clock.today();
      final results = await Future.wait([
        _businesses.dashboardStats(business.id),
        _appointments.inRange(business.id, _clock.startOfDay(today), _clock.endOfDay(today)),
        _businesses.subscription(business.id),
      ]);
      emit(DashboardState(
        loading: false,
        stats: results[0] as DashboardStats,
        today: results[1] as List<Appointment>,
        subscription: results[2] as Subscription?,
      ));
    } catch (error) {
      emit(DashboardState(
          loading: false, stats: state.stats, today: state.today, subscription: state.subscription, error: error));
    }
  }
}
