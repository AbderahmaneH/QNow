import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// An error the UI can translate: [code] maps to the l10n key `err_<code>`.
class AppException implements Exception {
  const AppException(this.code, [this.detail]);
  final String code;
  final String? detail;

  static const _known = {
    'not_authenticated',
    'profile_missing',
    'customers_only',
    'queue_not_found',
    'queue_paused',
    'already_in_queue',
    'max_active_queues',
    'queue_full',
    'entry_not_found',
    'entry_not_active',
    'name_required',
    'invalid_phone',
    'queue_empty',
    'invalid_credentials',
    'email_taken',
    'email_not_confirmed',
    'weak_password',
    'network',
    'rate_limited',
    'invalid_code',
    'location_denied',
    'location_off',
    'wrong_password',
  };

  /// Normalises Supabase, network and auth errors into an [AppException].
  factory AppException.from(Object error) {
    if (error is AppException) return error;
    if (error is PostgrestException) {
      final msg = error.message.trim();
      if (_known.contains(msg)) return AppException(msg);
      if (error.code == '42501') return AppException('forbidden', msg);
      return AppException('unknown', msg);
    }
    if (error is AuthException) {
      final code = error.code ?? '';
      final msg = error.message.toLowerCase();
      if (code == 'invalid_credentials' || msg.contains('invalid login')) {
        return const AppException('invalid_credentials');
      }
      if (code == 'user_already_exists' || code == 'email_exists' || msg.contains('already registered')) {
        return const AppException('email_taken');
      }
      if (code == 'email_not_confirmed' || msg.contains('not confirmed')) {
        return const AppException('email_not_confirmed');
      }
      if (code == 'weak_password' || msg.contains('password should')) {
        return const AppException('weak_password');
      }
      if (code == 'over_email_send_rate_limit' || code == 'over_request_rate_limit' || error.statusCode == '429') {
        return const AppException('rate_limited');
      }
      if (code == 'otp_expired' || msg.contains('token has expired') || msg.contains('invalid')) {
        return AppException('invalid_code', error.message);
      }
      return AppException('unknown', error.message);
    }
    if (error is SocketException || error is TimeoutException || error is HttpException) {
      return const AppException('network');
    }
    final text = error.toString();
    if (text.contains('SocketException') || text.contains('Failed host lookup') || text.contains('ClientException')) {
      return const AppException('network');
    }
    return AppException('unknown', text);
  }

  String get l10nKey => _known.contains(code) || code == 'forbidden' ? 'err_$code' : 'err_unknown';

  @override
  String toString() => 'AppException($code${detail == null ? '' : ': $detail'})';
}
