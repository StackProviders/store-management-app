import 'dart:async';
import 'dart:developer' as developer;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/system_ui.dart';
import 'core/app_platform.dart';
import 'core/auth/device_profile.dart';
import 'core/auth/token_store.dart';
import 'core/network/api_exception.dart';
import 'core/providers.dart';

/// Loads the session, preferences and device profile before the first frame,
/// so a signed-in user lands on Home with no login flash.
/// Crash reports go to Firebase Crashlytics once Firebase has started (with push,
/// after the first frame), on the phones it supports (plan step 7, ঢ১২).
// shortcut: Dart symbols are not uploaded, so a release trace stays obfuscated until run through `flutter symbolize` with that release's symbols; wire the upload if that gets tedious.
bool get _crashReports => AppPlatform.isMobile && Firebase.apps.isNotEmpty;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    developer.log('Flutter error', error: details.exception, stackTrace: details.stack, name: 'app');
    if (_crashReports) FirebaseCrashlytics.instance.recordFlutterFatalError(details);
  };
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    developer.log('Uncaught error', error: error, stackTrace: stack, name: 'app');
    if (_crashReports) unawaited(FirebaseCrashlytics.instance.recordError(error, stack, fatal: true));
    return true;
  };

  await SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown, DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await configureSystemChrome();

  final tokens = TokenStore();
  final results = await Future.wait<Object>([
    SharedPreferences.getInstance(),
    tokens.load().then((_) => tokens),
    DeviceProfile.load(),
    // Month names and digits for English and বাংলা date formats.
    initializeDateFormatting().then((_) => true),
  ]);

  runApp(
    ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(results[0] as SharedPreferences),
        tokenStoreProvider.overrideWithValue(results[1] as TokenStore),
        deviceProfileProvider.overrideWithValue(results[2] as DeviceProfile),
      ],
      // Retry transient network failures a couple of times; never retry 4xx.
      retry: (count, error) {
        final apiError = ApiException.from(error);
        if (!apiError.isNetwork || count >= 2) return null;
        return Duration(milliseconds: 600 * (count + 1));
      },
      child: const StoreManagementApp(),
    ),
  );
}
