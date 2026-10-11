import 'dart:io';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preference prefixes holding store data (never UI preferences like theme).
const _dataPrefixes = ['cache.', 'draft.'];

/// Removes everything this device cached about the signed-in user's stores:
/// store contexts, form drafts, catalog files and downloaded images.
/// Called whenever a session ends (sign-out, revoked device, reused token);
/// docs/mobile-api/AUTH.md §5.
Future<void> wipeLocalData(SharedPreferences prefs) async {
  for (final key in prefs.getKeys().where((k) => _dataPrefixes.any(k.startsWith)).toList()) {
    await prefs.remove(key);
  }
  try {
    final dir = await getApplicationSupportDirectory();
    await for (final entity in dir.list()) {
      if (entity is File && entity.uri.pathSegments.last.startsWith('catalog_')) await entity.delete();
    }
  } catch (_) {}
  try {
    await DefaultCacheManager().emptyCache();
  } catch (_) {}
}
