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

/// Every plural message, rendered with [count].
///
/// Built by hand because Dart has no reflection: a plural message added to
/// the ARB without a line here returns null, and the test above reports it
/// rather than passing by not looking.
String? _renderPlural(AppLocalizations l10n, String key, int count) {
  final cases = <String, String Function()>{
      'billsCount': () => l10n.billsCount(count),
      'branchCopiedItems': () => l10n.branchCopiedItems(count),
      'combinationsCount': () => l10n.combinationsCount(count),
      'daysLate': () => l10n.daysLate(count),
      'deleteSaleClaimsToo': () => l10n.deleteSaleClaimsToo(count),
      'deleteSaleReturnsToo': () => l10n.deleteSaleReturnsToo(count),
      'deleteSaleSupplierUnits': () => l10n.deleteSaleSupplierUnits(count),
      'invoicesCount': () => l10n.invoicesCount(count),
      'itemCount': () => l10n.itemCount(count),
      'liveKnows': () => l10n.liveKnows(count),
      'liveAddedCount': () => l10n.liveAddedCount(count),
      'liveTaughtViews': () => l10n.liveTaughtViews(count),
      'itemsCountPlain': () => l10n.itemsCountPlain(count),
      'itemsNeedQuantity': () => l10n.itemsNeedQuantity(count),
      'itemsNeedSerials': () => l10n.itemsNeedSerials(count),
      'leaveDays': () => l10n.leaveDays(count),
      'openClaimsCount': () => l10n.openClaimsCount(count),
      'orderCount': () => l10n.orderCount(count),
      'ordersCount': () => l10n.ordersCount(count),
      'partyCustomersCount': () => l10n.partyCustomersCount(count),
      'partySuppliersCount': () => l10n.partySuppliersCount(count),
      'paymentsCount': () => l10n.paymentsCount(count),
      'pickSerialsFor': () => l10n.pickSerialsFor(count, 'name'),
      'productsCount': () => l10n.productsCount(count),
      'removeSerialsCount': () => l10n.removeSerialsCount(count),
      'returnsCount': () => l10n.returnsCount(count),
      'roleMemberCount': () => l10n.roleMemberCount(count),
      'rowsShown': () => l10n.rowsShown(count),
      'serialCount': () => l10n.serialCount(count),
      'serialsNeedCombination': () => l10n.serialsNeedCombination(count),
      'servicesCount': () => l10n.servicesCount(count),
      'smsHistoryLink': () => l10n.smsHistoryLink(count),
      'smsPartCount': () => l10n.smsPartCount(count),
      'stockLowCount': () => l10n.stockLowCount(count),
      'stockLowOrOutCount': () => l10n.stockLowOrOutCount(count),
      'stockOutCount': () => l10n.stockOutCount(count),
      'unitsAdded': () => l10n.unitsAdded(count),
      'useSerials': () => l10n.useSerials(count),
      'unsentBar': () => l10n.unsentBar(count),
      'unsentStuckBar': () => l10n.unsentStuckBar(count),
      'signOutUnsentBody': () => l10n.signOutUnsentBody(count),
    };
  return cases[key]?.call();
}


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

  test('every Bangla plural writes its number in Bangla digits', () {
    // `flutter gen-l10n` interpolates the raw int inside an ICU plural, so a
    // plural message is only in Bangla digits because
    // `AppLocalizationsBnNumerals` overrides it. This fails the moment a
    // plural is added to the ARB without an override there — 41 would reach
    // the screen beside ৳৯৮,৩০০ otherwise.
    setCurrentL10n(lookupAppLocalizations(const Locale('bn')));
    final l10n = currentL10n;
    final en = _arb('app_en.arb');
    final plurals = en.entries
        .where((e) => !e.key.startsWith('@') && e.value is String && (e.value as String).contains(', plural,'))
        .map((e) => e.key)
        .toList();
    expect(plurals, isNotEmpty, reason: 'the ARB should still have plural messages');

    // 41 is two digits and not a plural special case, so every branch that
    // shows the number at all has to have rewritten it.
    final missing = <String>[];
    for (final key in plurals) {
      final rendered = _renderPlural(l10n, key, 41);
      if (rendered == null) {
        missing.add('$key (not reachable from the test — add it to _renderPlural)');
      } else if (RegExp(r'[0-9]').hasMatch(rendered)) {
        missing.add('$key -> "$rendered"');
      }
    }
    expect(missing, isEmpty, reason: 'plural messages still showing 0-9 in বাংলা');
  });

  test('a name inside a plural keeps the digits it was given', () {
    // The rewrite must not reach the shop's own text: an item really called
    // "LED 18W" is not "LED ১৮W".
    setCurrentL10n(lookupAppLocalizations(const Locale('bn')));
    final rendered = currentL10n.pickSerialsFor(3, 'LED 18W');
    expect(rendered, contains('LED 18W'));
    expect(rendered, contains('৩'));
  });

  test('English plurals and numbers are untouched', () {
    setCurrentL10n(lookupAppLocalizations(const Locale('en')));
    expect(currentL10n.orderCount(41), '41 memos');
    expect(currentL10n.pickSerialsFor(3, 'LED 18W'), contains('LED 18W'));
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
