import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'barcode.dart';
import 'catalog.dart';
import 'models/models.dart';
import 'network/api_client.dart';
import 'network/api_exception.dart';
import 'providers.dart';
import 'utils/json.dart';

/// Whether the item searches offer the camera scan button: New sale, the item
/// picker (New purchase, the desktop till), the return exchange, the Items,
/// Sales and Purchases lists and Search.
///
/// A scan finds an item by its item code or by a serial number
/// ([resolveScannedCode]). A store that tracks no serial numbers and has no
/// item with a code has nothing a scan could find, so the button is left out;
/// it comes back as soon as either changes, without a restart. A reader that
/// types into the search box works either way, and Price checker, Warranty
/// checker and the return lookup keep their scanners.
final itemScanProvider = Provider<bool>((ref) {
  if (ref.watch(serialTrackingProvider)) return true;
  return ref.watch(catalogProvider.select((catalog) => catalog.hasItemCodes));
});

/// What a scanned code refers to: an item by its item code, or an item
/// through one of its serial numbers.
class ScanMatch {
  const ScanMatch(this.item, {this.serial, this.sold = false, this.variantId});

  final Item item;

  /// The serial number as stored on the server, when the code was a serial.
  final String? serial;

  /// Whether that serial has already been sold.
  final bool sold;

  /// The combination the scanned unit is, for an item counted by option, from
  /// its serial number or from that size's own barcode: the till fills the line in with it instead of asking
  /// (docs/VARIANT_STOCK_PLAN.md).
  final String? variantId;
}

/// Resolves a scanned (or typed) code the same way on every screen: an item
/// code from the on-device catalog first (instant, offline), else a serial
/// number on the server. Almost every product here is serial-tracked and few
/// have an item code, so a scan is usually a serial — screens that only
/// checked item codes never matched.
///
/// Returns null when nothing matches; other failures (network, permission)
/// throw [ApiException].
Future<ScanMatch?> resolveScannedCode(WidgetRef ref, String code) => lookUpScannedCode(
      code,
      catalog: () => ref.read(catalogProvider),
      api: ref.read(apiClientProvider),
      syncCatalog: () => ref.read(catalogProvider.notifier).sync(),
    );

/// [resolveScannedCode] with its dependencies passed in.
Future<ScanMatch?> lookUpScannedCode(
  String code, {
  required CatalogState Function() catalog,
  required ApiClient api,
  required Future<void> Function() syncCatalog,
}) async {
  final value = normalizeScannedCode(code);
  if (value.isEmpty) return null;

  if (catalog().matchCode(value) case (final item, final variant)?) return ScanMatch(item, variantId: variant?.id);

  final Json serial;
  try {
    serial = await api.getJson('/serials/lookup', query: {'serialNo': value});
  } on ApiException catch (error) {
    if (error.isNotFound) return null;
    rethrow;
  }

  final itemId = serial.str('itemId');
  var item = catalog().byId(itemId);
  if (item == null) {
    // Received after the last catalog sync (e.g. just purchased): sync once.
    await syncCatalog();
    item = catalog().byId(itemId);
  }
  if (item == null) return null;
  return ScanMatch(
    item,
    serial: serial.strOrNull('serialNo') ?? value,
    sold: serial.boolean('isSold'),
    variantId: serial.strOrNull('variantId'),
  );
}
