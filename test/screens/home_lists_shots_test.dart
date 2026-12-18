// Home's lists of who owes, what ran out and what runs low (NEXT_TASKS ৫৬),
// for review. Render with
//   flutter test --tags screenshots --run-skipped --update-goldens test/screens/home_lists_shots_test.dart
@Tags(['screenshots'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/features/auth/app_lock.dart';

import 'fixtures.dart';
import 'harness.dart';

Future<List<Object>> _overrides() async => [
      ...await baseOverrides(routes(), store: demoStore()),
      catalogProvider.overrideWith(FakeCatalog.new),
      appLockProvider.overrideWith(FakeUnlocked.new),
    ];

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await initializeDateFormatting();
  });
  setUp(() => demoCatalogItems = [
        ...items(),
        {'id': 'i9', 'name': 'Nokia 105', 'type': 'product', 'salePrice': 1900, 'currentStock': 0, 'minStockAlert': 0, 'stockManagement': true},
        {'id': 'i10', 'name': 'Walton fan 16"', 'type': 'product', 'salePrice': 4200, 'currentStock': 1, 'minStockAlert': 3, 'stockManagement': true},
      ]);
  tearDown(() => demoCatalogItems = const []);

  const bn = Locale('bn');
  testWidgets('phone, the whole page', (tester) async {
    await shootApp(tester, 'home_lists_phone_bn', location: '/home', overrides: await _overrides(), locale: bn, size: const Size(412, 2300));
  });

  testWidgets('desktop', (tester) async {
    await shootApp(tester, 'home_lists_desktop_bn', location: '/home', overrides: await _overrides(), locale: bn, size: const Size(1440, 1180));
    await shootApp(tester, 'home_lists_desktop_dark_bn', location: '/home', overrides: await _overrides(), locale: bn, size: const Size(1440, 1180), dark: true);
  });
}
