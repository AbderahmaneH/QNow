/// Build-time configuration, injected with
/// `flutter run --dart-define-from-file=env/app.env`.
///
/// Only public client values belong here: everything compiled into the app
/// can be extracted from the binary. Server secrets live in
/// `supabase/functions/.env` and never reach this file.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Base URL of the public booking web app, used to build share links.
  static const publicBookingUrl =
      String.fromEnvironment('PUBLIC_BOOKING_URL');

  static const sentryDsn = String.fromEnvironment('SENTRY_DSN');
  static const environment =
      String.fromEnvironment('APP_ENV', defaultValue: 'development');

  /// Push notifications need the Firebase config files from your own Firebase
  /// project. Leave this false until they are in place.
  static const pushEnabled = bool.fromEnvironment('PUSH_ENABLED');

  /// Old Node backend. Removed once Supabase Auth replaces it.
  static const legacyApiUrl = String.fromEnvironment('LEGACY_API_URL');

  static List<String> missingRequired() => [
        if (supabaseUrl.isEmpty) 'SUPABASE_URL',
        if (supabaseAnonKey.isEmpty) 'SUPABASE_ANON_KEY',
      ];
}
