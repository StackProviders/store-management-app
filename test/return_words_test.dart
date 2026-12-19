// A return's page in the Bangla app says its quantity and serial in Bangla ("Qty ১ · S/N …" in 3.9.0), and goods sent for
// another one are not called a refund.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/features/returns/returns_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

void main() {
  Future<void> open(WidgetTester tester, {String type = 'refund'}) async {
    await initializeDateFormatting('bn');
    setMoneyLanguage('bn');
    setDateLanguage('bn');
    addTearDown(() {
      setMoneyLanguage('en');
      setDateLanguage('en');
    });
    final overrides = await baseOverrides({
      ...routes(),
      '/purchase-returns/pr1': (_) => {
            'data': {
              'id': 'pr1',
              'returnDate': '2026-12-18T06:00:00.000Z',
              'type': type,
              'status': type == 'refund' ? 'completed' : 'awaiting_replacement',
              'totalRefundAmount': 1200,
              'purchase': {'id': 'pu1', 'referenceNumber': 'ST-2041', 'partyName': 'Smart Tech'},
              'items': [
                {'id': 'l1', 'itemName': 'Charger', 'quantity': 1, 'refundAmount': 1200, 'serialNo': 'CH-77'},
              ],
            },
          },
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides.cast(),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          locale: const Locale('bn'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            setCurrentL10n(context.l10n);
            return child!;
          },
          home: const ReturnDetailScreen(kind: ReturnKind.purchase, id: 'pr1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the quantity and the serial are in the app\'s language', (tester) async {
    await open(tester);
    expect(find.text('পরিমাণ ১ · সিরিয়াল CH-77'), findsOneWidget);
  });

  testWidgets('goods sent for another one are named so', (tester) async {
    await open(tester, type: 'replacement');
    expect(find.text('টাকা ফেরত'), findsNothing);
    expect(find.text('বদলি পণ্য'), findsNWidgets(2)); // the chip and the card below it
  });
}
