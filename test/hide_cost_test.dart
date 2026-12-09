// Plan step 4ঙ: the owner can hide cost prices on one device. With the
// switch on, that phone shows no cost, profit or stock value anywhere but
// the purchase screens; a price below cost still gets a warning, without
// the figures; the reports say why their profit is missing; and turning it
// off asks for the app lock, so nobody at the counter can.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/app_prefs.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/features/account/account_screens.dart';
import 'package:store_management_app/features/auth/app_lock.dart';
import 'package:store_management_app/features/reports/reports_screen.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/features/sales/sales_list_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _hidden = {'pref.hideCost': true};

/// An app lock that is on, opened by the PIN 1234.
class _Locked extends AppLockController {
  @override
  AppLockState build() => const AppLockState(enabled: true, hasPin: true, locked: false, timeoutMinutes: 5);

  @override
  Future<bool> unlockWithPin(String pin) async => pin == '1234';
}

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  String role = 'owner',
  Map<String, Object> prefs = const {},
  List<Object> extra = const [],
  Size size = const Size(412, 1800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides(routes(), prefs: prefs, store: demoStore(role: role));
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => screen),
    GoRoute(path: '/:a', builder: (_, state) => Scaffold(body: Text('opened ${state.uri}'))),
    GoRoute(path: '/:a/:b', builder: (_, state) => Scaffold(body: Text('opened ${state.uri}'))),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new), ...extra].cast(),
      child: MaterialApp.router(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
      ),
    ),
  );
  await settleApp(tester);
}

ProviderContainer _container(WidgetTester tester, Type screen) => ProviderScope.containerOf(tester.element(find.byType(screen)));

void main() {
  group('who sees cost', () {
    Future<ProviderContainer> make({required String role, bool hidden = false}) async {
      SharedPreferences.setMockInitialValues(hidden ? _hidden : {});
      final preferences = await SharedPreferences.getInstance();
      final container = ProviderContainer(overrides: [
        preferencesProvider.overrideWithValue(preferences),
        storeContextProvider.overrideWith(() => FakeStoreContext(demoStore(role: role))),
      ]);
      addTearDown(container.dispose);
      await container.read(storeContextProvider.future);
      return container;
    }

    test('an owner sees it until this device hides it', () async {
      final container = await make(role: 'owner');
      expect(container.read(showCostProvider), isTrue);
      expect(container.read(costHiddenProvider), isFalse);

      await container.read(appPrefsProvider.notifier).setHideCost(true);
      expect(container.read(showCostProvider), isFalse);
      expect(container.read(costHiddenProvider), isTrue);
      // Kept on the phone, for whoever signs in next.
      expect(container.read(preferencesProvider).getBool('pref.hideCost'), isTrue);
    });

    test('the switch is per device: it starts hidden where it was hidden', () async {
      final container = await make(role: 'manager', hidden: true);
      expect(container.read(showCostProvider), isFalse);
      expect(container.read(costHiddenProvider), isTrue);
    });

    test('a seller never sees cost, so there is nothing to hide', () async {
      final container = await make(role: 'seller', hidden: true);
      expect(container.read(showCostProvider), isFalse);
      expect(container.read(costHiddenProvider), isFalse);
    });
  });

  group('App settings', () {
    testWidgets('an owner hides cost with one tap', (tester) async {
      await _pump(tester, const AppSettingsScreen(), extra: [appLockProvider.overrideWith(FakeUnlocked.new)]);
      expect(find.text('Hide cost prices'), findsOneWidget);
      expect(find.text('On this device, no cost price, profit or stock value shows, except on purchase screens'), findsOneWidget);

      await tester.tap(find.text('Hide cost prices'));
      await settleApp(tester);
      expect(_container(tester, AppSettingsScreen).read(appPrefsProvider).hideCost, isTrue);
    });

    testWidgets('with no app lock, showing it again needs nothing', (tester) async {
      await _pump(tester, const AppSettingsScreen(), prefs: _hidden, extra: [appLockProvider.overrideWith(FakeUnlocked.new)]);
      await tester.tap(find.text('Hide cost prices'));
      await settleApp(tester);
      expect(find.text('Show cost prices again'), findsNothing);
      expect(_container(tester, AppSettingsScreen).read(appPrefsProvider).hideCost, isFalse);
    });

    testWidgets('with the app lock on, showing it again asks for the PIN', (tester) async {
      await _pump(tester, const AppSettingsScreen(), prefs: _hidden, extra: [appLockProvider.overrideWith(_Locked.new)]);
      await tester.tap(find.text('Hide cost prices'));
      await settleApp(tester);
      expect(find.text('Show cost prices again'), findsOneWidget);

      final pin = find.descendant(of: find.byType(BottomSheet), matching: find.byType(EditableText));
      await tester.enterText(pin, '1111');
      await tester.tap(find.widgetWithText(FilledButton, 'Show'));
      await settleApp(tester);
      expect(find.text('Wrong PIN'), findsOneWidget);
      expect(_container(tester, AppSettingsScreen).read(appPrefsProvider).hideCost, isTrue);
      // Ready for the next try without another tap.
      expect(tester.widget<EditableText>(pin).focusNode.hasFocus, isTrue);

      await tester.enterText(pin, '1234');
      await tester.tap(find.widgetWithText(FilledButton, 'Show'));
      await settleApp(tester);
      expect(find.text('Show cost prices again'), findsNothing);
      expect(_container(tester, AppSettingsScreen).read(appPrefsProvider).hideCost, isFalse);
    });

    testWidgets('closing the PIN sheet keeps cost hidden', (tester) async {
      await _pump(tester, const AppSettingsScreen(), prefs: _hidden, extra: [appLockProvider.overrideWith(_Locked.new)]);
      await tester.tap(find.text('Hide cost prices'));
      await settleApp(tester);
      await tester.tapAt(const Offset(200, 40));
      await settleApp(tester);
      expect(find.text('Show cost prices again'), findsNothing);
      expect(_container(tester, AppSettingsScreen).read(appPrefsProvider).hideCost, isTrue);
    });

    testWidgets('a seller has no such switch', (tester) async {
      await _pump(tester, const AppSettingsScreen(), role: 'seller', extra: [appLockProvider.overrideWith(FakeUnlocked.new)]);
      expect(find.text('Hide cost prices'), findsNothing);
    });
  });

  group('the till', () {
    Future<void> openLine(WidgetTester tester, {required bool hidden}) async {
      // As wide as the other till tests: the test font's square glyphs crowd
      // the cost card's profit line at phone width.
      await _pump(tester, const PosScreen(), prefs: {...posDraftPrefs(), if (hidden) ..._hidden}, size: const Size(800, 1800));
      await tester.tap(find.text('Samsung Galaxy A35'));
      await tester.pumpAndSettle();
    }

    // The saved cart sells the Samsung at 38,900; it cost 82% of that.
    Finder priceField() => find.byWidgetPredicate((w) => w is EditableText && w.controller.text.replaceAll(',', '') == '38900');

    testWidgets('shows no cost or profit while hidden', (tester) async {
      await openLine(tester, hidden: true);
      expect(find.text('Apply'), findsOneWidget, reason: 'the sheet opened');
      expect(find.text('Purchase price'), findsNothing);
      expect(find.text('Profit'), findsNothing);
      expect(find.text('This price is below what the item cost'), findsNothing);
    });

    testWidgets('still warns about a price below cost, without the figures', (tester) async {
      await openLine(tester, hidden: true);
      await tester.enterText(priceField(), '30000');
      await tester.pump();
      expect(find.text('This price is below what the item cost'), findsOneWidget);
      expect(find.text('Purchase price'), findsNothing);
      expect(find.textContaining('31,898'), findsNothing);
    });

    testWidgets('shows both again once it is not hidden', (tester) async {
      await openLine(tester, hidden: false);
      expect(find.text('Purchase price'), findsOneWidget);
      expect(find.text('Profit'), findsOneWidget);
    });
  });

  group('reports and sales', () {
    testWidgets('the report leaves profit out and says why', (tester) async {
      await _pump(tester, const ReportsScreen(), prefs: _hidden);
      expect(find.text('Cost prices are hidden on this device'), findsOneWidget);
      expect(find.text('Profit'), findsNothing);

      await _pump(tester, const ReportsScreen());
      expect(find.text('Cost prices are hidden on this device'), findsNothing);
      expect(find.text('Profit'), findsWidgets);
    });

    testWidgets('a sale row shows no margin while hidden', (tester) async {
      final sale = Sale.fromJson({
        'id': 'sa1',
        'invoiceNumber': 'INV-357504',
        'createdAt': DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String(),
        'partyName': 'Cash Sale',
        'total': 10000,
        'receivedAmount': 10000,
        'due': 0,
        'status': 'completed',
        'paymentStatus': 'paid',
        'itemCount': 1,
        'profit': 4000,
      });
      await _pump(tester, Scaffold(body: SaleTile(sale: sale)), prefs: _hidden);
      expect(find.textContaining('Profit'), findsNothing);

      await _pump(tester, Scaffold(body: SaleTile(sale: sale)));
      expect(find.textContaining('Profit ৳4,000'), findsOneWidget);
    });
  });
}
