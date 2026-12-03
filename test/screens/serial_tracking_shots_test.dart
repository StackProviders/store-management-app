// Screenshots of both sides of the serial-tracking switch: New sale's search
// row and Home's quick actions with tracking on and off, in the dark theme the
// shop runs the app in, plus the create sheet with tracking off. Review images
// only (goldens/ is not tracked); render with
//   flutter test --tags screenshots --run-skipped --update-goldens test/screens/serial_tracking_shots_test.dart
@Tags(['screenshots'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/shell.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';

import 'fixtures.dart';
import 'harness.dart';

StoreContext _store({required bool serials, bool owner = true}) {
  final base = demoStore(owner: owner);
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

/// The demo catalog with no item codes: a shop that uses no barcodes.
List<Map<String, Object?>> _itemsWithoutCodes() => [
      for (final item in items()) {...item}..remove('itemCode'),
    ];

class _CreateButton extends ConsumerWidget {
  const _CreateButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(storeProvider);
    return Scaffold(body: Center(child: FilledButton(onPressed: () => showQuickCreate(context, ref), child: const Text('open create'))));
  }
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    demoCategories = categories();
  });
  setUp(() => demoCatalogItems = items());
  tearDown(() => demoCatalogItems = const []);

  for (final serials in [true, false]) {
    final side = serials ? 'on' : 'off';

    testWidgets('new sale, tracking $side', (tester) async {
      // Off: a shop with no item codes either, so nothing to scan.
      if (!serials) demoCatalogItems = _itemsWithoutCodes();
      await shoot(
        tester,
        'serial_${side}_pos',
        const PosScreen(),
        dark: true,
        overrides: [...await baseOverrides(routes(), store: _store(serials: serials)), catalogProvider.overrideWith(FakeCatalog.new)],
      );
    });

    testWidgets('home quick actions, tracking $side', (tester) async {
      await shoot(
        tester,
        'serial_${side}_home',
        const HomeScreen(),
        dark: true,
        size: const Size(412, 1300),
        overrides: await baseOverrides(routes(), store: _store(serials: serials)),
      );
    });

    testWidgets('create sheet, tracking $side', (tester) async {
      await shoot(
        tester,
        'serial_${side}_create',
        const _CreateButton(),
        dark: true,
        overrides: await baseOverrides(routes(), store: _store(serials: serials)),
        interact: (tester) async {
          await tester.tap(find.text('open create'));
          await settleApp(tester);
        },
      );
    });
  }

  testWidgets('new sale, tracking off but items have barcodes', (tester) async {
    await shoot(
      tester,
      'serial_off_barcodes_pos',
      const PosScreen(),
      dark: true,
      overrides: [...await baseOverrides(routes(), store: _store(serials: false)), catalogProvider.overrideWith(FakeCatalog.new)],
    );
  });

  testWidgets('home quick actions, tracking off, Bangla', (tester) async {
    await shoot(
      tester,
      'serial_off_home_bn',
      const HomeScreen(),
      dark: true,
      locale: const Locale('bn'),
      size: const Size(360, 1300),
      overrides: await baseOverrides(routes(), store: _store(serials: false)),
    );
  });
}
