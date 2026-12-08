import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

import '../../core/errors.dart';
import '../../data/models/models.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../services/push_service.dart';

/// [recovery]: the user opened a password reset link and must pick a new password.
enum SessionStatus { loading, signedOut, signedIn, needsBusiness, failed, recovery }

class SessionState extends Equatable {
  const SessionState({this.status = SessionStatus.loading, this.profile, this.business, this.error});

  final SessionStatus status;
  final Profile? profile;
  final Business? business;
  final AppException? error;

  SessionState copyWith({SessionStatus? status, Profile? profile, Business? business, AppException? error}) =>
      SessionState(
        status: status ?? this.status,
        profile: profile ?? this.profile,
        business: business ?? this.business,
        error: error,
      );

  @override
  List<Object?> get props => [status, profile, business, error];
}

/// Who is signed in, their profile and (for owners) their business.
class SessionCubit extends Cubit<SessionState> {
  SessionCubit({
    required AuthRepository auth,
    required NotificationRepository notifications,
    required PushService push,
    required String Function() currentLanguage,
  }) : _auth = auth,
       _notifications = notifications,
       _push = push,
       _currentLanguage = currentLanguage,
       super(const SessionState());

  final AuthRepository _auth;
  final NotificationRepository _notifications;
  final PushService _push;
  final String Function() _currentLanguage;
  StreamSubscription<dynamic>? _sub;
  String? _loadedFor;

  AuthRepository get auth => _auth;

  bool _recovering = false;

  void start() {
    _sub = _auth.authChanges.listen(
      (event) {
        switch (event.event) {
          case AuthChangeEvent.passwordRecovery:
            _recovering = true;
            emit(const SessionState(status: SessionStatus.recovery));
          case AuthChangeEvent.initialSession:
          case AuthChangeEvent.signedIn:
          case AuthChangeEvent.userUpdated:
            if (_recovering) break;
            if (event.session == null) {
              _signedOut();
            } else if (_loadedFor != event.session!.user.id) {
              _load();
            }
          case AuthChangeEvent.signedOut:
            _recovering = false;
            _signedOut();
          default:
            break;
        }
      },
      // An expired or reused reset link lands here: fall back to the sign-in screen.
      onError: (Object e) {
        if (_auth.currentUser == null) {
          _signedOut();
        } else if (state.status == SessionStatus.loading) {
          emit(SessionState(status: SessionStatus.failed, error: AppException.from(e)));
        }
      },
    );
  }

  /// Finishes a reset-link flow: saves the new password and opens the app.
  Future<void> finishRecovery(String newPassword) async {
    await _auth.setNewPassword(newPassword);
    _recovering = false;
    _loadedFor = null;
    await _load();
  }

  void _signedOut() {
    _loadedFor = null;
    emit(const SessionState(status: SessionStatus.signedOut));
  }

  Future<void> _load() async {
    final user = _auth.currentUser;
    if (user == null) return _signedOut();
    _loadedFor = user.id;
    emit(const SessionState(status: SessionStatus.loading));
    try {
      final profile = await _auth.loadProfile();
      if (profile == null) throw const AppException('profile_missing');
      Business? business;
      if (profile.isBusiness) business = await _auth.loadMyBusiness();
      emit(
        SessionState(
          status: profile.isBusiness && business == null ? SessionStatus.needsBusiness : SessionStatus.signedIn,
          profile: profile,
          business: business,
        ),
      );
      unawaited(_push.attach(_notifications));
      unawaited(syncLanguage(_currentLanguage()));
    } catch (e) {
      _loadedFor = null;
      emit(SessionState(status: SessionStatus.failed, error: AppException.from(e)));
    }
  }

  Future<void> retry() => _load();

  /// Keeps the server-side language in step, so pushes arrive in it.
  Future<void> syncLanguage(String lang) async {
    final p = state.profile;
    if (p == null || p.locale == lang) return;
    try {
      await _auth.setLocale(p.id, lang);
      emit(state.copyWith(profile: p.copyWith(locale: lang)));
    } catch (_) {
      /* not critical */
    }
  }

  Future<void> updateProfile({required String fullName, String? phone}) async {
    final p = state.profile;
    if (p == null) return;
    final updated = await _auth.updateProfile(p, fullName: fullName, phone: phone);
    emit(state.copyWith(profile: updated));
  }

  Future<void> saveBusiness(BusinessDraft draft) async {
    final saved = await _auth.saveBusiness(draft, existingId: state.business?.id);
    emit(state.copyWith(status: SessionStatus.signedIn, business: saved));
  }

  Future<void> signOut() async {
    await _push.detach(_notifications);
    await _auth.signOut();
  }

  Future<void> deleteAccount() async {
    await _push.detach(_notifications);
    await _auth.deleteAccount();
    _signedOut();
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
