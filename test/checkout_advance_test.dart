// A customer who paid ahead: the till offers to pay the bill from that
// advance (NEXT_TASKS ০খ), switched on, and takes only what is left.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Future<CheckoutResult?> _checkout(
  WidgetTester tester, {
  required Money total,
  required Money advance,
  Money? held,
  Future<void> Function(WidgetTester tester)? before,
}) async {
  tester.view.physicalSize = phoneSize * 2.5;
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  CheckoutResult? result;
  final overrides = await baseOverrides(routes());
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
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  result = await showModalBottomSheet<CheckoutResult>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => CheckoutSheet(
                      total: total,
                      advance: advance,
                      advanceHeld: held,
                      // What the till passes: the advance pays first.
                      initialReceived: roundMoney(total - (advance < total ? advance : total)),
                      initialMethod: 'cash',
                      initialNotes: '',
                      hasParty: true,
                      smsOffered: false,
                    ),
                  );
                },
                child: const Text('checkout'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('checkout'));
  await tester.pumpAndSettle();
  if (before != null) await before(tester);
  await tester.ensureVisible(find.text('Complete sale'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Complete sale'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  testWidgets('an advance bigger than the bill pays all of it, on by default', (tester) async {
    final result = await _checkout(tester, total: 500, advance: 3000, before: (tester) async {
      expect(find.text('Pay this bill from the advance'), findsOneWidget);
      expect(find.text('৳500 comes off the advance, ৳2,500 stays'), findsOneWidget);
      // Nothing to take, so nothing is owed and no change is due.
      expect(find.textContaining('due'), findsNothing);
    });
    expect(result!.fromAdvance, 500);
    expect(result.received, 0);
    expect(result.dueDate, isNull);
  });

  testWidgets('what stays is read from all the advance held, not only the usable part', (tester) async {
    final result = await _checkout(tester, total: 20, advance: 3010, held: 3478, before: (tester) async {
      expect(find.text('৳20 comes off the advance, ৳3,458 stays'), findsOneWidget);
    });
    expect(result!.fromAdvance, 20);
  });

  testWidgets('a smaller advance pays its part and the rest is taken', (tester) async {
    final result = await _checkout(tester, total: 500, advance: 200);
    expect(result!.fromAdvance, 200);
    expect(result.received, 300);
  });

  testWidgets('switched off, the bill is taken in full as before', (tester) async {
    final result = await _checkout(tester, total: 500, advance: 3000, before: (tester) async {
      await tester.tap(find.text('Pay this bill from the advance'));
      await tester.pumpAndSettle();
      expect(find.text('Advance on account: ৳3,000'), findsOneWidget);
    });
    expect(result!.fromAdvance, 0);
    expect(result.received, 500);
  });

  testWidgets('no advance, no card', (tester) async {
    final result = await _checkout(tester, total: 500, advance: 0, before: (tester) async {
      expect(find.text('Pay this bill from the advance'), findsNothing);
    });
    expect(result!.fromAdvance, 0);
    expect(result.received, 500);
  });
}
