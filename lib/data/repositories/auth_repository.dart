import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase Auth with email + password. Signup confirmation and password reset
/// use the 6-digit code from the email (no deep links needed).
class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  Stream<AuthState> get changes => _client.auth.onAuthStateChange;

  User? get currentUser => _client.auth.currentUser;

  Future<void> signIn(String email, String password) =>
      _client.auth.signInWithPassword(email: email.trim().toLowerCase(), password: password);

  /// Returns true when the account still needs its email confirmed (code).
  Future<bool> signUp({
    required String fullName,
    required String email,
    required String password,
    required String language,
  }) async {
    final response = await _client.auth.signUp(
      email: email.trim().toLowerCase(),
      password: password,
      data: {'full_name': fullName.trim(), 'language': language},
    );
    return response.session == null;
  }

  Future<void> verifySignupCode(String email, String code) =>
      _client.auth.verifyOTP(type: OtpType.signup, email: email.trim().toLowerCase(), token: code.trim());

  Future<void> resendSignupCode(String email) =>
      _client.auth.resend(type: OtpType.signup, email: email.trim().toLowerCase());

  Future<void> sendPasswordResetCode(String email) => _client.auth.resetPasswordForEmail(email.trim().toLowerCase());

  /// Verifies the reset code (which signs the user in) and sets the new password.
  Future<void> resetPassword(String email, String code, String newPassword) async {
    await _client.auth.verifyOTP(type: OtpType.recovery, email: email.trim().toLowerCase(), token: code.trim());
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> signOut() => _client.auth.signOut();

  /// Joins businesses that invited this email. Safe to call on every sign-in.
  Future<int> acceptPendingInvitations() async =>
      ((await _client.rpc('accept_pending_invitations')) as num?)?.toInt() ?? 0;

  Future<({String fullName, String language})> profile() async {
    final row = await _client.from('profiles').select('full_name, language').eq('id', currentUser!.id).single();
    return (fullName: row['full_name'] as String? ?? '', language: row['language'] as String? ?? 'en');
  }

  Future<void> updateProfile({String? fullName, String? language}) => _client
      .from('profiles')
      .update({if (fullName != null) 'full_name': fullName.trim(), if (language != null) 'language': language})
      .eq('id', currentUser!.id);
}
