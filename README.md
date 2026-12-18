# My Store: Mobile & Desktop App (Flutter)

The native app (**My Store**) for **Store Management** (web: <https://store.stackprovider.com>,
repo `../store-management`). It aims at the same features as the web dashboard
(POS sales, purchases, inventory, parties, payments, expenses and loans, staff,
online orders, reports and multi-store management), in an app built for phones
first and for Windows/macOS desktop later.

- **One codebase:** Android and iOS now, Windows and macOS next (`docs/PLAN.md` Phase 11).
- **Same backend:** talks only to the secure Mobile API at `/api/mobile/v1` in the web repo. No direct database access, no duplicated business rules.
- **Sign in once:** device sessions never expire. Rotating refresh tokens and an optional biometric/PIN app lock keep that safe (`../store-management/docs/mobile-api/AUTH.md`).
- **Fast:** the catalog is cached on-device for instant search and barcode lookup, one request per screen, optimistic UI, idempotent writes that are safe to retry on bad networks.

> **Status:** Android and iOS app feature-complete against the web dashboard (Phases 0–9),
> in English and বাংলা. Blocked on outside setup: push notifications (Firebase project),
> Google sign-in client IDs, store listings. See the status table in
> [`docs/FEATURES.md`](docs/FEATURES.md) and the open items in [`docs/PLAN.md`](docs/PLAN.md).

---

## Documentation

| Doc | Read it for |
| --- | --- |
| [docs/PLAN.md](docs/PLAN.md) | Phased roadmap (server + app), deliverables, definition of done |
| [docs/FEATURES.md](docs/FEATURES.md) | Web → mobile feature parity matrix, screen by screen, with roles |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Folder layout, state management, networking, offline cache, conventions |
| [docs/UI_UX.md](docs/UI_UX.md) | Design system, navigation, quick actions, screen blueprints, accessibility |
| [docs/VISUAL_SEARCH.md](docs/VISUAL_SEARCH.md) | On-device photo search: the optional AI model, how to host it, the index, and what is still unverified |
| `../store-management/docs/mobile-api/README.md` | Server architecture and security checklist for the Mobile API |
| `../store-management/docs/mobile-api/API_CONTRACT.md` | Every endpoint and payload |
| `../store-management/docs/mobile-api/AUTH.md` | Token design, device sessions, revocation |

## Tech stack

| Concern | Choice |
| --- | --- |
| Framework | Flutter (latest stable), Dart 3, Material 3 |
| State / DI | Riverpod 3 (`flutter_riverpod` + `riverpod_generator`) |
| Routing | `go_router` (`StatefulShellRoute` for bottom tabs, auth and permission redirects) |
| Networking | `dio` with interceptors: auth, store header, refresh single-flight, retry, idempotency |
| Models | `freezed` + `json_serializable` |
| Local data | `drift` (SQLite) for the catalog/party cache and outbox · `flutter_secure_storage` for tokens · `shared_preferences` for UI prefs |
| Scanning | `mobile_scanner` (barcode / QR / IMEI) |
| Charts | `fl_chart` |
| Look and motion | Bundled Plus Jakarta Sans + Noto Sans Bengali, Phosphor icon fonts (`lib/app/icons.dart`), `flutter_animate` |
| Live data | ETag cache (`core/network/http_cache.dart`) + `/sync` long-poll (`core/sync/live_sync.dart`) |
| Invoices | `pdf` + `printing` (print / save PDF) + `share_plus` (WhatsApp, etc.) |
| Media | `image_picker` + `flutter_image_compress` + `cached_network_image` (ImageKit transforms) |
| Security | `local_auth` (biometric app lock), secure storage, no tokens in logs |
| Push | `firebase_messaging` + `flutter_local_notifications` (Phase 8) |
| Monitoring | `sentry_flutter` (Phase 10) |
| i18n | `flutter_localizations` + gen-l10n ARB (`lib/l10n/app_en.arb`, `app_bn.arb`), Bangla digits and BDT formatting via `intl` |

## Prerequisites

1. **Flutter SDK** (stable): <https://docs.flutter.dev/get-started/install/windows>
   ```bash
   flutter doctor
   ```
2. Android Studio (SDK + emulator) and/or Xcode on a Mac for iOS.
3. The web app running locally (`../store-management`, `pnpm dev`) with the Mobile API
   (Phase 1 of the plan) or a deployed environment.

## First-time setup

```bash
flutter pub get
```

```bash
cp env/example.json env/dev.json
```

Edit `env/dev.json`. On a physical phone, `API_BASE_URL` must be your PC's LAN IP,
not `localhost`. Leave `GOOGLE_SERVER_CLIENT_ID` empty to hide the Google button.

```bash
flutter run --dart-define-from-file=env/dev.json
```

The first Android build downloads the NDK, CMake and SDK platforms (about 20 minutes).

### Platform notes

- **Android:** `MainActivity` is a `FlutterFragmentActivity` and the launch themes are
  AppCompat (both required by `local_auth`). Backups and device-to-device transfer are
  disabled so the Keystore session never moves to another phone.
- **iOS:** run `pod install` on a Mac on first build. The app targets iOS 16+, which `flutter_onnxruntime` (photo search) requires.
  Google sign-in also needs the iOS client ID and its reversed URL scheme in `Info.plist`.
- **Windows desktop:** `flutter build windows --release --dart-define-from-file=env/prod.json`,
  then `./tool/package_windows.ps1 -Output my-store.zip -Installer my-store-setup.exe`
  (the installer needs [Inno Setup 6](https://jrsoftware.org/isdl.php)).
  The Release build carries the whole Visual C++ runtime (`msvcp140*.dll`, `vcruntime140*.dll`,
  `concrt140.dll`) next to `my_store.exe`, copied from Visual Studio's redist folder by
  `windows/CMakeLists.txt`, so PCs without the VC++ Redistributable start the app. The
  packaging script reads every bundled exe and DLL and refuses to package if one needs a
  runtime DLL that isn't there (`onnxruntime.dll` needs `msvcp140_1.dll`, for example).
  ONNX Runtime (for `flutter_onnxruntime`) comes from the official NuGet package
  `Microsoft.ML.OnnxRuntime`, pinned by version and SHA-256 in `windows/CMakeLists.txt`,
  because the plugin's own download host, github.com/microsoft/onnxruntime, is gone.
  The first build after `flutter clean` downloads the package (about 140 MB).
  The installer (`windows/installer/my_store.iss`) installs per user in
  `%LOCALAPPDATA%\Programs\My Store` with no administrator prompt, adds Start menu and
  desktop shortcuts and an uninstaller, and a newer one upgrades in place (sign-in and
  settings live in AppData and survive). Releases attach the installer and the zip
  (`release.yml`); the web Download page offers the installer. The in-app updater
  (`lib/core/update/app_updater.dart`) updates Windows too, from 2.22.4 on: it downloads
  the release's setup.exe (the API's `windows` file, its link read from the redirect of
  `/app/releases/latest/download?platform=windows`), checks GitHub's SHA-256, runs it with
  `/SILENT /RELAUNCH=1` and closes; the installer replaces the files and opens My Store
  again. A copy older than 2.22.4 can't do that and is updated once by hand from the
  Download page. If the in-app update can't run, "Update now" opens that download link.
  No camera scanning, Google sign-in, camera capture or app shortcuts on Windows
  (`lib/core/device_caps.dart`): scanning goes through a USB / Bluetooth barcode
  reader or typing, photos come from files, sign-in uses the email code.
  **Not code-signed yet:** SmartScreen shows "Windows protected your PC" (More info →
  Run anyway) and PCs with Smart App Control on block it. Only a trusted signature
  removes that: publish through the Microsoft Store (free for individuals; Microsoft
  signs the package) or sign with a purchased code-signing certificate. Azure Artifact
  Signing is US/Canada-only for individuals.
- **Web (browser):** `flutter run -d chrome --dart-define-from-file=env/local.json` to try it,
  `flutter build web --release --dart-define-from-file=env/prod.json` to host `build/web`.
  The mobile API lets a browser in only from the origins in the server's
  `MOBILE_WEB_ORIGINS` (localhost and LAN origins in development), so set it to wherever
  the build is served (`../store-management/lib/api/mobile/cors.ts`).
  What differs from the phone build (`lib/core/app_platform.dart`, `device_caps.dart`):
  no camera scanning, Google sign-in, push, app shortcuts, in-app updater or biometric
  unlock (the PIN lock works); photo search always uses the server; the catalog and
  HTTP caches live in memory, so a reload downloads the catalog again; photos are scaled
  by the browser's picker instead of `flutter_image_compress`; the CSV export shares or
  downloads the file; no update prompt (a reload is the update).
  **Session storage:** the device session, refresh token included (it never expires),
  sits in the browser's `localStorage`. `flutter_secure_storage` encrypts it, but with a
  key stored beside it, so any script running on the app's origin can read it. Serve the
  build from an origin of its own with a strict Content-Security-Policy, and sign out on
  shared computers.
- **Icons:** `python tool/make_icons.py .` redraws every Android, iOS, web and Windows
  icon (`windows/runner/resources/app_icon.ico` included) and the in-app logo (needs Pillow);
  with `../store-management` as a second argument, the website's icons too. The logo's vector
  files for print and for designers are in `design/logo`.

## Everyday commands

| Task | Command |
| --- | --- |
| Run (dev) | `flutter run --dart-define-from-file=env/dev.json` |
| Run in the browser | `flutter run -d chrome --dart-define-from-file=env/local.json` (needs the local server: `pnpm dev` in `../store-management`) |
| Regenerate translations | `flutter gen-l10n` (also runs on `flutter pub get`) |
| Analyze | `flutter analyze` |
| Tests | `flutter test` |
| Screen screenshots (design review) | `flutter test --tags screenshots --run-skipped --update-goldens` → `test/screens/goldens/*.png` (fake API, real fonts) |
| Every page against the last release, light and dark, English and Bangla (before each release) | `GOLDEN_STORE=… GOLDEN_TOKEN=… tool/golden_check.sh v3.2.0` (needs the local server) |
| Layout safety net (runs with `flutter test`) | `flutter test test/screens/layout_test.dart` — every main screen at 1.0–2.0× text and 320–412 dp wide, en and bn; fails on any overflow |
| App icons | `python tool/make_icons.py .` (needs Pillow and numpy) |
| Integration tests | `flutter test integration_test` |
| Android release | `flutter build appbundle --dart-define-from-file=env/prod.json --obfuscate --split-debug-info=build/symbols` |
| iOS release | `flutter build ipa --dart-define-from-file=env/prod.json --obfuscate --split-debug-info=build/symbols` |

## Environment (`env/*.json`, passed with `--dart-define-from-file`)

| Key | Example | Meaning |
| --- | --- | --- |
| `APP_ENV` | `dev` / `staging` / `prod` | Switches logging, banners and Sentry environment |
| `API_BASE_URL` | `https://mystore.stackprovider.com/api/mobile/v1` (prod, also the built-in default) | Mobile API root |
| `GOOGLE_SERVER_CLIENT_ID` | `xxxx.apps.googleusercontent.com` | The **web** OAuth client ID (ID-token audience the server verifies) |
| `SENTRY_DSN` | *(empty in dev)* | Crash reporting |
| `VISUAL_MODEL_MANIFEST_URL` | *(empty)* | HTTPS manifest for the optional on-device visual-search model. Empty turns the on-device path off: photo search keeps using the server ([docs/VISUAL_SEARCH.md](docs/VISUAL_SEARCH.md)) |
| `VISUAL_MODEL_HOSTS` | *(empty)* | Extra hosts the model download may come from, comma separated. The manifest's own host always counts |

`env/*.json` is git-ignored except `env/example.json`. Never commit real keys.

## Release builds

Create `android/key.properties` (git-ignored) next to your upload keystore:

```properties
storeFile=../upload-keystore.jks
storePassword=…
keyAlias=upload
keyPassword=…
```

Without it, release builds are signed with the debug key so `flutter run --release`
still works locally.

### Publishing an update (GitHub Releases + in-app updater)

The app updates itself without Google Play: it asks the API for the latest
GitHub release, downloads the APK for the phone's CPU, checks it (SHA-256,
package name, signing key) and opens Android's installer. Server side and
details: `docs/mobile-api/RELEASES.md` in the web repo.

The installer is started in a task of its own (`FLAG_ACTIVITY_NEW_TASK` in
`AppUpdater.kt`). Started inside the app's own task, it sat on top of the
activity the update kills, and on Android 13/14 "App installed → Open" then
did nothing. The fix lives in the app that *launches* the installer, so it
takes effect from the update after the one that ships it: updating from 2.13.0
or earlier still shows the dead Open button once (tap Done, then the app icon).

Releases are published to a **separate public repo**,
[`StackProviders/my-store-releases`](https://github.com/StackProviders/my-store-releases),
which holds only the downloadable builds. This repo, with the source, stays
private. That keeps release hosting off this repo's metered Actions storage and
gives users a page they can open. The app never talks to GitHub itself, so the
repo it reads is one server-side setting (`mobileConfig.releases.repo`); change
both together or updates stop being found. Override the target with the
`RELEASES_REPO` repository variable, or `-ReleasesRepo` locally.

Every release is one of two kinds, picked with `update_type`:

| Kind | What shops see | When |
| --- | --- | --- |
| **normal** | A green banner across the tabs: "My Store 2.15.0 is ready", **Update** and ✕. ✕ puts it off for 24 hours (for that version only; a newer one shows at once). The app keeps working either way. | Minor and patch releases (`2.15.0`, `2.14.1`) |
| **important** | Everyone on an older version is stopped at the update screen: what's new, size, and one **Download and install** button. No "Later". | Breaking changes, a bad bug to get out of shops, every new major version (`3.0.0`) |

`auto` (the default) picks **important** for a new major version and
**normal** otherwise. An important release sets `minSupportedVersion` to its
own version, and the API answers anything older with `426 UPGRADE_REQUIRED`,
so it reaches every installed copy, including ones from before the banner
existed. A normal release keeps the previous release's minimum.
`min_supported_version` overrides both.

1. Bump `version:` in `pubspec.yaml` (e.g. `1.0.2+3`), commit, merge to `main`.
2. Push a version tag for that commit: `v` and the pubspec version without the
   build number. That starts **Release Android**, which builds, publishes, and
   adds the Windows installer:

   ```powershell
   git fetch origin
   git tag -a v1.0.2 origin/main -m "- What changed"
   git push origin v1.0.2
   ```

   The tag's message becomes the release notes. A plain `git tag v1.0.2 origin/main`
   (no `-a`/`-m`) uses the commit subjects since the last release instead.
   `update_type` is `auto`. The run fails in its first seconds if the tag doesn't
   match `pubspec.yaml` or isn't on `main`; delete it
   (`git push origin :refs/tags/v1.0.2`, `git tag -d v1.0.2`), fix, tag again.

   Or start it by hand (**Actions → Release Android → Run workflow** on `main`,
   or `gh workflow run release.yml -f notes="- What changed" -f update_type=important`)
   to pick `update_type` or `min_supported_version`, or tick `dry_run` to build
   and verify without publishing (the APKs are kept as a run artifact). The
   workflow tags the commit itself once the release is live.

   Or locally (needs a working `flutter` on the PC):

   ```powershell
   ./tool/release.ps1 -Notes "- What changed"
   ```

   Add `-UpdateType important` (or `normal`) to choose the kind,
   `-MinSupportedVersion 1.0.2` to set the minimum yourself, or `-DryRun` to
   build and verify without publishing. The script pushes the version tag once
   the release is live. That push starts Release Android, which sees the
   version is already released and stops in its first minute (a failed run,
   nothing built or published).

If a run stops after **Upload to a draft release** (Release Android #37 did:
billing kept `publish` from starting), **Re-run failed jobs** on that run
publishes the draft already uploaded, without building again.

Both refuse to publish an APK not signed with the upload key or whose
`versionCode` isn't the pubspec build number. The workflow needs these
repository secrets once (set them from the PC that holds the keystore):

```powershell
$repo = 'StackProviders/store-management-app'
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:USERPROFILE\keystores\my-store-upload.jks")) | gh secret set ANDROID_KEYSTORE_BASE64 --repo $repo
$kp = ConvertFrom-StringData (Get-Content android\key.properties -Raw)
$kp.storePassword | gh secret set ANDROID_STORE_PASSWORD --repo $repo
$kp.keyPassword | gh secret set ANDROID_KEY_PASSWORD --repo $repo
$kp.keyAlias | gh secret set ANDROID_KEY_ALIAS --repo $repo
Get-Content env\prod.json -Raw | gh secret set ENV_PROD_JSON --repo $repo
```

One more secret, `RELEASES_REPO_TOKEN`: the workflow publishes to another repo,
and the built-in `GITHUB_TOKEN` only reaches this one. Create a fine-grained
personal access token scoped to `StackProviders/my-store-releases` with
**Contents: Read and write**, then:

```powershell
gh secret set RELEASES_REPO_TOKEN --repo 'StackProviders/store-management-app'
```

The release fails in its first seconds with a clear message if it is missing.

Each release has per-ABI APKs (what the updater downloads), a universal APK
(send this one for a first install), and the obfuscation symbols zip.
`force-version-code-ignoring-abi=true` in `android/gradle.properties` keeps
every APK's `versionCode` equal to the pubspec build number.

### Google Sign-In on Android

`GOOGLE_SERVER_CLIENT_ID` is the **web** client, but Google only issues tokens
to an app it knows. The same Google Cloud project needs an OAuth client of type
**Android** for package `com.stackprovider.store_management_app` and each
signing key's SHA-1:

| Build | SHA-1 | Android OAuth client |
| --- | --- | --- |
| Release (upload key, also what GitHub Releases ship) | `F9:53:0E:11:47:EA:77:94:E6:C5:89:43:74:F9:8F:87:12:B3:4F:32` | `959617281729-23kutidmkthf77br4pt01dsca8hg2c8g` |
| Debug (`~/.android/debug.keystore`, this machine) | `3E:32:49:E6:65:D3:8E:13:5E:32:05:FF:54:90:C3:DF:6D:B9:E5:1D` | not registered (debug builds can't use Google sign-in) |

The project is **Shop-Management-System**: every client ID in it starts with
`959617281729-`, the web client's prefix. A client in another project doesn't
count. The Android client ID is never put in the app; Google matches it by
package name + SHA-1, and the app keeps sending the web client ID.

Without that client, Android reports the sign-in as *cancelled* ("[16] Account
reauth failed"). The app now shows "Google sign-in isn't set up for this
version of the app yet" instead of doing nothing.

"[28444] Developer console is not set up correctly" means the app was built
with the wrong `GOOGLE_SERVER_CLIENT_ID` (1.0.3 and 1.1.0 shipped with the
Android client's ID). It must be the web client
`959617281729-qle3i4o02mea6kdu6ps0u9imqvvdhu1q.apps.googleusercontent.com`;
`tool/release.ps1` and the release workflow refuse to build with anything else.

## Translations

Every string the user sees lives in `lib/l10n/app_en.arb` with its Bangla twin in
`app_bn.arb` (a test fails if a key is missing). Widgets use `context.l10n.key`;
helpers without a `BuildContext` (status chips, payment methods) use `currentL10n`.
Numbers and dates switch to Bangla digits in বাংলা. Invoice PDFs stay in English
(they mirror the web invoice) but render Bangla names with Noto Sans Bengali.

## Project layout (summary)

```
lib/
  main.dart                 bootstrap: env, date symbols, session, ProviderScope
  app/                      MaterialApp.router, theme, router (+ redirect), shell (bottom nav / rail + FAB)
  core/                     api client, session + store context, app gate (/config), catalog cache,
                            app prefs, PDFs, utils (money, dates, versions), widgets (design system)
  features/<feature>/       screens and their providers, one file per feature area
  l10n/                     app_en.arb, app_bn.arb and the generated AppLocalizations
tool/make_icons.py          app icon generator
tool/make_memo_goods.py     the memo's product pictures, for this app and the server
tool/make_visual_model_manifest.py
                          builds the visual-search model manifest from the artifact you host
```

Full details are in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) (see "As built" for where the
code differs from the original plan).

## Contributing rules (short)

- Any new screen must exist in `docs/FEATURES.md` and use only endpoints in the API contract. If the endpoint is missing, add it to the server first.
- Money is an `int` in BDT major units, so money arithmetic never uses `double`.
- Check permissions with `can(resource, action)` from the store context, never by comparing role names.
- No `print`. Use the logger, and never log tokens, OTPs or full request bodies.
- Every POST create sends an `Idempotency-Key` (the API client does this automatically).
