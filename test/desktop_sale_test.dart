// Finishing a sale on a computer without the mouse: Enter in the amount takes
// it, then Ctrl+P prints or Enter starts the next one. A phone keeps its
// sheets from the bottom and its own main button.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/widgets/app_modal.dart';
import 'package:store_management_app/core/widgets/premium.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _desktop = Size(1366, 900);
const _phone = Size(412, 900);

/// Opens [sheet] from a button and returns where its answer arrives.
Future<List<Object?>> _open(WidgetTester tester, Widget sheet, {required Size size}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final answers = <Object?>[];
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
            body: TextButton(
              onPressed: () async => answers.add(await showAppModal<Object>(context: context, isScrollControlled: true, builder: (_) => sheet)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return answers;
}

Widget _checkout() => const CheckoutSheet(
      total: 500,
      initialReceived: 500,
      initialMethod: 'cash',
      initialNotes: '',
      hasParty: true,
      smsOffered: false,
    );

void main() {
  testWidgets('Enter in the amount completes the sale', (tester) async {
    final answers = await _open(tester, _checkout(), size: _desktop);
    expect(answers, isEmpty);
    // The amount has the cursor already.
    tester.testTextInput.enterText('500');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect((answers.single! as CheckoutResult).received, 500);
  });

  testWidgets('after the sale, Ctrl+P prints and Enter starts the next one', (tester) async {
    final answers = await _open(tester, const SaleDoneActions(whatsApp: true), size: _desktop);
    expect(find.descendant(of: find.byType(GradientButton), matching: find.text('Print')), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(answers, ['print']);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(answers, ['print', 'new']);
  });

  testWidgets('a popup is in the middle of a computer window and at the bottom of a phone', (tester) async {
    await _open(tester, _checkout(), size: _desktop);
    var sheet = tester.getRect(find.byType(CheckoutSheet));
    expect(sheet.center.dx, moreOrLessEquals(_desktop.width / 2, epsilon: 1));
    expect(sheet.center.dy, moreOrLessEquals(_desktop.height / 2, epsilon: 40));
    expect(sheet.width, lessThanOrEqualTo(560));

    await tester.pumpWidget(const SizedBox());
    await _open(tester, _checkout(), size: _phone);
    sheet = tester.getRect(find.byType(CheckoutSheet));
    expect(sheet.bottom, _phone.height);
    expect(sheet.width, _phone.width);
  });

  testWidgets('a phone still offers to send the memo first', (tester) async {
    await _open(tester, const SaleDoneActions(whatsApp: true), size: _phone);
    expect(find.descendant(of: find.byType(GradientButton), matching: find.text('Print')), findsNothing);
    expect(find.text('Print'), findsOneWidget);
  });
}
