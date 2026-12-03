// New purchase with serial tracking on and off, in the dark theme, for review.
// Render with
//   flutter test --tags screenshots --run-skipped --update-goldens test/screens/purchase_scan_gate_shots_test.dart
@Tags(['screenshots'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';

import 'fixtures.dart';
import 'harness.dart';

StoreContext _store({required bool serials}) {
  final base = demoStore();
  return StoreContext(
    id: base.id,
    name: base.name,
    role: base.role,
    memberId: base.memberId,
    permissions: base.permissions,
    viewPurchasePrice: base.viewPurchasePrice,
    manageAllSales: base.manageAllSales,
    itemSettings: ItemSettings.fromJson({'serialNoTracking': serials}),
  );
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    demoCategories = categories();
  });
  tearDown(() => demoCatalogItems = const []);

  for (final serials in [true, false]) {
    final side = serials ? 'on' : 'off';
    testWidgets('new purchase, tracking $side', (tester) async {
      // Off: a shop with no item codes either, so nothing to scan.
      demoCatalogItems = [
        for (final item in items()) serials ? item : ({...item}..remove('itemCode')),
      ];
      await shoot(
        tester,
        'serial_${side}_purchase',
        const PurchaseFormScreen(),
        dark: true,
        overrides: [...await baseOverrides(routes(), store: _store(serials: serials)), catalogProvider.overrideWith(FakeCatalog.new)],
      );
    });
  }
}
