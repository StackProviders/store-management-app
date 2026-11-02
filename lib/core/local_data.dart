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
      final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (entity is File && name.startsWith('catalog_')) await entity.delete();
      // Visual-search vectors describe this user's products, so they go with
      // the rest of the store data. The downloaded AI model (`ai_models/`)
      // stays: it belongs to the device, cost the shop its mobile data, and
      // holds nothing about anybody (docs/VISUAL_SEARCH.md §3.2).
      if (entity is Directory && name == 'visual_search') await entity.delete(recursive: true);
    }
  } catch (_) {}
  try {
    await DefaultCacheManager().emptyCache();
  } catch (_) {}
}
