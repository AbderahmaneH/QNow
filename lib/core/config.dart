/// Build-time configuration. Plain `flutter run` uses the QNow project below;
/// point a build at another project with
///   flutter run --dart-define-from-file=env/qnow.env
/// Only public values belong here (they are compiled into the app): the
/// publishable key is safe to ship, row level security protects the data.
abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://drkjmzbsvfnmwbwrddmk.supabase.co',
  );
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_6HB4uWxtq7Z_4x6U0wpjaw_EfNXjRKJ',
  );

  /// Map tiles. CARTO's light basemap matches the app's look; any XYZ URL works.
  static const mapTilesUrl = String.fromEnvironment(
    'MAP_TILES_URL',
    defaultValue: 'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}{r}.png',
  );

  /// Where the map opens when the user's location is unknown (Algiers).
  static const defaultLat = 36.7538;
  static const defaultLng = 3.0588;

  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
