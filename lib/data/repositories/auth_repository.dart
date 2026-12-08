import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import '../models/models.dart';

/// Accounts, profiles and the owner's business. Passwords only ever go to
/// Supabase Auth; nothing password-related is stored in our tables.
class AuthRepository {
  AuthRepository(this._client);
  final SupabaseClient _client;

  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;
  User? get currentUser => _client.auth.currentUser;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      throw AppException.from(e);
    }
  }

  Future<void> signIn({required String email, required String password}) => _guard(() async {
    await _client.auth.signInWithPassword(email: email.trim().toLowerCase(), password: password);
  });

  /// Returns true when the user is signed in right away, false when Supabase
  /// asks them to confirm their email first.
  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required UserRole role,
    required String locale,
    String? phone,
    BusinessDraft? business,
  }) => _guard(() async {
    final data = <String, dynamic>{
      'full_name': fullName.trim(),
      'role': role.name,
      'locale': locale,
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
    };
    if (role == UserRole.business && business != null) {
      final b = business.toRow();
      data.addAll(
        {
          'business_name': b['name'],
          'category': b['category'],
          'business_phone': b['phone'],
          'address': b['address'],
          'area': b['area'],
          'city': b['city'],
          'wilaya': b['wilaya'],
          'postal_code': b['postal_code'],
          'landmark': b['landmark'],
          'latitude': b['latitude'],
          'longitude': b['longitude'],
        }..removeWhere((_, v) => v == null),
      );
    }
    final res = await _client.auth.signUp(
      email: email.trim().toLowerCase(),
      password: password,
      data: data,
      emailRedirectTo: 'com.qnow.app://login-callback',
    );
    // An existing confirmed email comes back as a user without identities.
    if (res.user != null && (res.user!.identities?.isEmpty ?? false)) {
      throw const AppException('email_taken');
    }
    return res.session != null;
  });

  Future<void> signOut() => _guard(() => _client.auth.signOut());

  Future<Profile?> loadProfile() => _guard(() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final row = await _client.from('profiles').select().eq('id', user.id).maybeSingle();
    return row == null ? null : Profile.fromRow(row, email: user.email ?? '');
  });

  Future<Business?> loadMyBusiness() => _guard(() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final row = await _client.from('businesses').select().eq('owner_id', user.id).maybeSingle();
    return row == null ? null : Business.fromRow(row);
  });

  Future<Profile> updateProfile(Profile profile, {required String fullName, String? phone}) => _guard(() async {
    final cleanPhone = phone == null || phone.trim().isEmpty ? null : phone.replaceAll(RegExp(r'[\s\-\.]'), '');
    await _client.from('profiles').update({'full_name': fullName.trim(), 'phone': cleanPhone}).eq('id', profile.id);
    return profile.copyWith(fullName: fullName.trim(), phone: cleanPhone, clearPhone: cleanPhone == null);
  });

  Future<void> setLocale(String userId, String locale) => _guard(() async {
    await _client.from('profiles').update({'locale': locale}).eq('id', userId);
  });

  Future<Business> saveBusiness(BusinessDraft draft, {String? existingId}) => _guard(() async {
    final user = _client.auth.currentUser!;
    final row = draft.toRow();
    if (row['phone'] is String) row['phone'] = (row['phone'] as String).replaceAll(RegExp(r'[\s\-\.]'), '');
    final saved = existingId == null
        ? await _client.from('businesses').insert({...row, 'owner_id': user.id}).select().single()
        : await _client.from('businesses').update(row).eq('id', existingId).select().single();
    return Business.fromRow(saved);
  });

  Future<void> changePassword({required String currentPassword, required String newPassword}) => _guard(() async {
    final email = _client.auth.currentUser?.email;
    if (email == null) throw const AppException('not_authenticated');
    try {
      await _client.auth.signInWithPassword(email: email, password: currentPassword);
    } on AuthException {
      throw const AppException('wrong_password');
    }
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  });

  /// Deep link the reset email opens (registered in AndroidManifest/Info.plist
  /// and allowed in Supabase Auth > URL Configuration).
  static const resetRedirect = 'com.qnow.app://reset-callback';

  /// Emails a reset link. Opened on this phone, it brings the user back into
  /// the app (AuthChangeEvent.passwordRecovery) to choose a new password.
  Future<void> sendResetLink(String email) => _guard(() async {
    await _client.auth.resetPasswordForEmail(email.trim().toLowerCase(), redirectTo: resetRedirect);
  });

  /// Sets the password of the signed-in user (after a reset link).
  Future<void> setNewPassword(String password) => _guard(() async {
    await _client.auth.updateUser(UserAttributes(password: password));
  });

  Future<void> deleteAccount() => _guard(() async {
    await _client.rpc('delete_my_account');
    await _client.auth.signOut(scope: SignOutScope.local);
  });
}
