// What an invoice earned belongs to owners and managers only. The server
// decides that (`criteria.viewPurchasePrice`) and simply leaves `profit` off
// the row for anyone else, so the app must show nothing rather than ৳0 —
// "not yours to see" is not a zero margin.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/features/sales/sales_list_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/harness.dart';

Map<String, Object?> _row({Object? profit = 4000}) => {
      'id': 'sa1',
      'invoiceNumber': 'INV-357504',
      'createdAt': DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String(),
      'partyName': 'Cash Sale',
      'total': 10000,
      'receivedAmount': 4000,
      'due': 6000,
      'status': 'completed',
      'paymentStatus': 'partial',
      'itemCount': 1,
      'profit': ?profit,
    };

Future<void> _pumpTile(WidgetTester tester, Sale sale, {required String role}) async {
  // Whether this phone hides cost (plan step 4ঙ) lives in its preferences.
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      preferencesProvider.overrideWithValue(preferences),
      storeContextProvider.overrideWith(() => FakeStoreContext(demoStore(role: role))),
    ],
    child: MaterialApp(
      theme: buildTheme(Brightness.light),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        setCurrentL10n(context.l10n);
        return child!;
      },
      home: Scaffold(body: SaleTile(sale: sale)),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('a sale row carries the profit the server worked out', () {
    expect(Sale.fromJson(_row()).profit, 4000);
    expect(Sale.fromJson(_row(profit: -1500)).profit, -1500);
    // A real zero margin is a number, not a missing field.
    expect(Sale.fromJson(_row(profit: 0)).profit, 0);
    // Sellers, and older servers, send no profit at all.
    expect(Sale.fromJson(_row(profit: null)).profit, isNull);
  });

  testWidgets('an owner sees what the invoice earned', (tester) async {
    await _pumpTile(tester, Sale.fromJson(_row()), role: 'owner');
    expect(find.textContaining('Profit ৳4,000'), findsOneWidget);
  });

  testWidgets('a manager sees it too', (tester) async {
    await _pumpTile(tester, Sale.fromJson(_row()), role: 'manager');
    expect(find.textContaining('Profit ৳4,000'), findsOneWidget);
  });

  testWidgets('the margin is the whole invoice, not the part paid for', (tester) async {
    // ৳10,000 sold, only ৳4,000 collected: the goods earned ৳4,000 when they
    // left, and the ৳6,000 still owed is the row's due, not a smaller margin.
    await _pumpTile(tester, Sale.fromJson(_row()), role: 'owner');
    expect(find.textContaining('Profit ৳1,600'), findsNothing);
    expect(find.textContaining('Profit ৳4,000'), findsOneWidget);
  });

  testWidgets('a seller sees no margin, even on a row that carries one', (tester) async {
    await _pumpTile(tester, Sale.fromJson(_row()), role: 'seller');
    expect(find.textContaining('Profit'), findsNothing);
  });

  testWidgets('a sale below cost reads as a loss', (tester) async {
    await _pumpTile(tester, Sale.fromJson(_row(profit: -1500)), role: 'owner');
    expect(find.textContaining('Profit -৳1,500'), findsOneWidget);
  });

  testWidgets('a row with no profit at all says nothing', (tester) async {
    await _pumpTile(tester, Sale.fromJson(_row(profit: null)), role: 'owner');
    expect(find.textContaining('Profit'), findsNothing);
  });
}
