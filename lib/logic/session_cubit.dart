import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models/business.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/business_repository.dart';

sealed class SessionState extends Equatable {
  const SessionState();

  @override
  List<Object?> get props => [];
}

class SessionLoading extends SessionState {
  const SessionLoading();
}

/// Signed in but not part of any business yet (or adding another one): show
/// onboarding. [canCancel] when the user already has a business to go back to.
class SessionNeedsBusiness extends SessionState {
  const SessionNeedsBusiness({this.canCancel = false});

  final bool canCancel;

  @override
  List<Object?> get props => [canCancel];
}

class SessionReady extends SessionState {
  const SessionReady({required this.memberships, required this.current});

  final List<Membership> memberships;
  final Membership current;

  Business get business => current.business;

  @override
  List<Object?> get props => [memberships, current];
}

class SessionFailure extends SessionState {
  const SessionFailure(this.error);

  final Object error;

  @override
  List<Object?> get props => [error.toString()];
}

/// Which business the signed-in user is working in.
class SessionCubit extends Cubit<SessionState> {
  SessionCubit(this._businesses, this._auth) : super(const SessionLoading());

  final BusinessRepository _businesses;
  final AuthRepository _auth;

  Future<void> load({String? preferBusinessId}) async {
    final previous = state is SessionReady ? (state as SessionReady).current.business.id : null;
    emit(const SessionLoading());
    try {
      // Invitations are matched by confirmed email; accept them before listing.
      await _auth.acceptPendingInvitations().catchError((_) => 0);
      final memberships = await _businesses.memberships();
      if (memberships.isEmpty) {
        emit(const SessionNeedsBusiness());
        return;
      }
      final wanted = preferBusinessId ?? previous;
      final current = memberships.firstWhere((m) => m.business.id == wanted, orElse: () => memberships.first);
      emit(SessionReady(memberships: memberships, current: current));
    } catch (error) {
      emit(SessionFailure(error));
    }
  }

  void select(String businessId) {
    final s = state;
    if (s is! SessionReady) return;
    final next = s.memberships.firstWhere((m) => m.business.id == businessId, orElse: () => s.current);
    emit(SessionReady(memberships: s.memberships, current: next));
  }

  /// After the owner edits the business profile or settings.
  void businessUpdated(Business business) {
    final s = state;
    if (s is! SessionReady) return;
    final memberships = [
      for (final m in s.memberships) m.business.id == business.id ? m.withBusiness(business) : m,
    ];
    emit(SessionReady(
      memberships: memberships,
      current: memberships.firstWhere((m) => m.business.id == business.id, orElse: () => s.current),
    ));
  }

  /// Back to onboarding to create another business.
  void startNewBusiness() => emit(const SessionNeedsBusiness(canCancel: true));

  void reset() => emit(const SessionLoading());
}
