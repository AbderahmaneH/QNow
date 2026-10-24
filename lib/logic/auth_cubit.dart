import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

import '../data/repositories/auth_repository.dart';

sealed class AuthStatus extends Equatable {
  const AuthStatus();

  @override
  List<Object?> get props => [];
}

class AuthUnknown extends AuthStatus {
  const AuthUnknown();
}

class SignedOut extends AuthStatus {
  const SignedOut();
}

class SignedIn extends AuthStatus {
  const SignedIn(this.user);

  final User user;

  @override
  List<Object?> get props => [user.id];
}

/// Follows the Supabase session. Sign-in/up forms call the repository
/// directly; this cubit only reflects whether someone is signed in.
class AuthCubit extends Cubit<AuthStatus> {
  AuthCubit(this._auth) : super(const AuthUnknown()) {
    _subscription = _auth.changes.listen((change) {
      final user = change.session?.user;
      emit(user == null ? const SignedOut() : SignedIn(user));
    });
    // Report the restored session as a change (Unknown -> SignedIn) so
    // listeners load the business on a cold start. The stream usually does
    // this itself; this covers the case where it stays silent.
    Future<void>.delayed(Duration.zero, () {
      if (isClosed || state is! AuthUnknown) return;
      final user = _auth.currentUser;
      emit(user == null ? const SignedOut() : SignedIn(user));
    });
  }

  final AuthRepository _auth;
  late final StreamSubscription<dynamic> _subscription;

  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
