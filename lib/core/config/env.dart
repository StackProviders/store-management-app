/// Build-time configuration, passed with `--dart-define-from-file=env/<env>.json`.
abstract final class Env {
  static const appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'dev');
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://mystore.stackprovider.com/api/mobile/v1',
  );
  static const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  static const sentryDsn = String.fromEnvironment('SENTRY_DSN');

  /// Firebase **client** configuration for push (docs/NOTIFICATIONS.md).
  ///
  /// These are the values a `google-services.json` or `GoogleService-Info.plist`
  /// holds, and they are public by design: an API key here identifies the
  /// Firebase project, it does not authorise sending. The thing that can send
  /// — the Admin service account — never leaves the server
  /// (`../store-management/lib/services/firebase/admin.ts`).
  ///
  /// They are read from `env/*.json` rather than from a bundled
  /// `google-services.json` so that a build with no Firebase project still
  /// compiles and runs: [pushConfigured] is then false and the app simply
  /// never asks for notification permission.
  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  /// The project's cloud-messaging sender id (a number).
  static const firebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const firebaseStorageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  /// iOS needs its own app id, key and bundle id; left empty, the Android
  /// values are used, which is right for a project with one app registered.
  static const firebaseIosApiKey = String.fromEnvironment('FIREBASE_IOS_API_KEY');
  static const firebaseIosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const firebaseIosBundleId = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');

  /// Whether this build has enough to talk to Firebase Cloud Messaging.
  static bool get pushConfigured =>
      firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseProjectId.isNotEmpty &&
      firebaseSenderId.isNotEmpty;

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
