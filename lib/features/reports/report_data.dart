import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/utils/json.dart';

/// The resources whose changes make a report stale.
const _reportResources = ['sales', 'returns', 'items', 'parties', 'payments', 'purchases', 'expenses'];

/// One sales report, keyed by the exact query that asks for it.
///
/// Shared by the report screen and the detailed breakdown, keyed the same way
/// on purpose: the breakdown opens on the report already in hand rather than
/// asking the server for the same figures a second time, and because the key
/// is the query, the two can never disagree about which days they are showing.
/// Opened cold on a deep link it simply fetches, as the report screen does.
final reportProvider = FutureProvider.autoDispose.family<Json, String>((ref, query) {
  ref.watch(changesProvider.select((c) => _reportResources.fold<int>(0, (sum, r) => sum + (c[r] ?? 0))));
  return ref.read(apiClientProvider).getJson('/reports/sales', query: Uri.splitQueryString(query));
});
