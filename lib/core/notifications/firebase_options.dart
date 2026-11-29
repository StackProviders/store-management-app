import 'package:firebase_core/firebase_core.dart';

import '../app_platform.dart';
import '../config/env.dart';

/// Firebase client options, built from the build's own environment.
///
/// The usual `flutterfire configure` output is a generated file plus a
/// `google-services.json` committed into `android/app`. This app does it from
/// `--dart-define-from-file` instead, for two reasons:
///
/// * A build with no Firebase project still compiles and runs. Push is then
///   simply off ([firebaseOptions] returns null), the app never asks for
///   notification permission, and the bell keeps working — which is what
///   makes this feature safe to ship before the Firebase project exists.
/// * `env/*.json` is already where every other per-environment value lives
///   (`lib/core/config/env.dart`), so dev, staging and production differ by a
///   file rather than by which `google-services.json` was last copied in.
///
/// Nothing here is a secret. These are the values printed in the Firebase
/// console's "Your apps" panel: they name the project, they do not authorise
/// sending. The credential that *can* send is a service account that never
/// leaves the server.
FirebaseOptions? firebaseOptions() {
  if (!Env.pushConfigured) return null;

  final isApple = !AppPlatform.isAndroid && (AppPlatform.isIOS || AppPlatform.isMacOS);

  return FirebaseOptions(
    apiKey: isApple && Env.firebaseIosApiKey.isNotEmpty ? Env.firebaseIosApiKey : Env.firebaseApiKey,
    appId: isApple && Env.firebaseIosAppId.isNotEmpty ? Env.firebaseIosAppId : Env.firebaseAppId,
    messagingSenderId: Env.firebaseSenderId,
    projectId: Env.firebaseProjectId,
    storageBucket: Env.firebaseStorageBucket.isEmpty ? null : Env.firebaseStorageBucket,
    iosBundleId: isApple && Env.firebaseIosBundleId.isNotEmpty ? Env.firebaseIosBundleId : null,
  );
}

/// Whether push can work on this platform at all.
///
/// Windows, macOS and Linux have no FCM client in `firebase_messaging`, and
/// the desktop build is a first-class target here (docs/PLAN.md phase 11), so
/// this is asked before anything is initialised rather than discovered as a
/// crash on someone's till.
bool get pushSupportedPlatform => AppPlatform.isAndroid || AppPlatform.isIOS;

/// Whether this build addresses the device by its Firebase Installation ID
/// instead of a classic FCM registration token.
///
/// **Firebase makes these two mutually exclusive, and the switch is in the
/// native manifest, not here.** Turning the FID API on disables `getToken()`
/// app-wide ("API disabled"); leaving it off makes `register()` throw the same
/// way. So there is no runtime fallback: a build does one or the other, and
/// this constant exists to keep the Dart side in step with:
///
/// * `android/app/src/main/AndroidManifest.xml` —
///   `firebase_messaging_installation_id_enabled`
/// * `ios/Runner/Info.plist` — `FirebaseMessagingInstallationIdEnabled`
///
/// **Why it is `false`.** FID is the direction Firebase is going, and the
/// server already addresses either kind (`lib/services/push/fcm.ts` keys on
/// the `provider` the app reports). But on the devices tested here FID
/// registration is refused by Google Play services — `register()` reaches the
/// network and comes back "FCM Registration failed", so `onRegistered` never
/// fires and the shop simply gets no notifications — while the token path
/// registers first time. A deprecated API that delivers beats a current one
/// that does not; flip all three together when that changes, and old devices
/// keep working because the server reads the mode per device.
const pushUsesInstallationId = false;

/// What the app reports to `PUT /auth/devices/current/push-token`, so the
/// server knows how to address what it stored.
const pushProviderName = pushUsesInstallationId ? 'fcm-fid' : 'fcm';
