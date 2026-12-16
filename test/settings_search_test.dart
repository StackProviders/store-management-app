// One search on top of More for every feature and every single setting
// (NEXT_TASKS ২৮): what it finds, how it marks it, and that opening a setting
// goes to that setting on its page.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/settings_index.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/setting_help.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/setting_finder.dart';
import 'package:store_management_app/l10n/app_localizations_bn.dart';
import 'package:store_management_app/l10n/app_localizations_en.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

StoreContext _shop({bool owner = true}) => StoreContext.fromJson({
      'store': {'id': 's1', 'name': 'Rahim Store'},
      'role': owner ? 'owner' : 'staff',
      'permissions': {
        for (final r in ['sales', 'purchase', 'parties', 'items', 'payment', 'expenses', 'report', if (owner) 'organization']) r: ['create', 'read', 'update'],
      },
      'criteria': {'viewPurchasePrice': owner},
      'shopProfile': {'type': 'electronics'},
      'modules': ['emi', 'serial', 'warranty'],
      'itemSettings': {'warranty': {'enabled': true}},
      'billParties': {'sale': 'customer', 'purchase': 'supplier'},
      'installmentSettings': {
        'kinds': [for (final id in ['daily', 'weekly', 'monthly']) {'id': id, 'on': true}],
        'months': [3, 6],
      },
      'partySettings': {
        for (final type in ['customer', 'supplier'])
          type: [for (final key in PartyField.builtIn) {'key': key, 'on': true}],
        'email': {'customer': false, 'supplier': false},
      },
    });

Finder _mark() => find.descendant(of: find.byType(SettingFinder), matching: find.byType(Positioned)).hitTestable();

/// The settings pages' own answers, whole.
Map<String, Object Function(RequestOptions)> _answers() => {
      ...routes(),
      '/invoice-settings': (_) => {'data': <String, Object>{'showLogo': true}},
      '/invoice-settings/templates': (_) => {'data': <Object>[]},
      '/notifications/preferences': (_) => {
            'data': {
              'preferences': {'push': true, 'kinds': <String, Object>{}, 'quietHours': {'enabled': false, 'start': '22:00', 'end': '07:00'}},
              'store': {'enabled': true, 'kinds': <String, Object>{}, 'lowStockDelayMinutes': 0},
              'kinds': NotificationPrefsView.defaultKinds,
              'capabilities': {'push': true, 'schedules': true},
            },
          },
      '/sms/settings': (_) {
        final sms = smsSettings()['data']! as Map;
        return {
          'data': {
            ...sms,
            'placeholders': {...sms['placeholders'] as Map, 'installment_due': ['due'], 'warranty_ready': ['item']},
          },
        };
      },
    };

void main() {
  final en = AppLocalizationsEn(), bn = AppLocalizationsBn();

  group('what is found', () {
    List<String> found(String query, {StoreContext? store, AppLocalizations? l10n}) =>
        [for (final e in searchApp(l10n ?? en, store ?? _shop(), query)) '${e.title}${e.isSetting ? ' (setting)' : ''}'];

    test('a feature and its settings, by name, in either script', () {
      expect(found('installment'), containsAll(['Installments', 'Installment settings', 'An installment every (setting)', 'Paid off in (setting)']));
      expect(found('কিস্তি', l10n: bn), contains('কিস্তি'));
      expect(found('kisti', l10n: bn), contains('কিস্তি'));
      expect(found('theme'), contains('Appearance (setting)'));
      expect(found('ডার্ক', l10n: bn), contains('${bn.appearance} (setting)'));
      expect(found('zzzz'), isEmpty);
    });

    test('what is named so comes before what only mentions it', () {
      final first = found('expenses').first;
      expect(first, startsWith('Expenses'));
    });

    test('staff are not shown what they cannot change', () {
      final titles = found('', store: _shop(owner: false));
      expect(titles, isNot(contains('${en.hideCost} (setting)')));
      expect(titles, isNot(contains('${en.memoDesign} (setting)')));
      expect(titles, isNot(contains('${en.billPartiesTitle} (setting)')));
      expect(titles, contains('${en.language} (setting)'));
    });

    test('every setting says what it is, in both languages', () {
      for (final l10n in [en, bn]) {
        for (final setting in appSettings(l10n, _shop())) {
          expect(settingHelp(l10n, setting.title), isNotEmpty, reason: '${setting.page}: ${setting.title}');
        }
      }
      expect(settingHelp(bn, bn.appLock), isNot(settingHelp(en, en.appLock)));
    });

    test('each setting once on its page', () {
      final seen = <String>{};
      for (final setting in appSettings(en, _shop())) {
        expect(seen.add('${setting.page}: ${setting.title}'), isTrue, reason: '${setting.page}: ${setting.title}');
      }
    });
  });

  testWidgets('More has it on top; a result says which it is and opens at the setting', (tester) async {
    final router = await pumpRoutedApp(tester, store: _shop(), routes: routes(), size: const Size(412, 900));
    router.go('/more');
    await settleApp(tester);
    await tester.enterText(find.byType(TextField).first, 'beep');
    await settleApp(tester);
    expect(find.text(en.beepOnScan), findsOneWidget);
    expect(find.text('Setting'), findsOneWidget);
    expect(find.text(en.signOut), findsNothing);
    await tester.tap(find.text(en.beepOnScan));
    await settleApp(tester);
    expect(_mark(), findsNothing); // It never takes the tap meant for the switch.
    expect(find.descendant(of: find.byType(SettingFinder), matching: find.byType(Positioned)), findsWidgets);
    // Right there to switch.
    final row = find.ancestor(of: find.text(en.beepOnScan), matching: find.byType(SettingsSwitchRow));
    final before = tester.widget<SettingsSwitchRow>(row).value;
    await tester.tap(row);
    await settleApp(tester);
    expect(tester.widget<SettingsSwitchRow>(row).value, !before);
    // The "?" says what it is; so does holding the row, which switches nothing.
    await tester.tap(find.descendant(of: row, matching: find.byType(SettingHelpButton)));
    await settleApp(tester);
    expect(find.text(en.helpBeepOnScan), findsOneWidget);
    await tester.tapAt(const Offset(200, 10));
    await settleApp(tester);
    expect(find.text(en.helpBeepOnScan), findsNothing);
    await tester.longPress(find.text(en.beepOnScan));
    await settleApp(tester);
    expect(find.text(en.helpBeepOnScan), findsOneWidget);
    expect(tester.widget<SettingsSwitchRow>(row).value, !before);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('every setting is on the page it names, under that name', (tester) async {
    final router = await pumpRoutedApp(tester, store: _shop(), routes: _answers(), size: const Size(412, 900));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('net.nfet.printing'), (_) async => null);
    // Shown only once the server says the account has them.
    final account = {en.mobileNumber, en.passwordLabel};
    final lost = <String>[];
    for (final setting in appSettings(en, _shop(), bluetooth: false)) {
      if (!Uri.parse(setting.route).queryParameters.containsKey('at') || account.contains(setting.title)) continue;
      unawaited(router.push(setting.route));
      await settleApp(tester);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final shown = find.descendant(
        of: find.byType(SettingFinder),
        matching: find.byWidgetPredicate((w) => w is Text && (w.data == setting.title || w.data == setting.title.toUpperCase())),
      );
      if (shown.evaluate().isEmpty || tester.getCenter(shown.last).dy > 900 || tester.getCenter(shown.last).dy < 0) lost.add('${setting.page}: ${setting.title}');
      router.pop();
      await settleApp(tester);
    }
    expect(lost, isEmpty);
  });
}
