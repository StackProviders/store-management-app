// The serial register: every unit of one item and the state it is in.
//
// The item page shows what can still be sold; this screen is the whole list,
// so a shop can answer "where did this IMEI go?" by scanning it. The states
// come from the server (`SerialNumber.status`), with `isSold` as the older
// source of truth for units written before that field existed.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/filters.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/features/items/serial_numbers_screen.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Map<String, Object?> _serial(String no, {String status = 'in_stock', bool? isSold, int? salePrice}) => {
      'serialNo': no,
      'isSold': isSold ?? (status == 'sold'),
      'status': status,
      'soldAt': status == 'sold' ? DateTime(2026, 10, 2).toIso8601String() : null,
      'salePrice': salePrice,
      'purchasePrice': 30000,
    };

/// One of each state, plus a legacy row that only has `isSold`.
final _serials = <Map<String, Object?>>[
  _serial('SN-A1'),
  _serial('SN-A2'),
  _serial('SN-SOLD', status: 'sold', salePrice: 40000),
  _serial('SN-BROKEN', status: 'defective'),
  _serial('SN-OUT', status: 'with_supplier'),
  _serial('SN-GONE', status: 'replaced'),
  // Written before `status` existed: it reads back `in_stock` but is sold.
  _serial('SN-LEGACY', status: 'in_stock', isSold: true),
];

Map<String, Object Function(RequestOptions)> _itemRoutes({
  List<Map<String, Object?>>? serials,
  int? currentStock,
  List<String>? posted,
}) => {
      ...routes(),
      '/items/i3': (_) {
        final detail = Map<String, Object?>.from(itemDetail()['data'] as Map);
        detail['serialNoTracking'] = true;
        detail['serialNumbers'] = serials ?? _serials;
        if (currentStock != null) detail['currentStock'] = currentStock;
        return {'data': detail};
      },
      '/items/i3/recount-stock': (options) {
        posted?.add(options.uri.path);
        return {'data': {'previousStock': 49, 'newStock': 2, 'change': -47}};
      },
    };

Future<void> _pump(WidgetTester tester, List<Object> overrides, {String location = '/items/i3'}) async {
  tester.view.physicalSize = const Size(412, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox());
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(path: '/items/:id', builder: (_, s) => ItemDetailScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/items/:id/serials', builder: (_, s) => SerialNumbersScreen(itemId: s.pathParameters['id']!)),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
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
  await tester.pumpAndSettle();
}

/// Tap a state tab. The bar scrolls sideways and lays out lazily, so a later
/// tab has to be scrolled to before it exists.
Future<void> _tapPill(WidgetTester tester, String label) async {
  final pill = find.widgetWithText(FilterPill, label);
  if (pill.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      pill,
      150,
      scrollable: find.descendant(of: find.byType(FilterBar), matching: find.byType(Scrollable)),
    );
    await tester.pumpAndSettle();
  }
  expect(pill, findsOneWidget);
  await tester.ensureVisible(pill);
  await tester.pumpAndSettle();
  await tester.tap(pill);
  await tester.pumpAndSettle();
}

/// The purchases list, with a warranty replacement among the ordinary bills.
Future<void> _pumpPurchases(WidgetTester tester, List<Object> overrides) async {
  tester.view.physicalSize = const Size(412, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        home: const PurchasesListScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('a serial number', () {
    test('a sold unit is never called in stock, however old the row is', () {
      // The bug this guards: the item card counted in-stock units but listed
      // every unit, so the heading and the chips disagreed.
      final legacy = SerialNumberInfo.fromJson(Json.from(_serial('SN-LEGACY', isSold: true)));
      expect(legacy.state, 'sold');
      expect(legacy.isAvailable, isFalse);

      final out = SerialNumberInfo.fromJson(Json.from(_serial('SN-OUT', status: 'with_supplier')));
      expect(out.state, 'with_supplier');
      expect(out.isAvailable, isFalse);

      final free = SerialNumberInfo.fromJson(Json.from(_serial('SN-A1')));
      expect(free.state, 'in_stock');
      expect(free.isAvailable, isTrue);
    });
  });

  group('the item page', () {
    testWidgets('lists only what can still be sold, and says how many are not', (tester) async {
      await _pump(tester, await baseOverrides(_itemRoutes()));

      // Two free units; the heading and the chips finally agree.
      expect(find.text('Serial numbers (2 in stock)'), findsOneWidget);
      expect(find.widgetWithText(Chip, 'SN-A1'), findsOneWidget);
      expect(find.widgetWithText(Chip, 'SN-A2'), findsOneWidget);
      expect(find.widgetWithText(Chip, 'SN-SOLD'), findsNothing);
      expect(find.widgetWithText(Chip, 'SN-LEGACY'), findsNothing);
      expect(find.text('All 7 serial numbers · 5 not in stock'), findsOneWidget);
    });

    testWidgets('an item whose units are all gone still opens its register', (tester) async {
      await _pump(
        tester,
        await baseOverrides(_itemRoutes(serials: [_serial('SN-SOLD', status: 'sold')])),
      );
      expect(find.text('Serial numbers (0 in stock)'), findsOneWidget);
      expect(find.text('No serials in stock'), findsOneWidget);
      expect(find.text('All 1 serial numbers · 1 not in stock'), findsOneWidget);
    });
  });

  group('a stock count that disagrees with the serials', () {
    testWidgets('says what each number is instead of showing a count you cannot sell', (tester) async {
      // The shop's own report: the card said 49 while only a handful of units
      // had a serial to hand out.
      await _pump(tester, await baseOverrides(_itemRoutes(currentStock: 49)));

      expect(find.text('Stock count does not match the serials'), findsOneWidget);
      expect(
        find.textContaining('The card says 49, but only 2 unit(s) have a serial'),
        findsOneWidget,
      );
      expect(find.widgetWithText(FilledButton, 'Set stock to 2'), findsOneWidget);
    });

    testWidgets('stays quiet when the count already matches', (tester) async {
      await _pump(tester, await baseOverrides(_itemRoutes(currentStock: 2)));
      expect(find.text('Stock count does not match the serials'), findsNothing);
    });

    testWidgets('a role that cannot edit items is told, but not offered the fix', (tester) async {
      await _pump(
        tester,
        await baseOverrides(_itemRoutes(currentStock: 49), store: demoStore(role: 'viewer')),
      );
      expect(find.text('Stock count does not match the serials'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Set stock to 2'), findsNothing);
    });

    testWidgets('recounting asks first, then corrects the stock', (tester) async {
      final posted = <String>[];
      await _pump(tester, await baseOverrides(_itemRoutes(currentStock: 49, posted: posted)));

      await tester.tap(find.widgetWithText(FilledButton, 'Set stock to 2'));
      await tester.pumpAndSettle();
      // The sheet says what will change and where it is recorded.
      expect(find.textContaining('Stock goes from 49 to 2'), findsOneWidget);
      expect(find.textContaining('stock history'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Recount stock').last);
      await tester.pumpAndSettle();
      expect(posted, ['/api/mobile/v1/items/i3/recount-stock']);
    });
  });

  group('the purchases list', () {
    testWidgets("badges a supplier's warranty replacement instead of calling it paid", (tester) async {
      // It arrives as a free purchase, so a plain ৳0 "Paid" row reads like an
      // ordinary bill and hides the warranty work behind it.
      final overrides = await baseOverrides({
        ...routes(),
        '/purchases': (_) => {
              'data': [
                {
                  'id': 'pu9',
                  'referenceNumber': 'WR-9c87cf',
                  'invoiceDate': DateTime(2026, 10, 30).toIso8601String(),
                  'partyName': 'Rohim Electric Jet (Raihan SR)',
                  'total': 0,
                  'paidAmount': 0,
                  'due': 0,
                  'paymentStatus': 'paid',
                  'status': 'received',
                  'kind': 'warranty_replacement',
                  'itemCount': 1,
                },
                {
                  'id': 'pu8',
                  'referenceNumber': 'PUR-072814',
                  'invoiceDate': DateTime(2026, 10, 29).toIso8601String(),
                  'partyName': 'Jobada Electronics (Nazrul)',
                  'total': 480,
                  'paidAmount': 0,
                  'due': 480,
                  'paymentStatus': 'unpaid',
                  'status': 'received',
                  'kind': 'regular',
                  'itemCount': 1,
                },
              ],
              'meta': {'total': 2, 'limit': 20, 'offset': 0, 'hasMore': false},
            },
      });
      await _pumpPurchases(tester, overrides);

      Finder chip(String label) => find.descendant(of: find.byType(StatusChip), matching: find.text(label));
      expect(find.text('WR-9c87cf · 30 Oct 2026 · 1 item'), findsOneWidget);
      expect(chip('Warranty replacement'), findsOneWidget);
      // The ordinary bill keeps its payment status.
      expect(chip('Unpaid'), findsOneWidget);
      expect(chip('Paid'), findsNothing);
    });
  });

  group('the serial register', () {
    testWidgets('shows every unit with the state it is in', (tester) async {
      await _pump(tester, await baseOverrides(_itemRoutes()), location: '/items/i3/serials');

      expect(find.text('All serial numbers'), findsOneWidget);
      for (final no in ['SN-A1', 'SN-SOLD', 'SN-BROKEN', 'SN-OUT', 'SN-GONE', 'SN-LEGACY']) {
        expect(find.text(no), findsOneWidget, reason: '$no should be listed');
      }
      Finder chip(String label) => find.descendant(of: find.byType(StatusChip), matching: find.text(label));
      expect(chip('In stock'), findsNWidgets(2));
      expect(chip('Sold'), findsNWidgets(2)); // the sold one and the legacy one
      expect(chip('Defective'), findsOneWidget);
      expect(chip('At supplier'), findsOneWidget);
      expect(chip('Replaced'), findsOneWidget);
    });

    testWidgets('counts each state on its own tab and filters to it', (tester) async {
      await _pump(tester, await baseOverrides(_itemRoutes()), location: '/items/i3/serials');

      expect(find.widgetWithText(FilterPill, 'All 7'), findsOneWidget);
      expect(find.widgetWithText(FilterPill, 'In stock 2'), findsOneWidget);
      expect(find.widgetWithText(FilterPill, 'Sold 2'), findsOneWidget);
      // A state this item has none of earns no tab.
      expect(find.widgetWithText(FilterPill, 'Written off 0'), findsNothing);

      await _tapPill(tester, 'Defective 1');
      expect(find.text('SN-BROKEN'), findsOneWidget);
      expect(find.text('SN-A1'), findsNothing);
    });

    testWidgets('finds one unit by typing part of its serial', (tester) async {
      await _pump(tester, await baseOverrides(_itemRoutes()), location: '/items/i3/serials');

      await tester.enterText(find.byType(TextField).first, 'out');
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('SN-OUT'), findsOneWidget);
      expect(find.text('SN-A1'), findsNothing);
    });

    testWidgets('says so plainly when an item has no serials at all', (tester) async {
      await _pump(
        tester,
        await baseOverrides(_itemRoutes(serials: const [])),
        location: '/items/i3/serials',
      );
      expect(find.text('No serial numbers yet'), findsOneWidget);
    });
  });
}
