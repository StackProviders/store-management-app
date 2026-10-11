import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/l10n/l10n.dart';

Map<String, dynamic> _arb(String name) => jsonDecode(File('lib/l10n/$name').readAsStringSync()) as Map<String, dynamic>;

void main() {
  tearDown(() {
    setMoneyLanguage('en');
    setDateLanguage('en');
    setCurrentL10n(lookupAppLocalizations(const Locale('en')));
  });

  test('every English string has a Bangla translation', () {
    final en = _arb('app_en.arb').keys.where((k) => !k.startsWith('@')).toSet();
    final bn = _arb('app_bn.arb').keys.where((k) => !k.startsWith('@')).toSet();
    expect(en.difference(bn), isEmpty, reason: 'missing in app_bn.arb');
    expect(bn.difference(en), isEmpty, reason: 'unknown keys in app_bn.arb');
  });

  test('Bangla money uses Bangla digits, the taka sign first and lakh grouping', () {
    setMoneyLanguage('bn');
    expect(formatMoney(125000), '৳১,২৫,০০০');
    expect(parseMoney('৳১,২৫০'), 1250);
    setMoneyLanguage('en');
    expect(formatMoney(125000), '৳1,25,000');
  });

  test('Bangla dates once symbols are loaded', () async {
    await initializeDateFormatting('bn');
    setDateLanguage('bn');
    expect(formatDate(DateTime(2026, 10, 12)), contains('২০২৬'));
    // API dates stay ASCII whatever the language.
    expect(DateRangeValue(from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 12)).toQuery(), {'from': '2026-10-01', 'to': '2026-10-12'});
  });

  test('range presets follow the language', () {
    setCurrentL10n(lookupAppLocalizations(const Locale('bn')));
    expect(DateRangeValue.thisMonth().label, 'এই মাস');
    expect(DateRangeValue.all().label, 'সব সময়');
  });

  testWidgets('status chips and errors render in Bangla', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('bn'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(Brightness.light),
      home: Builder(builder: (context) {
        setCurrentL10n(context.l10n);
        return const Scaffold(body: Column(children: [StatusChip('partial'), StatusChip('paid')]));
      }),
    ));
    expect(find.text('আংশিক'), findsOneWidget);
    expect(find.text('পরিশোধিত'), findsOneWidget);
  });
}
