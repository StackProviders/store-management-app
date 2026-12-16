// Expenses, the report's account and Home's month card (NEXT_TASKS ৪৯), for
// review. Render with
//   flutter test --tags screenshots --run-skipped --update-goldens test/screens/expense_shots_test.dart
@Tags(['screenshots'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/features/auth/app_lock.dart';

import 'expense_fixtures.dart';
import 'fixtures.dart';
import 'harness.dart';

Future<List<Object>> _overrides({bool owner = true}) async {
  final all = expenseRoutes();
  final report = all['/reports/sales'];
  return [
    ...await baseOverrides({
      ...all,
      '/reports/sales': (options) {
        final body = report?.call(options);
        final data = body is Map ? body['data'] as Map : const <String, Object?>{};
        return {
          'data': {...data, 'statement': profitStatement()},
        };
      },
    }, store: demoStore(owner: owner)),
    catalogProvider.overrideWith(FakeCatalog.new),
    appLockProvider.overrideWith(FakeUnlocked.new),
  ];
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await initializeDateFormatting();
  });

  const bn = Locale('bn');
  for (final (name, location) in [
    ('expense_form', '/expenses/new'),
    ('expenses', '/expenses'),
    ('report_account', '/reports'),
    ('home_month', '/home'),
  ]) {
    testWidgets(name, (tester) async {
      await shootApp(tester, '${name}_bn', location: location, overrides: await _overrides(), locale: bn);
    });
  }

  testWidgets('expense_form picked', (tester) async {
    await shootApp(tester, 'expense_form_personal_bn', location: '/expenses/new', overrides: await _overrides(), locale: bn, interact: (t) async {
      await t.enterText(find.byType(TextField).first, '250');
      await t.tap(find.text('নিজের খরচ'));
      await t.pumpAndSettle();
      await t.tap(find.text('পড়াশোনা'));
    });
  });

  testWidgets('expense_form more', (tester) async {
    await shootApp(tester, 'expense_form_more_bn', location: '/expenses/new', overrides: await _overrides(), locale: bn, interact: (t) async {
      await t.tap(find.text('আরও'));
    });
  });

  testWidgets('dark', (tester) async {
    await shootApp(tester, 'expenses_dark_en', location: '/expenses', overrides: await _overrides(), dark: true);
  });

  testWidgets('a seller', (tester) async {
    await shootApp(tester, 'expense_form_dark_en', location: '/expenses/new', overrides: await _overrides(owner: false), dark: true);
  });

  testWidgets('desktop', (tester) async {
    await shootApp(tester, 'expenses_desktop_bn', location: '/expenses', overrides: await _overrides(), locale: bn, size: desktopSize);
    await shootApp(tester, 'expense_form_desktop_bn', location: '/expenses/new', overrides: await _overrides(), locale: bn, size: desktopSize);
  });

  // Keeps the fixtures import honest for the report's own body.
  test('the report fixture is there', () => expect(routes().keys, isNotEmpty));
}
