// A party's balance must say which way the money runs at a glance (plan
// NEXT_TASKS ০ক): the customer picker showed a bare "৳180" for a due and an
// advance alike. Pins the colour, the arrow and the word for every side.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/widgets/party_balance.dart';
import 'package:store_management_app/l10n/l10n.dart';

Party _party(String type, num balance) => Party.fromJson({'id': 'p', 'name': 'P', 'type': type, 'balance': balance});

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: child)),
    ));

void main() {
  final cases = [
    // type, balance, word, money comes to the shop
    ('customer', 180, 'to collect', true),
    ('customer', -500, 'advance', false),
    ('supplier', -300, 'to pay', false),
    ('supplier', 200, 'advance', true),
  ];
  for (final (type, balance, word, toShop) in cases) {
    testWidgets('$type $balance reads "$word", ${toShop ? 'red in' : 'green out'}', (tester) async {
      for (final inline in [false, true]) {
        await _pump(tester, PartyBalance(_party(type, balance), inline: inline));
        final status = StatusColors.light;
        final color = toShop ? status.danger : status.success;
        final icon = tester.widget<Icon>(find.byType(Icon));
        expect(icon.icon, toShop ? AppIcons.moneyIn : AppIcons.moneyOut);
        expect(icon.color, color);
        expect(tester.widget<Text>(find.text(word)).style?.color, color);
        expect(find.textContaining(balance.abs().toString()), findsOneWidget);
      }
    });
  }

  testWidgets('a settled party shows nothing, or "Settled" when asked', (tester) async {
    await _pump(tester, PartyBalance(_party('customer', 0)));
    expect(find.byType(Icon), findsNothing);
    expect(find.byType(Text), findsNothing);
    await _pump(tester, PartyBalance(_party('customer', 0), showSettled: true));
    expect(find.text('Settled'), findsOneWidget);
  });
}
