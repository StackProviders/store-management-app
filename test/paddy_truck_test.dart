// Selling to a mill by the truck in a paddy shop (NEXT_TASKS ১৭): the truck
// form, the truck's page with the mill's own weight, the list with each
// truck's profit, Home's tile, and a truck's memo that is changed on the
// truck's page instead of in the till. No other shop sees or asks for any.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/shop_types.dart';
import 'package:store_management_app/core/widgets/pickers.dart';
import 'package:store_management_app/features/home/home_tiles.dart';
import 'package:store_management_app/features/paddy/paddy_trucks.dart';
import 'package:store_management_app/features/sales/sale_detail_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'paddy_shop_test.dart' show paddyTestShop;
import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// A truck of 12,000 kg (300 maunds) at ৳1,500 a maund, as the server sends it.
Map<String, Object?> _truck({Map<String, Object?> extra = const {}, bool withCost = true}) => {
      'id': 't1',
      'saleId': 'sa3',
      'invoiceNumber': 'INV-A-12',
      'date': '2026-12-15T06:00:00.000Z',
      'cancelled': false,
      'partyId': 'p3',
      'partyName': 'Janata Rice Mill',
      'itemId': 'i1',
      'itemName': 'Miniket paddy',
      'truckNo': 'DHAKA-T 11-2233',
      'driverName': 'Karim',
      'driverPhone': null,
      'loadedKg': 12000,
      'bags': 240,
      'rate': 1500,
      'rateUnit': 'maund',
      'maundKg': 40,
      'fare': 12000,
      'farePaidBy': 'shop',
      'labour': 3000,
      'commissionRate': 0,
      'commission': 0,
      'millKg': null,
      'millDeductKg': null,
      'finalKg': null,
      'shortKg': null,
      'amount': 450000,
      'received': 100000,
      'due': 350000,
      if (withCost) ...{'cost': 390000, 'profit': 45000},
      ...extra,
    };

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextFormField)), text);
  await tester.pumpAndSettle();
}

/// [start] inside the app's shell-less router, in [store], with every body
/// sent to `/paddy/trucks*` collected in [sent] and every path asked in [asked].
Future<void> _pump(
  WidgetTester tester,
  String start, {
  required StoreContext store,
  List<(String, String, Object?)>? sent,
  List<String>? asked,
  Map<String, Object?> Function()? truck,
  bool withCost = true,
}) async {
  tester.view.physicalSize = const Size(412, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: start,
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('home'))),
      GoRoute(path: '/paddy/trucks', builder: (_, _) => const PaddyTrucksScreen(), routes: [
        GoRoute(path: 'new', builder: (_, _) => const PaddyTruckFormScreen()),
        GoRoute(path: ':id', builder: (_, s) => PaddyTruckScreen(id: s.pathParameters['id']!)),
      ]),
      GoRoute(path: '/sales/:id', builder: (_, s) => SaleDetailScreen(id: s.pathParameters['id']!)),
    ],
  );
  addTearDown(router.dispose);
  Map<String, Object?> one() => truck?.call() ?? _truck(withCost: withCost);
  final overrides = await baseOverrides({
    ...routes(),
    '/paddy/trucks': (RequestOptions options) {
      asked?.add(options.uri.path);
      if (options.method == 'POST') {
        sent?.add(('POST', options.uri.path, options.data));
        return {'data': {'truck': one()}};
      }
      return {
        'data': {
          'trucks': [one(), _truck(extra: {'id': 't2', 'partyName': 'Bismillah Auto Rice', 'truckNo': null, 'millKg': 11960, 'millDeductKg': 60, 'finalKg': 11900, 'shortKg': 100, 'amount': 446250, 'profit': 41250}, withCost: withCost)],
          'totals': {'count': 2, 'loadedKg': 24000, 'amount': 896250, 'due': 700000, if (withCost) ...{'cost': 780000, 'profit': 86250}},
        },
      };
    },
    '/paddy/trucks/t1': (RequestOptions options) {
      asked?.add(options.uri.path);
      if (options.method == 'PATCH') sent?.add(('PATCH', options.uri.path, options.data));
      return {'data': {'truck': one()}};
    },
  }, store: store);
  await tester.pumpWidget(ProviderScope(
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
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => demoCatalogItems = items());
  tearDown(() => demoCatalogItems = const []);

  group("Home's tiles", () {
    List<String> tiles(StoreContext store) => [for (final t in HomeTile.forStore(store)) t.id];

    test('a paddy shop: the three every shop has, then trucks and today\'s rates', () {
      expect(tiles(paddyTestShop()), ['purchase', 'khata', 'stock', 'paddyTruck', 'dailyPrice']);
    });

    test('no other shop gets the truck tile', () {
      for (final type in <ShopTypeId?>[for (final t in ShopTypeId.values) if (t != ShopTypeId.paddy) t, null]) {
        expect(tiles(paddyTestShop(type: type, modules: {'dailyPrice', 'challan', 'serial', 'warranty'})), isNot(contains('paddyTruck')), reason: '$type');
      }
    });
  });

  group('the trucks list', () {
    testWidgets('shows each truck with its mill, weight, amount and profit', (tester) async {
      await _pump(tester, '/paddy/trucks', store: paddyTestShop());
      expect(find.text('Trucks'), findsOneWidget);
      expect(find.text('Janata Rice Mill'), findsOneWidget);
      expect(find.text('Bismillah Auto Rice'), findsOneWidget);
      // 24,000 kg in all is 600 maunds; the profit of both.
      expect(find.text('2 trucks · 600 maund'), findsOneWidget);
      expect(find.text('৳86,250'), findsOneWidget);
      expect(find.text('Profit ৳45,000'), findsOneWidget);
      // The first truck's mill has not weighed yet.
      expect(find.text("Enter the mill's weight"), findsOneWidget);
      // The second is billed for what the mill pays for: 11,900 kg.
      expect(find.textContaining('297 maund 20 kg'), findsOneWidget);
    });

    testWidgets('a seller sees the trucks without what the paddy cost', (tester) async {
      await _pump(tester, '/paddy/trucks', store: paddyTestShop(owner: false), withCost: false);
      expect(find.text('Janata Rice Mill'), findsOneWidget);
      expect(find.textContaining('Profit'), findsNothing);
      expect(find.text('৳8,96,250'), findsOneWidget);
    });
  });

  group('a new truck', () {
    Future<void> fill(WidgetTester tester) async {
      await _tap(tester, find.byKey(const Key('paddy-truck-mill')));
      await _tap(tester, find.text('Dhaka Gadget House'));
      await _tap(tester, find.byKey(const Key('paddy-truck-item')));
      await tester.enterText(find.descendant(of: find.byType(ItemPickerPanel), matching: find.byType(TextField)), 'Type-C');
      await tester.pumpAndSettle();
      await _tap(tester, find.descendant(of: find.byType(ItemPickerPanel), matching: find.text('Type-C to Lightning cable')));
      await _type(tester, 'paddy-truck-kg', '12000');
      await _type(tester, 'paddy-truck-bags', '240');
      await _type(tester, 'paddy-truck-rate', '1500');
      await _type(tester, 'paddy-truck-no', 'DHAKA-T 11-2233');
      await _type(tester, 'paddy-truck-fare', '12000');
      await _type(tester, 'paddy-truck-labour', '3000');
      await _type(tester, 'paddy-truck-received', '100000');
    }

    testWidgets('is one memo for the loaded weight at the maund rate, with the fare the shop pays', (tester) async {
      final sent = <(String, String, Object?)>[];
      await _pump(tester, '/paddy/trucks/new', store: paddyTestShop(), sent: sent);
      expect(find.text('Sell by truck'), findsOneWidget);
      expect(find.text('Choose mill / party'), findsOneWidget);
      await fill(tester);

      // 12,000 kg is 300 maunds: ৳4,50,000, ৳3,50,000 of it due.
      expect(find.text('300 maund'), findsOneWidget);
      expect(find.text('৳4,50,000'), findsOneWidget);
      expect(find.text('৳3,50,000'), findsOneWidget);
      expect(find.text("Comes off this truck's profit"), findsOneWidget);
      expect(find.byKey(const Key('paddy-truck-commission')), findsNothing);

      await _tap(tester, find.byKey(const Key('paddy-truck-save')));
      final (method, _, body) = sent.single;
      expect(method, 'POST');
      expect(body, {
        'partyId': 'p3',
        'itemId': 'i6',
        'loadedKg': 12000,
        'bags': 240,
        'rate': 1500,
        'rateUnit': 'maund',
        'truckNo': 'DHAKA-T 11-2233',
        'fare': 12000,
        'farePaidBy': 'shop',
        'labour': 3000,
        'receivedAmount': 100000,
        'paymentMethod': 'cash',
        'labels': {'fare': 'Truck fare', 'labour': 'Labour cost', 'commission': 'Broker commission', 'millWeight': 'Mill weight difference'},
      });
      // It opens the truck's own page.
      expect(find.text("Mill's weight"), findsOneWidget);
    });

    testWidgets('by the ton, the mill paying the fare, with a broker once commission is on', (tester) async {
      final sent = <(String, String, Object?)>[];
      await _pump(tester, '/paddy/trucks/new', store: paddyTestShop(modules: {'dualUnit', 'dailyPrice', 'paddyCommission'}), sent: sent);
      await fill(tester);
      await _tap(tester, find.text('Per ton'));
      await _type(tester, 'paddy-truck-rate', '37500');
      expect(find.text('৳4,50,000'), findsOneWidget);
      await _tap(tester, find.text('The mill pays the fare'));
      expect(find.text('Noted only: it does not come off the profit'), findsOneWidget);
      await _type(tester, 'paddy-truck-commission', '5');
      await _tap(tester, find.byKey(const Key('paddy-truck-save')));
      final body = sent.single.$3 as Map;
      expect(body['rateUnit'], 'ton');
      expect(body['rate'], 37500);
      expect(body['farePaidBy'], 'mill');
      expect(body['commissionRate'], 5);
    });

    testWidgets('waits for the mill, the variety, the weight and the rate', (tester) async {
      final sent = <(String, String, Object?)>[];
      await _pump(tester, '/paddy/trucks/new', store: paddyTestShop(), sent: sent);
      await _tap(tester, find.byKey(const Key('paddy-truck-save')));
      expect(find.text('Choose the mill and the variety, then the weight and the rate'), findsOneWidget);
      expect(sent, isEmpty);
    });
  });

  group("a truck's page", () {
    testWidgets('shows the memo, the costs and the profit, and takes the mill\'s weight', (tester) async {
      final sent = <(String, String, Object?)>[];
      await _pump(tester, '/paddy/trucks/t1', store: paddyTestShop(), sent: sent);
      expect(find.text('DHAKA-T 11-2233'), findsWidgets);
      expect(find.text('12,000 kg · 300 maund · 240 bags'), findsOneWidget);
      expect(find.text('৳1,500 / maund'), findsOneWidget);
      expect(find.text('৳12,000 · I pay the fare'), findsOneWidget);
      // Sale ৳4,50,000 − paddy ৳3,90,000 − fare and labour ৳15,000.
      expect(find.text('- ৳3,90,000'), findsOneWidget);
      expect(find.text('- ৳15,000'), findsOneWidget);
      expect(find.text('৳45,000'), findsOneWidget);
      expect(find.textContaining("The mill's weight is not in yet"), findsOneWidget);

      // The mill weighed 11,960 kg and cut 60: it pays for 11,900 kg.
      await _tap(tester, find.byKey(const Key('paddy-mill-weight')));
      await _type(tester, 'paddy-mill-kg', '11960');
      await _type(tester, 'paddy-mill-cut', '60');
      expect(find.text('11,900 kg · 297 maund 20 kg'), findsOneWidget);
      expect(find.text('৳4,46,250'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('paddy-mill-save')));
      final (method, path, body) = sent.single;
      expect((method, path), ('PATCH', '/api/mobile/v1/paddy/trucks/t1'));
      expect(body, {
        'millKg': 11960,
        'millDeductKg': 60,
        'labels': {'fare': 'Truck fare', 'labour': 'Labour cost', 'commission': 'Broker commission', 'millWeight': 'Mill weight difference'},
      });
    });

    testWidgets('changes who pays the fare', (tester) async {
      final sent = <(String, String, Object?)>[];
      await _pump(tester, '/paddy/trucks/t1', store: paddyTestShop(), sent: sent);
      await _tap(tester, find.byKey(const Key('paddy-truck-edit')));
      await _tap(tester, find.text('The mill pays the fare'));
      await _type(tester, 'paddy-edit-labour', '4000');
      await _tap(tester, find.byKey(const Key('paddy-edit-save')));
      final body = sent.single.$3 as Map;
      expect(body['farePaidBy'], 'mill');
      expect(body['labour'], 4000);
      expect(body['fare'], 12000);
      expect(body['truckNo'], 'DHAKA-T 11-2233');
    });

    testWidgets('shows the mill\'s weighing once it is in, and nothing to change once the memo is cancelled', (tester) async {
      await _pump(
        tester,
        '/paddy/trucks/t1',
        store: paddyTestShop(),
        truck: () => _truck(extra: {'millKg': 11960, 'millDeductKg': 60, 'finalKg': 11900, 'shortKg': 100, 'amount': 446250, 'profit': 41250, 'cancelled': true}),
      );
      expect(find.text('11,960 kg'), findsOneWidget);
      expect(find.text('- 60 kg'), findsOneWidget);
      expect(find.text('100 kg'), findsOneWidget);
      expect(find.text('Memo cancelled'), findsOneWidget);
      expect(find.byKey(const Key('paddy-mill-weight')), findsNothing);
      expect(find.byKey(const Key('paddy-truck-edit')), findsNothing);
      // A cancelled truck has no profit to show.
      expect(find.text('Profit on this truck'), findsNothing);
    });

    testWidgets('a seller sees the truck without its profit', (tester) async {
      await _pump(tester, '/paddy/trucks/t1', store: paddyTestShop(owner: false), withCost: false);
      expect(find.text('12,000 kg · 300 maund · 240 bags'), findsOneWidget);
      expect(find.text('Profit on this truck'), findsNothing);
      expect(find.text('Cost of the paddy'), findsNothing);
    });
  });

  group("a truck's memo", () {
    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
    }

    testWidgets('in a paddy shop is changed on the truck\'s page, not in the till', (tester) async {
      await _pump(tester, '/sales/sa3', store: paddyTestShop());
      await openMenu(tester);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Trucks'), findsOneWidget);
      await tester.tap(find.text('Trucks'));
      await tester.pumpAndSettle();
      expect(find.text("Mill's weight"), findsOneWidget);
    });

    testWidgets('a paddy shop\'s memo without a truck is edited as ever', (tester) async {
      final store = paddyTestShop();
      tester.view.physicalSize = const Size(412, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final overrides = await baseOverrides({
        ...routes(),
        '/paddy/trucks': (RequestOptions _) => {'data': {'trucks': <Object>[], 'totals': {'count': 0, 'loadedKg': 0, 'amount': 0, 'due': 0}}},
      }, store: store);
      await tester.pumpWidget(ProviderScope(
        overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            setCurrentL10n(context.l10n);
            return child!;
          },
          home: const SaleDetailScreen(id: 'sa3'),
        ),
      ));
      await tester.pumpAndSettle();
      await openMenu(tester);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Trucks'), findsNothing);
    });

    testWidgets('in any other shop is edited as ever, and no truck is asked for', (tester) async {
      for (final type in <ShopTypeId?>[ShopTypeId.construction, ShopTypeId.grocery, null]) {
        final asked = <String>[];
        await _pump(tester, '/sales/sa3', store: paddyTestShop(type: type, modules: {'challan'}), asked: asked);
        await openMenu(tester);
        expect(find.text('Edit'), findsOneWidget, reason: '$type');
        expect(find.text('Trucks'), findsNothing, reason: '$type');
        expect(asked, isEmpty, reason: '$type');
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      }
    });
  });
}
