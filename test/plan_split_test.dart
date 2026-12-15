// Which plan gets what (NEXT_TASKS ১১): the app prints a memo as the plan
// lets it, shows what is locked with the plan that has it, and locks nothing
// for a server from before the split.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/icons.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/pdf/invoice_pdf.dart';
import 'package:store_management_app/core/pdf/pdf_kit.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _line = 'Made with StackProvider · mystore.stackprovider.com';

const _basic = {'customBranding', 'memoTemplates', 'duePromises', 'lowStockSoon', 'dailyReport', 'sms'};
const _business = {..._basic, 'memoDesign', 'dueAutoSms', 'reportDigests'};

/// What the owner saved while on a bigger plan.
const _saved = {
  'template': 'rod_pad',
  'accentColor': '#8A3B12',
  'logoPosition': 'center',
  'language': 'bn',
  'showLogo': true,
  'footerNote': 'Come again',
};

/// A store on [plan]: `GET /stores/current` sends its settings as they print.
StoreContext _store(String plan, Set<String> features) {
  final own = features.contains('memoDesign');
  return demoStore(
    billing: StoreBilling.fromJson({'enforced': true, 'plan': plan, 'effectivePlan': plan, 'status': 'active', 'features': features.toList()}),
    invoiceSettings: InvoiceSettings.fromJson({
      ..._saved,
      'showLogo': features.contains('customBranding'),
      'template': features.contains('memoTemplates') ? 'rod_pad' : 'memo_pad',
      if (!own) ...{'accentColor': '', 'logoPosition': 'left', 'language': 'app'},
      'madeWith': own ? '' : _line,
    }),
  );
}

Future<void> _open(WidgetTester tester, String path, StoreContext store, {Map<String, Object Function(RequestOptions)> extra = const {}}) async {
  final router = await pumpRoutedApp(
    tester,
    store: store,
    size: const Size(412, 4200),
    routes: {
      ...routes(),
      '/invoice-settings': (_) => {'data': _saved},
      '/invoice-settings/templates': (_) => {'data': <Object>[]},
      ...extra,
    },
  );
  unawaited(router.push(path));
  await settleApp(tester);
}

Finder _row(String title) => find.ancestor(of: find.text(title), matching: find.byType(ListTile)).first;

Finder _lockOn(String title) => find.descendant(of: _row(title), matching: find.byIcon(AppIcons.lock));

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await PdfKit.load();
    await loadMemoAssets();
  });

  group('the plan', () {
    test('a server from before the split locks nothing new', () {
      final store = demoStore(
        billing: StoreBilling.fromJson({'enforced': true, 'plan': 'business', 'features': ['customBranding', 'duePromises', 'reportDigests']}),
      );
      for (final feature in PlanFeature.sinceSplit) {
        expect(store.has(feature), isTrue, reason: feature);
      }
      expect(store.has(PlanFeature.apiKeys), isFalse);
    });

    test('prints what is saved only as far as the plan goes', () {
      final saved = InvoiceSettings.fromJson(_saved);

      final free = _store('free', {}).printed(saved);
      expect((free.showLogo, free.template, free.accentColor, free.language, free.madeWith), (false, 'memo_pad', '', MemoLanguage.app, _line));
      expect(free.footerNote, 'Come again');

      final basic = _store('basic', _basic).printed(saved);
      expect((basic.showLogo, basic.template, basic.accentColor, basic.logoPosition, basic.madeWith), (true, 'rod_pad', '', MemoLogoPosition.left, _line));

      final business = _store('business', _business).printed(saved);
      expect((business.accentColor, business.logoPosition, business.language, business.madeWith), ('#8A3B12', MemoLogoPosition.center, MemoLanguage.bn, ''));
    });

    test('the line is never sent back with the settings', () {
      expect(_store('free', {}).invoiceSettings.toJson().containsKey('madeWith'), isFalse);
    });

    test('names the cheapest plan for each', () {
      expect(PlanFeature.cheapestPlan(PlanFeature.duePromises), 'basic');
      expect(PlanFeature.cheapestPlan(PlanFeature.lowStockSoon), 'basic');
      expect(PlanFeature.cheapestPlan(PlanFeature.memoDesign), 'business');
      expect(PlanFeature.cheapestPlan(PlanFeature.dueAutoSms), 'business');
    });
  });

  testWidgets('our line is on the sheet memo, the PDF to send and the roll receipt', (tester) async {
    final invoice = {
      'type': 'sale',
      'referenceNumber': 'INV-A-9',
      'date': '2026-12-15T06:00:00.000Z',
      'partyName': 'Karim',
      'orgName': 'Rahim Store',
      'items': [
        {'name': 'Cable', 'quantity': 1, 'unitPrice': 100, 'total': 100},
      ],
      'subtotal': 100,
      'total': 100,
      'paidAmount': 100,
      'paymentStatus': 'paid',
    };
    for (final (format, fit) in [(InvoiceFormat.a5, false), (InvoiceFormat.a5, true), (InvoiceFormat.roll80, false), (InvoiceFormat.roll58, false)]) {
      Future<int> size(String line) async => (await tester.runAsync(
            () => buildInvoicePdf(invoice, format: format, fit: fit, settings: InvoiceSettings(madeWith: line)),
          ))!
              .length;
      expect(await size(_line), greaterThan(await size('')), reason: '${format.name} fit=$fit');
    }
  });

  group('memo settings', () {
    // The live preview asks the phone to draw the PDF; there is no phone here.
    const printing = MethodChannel('net.nfet.printing');
    setUp(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(printing, (_) async => 1));
    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(printing, null));

    testWidgets('Basic picks a design; its own ink and language show the plan that has them', (tester) async {
      await _open(tester, '/invoice-settings', _store('basic', _basic));
      expect(_lockOn('Memo design'), findsNothing);
      expect(_lockOn('Ink colour'), findsOneWidget);
      expect(_lockOn('Memo language'), findsOneWidget);
      expect(find.text(_line), findsOneWidget);

      await tester.tap(_row('Ink colour'));
      await settleApp(tester);
      expect(find.textContaining('needs the Business plan'), findsWidgets);
      expect(find.text('See plans'), findsOneWidget);
    });

    testWidgets('Free prints no logo and cannot switch it on', (tester) async {
      await _open(tester, '/invoice-settings', _store('free', {}));
      expect(_lockOn('Memo design'), findsOneWidget);
      final logo = find.widgetWithText(SwitchListTile, 'Show the logo on memos');
      expect(tester.widget<SwitchListTile>(logo).value, isFalse);
      await tester.tap(logo);
      await settleApp(tester);
      expect(find.textContaining('needs the Basic plan'), findsWidgets);
    });

    testWidgets('Business has no line and no locks', (tester) async {
      await _open(tester, '/invoice-settings', _store('business', _business));
      expect(find.text(_line), findsNothing);
      expect(find.byIcon(AppIcons.lock), findsNothing);
      expect(find.text('#8A3B12'), findsOneWidget);
    });
  });

  group('notification settings', () {
    final prefs = {
      '/notifications/preferences': (RequestOptions _) => {
            'data': {
              'preferences': {'push': true, 'inapp': true, 'kinds': <String, Object>{}, 'quietHours': {'enabled': false, 'start': '22:00', 'end': '07:00'}},
              'store': {'enabled': true, 'kinds': <String, Object>{}, 'lowStockDelayMinutes': 20},
              'kinds': NotificationPrefsView.defaultKinds,
              'capabilities': {'push': true, 'schedules': true},
            },
          },
    };

    testWidgets("Basic gets the day's report and quick stock alerts; longer reports are Business", (tester) async {
      await _open(tester, '/notification-settings', _store('basic', _basic), extra: prefs);
      expect(find.text('20 minutes'), findsOneWidget);
      // The weekly and the monthly report, nothing else.
      expect(find.byIcon(AppIcons.lock), findsNWidgets(2));
      expect(find.textContaining('needs the Business plan'), findsNWidgets(2));
    });

    testWidgets('Free is told about stock once a day', (tester) async {
      await _open(tester, '/notification-settings', _store('free', {}), extra: prefs);
      expect(find.text('Once a day, at night'), findsOneWidget);
      await tester.tap(find.text('Once a day, at night'));
      await settleApp(tester);
      expect(find.textContaining('Low-stock alerts within minutes needs the Basic plan'), findsOneWidget);
    });
  });
}
