// Deleting an invoice that has returns: the server reverses the returns in the
// same transaction (queries/sales.ts deleteSale), so the confirmation says so,
// and a seller, who may not reverse returns, is not offered the delete.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/sales/sale_detail_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Map<String, Object> _saleWithReturn() => {
      'data': {
        ...(saleDetail()['data']! as Map<String, Object?>),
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
        ...(saleDetail()['data']! as Map<String, Object?>),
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

Future<void> _openMenu(WidgetTester tester, {required StoreContext store, required Map<String, Object> sale}) async {
  tester.view.physicalSize = phoneSize * 2.5;
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides({...routes(), '/sales/sa3': (_) => sale}, store: store);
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
  await tester.tap(find.byIcon(AppIcons.dotsVertical));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an owner is told the returns are reversed with the invoice', (tester) async {
    await _openMenu(tester, store: demoStore(), sale: _saleWithReturn());

    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(find.text('Delete INV-1043?'), findsOneWidget);
    expect(find.textContaining('Its return is reversed too'), findsOneWidget);
  });

  testWidgets('an invoice without returns keeps the plain warning', (tester) async {
    await _openMenu(tester, store: demoStore(), sale: saleDetail());

    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('This cannot be undone'), findsOneWidget);
    expect(find.textContaining('reversed too'), findsNothing);
  });

  testWidgets('a seller is not offered the delete once the invoice has returns', (tester) async {
    await _openMenu(tester, store: demoStore(owner: false), sale: _saleWithReturn());

    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('an owner is told the warranty claim goes too, its replacement back into stock', (tester) async {
    await _openMenu(tester, store: demoStore(), sale: _saleWithClaim());

    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('Its warranty claim is deleted too'), findsOneWidget);
    expect(find.textContaining('reversed too'), findsNothing);
  });

  testWidgets('a seller is not offered the delete once the invoice has a claim', (tester) async {
    await _openMenu(tester, store: demoStore(owner: false), sale: _saleWithClaim());

    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('a seller still deletes an invoice that has none', (tester) async {
    await _openMenu(tester, store: demoStore(owner: false), sale: saleDetail());

    expect(find.text('Delete'), findsOneWidget);
  });
}
