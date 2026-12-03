// Warranty on and off, in the dark theme, for review: More's Tools and team,
// a sale with its menu open, and a warranty page reached with warranty off.
// Render with
//   flutter test --tags screenshots --run-skipped --update-goldens test/screens/warranty_switch_shots_test.dart
@Tags(['screenshots'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';

import 'fixtures.dart';
import 'harness.dart';

StoreContext _store({required bool warranty}) {
  final base = demoStore();
  return StoreContext(
    id: base.id,
    name: base.name,
    role: base.role,
    memberId: base.memberId,
    permissions: base.permissions,
    viewPurchasePrice: base.viewPurchasePrice,
    manageAllSales: base.manageAllSales,
    itemSettings: ItemSettings.fromJson({
      'warranty': {'enabled': warranty},
    }),
  );
}

Future<List<Object>> _overrides({required bool warranty}) async => [
      ...await baseOverrides(
        {
          ...routes(),
          '/sales/sa3': (_) => {
                'data': {
                  ...(saleDetail()['data']! as Map),
                  'claims': [
                    {
                      'id': 'c1',
                      'claimNumber': 'WC-1001',
                      'status': 'open',
                      'saleItemId': 'l1',
                      'itemName': 'Redmi Note 13 (8/256)',
                      'serialNo': '864213057712349',
                      'createdAt': DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
                    },
                  ],
                },
              },
        },
        store: _store(warranty: warranty),
      ),
      catalogProvider.overrideWith(FakeCatalog.new),
    ];

void main() {
  setUpAll(() async {
    await loadAppFonts();
    demoCategories = categories();
  });

  for (final warranty in [true, false]) {
    final side = warranty ? 'on' : 'off';

    testWidgets('More, warranty $side', (tester) async {
      await shootApp(
        tester,
        'warranty_${side}_more',
        location: '/more',
        dark: true,
        overrides: await _overrides(warranty: warranty),
      );
    });

    testWidgets('a sale and its menu, warranty $side', (tester) async {
      await shootApp(
        tester,
        'warranty_${side}_sale',
        location: '/sales/sa3',
        dark: true,
        overrides: await _overrides(warranty: warranty),
        interact: (tester) async {
          await tester.tap(find.byType(PopupMenuButton<String>).first);
          await tester.pumpAndSettle();
        },
      );
    });
  }

  testWidgets('a warranty page with warranty off', (tester) async {
    await shootApp(
      tester,
      'warranty_off_page',
      location: '/warranty/claims',
      dark: true,
      overrides: await _overrides(warranty: false),
    );
  });
}
