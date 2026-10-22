// A sale whose goods came back must say so wherever it is listed, instead of
// reading as an ordinary paid invoice (the server decides `returnStatus`).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/sales/sales_list_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

Map<String, Object?> _row({String? returnStatus, int returnedAmount = 0, String kind = 'regular'}) => {
      'id': 'sa1',
      'invoiceNumber': 'INV-357504',
      'createdAt': DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String(),
      'partyName': 'Cash Sale',
      'total': 120,
      'receivedAmount': 120,
      'due': 0,
      'status': 'completed',
      'paymentStatus': 'paid',
      'itemCount': 1,
      'kind': kind,
      'returnStatus': returnStatus,
      'returnedAmount': returnedAmount,
    };

Future<void> _pumpTile(WidgetTester tester, Sale sale) async {
  await tester.pumpWidget(ProviderScope(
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
  test('a sale row reads its kind and what came back', () {
    final returned = Sale.fromJson(_row(returnStatus: 'returned', returnedAmount: 120));
    expect(returned.returnStatus, 'returned');
    expect(returned.returnedAmount, 120);
    expect(returned.fullyReturned, isTrue);

    final partly = Sale.fromJson(_row(returnStatus: 'partly_exchanged', returnedAmount: 60, kind: 'exchange'));
    expect(partly.fullyReturned, isFalse);
    expect(partly.isExchange, isTrue);

    // Older servers send neither field.
    final plain = Sale.fromJson({..._row()}..remove('kind')..remove('returnStatus')..remove('returnedAmount'));
    expect(plain.returnStatus, isNull);
    expect(plain.kind, 'regular');
    expect(plain.returnedAmount, 0);
  });

  testWidgets('a returned sale is labelled returned, not paid', (tester) async {
    await _pumpTile(tester, Sale.fromJson(_row(returnStatus: 'returned', returnedAmount: 120)));
    expect(find.text('Returned'), findsOneWidget);
    expect(find.text('Paid'), findsNothing);
    expect(find.textContaining('Returned ৳120', findRichText: true), findsOneWidget);
  });

  testWidgets('a sale nothing came back from keeps its payment status', (tester) async {
    await _pumpTile(tester, Sale.fromJson(_row()));
    expect(find.text('Paid'), findsOneWidget);
    expect(find.textContaining('Returned', findRichText: true), findsNothing);
  });

  testWidgets('an exchange invoice says so', (tester) async {
    await _pumpTile(tester, Sale.fromJson(_row(kind: 'exchange')));
    expect(find.textContaining('Exchange invoice', findRichText: true), findsOneWidget);
  });
}
