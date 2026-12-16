// After-sales cross-links (docs/RETURNS_WARRANTY_PLAN.md §3.4, Phase C): an
// exchange return shows what went out and offers its slip, an item shows the
// stock promised to claims and its open claims, and a customer's page shows
// what they returned, what they took instead and their claims.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/features/parties/party_screens.dart';
import 'package:store_management_app/features/returns/returns_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

DateTime _ago(int days) => DateTime.now().subtract(Duration(days: days));

Map<String, Object?> _claimRow({String id = 'wc1', String status = 'awaiting_stock', DateTime? promised}) => {
      'id': id,
      'claimNumber': 'WC-10${id.substring(2)}',
      'status': status,
      'itemId': 'i3',
      'itemName': 'Samsung Galaxy A35',
      'customerName': 'Dhaka Gadget House',
      'createdAt': _ago(2).toIso8601String(),
      'promisedDate': promised?.toIso8601String(),
    };

/// `GET /sales-returns/:id` for an exchange: one bulb back, a better one out.
Map<String, Object?> _exchangeReturn({int difference = 800, int received = 500}) => {
      'id': 'r1',
      'type': 'exchange',
      'refundMode': 'goods',
      'status': 'completed',
      'returnDate': _ago(1).toIso8601String(),
      'totalRefundAmount': 1200,
      'exchangeSaleId': 'sa9',
      'exchangeDifference': difference,
      'sale': {'id': 'sa3', 'invoiceNumber': 'INV-1046', 'partyId': 'p3', 'partyName': 'Dhaka Gadget House'},
      'items': [
        {'id': 'ri1', 'itemId': 'i8', 'quantity': 1, 'refundAmount': 1200, 'condition': 'resellable', 'item': {'name': 'Smart LED Bulb'}},
      ],
      'exchangeSale': {
        'id': 'sa9',
        'invoiceNumber': 'INV-1050',
        'kind': 'exchange',
        'subtotal': 1200 + difference,
        'discount': 0,
        'total': 1200 + difference,
        'receivedAmount': received,
        'paymentStatus': 'partial',
        'paymentMethod': 'cash',
        'items': [
          {'id': 'l9', 'itemName': 'Smart Bulb Pro', 'quantity': 1, 'price': 1200 + difference, 'total': 1200 + difference, 'warrantyLabel': '1 Year'},
        ],
      },
    };

Future<void> _pump(WidgetTester tester, Widget screen, List<Object> overrides) async {
  // Tall enough that every card is built: these tests are about what the
  // screens show, not about scrolling a lazy list.
  tester.view.physicalSize = const Size(412, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A member who may look at items and parties but not at returns or claims.
StoreContext _catalogOnlyStore() => StoreContext(
      id: 's1',
      name: 'Shakib Electronics',
      role: 'viewer',
      memberId: 'm1',
      permissions: const {'items': ['read'], 'parties': ['read']},
      viewPurchasePrice: false,
      manageAllSales: false,
      itemSettings: ItemSettings.fromJson(const {}),
    );

void main() {
  group('exchange return detail', () {
    testWidgets('lists what went out, the difference, and offers the slip', (tester) async {
      final overrides = await baseOverrides({...routes(), '/sales-returns/r1': (_) => {'data': _exchangeReturn()}});
      await _pump(tester, const ReturnDetailScreen(kind: ReturnKind.sales, id: 'r1'), overrides);

      expect(find.text('Items taken instead'), findsOneWidget);
      expect(find.text('Smart Bulb Pro'), findsOneWidget);
      expect(find.text('Customer pays'), findsOneWidget);
      expect(find.text('Collected now'), findsOneWidget);
      expect(find.text('Exchange invoice: INV-1050'), findsOneWidget);
      expect(find.byTooltip('Exchange slip'), findsOneWidget);
    });

    testWidgets('says the store owes when the new goods cost less', (tester) async {
      final overrides = await baseOverrides({
        ...routes(),
        '/sales-returns/r1': (_) => {'data': _exchangeReturn(difference: -400, received: 0)},
      });
      await _pump(tester, const ReturnDetailScreen(kind: ReturnKind.sales, id: 'r1'), overrides);

      expect(find.text('Store owes'), findsOneWidget);
      expect(find.text('Collected now'), findsNothing);
    });

    testWidgets('a plain refund has no exchange card and no slip', (tester) async {
      final refund = {..._exchangeReturn(), 'type': 'refund', 'exchangeSaleId': null, 'exchangeSale': null, 'exchangeDifference': 0};
      final overrides = await baseOverrides({...routes(), '/sales-returns/r1': (_) => {'data': refund}});
      await _pump(tester, const ReturnDetailScreen(kind: ReturnKind.sales, id: 'r1'), overrides);

      expect(find.text('Items taken instead'), findsNothing);
      expect(find.byTooltip('Exchange slip'), findsNothing);
    });
  });

  group('item detail', () {
    Map<String, Object> item({int reserved = 1, int openClaims = 2}) => {
          'data': {...itemDetail()['data']! as Map<String, Object?>, 'reservedStock': reserved, 'openClaims': openClaims},
        };

    testWidgets('shows the units promised to claims and the open claims', (tester) async {
      Map<String, dynamic>? asked;
      final overrides = await baseOverrides({
        ...routes(),
        '/items/i3': (_) => item(),
        '/warranty/claims': (RequestOptions options) {
          asked = options.queryParameters;
          return page([_claimRow(), _claimRow(id: 'wc2', status: 'ready_for_handover')]);
        },
      });
      await _pump(tester, const ItemDetailScreen(id: 'i3'), overrides);

      // The count carries the unit it is counted in, as every stock figure does.
      expect(find.text('1 pcs reserved for claims'), findsOneWidget);
      expect(find.text('2 open claims'), findsOneWidget);
      expect(find.text('Open warranty claims'), findsOneWidget);
      expect(find.text('Samsung Galaxy A35'), findsWidgets);
      expect(find.textContaining('WC-101'), findsOneWidget);
      expect(find.textContaining('WC-102'), findsOneWidget);
      // Only this item's claims, and only the ones still open.
      expect(asked?['itemId'], 'i3');
      expect(asked?['status'], 'open,in_repair,awaiting_stock,with_supplier,ready_for_handover');
    });

    testWidgets('with no open claims there is no claims card and no request', (tester) async {
      var asked = false;
      final overrides = await baseOverrides({
        ...routes(),
        '/items/i3': (_) => item(reserved: 0, openClaims: 0),
        '/warranty/claims': (_) {
          asked = true;
          return page(const []);
        },
      });
      await _pump(tester, const ItemDetailScreen(id: 'i3'), overrides);

      expect(find.text('Open warranty claims'), findsNothing);
      expect(find.textContaining('reserved for claims'), findsNothing);
      expect(asked, isFalse);
    });

    testWidgets('says what the live camera was taught, and takes it back', (tester) async {
      var taught = 3;
      final asked = <String>[];
      final overrides = await baseOverrides({
        ...routes(),
        '/items/i3': (_) => {
              'data': {...item(reserved: 0, openClaims: 0)['data']! as Map<String, Object?>, 'taughtLooks': taught},
            },
        '/items/i3/looks': (RequestOptions options) {
          asked.add(options.method);
          taught = 0;
          return {'data': null};
        },
      });
      await _pump(tester, const ItemDetailScreen(id: 'i3'), overrides);
      expect(find.text('The camera was taught this item'), findsOneWidget);
      expect(find.text('Remembers 3 looks of it'), findsOneWidget);

      await tester.tap(find.byTooltip('Forget what the camera was taught'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));
      expect(asked, ['DELETE']);
      expect(find.text('The camera was taught this item'), findsNothing);
    });

    testWidgets('whoever may not change items is not shown it', (tester) async {
      final overrides = await baseOverrides(
        {
          ...routes(),
          '/items/i3': (_) => {
                'data': {...item()['data']! as Map<String, Object?>, 'taughtLooks': 3},
              },
        },
        store: _catalogOnlyStore(),
      );
      await _pump(tester, const ItemDetailScreen(id: 'i3'), overrides);
      expect(find.text('The camera was taught this item'), findsNothing);
    });

    testWidgets('a role that cannot read claims sees the count but no list', (tester) async {
      final overrides = await baseOverrides(
        {...routes(), '/items/i3': (_) => item(), '/warranty/claims': (_) => page([_claimRow()])},
        store: _catalogOnlyStore(),
      );
      await _pump(tester, const ItemDetailScreen(id: 'i3'), overrides);

      expect(find.text('2 open claims'), findsOneWidget);
      expect(find.text('Open warranty claims'), findsNothing);
    });
  });

  group('item detail, online store', () {
    StoreContext shop(Set<String> modules) {
      final base = demoStore();
      return StoreContext(
        id: base.id,
        name: base.name,
        role: base.role,
        memberId: base.memberId,
        permissions: base.permissions,
        viewPurchasePrice: base.viewPurchasePrice,
        manageAllSales: base.manageAllSales,
        itemSettings: base.itemSettings,
        modules: modules,
      );
    }

    Map<String, Object> item({bool published = false}) => {
          'data': {...itemDetail()['data']! as Map<String, Object?>, 'publishOnline': published},
        };

    for (final (label, modules, published, shown) in [
      ('online orders off: no toggle', <String>{}, false, false),
      ('online orders on: the toggle', {'onlineStore'}, false, true),
      ('off but already published: the toggle, to take it off', <String>{}, true, true),
    ]) {
      testWidgets(label, (tester) async {
        final overrides = await baseOverrides({...routes(), '/items/i3': (_) => item(published: published)}, store: shop(modules));
        await _pump(tester, const ItemDetailScreen(id: 'i3'), overrides);
        expect(find.text('Show in online store'), shown ? findsOneWidget : findsNothing);
      });
    }
  });

  group('customer page', () {
    Map<String, Object> returnsPage() => page([
          {
            'id': 'r1',
            'type': 'exchange',
            'returnDate': _ago(1).toIso8601String(),
            'totalRefundAmount': 1200,
            'exchangeSaleId': 'sa9',
            'sale': {'invoiceNumber': 'INV-1046', 'partyId': 'p3'},
            'items': [
              {'id': 'ri1', 'quantity': 1, 'item': {'name': 'Smart LED Bulb'}},
            ],
            'exchangeSale': {
              'id': 'sa9',
              'invoiceNumber': 'INV-1050',
              'total': 2000,
              'items': [{'itemName': 'Smart Bulb Pro', 'quantity': 1}],
            },
          },
        ]);

    testWidgets('shows what they returned, what they took instead, and their claims', (tester) async {
      final asked = <String, Object?>{};
      final overrides = await baseOverrides({
        ...routes(),
        '/sales-returns': (RequestOptions options) {
          asked['returns'] = options.queryParameters['partyId'];
          return returnsPage();
        },
        '/warranty/claims': (RequestOptions options) {
          asked['claims'] = options.queryParameters['partyId'];
          return page([_claimRow(promised: DateTime.now().add(const Duration(days: 3)))]);
        },
      });
      await _pump(tester, const PartyDetailScreen(id: 'p3'), overrides);

      expect(find.text('RETURNS & CLAIMS'), findsOneWidget);
      expect(find.text('Warranty claims · 1'), findsOneWidget);
      expect(find.text('Returns · 1'), findsOneWidget);
      expect(find.text('Exchange · INV-1046'), findsOneWidget);
      expect(find.textContaining('Smart LED Bulb ×1'), findsOneWidget);
      expect(find.textContaining('Took Smart Bulb Pro ×1'), findsOneWidget);
      expect(find.textContaining('WC-101'), findsOneWidget);
      expect(asked, {'returns': 'p3', 'claims': 'p3'});
    });

    testWidgets('says so when there is nothing yet', (tester) async {
      final overrides = await baseOverrides({
        ...routes(),
        '/sales-returns': (_) => page(const []),
        '/warranty/claims': (_) => page(const []),
      });
      await _pump(tester, const PartyDetailScreen(id: 'p3'), overrides);

      expect(find.text('No returns or warranty claims yet.'), findsOneWidget);
    });

    testWidgets('a supplier page has no such section', (tester) async {
      final overrides = await baseOverrides({
        ...routes(),
        '/parties/p4': (_) => {'data': parties()[3]},
        '/parties/p4/transactions': (_) => {'data': <Object>[]},
        '/sales-returns': (_) => returnsPage(),
        '/warranty/claims': (_) => page([_claimRow()]),
      });
      await _pump(tester, const PartyDetailScreen(id: 'p4'), overrides);

      expect(find.text('RETURNS & CLAIMS'), findsNothing);
    });

    for (final mayRename in [false, true]) {
      testWidgets("another branch's customer: Edit ${mayRename ? 'shows' : 'hides'} with${mayRename ? '' : 'out'} the permission (round ত৩)", (tester) async {
        final store = StoreContext(
          id: 's1',
          name: 'Shakib Electronics',
          role: 'manager',
          memberId: 'm1',
          permissions: {
            'parties': const ['read', 'update'],
            'sharedParties': ['read', 'create', if (mayRename) 'update'],
          },
          viewPurchasePrice: false,
          manageAllSales: false,
          itemSettings: ItemSettings.fromJson(const {}),
        );
        final overrides = await baseOverrides({
          ...routes(),
          '/parties/p3': (_) => {
                'data': {...parties()[2], 'originStoreId': 's2'},
              },
          '/sales-returns': (_) => page(const []),
          '/warranty/claims': (_) => page(const []),
        }, store: store);
        await _pump(tester, const PartyDetailScreen(id: 'p3'), overrides);

        expect(find.byTooltip('Edit'), mayRename ? findsOneWidget : findsNothing);
      });
    }

    testWidgets('a role that may read neither sees nothing of it', (tester) async {
      final overrides = await baseOverrides(
        {...routes(), '/sales-returns': (_) => returnsPage(), '/warranty/claims': (_) => page([_claimRow()])},
        store: _catalogOnlyStore(),
      );
      await _pump(tester, const PartyDetailScreen(id: 'p3'), overrides);

      expect(find.text('RETURNS & CLAIMS'), findsNothing);
    });
  });
}
