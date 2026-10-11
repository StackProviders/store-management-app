/// Build-time configuration, passed with `--dart-define-from-file=env/<env>.json`.
abstract final class Env {
  static const appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'dev');
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://store.stackprovider.com/api/mobile/v1',
  );
  static const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  static const sentryDsn = String.fromEnvironment('SENTRY_DSN');

  static bool get isProd => appEnv == 'prod';
  static bool get googleSignInEnabled => googleServerClientId.isNotEmpty;

  /// Web origin derived from the API URL, for links back to the dashboard.
  static String get webOrigin {
    final uri = Uri.parse(apiBaseUrl);
    return uri.replace(path: '', query: null).toString().replaceAll(RegExp(r'/$'), '');
  }
}
