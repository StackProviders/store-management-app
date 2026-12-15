// Warranty is a per-store switch (Store settings → Item settings → Enable
// warranty), off unless the store saved it on, as the server reads it.
//
// While it is off there is no way into warranty anywhere in the app: the
// three More tiles (and the desktop sidebar, which lists the same pages), the
// sale menu's Warranty claim, the warranty chip on sale and cart lines, the
// Sales list's checker button, an item's warranty and open claims, Home's
// warranty card, a customer's claims, a supplier's units out for warranty and
// the warranty notification kind. A warranty page reached anyway (a saved
// link, a notification) says warranty is off. A new sale carries no warranty.
//
// Nothing is deleted: everything comes back as soon as warranty is turned on,
// and either way the change shows without a restart.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/app_frame.dart';
import 'package:store_management_app/app/router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// What GET /stores/current answers about warranty, so a reload (after Save
/// settings, or a live update from another device) reads the latest.
var _serverWarranty = false;

Map<String, Object?> _itemSettings(bool warranty) => {
      'warranty': {'enabled': warranty},
    };

StoreContext _store({required bool warranty, String role = 'owner'}) {
  final base = demoStore(role: role);
  return StoreContext(
    id: base.id,
    name: base.name,
    role: base.role,
    memberId: base.memberId,
    permissions: base.permissions,
    viewPurchasePrice: base.viewPurchasePrice,
    manageAllSales: base.manageAllSales,
    itemSettings: ItemSettings.fromJson(_itemSettings(warranty)),
  );
}

Map<String, Object?> _contextJson() => {
      'store': {'id': 's1', 'name': 'Shakib Electronics'},
      'role': 'owner',
      'memberId': 'm1',
      'permissions': ownerPermissions(),
      'criteria': {'viewPurchasePrice': true, 'manageAllSales': true},
      'itemSettings': _itemSettings(_serverWarranty),
    };

final _claim = {
  'id': 'c1',
  'claimNumber': 'WC-1001',
  'status': 'open',
  'saleItemId': 'l1',
  'itemName': 'Redmi Note 13 (8/256)',
  'serialNo': '864213057712349',
  'supplierState': 'none',
  'customerName': 'Dhaka Gadget House',
  'createdAt': DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
};

/// The demo shop's server, with a sale, an item, a customer and a supplier
/// that all have warranty history.
Map<String, Object Function(RequestOptions)> _server() => {
      ...routes(),
      '/stores/current': (_) => {'data': _contextJson()},
      '/warranty/claims/summary': (_) => {
            'data': {'readyForHandover': 2, 'awaitingStock': 1, 'withSupplier': 0, 'overdue': 0},
          },
      '/warranty/claims': (_) => page([_claim]),
      '/warranty/stock/summary': (_) => {
            'data': {'pending': 1, 'sent': 0, 'overdue': 0, 'completed': 0},
          },
      '/warranty/stock': (_) => page(const []),
      '/sales/sa3': (_) => {
            'data': {...(saleDetail()['data']! as Map), 'claims': [_claim]},
          },
      '/items/i3': (_) {
        final item = (itemDetail()['data']! as Map).cast<String, Object?>();
        return {
          'data': {
            ...item,
            'customFields': {
              ...?(item['customFields'] as Map?)?.cast<String, Object?>(),
              'warranty': {'label': '1 Year', 'days': 365},
            },
            'openClaims': 1,
            'reservedStock': 1,
          },
        };
      },
      '/sales-returns': (_) => page(const []),
      '/parties/p9': (_) => {
            'data': {'id': 'p9', 'name': 'Smart Tech Distribution', 'type': 'supplier', 'contactInfo': {'phone': '01711-000111'}, 'balance': 0},
          },
      '/parties/p9/transactions': (_) => {'data': <Object>[]},
      '/purchase-returns/suppliers/p9': (_) => {
            'data': {
              'withSupplier': 1,
              'overdue': 0,
              'dueBack': 1,
              'recovered': 0,
              'recoveryRate': null,
              'units': [
                {
                  'itemName': 'Redmi Note 13 (8/256)',
                  'quantity': 1,
                  'claimId': 'c1',
                  'claimNumber': 'WC-1001',
                  'serialNo': '864213057712349',
                  'sentAt': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
                  'overdue': false,
                },
              ],
            },
          },
      '/notifications/preferences': (_) => {
            'data': {
              'preferences': {
                'push': true,
                'inapp': true,
                'kinds': <String, Object>{},
                'quietHours': {'enabled': false, 'start': '22:00', 'end': '07:00'},
                'timezone': 'Asia/Dhaka',
                'language': 'en',
              },
              'store': {'enabled': true, 'kinds': <String, Object>{}, 'customerSms': false},
              'kinds': NotificationPrefsView.defaultKinds,
              'capabilities': {'push': false, 'schedules': true},
            },
          },
    };

/// The whole app (the real router, and the sidebar on a desktop window) at
/// [location], for a store with warranty on or off.
Future<GoRouter> _pumpApp(
  WidgetTester tester, {
  required bool warranty,
  required String location,
  String role = 'owner',
  Map<String, Object> prefs = const {},
  Map<String, Object Function(RequestOptions)> extra = const {},
  Size size = const Size(412, 1400),
  Locale locale = const Locale('en'),
}) async {
  _serverWarranty = warranty;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  setMoneyLanguage(locale.languageCode);
  setDateLanguage(locale.languageCode);
  addTearDown(() {
    setMoneyLanguage('en');
    setDateLanguage('en');
  });
  final overrides = await baseOverrides({..._server(), ...extra}, store: _store(warranty: warranty, role: role), prefs: prefs);
  late GoRouter router;
  await tester.pumpWidget(ProviderScope(
    overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
    child: Consumer(builder: (context, ref, _) {
      router = ref.watch(routerProvider);
      return MaterialApp.router(
        theme: buildTheme(Brightness.light),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return AppFrame(child: child!);
        },
      );
    }),
  ));
  router.go(location);
  await settleApp(tester);
  return router;
}

/// Warranty saved on or off elsewhere: the store context reloads, as it does
/// after Save settings or a live update.
Future<void> _switchWarranty(WidgetTester tester, bool on) async {
  _serverWarranty = on;
  final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  // The fake server answers on the test's clock, so pump it through.
  unawaited(container.read(storeContextProvider.notifier).reload());
  await settleApp(tester);
}

/// Warranty's one entry in the menu.
const _warrantyPages = ['Warranty'];
const _off = 'Warranty is turned off';

void main() {
  tearDown(() => demoCatalogItems = const []);

  for (final warranty in [true, false]) {
    final side = warranty ? 'on' : 'off';
    final shown = warranty ? findsOneWidget : findsNothing;

    group('warranty $side', () {
      testWidgets('More lists the warranty pages only while it is on', (tester) async {
        await _pumpApp(tester, warranty: warranty, location: '/more');
        for (final label in _warrantyPages) {
          expect(find.text(label), shown, reason: label);
        }
        // The rest of Tools and team is there either way.
        expect(find.text('Price checker'), findsOneWidget);
        expect(find.text('Staff'), findsOneWidget);
      });

      testWidgets('the desktop sidebar follows too', (tester) async {
        // On a page in Tools and team, so the sidebar has that group open.
        await _pumpApp(tester, warranty: warranty, location: '/price-checker', size: const Size(1280, 1600));
        expect(find.text('Warranty'), shown);
      });

      testWidgets('a sale: the warranty chip, its claims and the menu\'s Warranty claim', (tester) async {
        await _pumpApp(tester, warranty: warranty, location: '/sales/sa3');
        expect(find.text('Warranty 1 year'), shown);
        expect(find.textContaining('WC-1001'), shown);
        // The line itself is all there either way.
        expect(find.text('Redmi Note 13 (8/256)'), findsWidgets);
        expect(find.textContaining('864213057712349'), findsWidgets);

        await tester.tap(find.byType(PopupMenuButton<String>).first);
        await settleApp(tester);
        expect(find.text('Return items'), findsOneWidget);
        expect(find.text('Warranty claim'), shown);
      });

      testWidgets('the Sales list\'s Warranty checker button', (tester) async {
        await _pumpApp(tester, warranty: warranty, location: '/sales');
        expect(find.byTooltip('Warranty checker'), shown);
        expect(find.byTooltip('Sales returns'), findsOneWidget);
      });

      testWidgets('New sale: a kept cart line shows its warranty only while it is on', (tester) async {
        await _pumpApp(tester, warranty: warranty, location: '/pos', prefs: posDraftPrefs());
        expect(find.text('Samsung Galaxy A35'), findsOneWidget);
        expect(find.text('Warranty 1 year'), shown);
      });

      testWidgets('an item: its warranty, the units kept for claims and its open claims', (tester) async {
        await _pumpApp(tester, warranty: warranty, location: '/items/i3');
        expect(find.text('Open warranty claims'), shown);
        expect(find.text('1 Year'), shown);
        expect(find.textContaining('reserved for claims'), shown);
      });

      testWidgets('Home\'s warranty card', (tester) async {
        await _pumpApp(tester, warranty: warranty, location: '/home');
        expect(find.textContaining('ready to hand over'), shown);
        expect(find.textContaining('ready to hand over'), shown);
      });

      testWidgets('a customer\'s claims, under Returns', (tester) async {
        await _pumpApp(tester, warranty: warranty, location: '/parties/p3', size: const Size(412, 3000));
        // Section labels are set in capitals.
        expect(find.text('RETURNS & CLAIMS'), shown);
        expect(find.text('RETURNS'), warranty ? findsNothing : findsOneWidget);
        expect(find.textContaining('WC-1001'), shown);
        expect(find.text(warranty ? 'Warranty claims · 1' : 'No returns yet'), findsOneWidget);
      });

      testWidgets('a supplier\'s units out for warranty', (tester) async {
        await _pumpApp(tester, warranty: warranty, location: '/parties/p9', size: const Size(412, 3000));
        expect(find.text('Smart Tech Distribution'), findsWidgets);
        expect(find.text('WITH THIS SUPPLIER'), shown);
        expect(find.textContaining('WC-1001'), shown);
      });

      testWidgets('the warranty notification kind', (tester) async {
        await _pumpApp(tester, warranty: warranty, location: '/notification-settings');
        expect(find.text('Low stock'), findsOneWidget);
        expect(find.text('Warranty and service'), shown);
      });
    });
  }

  group('warranty pages behind the switch', () {
    for (final location in ['/warranty', '/warranty/claims', '/warranty/stock', '/warranty/claims/new', '/warranty/claims/c1']) {
      testWidgets('$location says warranty is off, and how to turn it on', (tester) async {
        await _pumpApp(tester, warranty: false, location: location);
        expect(find.text(_off), findsOneWidget);
        expect(find.textContaining('Turn on warranty in Item settings'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Item settings'));
        await settleApp(tester);
        // Item settings, opened over the page, with the switch to turn.
        expect(find.text('Enable warranty'), findsOneWidget);
        expect(find.text('Serial number tracking'), findsOneWidget);
      });
    }

    testWidgets('a link opened cold offers the way Home', (tester) async {
      await _pumpApp(tester, warranty: false, location: '/warranty/stock');
      await tester.tap(find.byTooltip('Home'));
      await settleApp(tester);
      expect(find.text(_off), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('someone who cannot change item settings is not offered the button', (tester) async {
      await _pumpApp(tester, warranty: false, location: '/warranty/claims', role: 'seller');
      expect(find.text(_off), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Item settings'), findsNothing);
    });

    testWidgets('with warranty on the page itself opens', (tester) async {
      await _pumpApp(tester, warranty: true, location: '/warranty');
      expect(find.text(_off), findsNothing);
      expect(find.text('For the customer'), findsOneWidget);
    });

    testWidgets('in Bangla', (tester) async {
      await _pumpApp(tester, warranty: false, location: '/warranty', locale: const Locale('bn'));
      expect(find.text('ওয়ারেন্টি বন্ধ আছে'), findsOneWidget);
      expect(find.text('পণ্যের সেটিংস'), findsOneWidget);
    });
  });

  group('switching it', () {
    testWidgets('on: More gains the warranty pages without a restart', (tester) async {
      await _pumpApp(tester, warranty: false, location: '/more');
      expect(find.text('Warranty'), findsNothing);

      await _switchWarranty(tester, true);
      for (final label in _warrantyPages) {
        expect(find.text(label), findsOneWidget, reason: label);
      }

      await _switchWarranty(tester, false);
      for (final label in _warrantyPages) {
        expect(find.text(label), findsNothing, reason: label);
      }
    });

    testWidgets('off while a warranty page is open: it says so at once, and comes back', (tester) async {
      await _pumpApp(tester, warranty: true, location: '/warranty');
      expect(find.text(_off), findsNothing);

      await _switchWarranty(tester, false);
      expect(find.text(_off), findsOneWidget);

      await _switchWarranty(tester, true);
      expect(find.text(_off), findsNothing);
      expect(find.text('For the customer'), findsOneWidget);
    });

    testWidgets('an open sale drops and regains its warranty chip', (tester) async {
      await _pumpApp(tester, warranty: true, location: '/sales/sa3');
      expect(find.text('Warranty 1 year'), findsOneWidget);
      await _switchWarranty(tester, false);
      expect(find.text('Warranty 1 year'), findsNothing);
      await _switchWarranty(tester, true);
      expect(find.text('Warranty 1 year'), findsOneWidget);
    });

    testWidgets('through Item settings, the way an owner does it', (tester) async {
      Object? saved;
      final router = await _pumpApp(
        tester,
        warranty: false,
        location: '/more',
        extra: {
          '/item-settings': (RequestOptions options) {
            saved = options.data;
            _serverWarranty = ((saved! as Map)['warranty'] as Map)['enabled'] == true;
            return {'data': saved};
          },
        },
      );
      expect(find.text('Warranty'), findsNothing);

      unawaited(router.push('/item-settings'));
      await settleApp(tester);
      await tester.tap(find.text('Enable warranty'));
      await settleApp(tester);
      await tester.tap(find.text('Save settings'));
      await settleApp(tester);
      expect(((saved! as Map)['warranty'] as Map)['enabled'], isTrue);

      router.pop();
      await settleApp(tester);
      expect(find.text('Warranty'), findsOneWidget);
    });
  });

  group('a new sale while warranty is off', () {
    final item = Item.fromJson({
      ...items()[2],
      'customFields': {
        'warranty': {'label': '1 Year', 'days': 365},
      },
    });
    final line = CartLine(item: item, unitPrice: 38900, warrantyLabel: '1 Year', warrantyDays: 365);

    test('sends no warranty for a line', () {
      final payload = line.toPayload(warranty: false);
      expect(payload.containsKey('warrantyLabel'), isFalse);
      expect(payload.containsKey('warrantyDays'), isFalse);
      expect(payload['itemName'], 'Samsung Galaxy A35');
    });

    test('sends the line\'s warranty while it is on', () {
      final payload = line.toPayload();
      expect(payload['warrantyLabel'], '1 Year');
      expect(payload['warrantyDays'], 365);
    });
  });
}
