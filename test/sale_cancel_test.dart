// Memos are cancelled, never deleted (plan step 4ক, answer ঘ৮). Cancelling an
// invoice that has returns or claims undoes them in the same transaction
// (queries/sales.ts cancelSale), so the confirmation says so; a member without
// the right to cancel is not offered it. A cancelled memo stays, marked in
// red, with its history underneath, and nothing more can be done to it.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/sales/sale_detail_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Map<String, Object?> _sale() => Map<String, Object?>.from(saleDetail()['data']! as Map);

Map<String, Object> _saleWithReturn() => {
      'data': {
        ..._sale(),
        'returns': [
          {
            'id': 'sr1',
            'type': 'refund',
            'refundMode': 'cash',
            'returnDate': DateTime.now().toIso8601String(),
            'totalRefundAmount': 1650,
            'itemCount': 1,
          },
        ],
      },
    };

/// A sale whose unit was replaced under warranty (no return of its own).
Map<String, Object> _saleWithClaim() => {
      'data': {
        ..._sale(),
        'claims': [
          {
            'id': 'wc1',
            'claimNumber': 'WC-1001',
            'status': 'resolved',
            'resolution': 'replaced',
            'saleItemId': 'l1',
            'itemName': 'Redmi Note 13 (8/256)',
            'serialNo': '864213057712349',
            'createdAt': DateTime.now().toIso8601String(),
          },
        ],
      },
    };

/// The same memo once a manager fixed it and the owner cancelled it.
Map<String, Object> _cancelledSale() => {
      'data': {
        ..._sale(),
        'status': 'cancelled',
        'profit': 2000,
        'history': [
          {'action': 'created', 'userName': 'Karim', 'at': '2026-12-01T04:00:00.000Z'},
          {
            'action': 'edited',
            'userName': 'Salma',
            'at': '2026-12-01T05:00:00.000Z',
            'changes': [
              {'field': 'total', 'from': 16300, 'to': 15800},
              {'field': 'item', 'name': 'USB cable', 'from': null, 'to': {'quantity': 1, 'price': 200}},
            ],
          },
          {'action': 'cancelled', 'userName': 'Rahim Uddin', 'at': '2026-12-01T06:00:00.000Z', 'reason': 'Customer changed their mind'},
        ],
      },
    };

/// A line sold off the list: a name and a price, no catalog item.
Map<String, Object> _saleWithOffListLine() {
  final sale = _sale();
  return {
    'data': {
      ...sale,
      'items': [
        ...(sale['items']! as List),
        {'id': 'l4', 'itemName': 'Phone cover (blue)', 'quantity': 1, 'price': 250, 'total': 250},
      ],
    },
  };
}

Future<void> _open(
  WidgetTester tester, {
  required StoreContext store,
  required Object Function(RequestOptions) sale,
  Map<String, Object Function(RequestOptions)> extra = const {},
}) async {
  tester.view.physicalSize = phoneSize * 2.5;
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides({...routes(), '/sales/sa3': sale, ...extra}, store: store);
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
        home: const SaleDetailScreen(id: 'sa3'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openMenu(WidgetTester tester, {required StoreContext store, required Map<String, Object> sale}) async {
  await _open(tester, store: store, sale: (_) => sale);
  await tester.tap(find.byIcon(AppIcons.dotsVertical), warnIfMissed: false);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an owner is told the returns are reversed with the memo', (tester) async {
    await _openMenu(tester, store: demoStore(), sale: _saleWithReturn());

    await tester.tap(find.text('Cancel memo').last);
    await tester.pumpAndSettle();

    expect(find.text('Cancel INV-1043?'), findsOneWidget);
    expect(find.textContaining('The memo stays in the list'), findsOneWidget);
    expect(find.textContaining('Its return is reversed too'), findsOneWidget);
  });

  testWidgets('a memo without returns keeps the plain warning', (tester) async {
    await _openMenu(tester, store: demoStore(), sale: saleDetail());

    await tester.tap(find.text('Cancel memo').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('The memo stays in the list'), findsOneWidget);
    expect(find.textContaining('reversed too'), findsNothing);
  });

  testWidgets('an owner is told the warranty claim goes too, its replacement back into stock', (tester) async {
    await _openMenu(tester, store: demoStore(), sale: _saleWithClaim());

    await tester.tap(find.text('Cancel memo').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('Its warranty claim is deleted too'), findsOneWidget);
    expect(find.textContaining('reversed too'), findsNothing);
  });

  testWidgets('a seller may neither fix, cancel nor take back a memo', (tester) async {
    await _openMenu(tester, store: demoStore(owner: false), sale: saleDetail());

    expect(find.text('Cancel memo'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Return items'), findsNothing);
  });

  testWidgets('cancelling sends the reason, and the memo stays, marked cancelled', (tester) async {
    Object? sent;
    var current = saleDetail();
    await _open(
      tester,
      store: demoStore(),
      sale: (_) => current,
      extra: {
        '/sales/sa3/cancel': (request) {
          sent = request.data;
          current = _cancelledSale();
          return current;
        },
      },
    );
    await tester.tap(find.byIcon(AppIcons.dotsVertical), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel memo').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Customer changed their mind');
    // Money was taken on it: whether it was paid back is asked (plan step 4গ).
    await tester.tap(find.text('Yes, paid back'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel memo'));
    await tester.pumpAndSettle();

    expect(sent, {'reason': 'Customer changed their mind', 'refunded': true});
    // Still on the memo, now cancelled.
    expect(find.byType(SaleDetailScreen), findsOneWidget);
    expect(find.text('Cancelled'), findsWidgets);
  });

  testWidgets('a cancelled memo is only read: red mark, its history, nothing to do on it', (tester) async {
    await _open(tester, store: demoStore(), sale: (_) => _cancelledSale());

    expect(find.text('Cancelled'), findsWidgets);
    // Nothing is owed on it any more, and it earned nothing.
    expect(find.textContaining('Collect'), findsNothing);
    expect(find.text('Profit'), findsNothing);

    await tester.scrollUntilVisible(find.text('Rahim Uddin cancelled it'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Memo history'), findsOneWidget);
    expect(find.text('Karim made it'), findsOneWidget);
    expect(find.text('Salma changed it'), findsOneWidget);
    expect(find.textContaining('Total: '), findsOneWidget);
    expect(find.textContaining('Added USB cable'), findsOneWidget);
    expect(find.text('Reason: Customer changed their mind'), findsOneWidget);

    await tester.tap(find.byIcon(AppIcons.dotsVertical), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Return items'), findsNothing);
    expect(find.text('Cancel memo'), findsNothing);
  });

  testWidgets('a line sold off the list can be saved to the product list', (tester) async {
    await _open(tester, store: demoStore(), sale: (_) => _saleWithOffListLine());

    // Only under the off-list line, not the catalog ones.
    expect(find.text('Save to Items'), findsOneWidget);
  });
}
