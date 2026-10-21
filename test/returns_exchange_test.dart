// Exchange returns (docs/RETURNS_WARRANTY_PLAN.md §3.2): the customer brings
// one item back and takes another. One submit must carry both halves — the
// returned lines and the goods going out — so the server can write them in a
// single transaction.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/features/returns/returns_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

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

Future<void> _pump(WidgetTester tester, List<Object> overrides) async {
  // Tall enough that the whole form is laid out: the exchange flow is one
  // long page and this test is about what it sends, not about scrolling.
  tester.view.physicalSize = const Size(412, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // A real (tiny) router: the screen pops itself after a successful save.
  final router = GoRouter(
    initialLocation: '/sales-returns/new',
    routes: [
      GoRoute(
        path: '/sales-returns',
        builder: (_, _) => const Scaffold(body: Center(child: Text('returns list'))),
        routes: [
          GoRoute(
            path: 'new',
            builder: (_, _) => const NewReturnScreen(kind: ReturnKind.sales, initialQuery: 'INV-1046'),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [...overrides.cast(), catalogProvider.overrideWith(FakeCatalog.new)],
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

/// The quantity stepper of the returned line (the only one before an exchange
/// item is added).
Future<void> _addOneReturnedUnit(WidgetTester tester) async {
  await tester.tap(find.widgetWithIcon(IconButton, AppIcons.add).first);
  await tester.pumpAndSettle();
}

/// Drags the page up until [finder] is in the tree (a lazy list only builds
/// what it needs).
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 8 && finder.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -260));
    await tester.pumpAndSettle();
  }
}

void main() {
  setUpAll(() => demoCatalogItems = items());

  testWidgets('a plain refund asks how it is settled and posts the sale line id', (tester) async {
    Object? body;
    final overrides = await baseOverrides({
      ...routes(),
      '/sales/returnable/lookup': (_) => _returnableSale(),
      '/sales-returns': (options) {
        body = options.data;
        return {'data': {'id': 'r1', 'exchangeSaleId': null, 'exchangeDifference': 0, 'cashPaidOut': 0}};
      },
    });

    await _pump(tester, overrides);
    await _addOneReturnedUnit(tester);
    await _scrollTo(tester, find.text('HOW IS THE REFUND SETTLED?'));
    expect(find.text('HOW IS THE REFUND SETTLED?'), findsOneWidget);
    await tester.tap(find.text('Pay cash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record return'));
    await tester.pumpAndSettle();

    final sent = body as Map<String, dynamic>;
    expect(sent['type'], 'refund');
    expect(sent['refundMode'], 'cash');
    final line = (sent['items'] as List).first as Map<String, dynamic>;
    expect(line['saleItemId'], 'line-1');
    expect(line['quantity'], 1);
    expect(line['unitPrice'], 1200);
    expect(line['refundAmount'], 1200);
    expect(sent.containsKey('exchange'), isFalse);
  });

  testWidgets('an exchange sends the returned line and the goods taken instead', (tester) async {
    Object? body;
    final overrides = await baseOverrides({
      ...routes(),
      '/sales/returnable/lookup': (_) => _returnableSale(),
      '/sales-returns': (options) {
        body = options.data;
        return {
          'data': {'id': 'r1', 'exchangeSaleId': 'sa9', 'exchangeDifference': 800, 'cashPaidOut': 0},
        };
      },
    });

    await _pump(tester, overrides);

    await _addOneReturnedUnit(tester);
    await tester.tap(find.text('Exchange'));
    await tester.pumpAndSettle();

    // The two halves of the maths sit in the action bar, always in view.
    expect(find.text('Credit for returned goods'), findsOneWidget);
    expect(find.text('New goods'), findsOneWidget);

    await _scrollTo(tester, find.text('Add an item'));
    expect(find.text('ITEMS TAKEN INSTEAD'), findsOneWidget);
    await tester.tap(find.text('Add an item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(items().first['name']! as String).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Record exchange'));
    await tester.pumpAndSettle();

    final sent = body as Map<String, dynamic>;
    expect(sent['type'], 'exchange');
    expect((sent['items'] as List).length, 1);
    final exchange = sent['exchange'] as Map<String, dynamic>;
    final taken = (exchange['items'] as List).first as Map<String, dynamic>;
    expect(taken['itemId'], items().first['id']);
    expect(taken['quantity'], 1);
    expect(taken['unitPrice'], items().first['salePrice']);
  });

  testWidgets('an exchange cannot be saved with nothing taken instead', (tester) async {
    final overrides = await baseOverrides({
      ...routes(),
      '/sales/returnable/lookup': (_) => _returnableSale(),
    });

    await _pump(tester, overrides);
    await _addOneReturnedUnit(tester);
    await tester.tap(find.text('Exchange'));
    await tester.pumpAndSettle();

    final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Record exchange'));
    expect(button.onPressed, isNull);
    await _scrollTo(tester, find.text('Add at least one item the customer takes instead.'));
    expect(find.text('Add at least one item the customer takes instead.'), findsOneWidget);
  });
}
