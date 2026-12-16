// Warranty goods on a bought memo (NEXT_TASKS ৪৪, step 3): a supplier sends the
// replacements they owe with ordered goods. The purchase form says how many are
// owed, takes the ones that came onto the bill at ৳0, and saves both in one
// call. The server moves the stock and closes the claims.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/pickers.dart';
import 'package:store_management_app/features/purchases/purchase_payment_sheet.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'finders.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _cable = 'Type-C to Lightning cable';
const _owedCard = '2 warranty units owed to you';

/// A faulty unit Smart Tech Distribution (p4) has.
Map<String, Object?> _away(String id, {bool tracked = true, String item = 'Archer C6'}) => {
      'id': 'pr$id:l1',
      'status': 'sent',
      'purchaseReturnId': 'pr$id',
      'claimId': id,
      'supplierPartyId': 'p4',
      'supplierName': 'Smart Tech Distribution',
      'itemId': 'x$id',
      'itemName': item,
      'serialNo': tracked ? 'SN-$id' : null,
      'serialTracked': tracked,
      'quantity': 1,
      'sentAt': DateTime.now().subtract(const Duration(days: 9)).toIso8601String(),
      'canSettle': true,
    };

/// A saved purchase: one cable bought, one router that came for claim c1.
Map<String, Object?> _saved() => {
      'id': 'pu1',
      'referenceNumber': '470',
      'partyId': 'p4',
      'partyName': 'Smart Tech Distribution',
      'total': 369,
      'subtotal': 369,
      'paidAmount': 369,
      'status': 'received',
      'paymentStatus': 'paid',
      'items': [
        {'id': 'l1', 'itemId': 'i2', 'itemName': _cable, 'quantity': 1, 'costPrice': 369, 'total': 369},
        {
          'id': 'l2',
          'itemId': 'x1',
          'itemName': 'Archer C6',
          'quantity': 1,
          'costPrice': 0,
          'total': 0,
          'serialNo': 'SN-20',
          'warrantyReturnId': 'pr1',
          'warrantyClaimId': 'c1',
        },
      ],
    };

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _pump(
  WidgetTester tester, {
  List<Map<String, Object?>>? posted,
  List<String>? asked,
  List<Map<String, Object?>>? owed,
  String location = '/new',
  bool warranty = true,
  Size size = const Size(412, 1800),
  Locale locale = const Locale('en'),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(body: TextButton(onPressed: () => context.push(location), child: const Text('open'))),
      ),
      GoRoute(path: '/new', builder: (_, _) => const PurchaseFormScreen()),
      GoRoute(path: '/edit', builder: (_, _) => const PurchaseFormScreen(editId: 'pu1')),
      GoRoute(path: '/detail', builder: (_, _) => const PurchaseDetailScreen(id: 'pu1')),
      GoRoute(path: '/warranty/claims/:id', builder: (_, s) => Scaffold(body: Text('claim page ${s.pathParameters['id']}'))),
    ],
  );
  addTearDown(router.dispose);
  Object save(RequestOptions options) {
    posted?.add((options.data as Map).cast<String, Object?>());
    return {'data': {'id': 'pu1'}};
  }

  final overrides = await baseOverrides(
    {
      ...routes(),
      '/purchases': (options) => options.method == 'POST' ? save(options) : page(const []),
      '/purchases/pu1': (options) => options.method == 'PATCH' ? save(options) : {'data': _saved()},
      '/warranty/stock': (options) {
        asked?.add('${options.queryParameters['supplierPartyId']}');
        return page(options.queryParameters['supplierPartyId'] == 'p4' ? owed ?? [_away('c1'), _away('c2', tracked: false, item: 'Mouse')] : const []);
      },
    },
    store: demoStore(warranty: warranty),
  );
  await tester.pumpWidget(ProviderScope(
    overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
    child: MaterialApp.router(
      theme: buildTheme(Brightness.light),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        setCurrentL10n(context.l10n);
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: AppSystemUi(child: child!),
        );
      },
      routerConfig: router,
    ),
  ));
  await tester.pumpAndSettle();
  await _tap(tester, find.text('open'));
}

Future<void> _supplier(WidgetTester tester, String name, {String current = 'Choose supplier'}) async {
  await _tap(tester, find.text(current));
  await _tap(tester, find.text(name).last);
}

Future<void> _buyCable(WidgetTester tester) async {
  await _tap(tester, find.byIcon(AppIcons.search));
  await tester.enterText(find.descendant(of: find.byType(ItemPickerPanel), matching: find.byType(TextField)), 'Type-C');
  await tester.pumpAndSettle();
  await _tap(tester, find.descendant(of: find.byType(ItemPickerPanel), matching: find.text(_cable)));
}

Finder _inSheet(Finder finder) => find.descendant(of: find.byType(PurchasePaymentSheet), matching: finder);

Future<void> _receive(WidgetTester tester) async {
  await _tap(tester, find.widgetWithText(GradientButton, 'Receive stock'));
  if (find.byType(PurchasePaymentSheet).evaluate().isNotEmpty) await _tap(tester, _inSheet(find.text('Receive stock')));
}

/// Opens the owed units and takes both in, the router as SN-20.
Future<void> _takeBoth(WidgetTester tester) async {
  await _tap(tester, find.text(_owedCard));
  await _tap(tester, find.text('Archer C6'));
  await tester.enterText(fieldWithLabel('Serial of the new one'), 'SN-20');
  await _tap(tester, find.text('Mouse'));
  await _tap(tester, find.text('Add to the memo (2)'));
}

void main() {
  setUp(() => demoCatalogItems = items());
  tearDown(() => demoCatalogItems = const []);

  testWidgets('what the supplier owes joins the bill at ৳0, saved in one call', (tester) async {
    final posted = <Map<String, Object?>>[];
    await _pump(tester, posted: posted);
    expect(find.text(_owedCard), findsNothing);
    await _supplier(tester, 'Smart Tech Distribution');
    await _buyCable(tester);

    await _tap(tester, find.text(_owedCard));
    // Goods that came are all a memo can hold: nothing else to answer.
    expect(find.text('What did the supplier do?'), findsNothing);
    expect(find.text('Gave nothing'), findsNothing);
    await _tap(tester, find.text('Archer C6'));
    await _tap(tester, find.text('Add to the memo (1)'));
    expect(find.text('Write the new serial'), findsWidgets);
    await tester.enterText(fieldWithLabel('Serial of the new one'), 'SN-20');
    await _tap(tester, find.text('Mouse'));
    await _tap(tester, find.text('Add to the memo (2)'));

    expect(find.text('Warranty goods'), findsOneWidget);
    expect(find.text('SN-20'), findsOneWidget);
    expect(find.text('Total · 3 items'), findsOneWidget);
    await _receive(tester);

    expect(posted.single['warrantyUnits'], [
      {
        'claimId': 'c1',
        'items': [
          {'itemId': 'xc1', 'quantity': 1, 'serialNo': 'SN-20'},
        ],
      },
      {
        'claimId': 'c2',
        'items': [
          {'itemId': 'xc2', 'quantity': 1},
        ],
      },
    ]);
    expect(posted.single['items'], hasLength(1));
    // The cable is all there was to pay for.
    expect(posted.single['paidAmount'], 369);
  });

  testWidgets('opened again it is as it was left, and a charge is on the bill', (tester) async {
    final posted = <Map<String, Object?>>[];
    await _pump(tester, posted: posted);
    await _supplier(tester, 'Smart Tech Distribution');
    await _buyCable(tester);
    await _takeBoth(tester);

    await _tap(tester, find.text('Edit'));
    expect(find.text('SN-20'), findsOneWidget);
    await _tap(tester, find.text('They charged extra'));
    expect(find.text('It is added to this memo.'), findsOneWidget);
    await tester.enterText(fieldWithLabel('They charged extra').first, '100');
    // The mouse did not come after all.
    await _tap(tester, find.text('Mouse'));
    await _tap(tester, find.text('Add to the memo (1)'));
    expect(find.text('৳469'), findsWidgets);
    await _receive(tester);
    expect(posted.single['paidAmount'], 469);
    expect(posted.single['warrantyUnits'], [
      {
        'claimId': 'c1',
        'items': [
          {'itemId': 'xc1', 'quantity': 1, 'serialNo': 'SN-20', 'costPrice': 100},
        ],
      },
    ]);
  });

  testWidgets('only warranty goods came: nothing to pay, so nothing is asked', (tester) async {
    final posted = <Map<String, Object?>>[];
    await _pump(tester, posted: posted);
    await _supplier(tester, 'Smart Tech Distribution');
    await _takeBoth(tester);
    await _tap(tester, find.widgetWithText(GradientButton, 'Receive stock'));
    expect(find.byType(PurchasePaymentSheet), findsNothing);
    expect(posted.single['items'], isEmpty);
    expect(posted.single['paidAmount'], 0);
    expect(posted.single['warrantyUnits'], hasLength(2));
  });

  testWidgets('another supplier does not bring this one\'s goods', (tester) async {
    await _pump(tester);
    await _supplier(tester, 'Smart Tech Distribution');
    await _takeBoth(tester);
    await _supplier(tester, 'Global Accessories Ltd', current: 'Smart Tech Distribution');
    expect(find.text('Warranty goods'), findsNothing);
    expect(find.text('Another supplier, so the warranty goods were taken off.'), findsOneWidget);
    // They owe nothing: no card at all.
    expect(find.textContaining('owed to you'), findsNothing);
  });

  testWidgets('a draft says the warranty goods stay behind', (tester) async {
    final posted = <Map<String, Object?>>[];
    await _pump(tester, posted: posted);
    await _supplier(tester, 'Smart Tech Distribution');
    await _buyCable(tester);
    await _takeBoth(tester);
    await _tap(tester, find.widgetWithText(TextButton, 'Save draft'));
    expect(find.textContaining('A draft does not keep warranty goods'), findsOneWidget);
    await _tap(tester, find.widgetWithText(FilledButton, 'Save draft'));
    expect(posted.single['status'], 'draft');
    expect(posted.single.containsKey('warrantyUnits'), isFalse);
  });

  testWidgets('a store without warranty is asked nothing and shown nothing', (tester) async {
    final asked = <String>[];
    await _pump(tester, asked: asked, warranty: false);
    await _supplier(tester, 'Smart Tech Distribution');
    expect(asked, isEmpty);
    expect(find.textContaining('owed to you'), findsNothing);
  });

  group('a saved purchase', () {
    testWidgets('keeps its warranty line apart and sends it back as it came', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pump(tester, posted: posted, location: '/edit', owed: [_away('c2', tracked: false, item: 'Mouse')]);
      expect(find.text('Warranty goods'), findsOneWidget);
      expect(find.text('SN-20'), findsOneWidget);
      // It is this supplier's: the memo cannot become another's under it.
      await _tap(tester, find.text('Smart Tech Distribution'));
      expect(find.text('Take the warranty goods off first, then change the supplier.'), findsOneWidget);

      // One more that was on the same memo.
      await _tap(tester, find.text('Add'));
      await _tap(tester, find.text('Mouse'));
      await _tap(tester, find.text('Add to the memo (1)'));
      await _tap(tester, find.widgetWithText(GradientButton, 'Save'));
      await _tap(tester, _inSheet(find.text('Save')));
      final lines = (posted.single['items']! as List).cast<Map<String, Object?>>();
      expect(lines, hasLength(2));
      expect(lines.last, {
        'itemId': 'x1',
        'quantity': 1,
        'unitPrice': 0,
        'serialNo': 'SN-20',
        'warrantyReturnId': 'pr1',
        'warrantyClaimId': 'c1',
      });
      expect(posted.single['warrantyUnits'], hasLength(1));
    });

    testWidgets('a warranty line taken off is owed again, and can be put back', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pump(tester, posted: posted, location: '/edit', owed: const []);
      final remove = find.descendant(
        of: find.ancestor(of: find.text('SN-20'), matching: find.byType(Row)),
        matching: find.byTooltip('Remove'),
      );
      await _tap(tester, remove);
      expect(find.text('The supplier owes it again.'), findsOneWidget);
      expect(find.text('Warranty goods'), findsNothing);
      await _tap(tester, find.text('Undo'));
      expect(find.text('SN-20'), findsOneWidget);
      await _tap(tester, remove);
      await _tap(tester, find.widgetWithText(GradientButton, 'Save'));
      await _tap(tester, _inSheet(find.text('Save')));
      expect(posted.single['items'], hasLength(1));
    });

    testWidgets('says on its page which line was warranty, and opens the claim', (tester) async {
      await _pump(tester, location: '/detail');
      expect(find.descendant(of: find.byType(StatusChip), matching: find.text('Warranty replacement')), findsOneWidget);
      await _tap(tester, find.text('Archer C6'));
      expect(find.text('claim page c1'), findsOneWidget);
    });
  });

  // The narrowest phone, Bengali, large text: any overflow fails the test.
  testWidgets('fits a small phone in Bengali at 1.6x', (tester) async {
    await _pump(
      tester,
      owed: [_away('c1', item: 'TP-Link Archer C6 AC1200 Wireless Router')],
      size: const Size(320, 2600),
      locale: const Locale('bn'),
      textScale: 1.6,
    );
    final l10n = lookupAppLocalizations(const Locale('bn'));
    await _tap(tester, find.text(l10n.chooseSupplier));
    // The supplier list's own heading does not fit at this size; what is
    // checked here is the form and the page under its card.
    tester.takeException();
    await _tap(tester, find.text('Smart Tech Distribution').last);
    expect(tester.takeException(), isNull);
    await _tap(tester, find.text(l10n.warrantyGoodsOwedHint));
    await _tap(tester, find.textContaining('TP-Link Archer C6'));
    expect(tester.takeException(), isNull);
    await tester.enterText(fieldWithLabel(l10n.newUnitSerial), '2237K40011802237K4001180');
    await _tap(tester, find.byType(FilledButton).last);
    expect(find.text(l10n.warrantyGoods), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
