import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/gen/app_localizations.dart';

/// Turns any error from Supabase (auth, database rules, network) into a
/// sentence the user can act on. Database business rules raise stable codes
/// (see private.fail in the migrations); they are translated here.
String describeError(Object error, AppLocalizations l10n) {
  if (error is AuthException) {
    switch (error.code) {
      case 'invalid_credentials':
        return l10n.errInvalidCredentials;
      case 'email_not_confirmed':
        return l10n.errEmailNotConfirmed;
      case 'weak_password':
        return l10n.errWeakPassword;
      case 'user_already_exists':
      case 'email_exists':
        return l10n.errEmailTaken;
      case 'otp_expired':
      case 'otp_disabled':
        return l10n.errInvalidCode;
      case 'over_email_send_rate_limit':
      case 'over_request_rate_limit':
        return l10n.errRateLimited;
    }
    return l10n.errorGeneric;
  }
  if (error is PostgrestException) {
    if (error.code == 'P0001') {
      return _ruleMessages(l10n)[error.message] ?? l10n.errorGeneric;
    }
    switch (error.code) {
      case '23P01':
        // Exclusion constraint: an overlapping booking or time range.
        return error.message.contains('appointments') ? l10n.errSlotUnavailable : l10n.errOverlap;
      case '23505':
        return error.message.contains('customers') ? l10n.errDuplicateCustomer : l10n.errInvalidValue;
      case '23514':
      case '22P02':
      case '23502':
        return l10n.errInvalidValue;
      case '42501':
        return l10n.errNotAuthorized;
    }
    return l10n.errorGeneric;
  }
  if (_isNetworkError(error)) return l10n.errorNetwork;
  if (kDebugMode) debugPrint('Unmapped error: $error');
  return l10n.errorGeneric;
}

/// The machine-readable code of a database rule error, if it is one.
String? ruleCode(Object error) => error is PostgrestException && error.code == 'P0001' ? error.message : null;

Map<String, String> _ruleMessages(AppLocalizations l10n) => {
      'not_authorized': l10n.errNotAuthorized,
      'slot_unavailable': l10n.errSlotUnavailable,
      'plan_limit_staff': l10n.errPlanLimitStaff,
      'plan_limit_appointments': l10n.errPlanLimitAppointments,
      'subscription_inactive': l10n.errSubscriptionInactive,
      'last_owner': l10n.errLastOwner,
      'invalid_start': l10n.errInvalidStart,
      'staff_not_available': l10n.errStaffNotAvailable,
      'appointment_not_active': l10n.errAppointmentNotActive,
      'slug_taken': l10n.errSlugTaken,
      'slug_unavailable': l10n.errSlugTaken,
      'too_many_businesses': l10n.errTooManyBusinesses,
    };

// dart:io is unavailable on the web, so network failures are recognised by
// type where possible and by name otherwise (http's ClientException,
// dart:io's SocketException).
bool _isNetworkError(Object error) {
  if (error is TimeoutException || error is AuthRetryableFetchException) return true;
  final text = error.runtimeType.toString();
  return text.contains('SocketException') || text.contains('ClientException') || text.contains('HandshakeException');
}
