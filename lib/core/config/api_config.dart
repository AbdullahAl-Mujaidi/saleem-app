/// Configuration for the temporary Brain MRI FastAPI service.
///
/// The tunnel URL expires, so it is kept in one place and can be overridden
/// without editing application code:
///
/// ```bash
/// flutter run --dart-define=SALEEM_API_BASE_URL=https://new-tunnel.loca.lt
/// ```
abstract final class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'SALEEM_API_BASE_URL',
    defaultValue: 'https://nice-games-stick.loca.lt',
  );

  static const String predictPath = '/predict';

  static String get normalizedBaseUrl => baseUrl.endsWith('/')
      ? baseUrl.substring(0, baseUrl.length - 1)
      : baseUrl;

  static Uri get predictUri => Uri.parse('$normalizedBaseUrl$predictPath');

  /// Maximum time allowed to open the connection, upload the multipart body,
  /// and receive the response headers.
  ///
  /// FastAPI sends its headers only after inference finishes, and the Colab
  /// tunnel has been observed taking 25–55 seconds for a single request. A
  /// shorter limit aborts a request that would otherwise succeed.
  static const Duration connectionTimeout = Duration(seconds: 120);

  /// Maximum time allowed for reading the response body after the headers.
  static const Duration responseTimeout = Duration(seconds: 180);

  /// Mirrors the existing image validation limit in the app.
  static const int maxImageBytes = 50 * 1024 * 1024;

  /// The app must use HTTPS. Android cleartext traffic is disabled in the
  /// manifest, so an HTTP tunnel URL fails loudly instead of silently leaking
  /// patient images over plain text.
  static bool get isHttps => predictUri.scheme.toLowerCase() == 'https';
}
