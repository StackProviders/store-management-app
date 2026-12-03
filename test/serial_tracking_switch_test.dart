// Serial-number tracking is a per-store switch (Store settings → Item
// settings), off for a store created since the server started saving it off
// (API_CONTRACT: POST /stores) and on for a store that never saved it.
//
// What follows it:
// - Quick actions (Home, the create sheet): Scan & sell when it is on, Price
//   checker in the same place when it is off, never both.
// - The camera scan button beside item searches (New sale, the item picker,
//   New purchase, the return exchange, the Items, Sales and
//   Purchases lists, Search). A scan finds an item by its item code or by a
//   serial, so with tracking off the button shows only while some item has a
//   code: a shop that uses neither gets a plain search, a barcode shop keeps
//   its scanner.
// Both follow a change as soon as it is saved, without a restart.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/shell.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/pickers.dart';
import 'package:store_management_app/features/catalog/catalog_screens.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/items/items_screen.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/features/returns/returns_screens.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/features/sales/sales_list_screen.dart';
import 'package:store_management_app/features/search/search_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _tracking = ['New sale', 'Scan & sell', 'Payment in', 'Payment out', 'Add expense', 'New purchase', 'Add item', 'Add party'];
const _notTracking = ['New sale', 'Price checker', 'Payment in', 'Payment out', 'Add expense', 'New purchase', 'Add item', 'Add party'];

/// The demo store, tracking serial numbers or not.
StoreContext _store({required bool serials, bool owner = true}) => _context(_settings(serials), owner: owner);

Map<String, Object?> _settings(bool serials) => {'serialNoTracking': serials};

StoreContext _context(Map<String, Object?> itemSettings, {bool owner = true}) {
  final base = demoStore(owner: owner);
  return StoreContext(
    id: base.id,
    name: base.name,
    role: base.role,
    memberId: base.memberId,
    permissions: base.permissions,
    viewPurchasePrice: base.viewPurchasePrice,
    manageAllSales: base.manageAllSales,
    itemSettings: ItemSettings.fromJson(itemSettings),
  );
}

/// GET /stores/current for the demo owner with [itemSettings].
Map<String, Object?> _contextJson(Map<String, Object?> itemSettings) => {
      'store': {'id': 's1', 'name': 'Shakib Electronics'},
      'role': 'owner',
      'memberId': 'm1',
      'permissions': ownerPermissions(),
      'criteria': {'viewPurchasePrice': true, 'manageAllSales': true},
      'itemSettings': itemSettings,
    };

/// The demo catalog with no item codes: nothing a barcode could find.
List<Map<String, Object?>> _itemsWithoutCodes() => [
      for (final item in items()) {...item}..remove('itemCode'),
    ];

/// Opens the create sheet from a button, the way the "+" does.
class _CreateButton extends ConsumerWidget {
  const _CreateButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The tab shell keeps the store context loaded under the real "+".
    ref.watch(storeProvider);
    return Scaffold(body: Center(child: FilledButton(onPressed: () => showQuickCreate(context, ref), child: const Text('open create'))));
  }
}

/// [location] in an app whose router knows the screens these tests visit;
/// every other route is a stub saying where it went.
Future<GoRouter> _pumpApp(
  WidgetTester tester, {
  required List<Object> overrides,
  String location = '/',
  Size size = const Size(412, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/create', builder: (_, _) => const _CreateButton()),
      GoRoute(path: '/pos', builder: (_, state) => PosScreen(startWithScan: state.uri.queryParameters['scan'] == '1')),
      GoRoute(path: '/purchases', builder: (_, _) => const PurchasesListScreen()),
      GoRoute(path: '/purchases/new', builder: (_, _) => const PurchaseFormScreen()),
      GoRoute(path: '/sales', builder: (_, _) => const SalesListScreen()),
      GoRoute(path: '/items', builder: (_, _) => const ItemsScreen()),
      GoRoute(path: '/search', builder: (_, _) => const GlobalSearchScreen()),
      GoRoute(path: '/item-settings', builder: (_, _) => const ItemSettingsScreen()),
      GoRoute(path: '/sales-returns/new', builder: (_, _) => const NewReturnScreen(kind: ReturnKind.sales, initialQuery: 'INV-1046')),
      for (final action in QuickAction.all)
        if (!['/', '/pos', '/purchases/new'].contains(Uri.parse(action.route).path))
          GoRoute(path: Uri.parse(action.route).path, builder: (_, state) => Scaffold(body: Text('opened ${state.uri}'))),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
      child: MaterialApp.router(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        routerConfig: router,
      ),
    ),
  );
  await settleApp(tester);
  return router;
}

/// Home's quick action tiles, by label, in reading order.
List<String> _homeTiles(WidgetTester tester) =>
    [for (final t in tester.widgetList<QuickActionTile>(find.byType(QuickActionTile))) t.action.label];

/// New sale's scan tile beside "Search or add item".
Finder get _tillScan => find.byTooltip('Scan');

/// The scan button inside the item picker.
Finder get _pickerScan => find.descendant(of: find.byType(ItemPickerPanel), matching: find.byIcon(AppIcons.scan));

/// The three cases: tracking on; off, but some items have codes; off with none.
enum _Case {
  tracking(serials: true, codes: true, scan: true),
  barcodesOnly(serials: false, codes: true, scan: true),
  neither(serials: false, codes: false, scan: false);

  const _Case({required this.serials, required this.codes, required this.scan});
  final bool serials;
  final bool codes;
  final bool scan;

  String get label => switch (this) {
        tracking => 'tracking on',
        barcodesOnly => 'tracking off, items with codes',
        neither => 'tracking off, no item codes',
      };
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    demoCategories = categories();
  });
  setUp(() => demoCatalogItems = items());
  tearDown(() => demoCatalogItems = const []);

  group('quick actions', () {
    test('tracking on: Scan & sell, and no Price checker', () {
      expect(QuickAction.available(_store(serials: true)).map((a) => a.label), _tracking);
    });

    test('tracking off: Price checker in Scan & sell\'s place', () {
      expect(QuickAction.available(_store(serials: false)).map((a) => a.label), _notTracking);
    });

    test('a store that never saved the setting reads it on, as the server does', () {
      expect(QuickAction.available(_context(const {})).map((a) => a.id), contains('scan_sell'));
      expect(const ItemSettings().serialNoTracking, isTrue);
    });

    test('the swap keeps to what the role may do', () {
      // A seller may sell and read items: Scan & sell, or Price checker.
      expect(QuickAction.available(_store(serials: true, owner: false)).map((a) => a.id), containsAllInOrder(['new_sale', 'scan_sell']));
      expect(QuickAction.available(_store(serials: false, owner: false)).map((a) => a.id), containsAllInOrder(['new_sale', 'price_check']));
      // A role that may not read items gets no Price checker in its place.
      final cashier = StoreContext(
        id: 's1',
        name: 'Shakib Electronics',
        role: 'viewer',
        memberId: 'm1',
        permissions: const {
          'sales': ['read', 'create'],
        },
        viewPurchasePrice: false,
        manageAllSales: false,
        itemSettings: ItemSettings.fromJson(_settings(false)),
      );
      expect(QuickAction.available(cashier).map((a) => a.id), ['new_sale']);
    });

    for (final serials in [true, false]) {
      final expected = serials ? _tracking : _notTracking;
      testWidgets('Home, tracking ${serials ? 'on' : 'off'}', (tester) async {
        await _pumpApp(tester, overrides: await baseOverrides(routes(), store: _store(serials: serials)));
        expect(_homeTiles(tester), expected);
        expect(find.text(serials ? 'Price checker' : 'Scan & sell'), findsNothing);
      });

      testWidgets('the create sheet, tracking ${serials ? 'on' : 'off'}', (tester) async {
        await _pumpApp(tester, location: '/create', overrides: await baseOverrides(routes(), store: _store(serials: serials)));
        await tester.tap(find.text('open create'));
        await settleApp(tester);
        for (final label in expected) {
          expect(find.text(label), findsOneWidget, reason: '$label is in the sheet');
        }
        expect(find.text(serials ? 'Price checker' : 'Scan & sell'), findsNothing);
      });
    }

    testWidgets('Price checker on Home opens the price checker', (tester) async {
      final router = await _pumpApp(tester, overrides: await baseOverrides(routes(), store: _store(serials: false)));
      await tester.tap(find.text('Price checker'));
      await settleApp(tester);
      expect(router.state.uri.toString(), '/price-checker');
    });

    testWidgets('Bangla: the swapped tile is named in Bangla', (tester) async {
      tester.view.physicalSize = const Size(412, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: (await baseOverrides(routes(), store: _store(serials: false))).cast(),
        child: MaterialApp(
          locale: const Locale('bn'),
          theme: buildTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            setCurrentL10n(context.l10n);
            return child!;
          },
          home: const HomeScreen(),
        ),
      ));
      await settleApp(tester);
      expect(find.text('দাম যাচাই'), findsOneWidget);
      expect(find.text('স্ক্যান করে বিক্রি'), findsNothing);
    });
  });

  group('scan button', () {
    for (final c in _Case.values) {
      Future<List<Object>> overrides() async {
        demoCatalogItems = c.codes ? items() : _itemsWithoutCodes();
        return baseOverrides(
          {...routes(), '/sales/returnable/lookup': (_) => _returnableSale()},
          store: _store(serials: c.serials),
        );
      }

      final shown = c.scan ? findsOneWidget : findsNothing;

      testWidgets('New sale, ${c.label}', (tester) async {
        await _pumpApp(tester, location: '/pos', overrides: await overrides());
        expect(find.text('Search or add item'), findsOneWidget);
        expect(_tillScan, shown);
        expect(
          find.text(c.scan ? 'Search, scan a barcode, or take a photo to add items.' : 'Search or take a photo to add items.'),
          findsOneWidget,
        );
        // The search and the photo search are there either way.
        expect(find.byTooltip('Find by photo'), findsOneWidget);
      });

      testWidgets('New sale\'s item picker, ${c.label}', (tester) async {
        await _pumpApp(tester, location: '/pos', overrides: await overrides());
        await tester.tap(find.text('Search or add item'));
        await settleApp(tester);
        expect(find.byType(ItemPickerPanel), findsOneWidget);
        expect(_pickerScan, shown);
      });

      testWidgets('New purchase, ${c.label}', (tester) async {
        await _pumpApp(tester, location: '/purchases/new', overrides: await overrides());
        // This form opens the item picker from "Add item"; the redesigned one
        // (feat/purchase-form-redesign) has New sale's search row with its own
        // scan tile instead. Either way the scan button follows the setting.
        final addItem = find.text('Add item');
        if (addItem.evaluate().isNotEmpty) {
          await tester.tap(addItem);
          await settleApp(tester);
          expect(find.byType(ItemPickerPanel), findsOneWidget);
          expect(_pickerScan, shown);
        } else {
          expect(find.text('Search or add item'), findsOneWidget);
          expect(find.byTooltip('Scan items'), shown);
        }
      });

      testWidgets('the return exchange, ${c.label}', (tester) async {
        await _pumpApp(tester, location: '/sales-returns/new', size: const Size(412, 1800), overrides: await overrides());
        await tester.tap(find.widgetWithIcon(IconButton, AppIcons.add).first);
        await settleApp(tester);
        await tester.tap(find.text('Exchange'));
        await settleApp(tester);
        for (var i = 0; i < 8 && find.text('ITEMS TAKEN INSTEAD').evaluate().isEmpty; i++) {
          await tester.drag(find.byType(ListView).first, const Offset(0, -260));
          await settleApp(tester);
        }
        final section = find.ancestor(of: find.text('ITEMS TAKEN INSTEAD'), matching: find.byType(SectionLabel));
        expect(find.descendant(of: section, matching: find.text('Add an item')), findsOneWidget);
        expect(find.descendant(of: section, matching: find.byIcon(AppIcons.scan)), shown);
      });

      for (final (name, location) in const [('Items', '/items'), ('Sales', '/sales'), ('Purchases', '/purchases'), ('Search', '/search')]) {
        testWidgets('the $name search, ${c.label}', (tester) async {
          await _pumpApp(tester, location: location, overrides: await overrides());
          expect(find.byIcon(AppIcons.scan), c.scan ? findsWidgets : findsNothing);
        });
      }
    }

    testWidgets('Scan & sell opens the till with its scanner up', (tester) async {
      await _pumpApp(tester, location: '/pos?scan=1', overrides: await baseOverrides(routes(), store: _store(serials: true)));
      expect(find.text('Scan items'), findsOneWidget);
    });

    testWidgets('Scan & sell from an old app-icon shortcut opens the till without a scanner', (tester) async {
      demoCatalogItems = _itemsWithoutCodes();
      await _pumpApp(tester, location: '/pos?scan=1', overrides: await baseOverrides(routes(), store: _store(serials: false)));
      expect(find.text('Scan items'), findsNothing);
      expect(find.text('Search or add item'), findsOneWidget);
      expect(_tillScan, findsNothing);
    });
  });

  group('switching it', () {
    /// A server that keeps what Item settings saves and answers
    /// /stores/current with it, the way the real one does.
    Future<List<Object>> server(Map<String, Object?> start) {
      var saved = start;
      return baseOverrides(
        {
          ...routes(),
          '/item-settings': (RequestOptions options) {
            saved = Map<String, Object?>.from(options.data as Map);
            return {'data': saved};
          },
          '/stores/current': (_) => {'data': _contextJson(saved)},
        },
        store: _context(start),
      );
    }

    Future<void> flip(WidgetTester tester, GoRouter router) async {
      unawaited(router.push('/item-settings'));
      await settleApp(tester);
      await tester.tap(find.text('Serial number tracking'));
      await settleApp(tester);
      await tester.tap(find.text('Save settings'));
      await settleApp(tester);
      router.pop();
      await settleApp(tester);
    }

    testWidgets('off in Item settings: Home swaps to Price checker, New sale drops its scan button', (tester) async {
      demoCatalogItems = _itemsWithoutCodes();
      final router = await _pumpApp(tester, overrides: await server(_settings(true)));
      expect(_homeTiles(tester), _tracking);

      await flip(tester, router);
      expect(_homeTiles(tester), _notTracking, reason: 'Home follows without a restart');

      unawaited(router.push('/pos'));
      await settleApp(tester);
      expect(_tillScan, findsNothing);
    });

    testWidgets('on again: an open New sale gets its scan button back, Home its Scan & sell', (tester) async {
      demoCatalogItems = _itemsWithoutCodes();
      final router = await _pumpApp(tester, overrides: await server(_settings(false)));
      expect(_homeTiles(tester), _notTracking);
      unawaited(router.push('/pos'));
      await settleApp(tester);
      expect(_tillScan, findsNothing);

      // Item settings over the till, which stays open underneath.
      await flip(tester, router);
      expect(find.text('Search or add item'), findsOneWidget, reason: 'back on the same till');
      expect(_tillScan, findsOneWidget);

      router.pop();
      await settleApp(tester);
      expect(_homeTiles(tester), _tracking);
    });

    testWidgets('a store that saved settings before keeps the rest of them', (tester) async {
      Object? sent;
      final saved = {..._settings(true), 'mrpPrice': true, 'warranty': {'enabled': true, 'claimsEnabled': false}};
      final overrides = await baseOverrides(
        {
          ...routes(),
          '/item-settings': (RequestOptions options) {
            sent = options.data;
            return {'data': sent};
          },
          '/stores/current': (_) => {'data': _contextJson(Map<String, Object?>.from(sent! as Map))},
        },
        store: _context(saved),
      );
      final router = await _pumpApp(tester, overrides: overrides);
      await flip(tester, router);
      final body = sent! as Map;
      expect(body['serialNoTracking'], isFalse);
      expect(body['mrpPrice'], isTrue);
      expect((body['warranty'] as Map)['claimsEnabled'], isFalse);
    });
  });
}

Map<String, Object> _returnableSale() => {
      'data': {
        'id': 'sa3',
        'invoiceNumber': 'INV-1046',
        'saleDate': DateTime.now().subtract(const Duration(days: 3)).toIso8601String(),
        'partyId': 'p3',
        'partyName': 'Karim Traders',
        'customerPhone': '01711000000',
        'billingName': null,
        'total': 2400,
        'items': [
          {
            'saleItemId': 'line-1',
            'itemId': 'i3',
            'itemName': 'Smart LED Bulb',
            'unit': 'pcs',
            'price': 1200,
            'soldQty': 2,
            'returnedQty': 0,
            'returnableQty': 2,
            'serialNo': null,
            'warrantyLabel': '1 Year',
            'warrantyDays': 365,
            'warrantyStatus': 'active',
            'daysRemaining': 362,
            'expiryDate': DateTime.now().add(const Duration(days: 362)).toIso8601String(),
            'openClaimId': null,
            'openClaimNumber': null,
            'claimable': true,
          },
        ],
      },
    };
