import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preference prefixes holding store data (never UI preferences like theme).
const _dataPrefixes = ['cache.', 'draft.'];

/// Removes everything this device cached about the signed-in user's stores:
/// store contexts, form drafts, catalog files and downloaded images.
/// Called whenever a session ends (sign-out, revoked device, reused token);
/// docs/mobile-api/AUTH.md §5.
/// Removes what this device holds about one store: its cached context, the
/// drafts started in it, its catalog file and its photo-search vectors.
///
/// Used when a platform admin leaves a store they were given access to
/// (API_CONTRACT 16.1): the shop's products, prices and customers were never
/// theirs to keep on their phone. Signing out still wipes everything
/// ([wipeLocalData]); this is the narrow version for one store.
Future<void> wipeStoreData(SharedPreferences prefs, String storeId) async {
  if (storeId.isEmpty) return;
  for (final key in prefs.getKeys().where((k) => _dataPrefixes.any(k.startsWith) && k.contains(storeId)).toList()) {
    await prefs.remove(key);
  }
  // The browser build keeps the catalog in memory and has no photo-search
  // vectors, so there are no files to remove.
  if (kIsWeb) return;
  try {
    final dir = await getApplicationSupportDirectory();
    final catalog = File('${dir.path}${Platform.pathSeparator}catalog_$storeId.json');
    if (catalog.existsSync()) await catalog.delete();
    final vectors = Directory('${dir.path}${Platform.pathSeparator}visual_search${Platform.pathSeparator}$storeId');
    if (vectors.existsSync()) await vectors.delete(recursive: true);
  } catch (_) {
    // A missing directory, or a platform without one: nothing to remove.
  }
}

Future<void> wipeLocalData(SharedPreferences prefs) async {
  for (final key in prefs.getKeys().where((k) => _dataPrefixes.any(k.startsWith)).toList()) {
    await prefs.remove(key);
  }
  // No catalog files in the browser build (see [wipeStoreData]).
  if (!kIsWeb) {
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
  }
  try {
    await DefaultCacheManager().emptyCache();
  } catch (_) {}
}
