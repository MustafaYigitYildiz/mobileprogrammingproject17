/// Keys for the two free APIs SubTrack uses. See SETUP.md for how to get them.
///
/// You can either paste the values between the quotes below, or pass them
/// when running:  flutter run --dart-define=TMDB_API_KEY=xxxx
///
/// Without them the app still works: Gmail scanning falls back to a demo
/// inbox and the content-overlap screen shows demo numbers.
class Secrets {
  /// OAuth *Web application* client ID from Google Cloud Console
  /// (looks like 1234567890-abc123.apps.googleusercontent.com).
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '720969877273-6ds37kb8pvt0cdtuceqebmicnmk15v68.apps.googleusercontent.com',
  );

  /// TMDB "API Key" (v3) or "API Read Access Token" (v4) from
  /// themoviedb.org → Settings → API.
  static const String tmdbApiKey = String.fromEnvironment('TMDB_API_KEY', defaultValue: '');

  static bool get hasGoogleConfig => googleServerClientId.isNotEmpty;
  static bool get hasTmdbKey => tmdbApiKey.isNotEmpty;

  /// Optional: raw URL of a prices JSON file you host (e.g. on GitHub), so
  /// Türkiye prices can be updated without a new APK. Empty = built-in prices.
  static const String priceCatalogUrl = String.fromEnvironment('PRICE_CATALOG_URL', defaultValue: '');
}
