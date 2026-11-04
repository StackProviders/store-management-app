/// Build-time configuration, passed with `--dart-define-from-file=env/<env>.json`.
abstract final class Env {
  static const appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'dev');
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://app.shakibelectro.com/api/mobile/v1',
  );
  static const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  static const sentryDsn = String.fromEnvironment('SENTRY_DSN');

  /// HTTPS manifest for the optional on-device visual-search model
  /// (docs/VISUAL_SEARCH.md §4). Empty — the default — turns the on-device
  /// path off entirely: photo search keeps going to the server.
  static const visualModelManifestUrl = String.fromEnvironment('VISUAL_MODEL_MANIFEST_URL');

  /// Extra hosts the model artifact may be downloaded from, comma separated.
  /// The manifest's own host always counts, so this is only needed when the
  /// artifact sits on a different CDN.
  static const visualModelHostsRaw = String.fromEnvironment('VISUAL_MODEL_HOSTS');

  static bool get isProd => appEnv == 'prod';
  static bool get googleSignInEnabled => googleServerClientId.isNotEmpty;

  /// Whether on-device visual search is configured for this build.
  static bool get visualModelEnabled {
    final uri = Uri.tryParse(visualModelManifestUrl);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  /// The manifest the app actually asks for: the configured one, or the one
  /// this build's own server publishes at `/visual-model/manifest.json`.
  ///
  /// Deriving it rather than leaving it empty is what makes a model
  /// changeable: a bad artifact, or one a device cannot run, is then a file
  /// edited on the server instead of a new build in the stores. It is not a
  /// dependency — the manifest compiled into the app answers whenever this
  /// cannot be fetched — only a say over which model, kept server-side.
  static String get visualModelManifest =>
      visualModelEnabled ? visualModelManifestUrl : '$webOrigin/visual-model/manifest.json';

  /// Every host a model download may come from: the manifest's, plus the
  /// configured extras. Lowercased, so comparisons are case-insensitive.
  static Set<String> get visualModelHosts => {
        for (final host in visualModelHostsRaw.split(','))
          if (host.trim().isNotEmpty) host.trim().toLowerCase(),
        ?Uri.tryParse(visualModelManifestUrl)?.host.toLowerCase(),
      }..removeWhere((host) => host.isEmpty);

  /// Web origin derived from the API URL, for links back to the dashboard.
  static String get webOrigin {
    final uri = Uri.parse(apiBaseUrl);
    return uri.replace(path: '', query: null).toString().replaceAll(RegExp(r'/$'), '');
  }
}
