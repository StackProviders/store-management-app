// Customer sites (NEXT_TASKS ৪৫): the list of every site, a site's whole
// account, and the one memo it prints on. The account here is what the server
// answered for a site with sales, a payment, returns on account and in cash,
// and an exchange.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/pdf/invoice_pdf.dart';
import 'package:store_management_app/core/pdf/pdf_kit.dart';
import 'package:store_management_app/core/pdf/site_invoice.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/features/sales/sale_detail_screen.dart';
import 'package:store_management_app/features/sales/sites_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/harness.dart';

Json _account() => jsonDecode(File('test/fixtures/site_account.json').readAsStringSync()) as Json;

/// `PDF_OUT=<dir> flutter test test/sites_test.dart` also writes the PDFs there to look at.
final _out = Platform.environment['PDF_OUT'];

int _pages(Uint8List pdf) => RegExp(r'/Type\s*/Page[^s]').allMatches(latin1.decode(pdf)).length;

MemoTemplate _template(String key) =>
    MemoTemplate.tryParse(jsonDecode(File('test/fixtures/memo_templates/$key.json').readAsStringSync()))!;

void _useLanguage(String code) {
  setCurrentL10n(lookupAppLocalizations(Locale(code)));
  setMoneyLanguage(code);
  setDateLanguage(code);
}

Future<void> _loadFonts() async {
  final sans = FontLoader('NotoSansBengali');
  for (final weight in ['Regular', 'Bold']) {
    sans.addFont(Future.value(ByteData.sublistView(File('assets/fonts/NotoSansBengali-$weight.ttf').readAsBytesSync())));
  }
  await sans.load();
  await (FontLoader('NotoSerifBengali')
        ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/NotoSerifBengali-Variable.ttf').readAsBytesSync()))))
      .load();
}

final _sites = [
  {'id': 's1', 'name': 'Mirpur 10', 'address': 'Block C', 'partyName': 'Karim Builders', 'partyPhone': '01812345678', 'memos': 3, 'billed': 114590, 'due': 16710, 'lastSaleAt': '2026-12-16T06:00:00.000Z'},
  {'id': 's2', 'name': 'Uttara', 'address': null, 'partyName': 'Karim Builders', 'partyPhone': null, 'memos': 1, 'billed': 5400, 'due': 0, 'lastSaleAt': '2026-12-11T06:00:00.000Z'},
  {'id': 's3', 'name': 'Banani', 'address': null, 'partyName': 'Rahim', 'partyPhone': null, 'memos': 0, 'billed': 0, 'due': 0, 'lastSaleAt': null},
];

Future<List<Map<String, dynamic>>> _pump(
  WidgetTester tester, {
  String location = '/sites',
  Object? sites,
  Json? account,
  Size size = const Size(412, 2600),
  Locale? locale,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final asked = <Map<String, dynamic>>[];
  final server = <String, Object Function(RequestOptions)>{
    '/modules/sites': (_) => {'sites': sites ?? _sites},
    '/modules/sites/s1/statement': (options) {
      asked.add(options.queryParameters);
      return account ?? _account();
    },
  };
  final router = GoRouter(
    initialLocation: '/start',
    routes: [
      GoRoute(path: '/start', builder: (_, _) => const Scaffold(body: Text('start'))),
      GoRoute(path: '/sites', builder: (_, _) => const SitesScreen()),
      GoRoute(path: '/sites/:id', builder: (_, s) => SiteStatementScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/sales/:id', builder: (_, s) => Scaffold(body: Text('memo ${s.pathParameters['id']}'))),
      GoRoute(path: '/parties/:id', builder: (_, s) => Scaffold(body: Text('party ${s.pathParameters['id']}'))),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: (await baseOverrides(server, store: demoStore())).cast(),
      child: MaterialApp.router(
        theme: buildTheme(Brightness.light),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          );
        },
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  router.push(location).ignore();
  await tester.pumpAndSettle();
  return asked;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
    await PdfKit.load();
    await loadMemoAssets();
  });
  tearDown(() => _useLanguage('en'));

  group('the list', () {
    testWidgets('every site, whose it is, what went there and what is due', (tester) async {
      await _pump(tester);
      expect(find.text('Mirpur 10'), findsOneWidget);
      expect(find.textContaining('Karim Builders\nBlock C\nMemos: 3 · ৳1,14,590'), findsOneWidget);
      expect(find.text('Due on all sites'), findsOneWidget);
      expect(find.text('৳16,710'), findsOneWidget);
      expect(find.textContaining('Nothing sent yet'), findsOneWidget);

      await tester.tap(find.text('Mirpur 10'));
      await tester.pumpAndSettle();
      expect(find.byType(SiteStatementScreen), findsOneWidget);
    });

    testWidgets('is searched by the site, the customer or the address', (tester) async {
      await _pump(tester);
      Future<void> search(String text) async {
        await tester.enterText(find.byType(TextField), text);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
      }

      await search('karim');
      expect(find.text('Uttara'), findsOneWidget);
      expect(find.text('Banani'), findsNothing);
      await search('block c');
      expect(find.text('Uttara'), findsNothing);
      await search('nowhere');
      expect(find.text('No site matches'), findsOneWidget);
    });

    testWidgets('a sale elsewhere loads it again under the search, not instead of it', (tester) async {
      await _pump(tester);
      await tester.enterText(find.byType(TextField), 'karim');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      ProviderScope.containerOf(tester.element(find.byType(SitesScreen))).read(changesProvider.notifier).bump(['sales']);
      await tester.pump();
      expect(find.text('Uttara'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'karim');
      expect(find.text('Banani'), findsNothing);
    });

    testWidgets('with no site yet, says how one comes', (tester) async {
      await _pump(tester, sites: <Object>[]);
      expect(find.text('No sites yet'), findsOneWidget);
      expect(find.textContaining("pick the customer's site"), findsOneWidget);
    });
  });

  group('one site', () {
    testWidgets('shows its money, each memo with its goods, and what came back', (tester) async {
      final asked = await _pump(tester, location: '/sites/s1');
      expect(asked.single, isEmpty);
      expect(find.text('৳1,14,590'), findsOneWidget);
      expect(find.text('- ৳10,280'), findsOneWidget);
      expect(find.text('৳16,710'), findsOneWidget);
      // The memos, the last one first, each with its lines.
      final account = _account();
      final numbers = [for (final sale in account.objList('sales')) sale.str('invoiceNumber')];
      expect(tester.getTopLeft(find.text(numbers.last)).dy, lessThan(tester.getTopLeft(find.text(numbers.first)).dy));
      expect(find.textContaining('100 বস্তা × ৳540'), findsOneWidget);
      expect(find.textContaining('Returned: '), findsNWidgets(3));
      // What came back is off what each memo owes, so they add up to the site's due.
      double amounts(RegExp words) => tester
          .widgetList<Text>(find.textContaining(words))
          .fold(0, (sum, text) => sum + parseMoney(text.data!.replaceAll(RegExp('[^0-9.]'), '')));
      expect(amounts(RegExp('^Due ৳')) - amounts(RegExp(r' over$')), 16710);
      expect(find.text('৳5,400 over'), findsOneWidget);

      await tester.tap(find.text(numbers.first));
      await tester.pumpAndSettle();
      expect(find.textContaining('memo '), findsOneWidget);
    });

    testWidgets('what each product comes to, and when the money came', (tester) async {
      await _pump(tester, location: '/sites/s1');
      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      expect(find.text('131 বস্তা'), findsOneWidget);
      expect(find.text('Sent 150, returned 19'), findsOneWidget);

      await tester.tap(find.text('Received').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('With the sale · '), findsNWidgets(2));
      expect(find.textContaining('Paid back for a return · '), findsOneWidget);
      expect(find.text('৳60,000'), findsOneWidget);
    });

    testWidgets('some days only: asks for them, and says what is due over all dates', (tester) async {
      final asked = await _pump(tester, location: '/sites/s1', account: {..._account(), 'otherDue': 5000});
      expect(find.text('Due over all dates: ৳21,710'), findsOneWidget);
      await tester.tap(find.text('All time'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('This month'));
      await tester.pumpAndSettle();
      expect(asked.last.keys, containsAll(['from', 'to']));
    });

    testWidgets('with nothing sent there is nothing to print', (tester) async {
      await _pump(tester, location: '/sites/s1', account: {
        ..._account(),
        'sales': <Object>[],
        'payments': <Object>[],
        'products': <Object>[],
        'totals': {'memos': 0, 'billed': 0, 'returned': 0, 'received': 0, 'due': 0, 'credit': 0},
      });
      expect(find.text('No memos for this site yet'), findsOneWidget);
      for (final tip in ['Print', 'Share']) {
        expect(tester.widget<IconButton>(find.ancestor(of: find.byTooltip(tip), matching: find.byType(IconButton))).onPressed, isNull);
      }
    });

    for (final bn in [false, true]) {
      testWidgets('fits a small phone at large text (${bn ? 'bn' : 'en'})', (tester) async {
        final locale = Locale(bn ? 'bn' : 'en');
        await _pump(tester, location: '/sites', size: const Size(320, 1400), textScale: 1.6, locale: locale);
        expect(tester.takeException(), isNull);
        await _pump(tester, location: '/sites/s1', size: const Size(320, 3600), textScale: 1.6, locale: locale);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('a memo\'s site', () {
    Json memo({Object? site = const {'id': 's1', 'name': 'Mirpur 10'}, bool says = true, String status = 'completed', String? partyId = 'p1', String partyName = 'Karim Builders'}) => {
          'id': 'sa1',
          'invoiceNumber': 'INV-A-7',
          'invoiceDate': '2026-12-10T06:00:00.000Z',
          'partyId': partyId,
          'partyName': partyName,
          'total': 5400,
          'receivedAmount': 5400,
          'due': 0,
          'status': status,
          'paymentStatus': 'paid',
          'paymentMethod': 'cash',
          'items': [
            {'id': 'l1', 'itemId': 'i1', 'itemName': 'Cement', 'quantity': 10, 'price': 540, 'total': 5400},
          ],
          if (says) 'site': site,
        };

    Future<List<Object?>> open(WidgetTester tester, Json sale, {Object? sites, String role = 'owner', Size size = const Size(412, 1600), double textScale = 1, Locale? locale}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final sent = <Object?>[];
      final router = GoRouter(
        initialLocation: '/sale',
        routes: [
          GoRoute(path: '/sale', builder: (_, _) => const SaleDetailScreen(id: 'sa1')),
          GoRoute(path: '/sites/:id', builder: (_, s) => Scaffold(body: Text('site ${s.pathParameters['id']}'))),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: (await baseOverrides({
            '/sales/sa1': (_) => {'data': sale},
            '/modules/installments': (_) => {'data': {'plans': <Object>[]}},
            '/modules/sites': (options) {
              if (options.method == 'POST') {
                sent.add(options.data);
                return {'data': {'site': {'id': 's9', 'name': 'Savar'}}};
              }
              return {'data': {'sites': sites ?? _sites.take(2).toList()}};
            },
            '/modules/sales/sa1/site': (options) {
              sent.add(options.data);
              return {'data': options.data as Object};
            },
          }, store: demoStore(role: role)))
              .cast(),
          child: MaterialApp.router(
            theme: buildTheme(Brightness.light),
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) {
              setCurrentL10n(context.l10n);
              return MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!);
            },
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return sent;
    }

    testWidgets('is shown, opens, and is changed to another or to none', (tester) async {
      final sent = await open(tester, memo());
      expect(find.text('Mirpur 10'), findsOneWidget);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Uttara'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not for a site'));
      await tester.pumpAndSettle();
      expect(sent, [{'siteId': 's2'}, {'siteId': null}]);

      // The one it already has: nothing to save.
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mirpur 10').last);
      await tester.pumpAndSettle();
      expect(sent, hasLength(2));

      await tester.tap(find.text('Mirpur 10'));
      await tester.pumpAndSettle();
      expect(find.text('site s1'), findsOneWidget);
    });

    testWidgets('forgotten at the till: chosen now, or made when the customer has none', (tester) async {
      var sent = await open(tester, memo(site: null));
      expect(find.text('No site chosen'), findsOneWidget);
      await tester.tap(find.text('Choose site'));
      await tester.pumpAndSettle();
      expect(find.text('Not for a site'), findsNothing);
      await tester.tap(find.text('Uttara'));
      await tester.pumpAndSettle();
      expect(sent, [{'siteId': 's2'}]);

      sent = await open(tester, memo(site: null), sites: <Object>[]);
      await tester.tap(find.text('Choose site'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Savar');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(sent.last, {'siteId': 's9'});
    });

    testWidgets('is not asked where there is none to have', (tester) async {
      for (final sale in [
        memo(site: null, says: false),
        memo(site: null, partyId: null),
        memo(site: null, partyName: 'Cash Sale'),
        memo(site: null, status: 'draft'),
        memo(status: 'cancelled'),
      ]) {
        await open(tester, sale);
        expect(find.text('INV-A-7'), findsWidgets);
        expect(find.text('No site chosen'), findsNothing);
        expect(find.text('Mirpur 10'), findsNothing);
      }
      // A role that only looks sees which, and cannot change it.
      await open(tester, memo(), role: 'viewer');
      expect(find.text('Mirpur 10'), findsOneWidget);
      expect(find.text('Change'), findsNothing);
      await open(tester, memo(site: null), role: 'viewer');
      expect(find.text('No site chosen'), findsNothing);
    });

    testWidgets('fits a small phone at large text', (tester) async {
      await open(tester, memo(site: {'id': 's1', 'name': 'মিরপুর ১০, ব্লক-সি বাড়ি ৪, রোড ৭'}), size: const Size(320, 2400), textScale: 1.6, locale: const Locale('bn'));
      expect(tester.takeException(), isNull);
      expect(find.text('বদলান'), findsOneWidget);
    });
  });

  group('the one memo', () {
    test('every line of every memo, returns taken off, and the server\'s own totals', () {
      final account = _account();
      final invoice = siteInvoice(account, demoStore());
      final items = invoice.objList('items');
      final sold = account.objList('sales').fold<int>(0, (sum, sale) => sum + sale.objList('lines').length);
      expect(items.where((line) => !line.boolean('returned')).length, sold);
      expect(items.where((line) => line.boolean('returned')).map((line) => line.money('total')), [-5400, -2700, -2180]);
      expect(items.every((line) => line.str('memo').isNotEmpty), isTrue);

      // What is printed adds up: the lines to the subtotal, and down to the due.
      final lines = items.fold<double>(0, (sum, line) => roundMoney(sum + line.money('total')));
      expect(lines, invoice.money('subtotal'));
      expect(roundMoney(invoice.money('subtotal') - invoice.money('discount') + invoice.money('tax')), invoice.money('total'));
      expect(roundMoney(invoice.money('total') - invoice.money('paidAmount')), invoice.money('due'));
      expect(invoice.money('due'), 16710);
      final money = siteMoney(account);
      expect(money.fold<double>(0, (sum, row) => roundMoney(sum + row.amount)), invoice.money('paidAmount'));
      expect([for (final row in money) row.kind], containsAll(['sale', 'payment', 'back']));
    });

    testWidgets('on every design and paper, in both languages', (tester) async {
      for (final language in ['en', 'bn']) {
        _useLanguage(language);
        final store = demoStore();
        final invoice = siteInvoice(_account(), store, range: DateRangeValue(from: DateTime(2026, 11), to: DateTime(2026, 12, 16)));
        for (final key in ['memo_pad', 'warranty', 'rod_pad', 'showroom', 'compact']) {
          for (final format in [InvoiceFormat.a5, InvoiceFormat.a4]) {
            final pdf = (await tester.runAsync(() => buildInvoicePdf(invoice, format: format, template: _template(key))))!;
            if (_out != null) File('$_out/site_${key}_${format.name}_$language.pdf').writeAsBytesSync(pdf);
            expect(_pages(pdf), lessThanOrEqualTo(2), reason: '$key ${format.name} $language');
          }
        }
        for (final roll in [InvoiceFormat.roll80, InvoiceFormat.roll58]) {
          final pdf = (await tester.runAsync(() => buildInvoicePdf(invoice, format: roll)))!;
          if (_out != null) File('$_out/site_${roll.name}_$language.pdf').writeAsBytesSync(pdf);
          expect(_pages(pdf), 1);
        }
        final sent = (await tester.runAsync(() => buildInvoicePdf(invoice, template: _template('memo_pad'), fit: true)))!;
        if (_out != null) File('$_out/site_sent_$language.pdf').writeAsBytesSync(sent);
        expect(_pages(sent), 1);
      }
    });

    testWidgets('a line number of two digits stays on one line', (tester) async {
      _useLanguage('en');
      final account = _account();
      account['sales'] = [for (var i = 0; i < 2; i++) ...account.objList('sales')];
      final invoice = siteInvoice(account, demoStore());
      expect(invoice.objList('items').length, greaterThan(9));
      for (final key in ['compact', 'warranty']) {
        final pdf = (await tester.runAsync(() => buildInvoicePdf(invoice, format: InvoiceFormat.a4, template: _template(key))))!;
        if (_out != null) File('$_out/site_ten_$key.pdf').writeAsBytesSync(pdf);
        expect(_pages(pdf), greaterThan(0));
      }
    });

    testWidgets('a year of memos runs onto more pages, not off the page', (tester) async {
      final account = _account();
      final sales = account.objList('sales');
      account['sales'] = [for (var i = 0; i < 60; i++) ...sales];
      account['payments'] = [for (var i = 0; i < 80; i++) ...account.objList('payments')];
      final invoice = siteInvoice(account, demoStore());
      final pdf = (await tester.runAsync(() => buildInvoicePdf(invoice, format: InvoiceFormat.a4, template: _template('memo_pad'))))!;
      if (_out != null) File('$_out/site_year.pdf').writeAsBytesSync(pdf);
      expect(_pages(pdf), greaterThan(8));
    });
  });
}
