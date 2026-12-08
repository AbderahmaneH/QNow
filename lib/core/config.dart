/// Build-time configuration, passed with
///   flutter run --dart-define-from-file=env/qnow.env
/// Only public values belong here (they are compiled into the app).
abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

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
