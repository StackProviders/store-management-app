// Receiving stock ends the way a sale does: a "Pay supplier" sheet with the
// bill taken as paid in full, the method it was paid with, and what stays
// owed spelled out before anything is saved.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/pickers.dart';
import 'package:store_management_app/features/purchases/purchase_payment_sheet.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Widget _app(Widget child, List<Object> overrides) => ProviderScope(
      overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        home: child,
      ),
    );

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Finder _inSheet(Finder finder) => find.descendant(of: find.byType(PurchasePaymentSheet), matching: finder);

/// The new-purchase form, with every saved body collected in [posted].
Future<void> _pumpForm(WidgetTester tester, List<Map<String, Object?>> posted) async {
  tester.view.physicalSize = const Size(412, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(body: TextButton(onPressed: () => context.push('/new'), child: const Text('open'))),
      ),
      GoRoute(path: '/new', builder: (_, _) => const PurchaseFormScreen()),
    ],
  );
  addTearDown(router.dispose);
  final overrides = await baseOverrides({
    ...routes(),
    '/purchases': (RequestOptions options) {
      if (options.method == 'POST') {
        posted.add((options.data as Map).cast<String, Object?>());
        return {'data': {'id': 'pu1'}};
      }
      return {'data': <Object>[], 'meta': {'total': 0}};
    },
  });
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
  await _tap(tester, find.text('open'));

  // One cable at its ৳369 cost.
  await _tap(tester, find.text('Search or add item'));
  await tester.enterText(find.descendant(of: find.byType(ItemPickerPanel), matching: find.byType(TextField)), 'Type-C');
  await tester.pumpAndSettle();
  await _tap(tester, find.descendant(of: find.byType(ItemPickerPanel), matching: find.text('Type-C to Lightning cable')));
}

void main() {
  setUp(() => demoCatalogItems = items());
  tearDown(() => demoCatalogItems = const []);

  group('receiving stock', () {
    testWidgets('asks how the supplier was paid, paid in full by default', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pumpForm(tester, posted);

      // The amount lives in the sheet now, not in the form.
      expect(find.text('Paid now'), findsNothing);
      await _tap(tester, find.widgetWithText(GradientButton, 'Receive stock'));

      expect(find.text('Pay supplier'), findsOneWidget);
      expect(_inSheet(find.widgetWithText(TextFormField, '369')), findsOneWidget);
      expect(_inSheet(find.textContaining('will be owed')), findsNothing);

      await _tap(tester, _inSheet(find.text('Receive stock')));
      expect(posted.single['paidAmount'], 369);
      expect(posted.single['paymentMethod'], 'cash');
      expect(posted.single['status'], 'received');
    });

    testWidgets('a bKash bill left unpaid says what stays owed', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pumpForm(tester, posted);
      await _tap(tester, find.widgetWithText(GradientButton, 'Receive stock'));

      await _tap(tester, _inSheet(find.text('bKash')));
      await _tap(tester, _inSheet(find.text('Unpaid')));
      // No supplier chosen, so nobody's account would carry it.
      expect(_inSheet(find.text('৳369 will be owed (add a supplier to track it)')), findsOneWidget);

      await _tap(tester, _inSheet(find.text('Receive stock')));
      expect(posted.single['paidAmount'], 0);
      expect(posted.single['paymentMethod'], 'bkash');
    });

    testWidgets('closing the sheet saves nothing', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pumpForm(tester, posted);
      await _tap(tester, find.widgetWithText(GradientButton, 'Receive stock'));

      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
      expect(find.byType(PurchasePaymentSheet), findsNothing);
      expect(posted, isEmpty);
    });

    testWidgets('a draft skips the sheet and pays nothing yet', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pumpForm(tester, posted);

      await _tap(tester, find.text('Save draft'));
      expect(find.byType(PurchasePaymentSheet), findsNothing);
      expect(posted.single['status'], 'draft');
      expect(posted.single['paidAmount'], 0);
    });
  });

  group('the pay supplier sheet', () {
    Future<PurchasePaymentResult?> open(WidgetTester tester, {required bool hasSupplier, Money total = 720}) async {
      tester.view.physicalSize = const Size(412, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      PurchasePaymentResult? result;
      await tester.pumpWidget(_app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => result = await showPurchasePayment(
                context,
                total: total,
                initialPaid: total,
                initialMethod: 'cash',
                hasSupplier: hasSupplier,
                actionLabel: 'Receive stock',
              ),
              child: const Text('pay'),
            ),
          ),
        ),
        await baseOverrides(routes()),
      ));
      await _tap(tester, find.text('pay'));
      return result;
    }

    testWidgets('part paid to a known supplier is owed to them', (tester) async {
      await open(tester, hasSupplier: true);
      await tester.enterText(_inSheet(find.byType(TextFormField)), '500.50');
      await tester.pumpAndSettle();
      expect(find.text('৳219.50 will be owed to the supplier'), findsOneWidget);
    });

    testWidgets('handing over more than the bill records only the bill', (tester) async {
      PurchasePaymentResult? result;
      tester.view.physicalSize = const Size(412, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => result = await showPurchasePayment(
                context,
                total: 720,
                initialPaid: 720,
                initialMethod: 'cash',
                hasSupplier: true,
                actionLabel: 'Receive stock',
              ),
              child: const Text('pay'),
            ),
          ),
        ),
        await baseOverrides(routes()),
      ));
      await _tap(tester, find.text('pay'));

      await tester.enterText(_inSheet(find.byType(TextFormField)), '1000');
      await tester.pumpAndSettle();
      expect(find.text('৳280 back from the supplier'), findsOneWidget);

      await _tap(tester, _inSheet(find.text('Receive stock')));
      expect(result?.paid, 720);
      expect(result?.method, 'cash');
    });
  });
}
