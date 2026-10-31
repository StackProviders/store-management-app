import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/system_ui.dart';
import 'core/auth/device_profile.dart';
import 'core/auth/token_store.dart';
import 'core/network/api_exception.dart';
import 'core/providers.dart';

/// Loads the session, preferences and device profile before the first frame,
/// so a signed-in user lands on Home with no login flash.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    developer.log('Flutter error', error: details.exception, stackTrace: details.stack, name: 'app');
  };
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    developer.log('Uncaught error', error: error, stackTrace: stack, name: 'app');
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
