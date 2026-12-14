// Bluetooth receipt printing and WhatsApp memos (plan step 4ঘ): a phone
// with a printer chosen in App settings → Printer prints memos and money
// receipts straight to it, as a picture of the roll layout (so Bangla
// prints), and says why when it can't. After a sale it can print one copy by
// itself, and the memo goes to the customer's WhatsApp chat.
import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/pdf/documents_pdf.dart';
import 'package:store_management_app/core/pdf/invoice_pdf.dart';
import 'package:store_management_app/core/pdf/pdf_kit.dart';
import 'package:store_management_app/core/print/bluetooth_printer.dart';
import 'package:store_management_app/core/print/escpos.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/share/whatsapp.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/features/account/account_screens.dart';
import 'package:store_management_app/features/payments/payment_screens.dart';
import 'package:store_management_app/features/printer/printer_screens.dart';
import 'package:store_management_app/features/sales/sale_detail_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

typedef Routes = Map<String, Object Function(RequestOptions)>;

/// [width] × [height] pixels, white except where [black] says.
Uint8List _picture(int width, int height, bool Function(int x, int y) black) {
  final rgba = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      final v = black(x, y) ? 0 : 255;
      rgba
        ..[i] = v
        ..[i + 1] = v
        ..[i + 2] = v
        ..[i + 3] = 255;
    }
  }
  return rgba;
}

/// The `GS v 0` blocks in [bytes]: (bytes a row, rows, the dots).
List<(int, int, List<int>)> _rasters(Uint8List bytes) {
  final blocks = <(int, int, List<int>)>[];
  var i = 2; // after ESC @
  while (i + 8 <= bytes.length && bytes[i] == 0x1D && bytes[i + 1] == 0x76) {
    final across = bytes[i + 4] | bytes[i + 5] << 8;
    final rows = bytes[i + 6] | bytes[i + 7] << 8;
    blocks.add((across, rows, bytes.sublist(i + 8, i + 8 + across * rows)));
    i += 8 + across * rows;
  }
  return blocks;
}

/// The phone's Bluetooth, as a test wants it.
class _FakeChannel implements PrinterChannel {
  _FakeChannel({this.available = true, this.enabled = true, this.permitted = true, this.grant = true, this.devices = const []});

  bool available;
  bool enabled;
  bool permitted;
  final bool grant;
  final List<PairedPrinter> devices;
  final asked = <String>[];
  final sent = <(String, Uint8List)>[];

  @override
  Future<BluetoothStatus> status() async => BluetoothStatus(available: available, enabled: enabled, permitted: permitted);

  @override
  Future<bool> requestPermission() async {
    asked.add('permission');
    permitted = grant;
    return grant;
  }

  @override
  Future<List<PairedPrinter>> paired() async => devices;

  @override
  Future<void> send(String address, Uint8List bytes) async => sent.add((address, bytes));

  @override
  Future<void> openBluetoothSettings() async => asked.add('settings');
}

/// Stands in for the printer itself: records each print, and fails with the
/// next of [failures] while there are any.
class _FakePrinter extends ReceiptPrinter {
  _FakePrinter(super.ref, this.log, [List<String>? failures]) : failures = failures ?? [];
  final List<String> log;
  final List<String> failures;

  @override
  Future<void> print(Future<Uint8List> Function(InvoiceFormat format) build) async {
    log.add('print');
    if (failures.isNotEmpty) throw PrinterException(failures.removeAt(0));
  }
}

class _FakeWhatsApp implements WhatsAppChannel {
  _FakeWhatsApp(this.installed);
  final List<WhatsAppApp> installed;
  final sent = <(String, WhatsAppApp, String?, int)>[];

  @override
  Future<List<WhatsAppApp>> apps() async => installed;

  @override
  Future<bool> sendPdf(Uint8List bytes, {required String filename, required WhatsAppApp app, String? number}) async {
    sent.add((filename, app, number, bytes.length));
    return true;
  }
}

/// A printer chosen on this phone, as App settings → Printer saves it.
Map<String, Object> _printerPrefs({bool autoPrint = false}) => {
      'printer.address': '66:22:01:AA:BB:CC',
      'printer.name': 'MTP-II',
      'printer.paper': 'mm58',
      'printer.autoPrint': autoPrint,
    };

/// [screen] on a router that says where a tap went.
Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  Routes? extraRoutes,
  Map<String, Object> prefs = const {},
  List<Object> extra = const [],
}) async {
  tester.view.physicalSize = const Size(412, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final overrides = await baseOverrides({...routes(), ...?extraRoutes}, prefs: prefs);
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => screen),
    GoRoute(path: '/:a', builder: (_, state) => Scaffold(body: Text('opened ${state.uri}'))),
    GoRoute(path: '/:a/:b', builder: (_, state) => Scaffold(body: Text('opened ${state.uri}'))),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      // A fresh phone each time, even when one test pumps twice.
      key: UniqueKey(),
      overrides: [...overrides, ...extra].cast(),
      child: MaterialApp.router(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
      ),
    ),
  );
  await settleApp(tester);
}

void _useLanguage(String code) {
  setCurrentL10n(lookupAppLocalizations(Locale(code)));
  setMoneyLanguage(code);
  setDateLanguage(code);
}

/// Lets the memo's PDF be made (real time) until [done], for at most 20 s.
/// Up to 80 s of real time: a memo PDF draws its headings as pictures
/// (memo templates), which takes long on a busy test machine.
Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 400 && !done(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  await settleApp(tester);
}

void main() {
  // The PDF fonts are loaded once and kept: load them here, on the real
  // clock, not inside the first test's fake one, where a later test would
  // wait on them forever.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PdfKit.load();
  });

  group('ESC/POS', () {
    test('a picture becomes rows of dots, then the paper feeds and is cut', () {
      // 16 dots across: the left half black on both rows.
      final bytes = escPosImage(_picture(16, 2, (x, _) => x < 8), 16, 2, dots: 16);
      expect(bytes.sublist(0, 2), [0x1B, 0x40], reason: 'starts clean');
      final blocks = _rasters(bytes);
      expect(blocks, hasLength(1));
      expect(blocks.single.$1, 2, reason: '16 dots are 2 bytes a row');
      expect(blocks.single.$2, 2);
      expect(blocks.single.$3, [0xFF, 0x00, 0xFF, 0x00]);
      expect(bytes.sublist(bytes.length - 7), [0x1B, 0x64, 0x04, 0x1D, 0x56, 0x42, 0x00], reason: 'feed past the tear bar, then cut');
    });

    test('blank paper at the bottom is not printed, and a long receipt goes in bands', () {
      // Ink on rows 0–4 of 10; bands of 2 rows.
      final bytes = escPosImage(_picture(8, 10, (x, y) => y < 5 && x == 0), 8, 10, dots: 8, band: 2);
      final blocks = _rasters(bytes);
      expect([for (final b in blocks) b.$2], [2, 2, 1], reason: '5 rows with ink, in bands of 2');
      expect([for (final b in blocks) ...b.$3], List.filled(5, 0x80));
    });

    test("a wider picture is drawn to the printer's width; see-through is paper", () {
      // 32 px across onto 16 dots: every 2×2 block of pixels is one dot.
      final rgba = _picture(32, 4, (x, _) => x >= 16);
      // The left half see-through black: paper, so blank.
      for (var i = 0; i < rgba.length; i += 4) {
        if ((i ~/ 4) % 32 < 16) {
          rgba
            ..[i] = 0
            ..[i + 1] = 0
            ..[i + 2] = 0
            ..[i + 3] = 0;
        }
      }
      final blocks = _rasters(escPosImage(rgba, 32, 4, dots: 16));
      expect(blocks.single.$2, 2, reason: 'half as many rows too');
      expect(blocks.single.$3, [0x00, 0xFF, 0x00, 0xFF]);
    });
  });

  group('receipts for the roll', () {
    tearDown(() => _useLanguage('en'));

    testWidgets('a money receipt and the test print are made on 58 and 80 mm, Bangla drawn as pictures', (tester) async {
      for (final language in ['en', 'bn']) {
        _useLanguage(language);
        for (final format in [InvoiceFormat.roll58, InvoiceFormat.roll80]) {
          final receipt = (await tester.runAsync(
            () => buildPaymentReceiptPdf(Payment.fromJson(payments()[1]), storeName: 'Shakib Electronics', storeContact: '01711-000000', format: format),
          ))!;
          expect(String.fromCharCodes(receipt.take(5)), '%PDF-');
          final page = (await tester.runAsync(() => buildTestPrintPdf(storeName: 'Shakib Electronics', printerName: 'MTP-II', format: format)))!;
          expect(String.fromCharCodes(page.take(5)), '%PDF-');
          // The Bangla check line: what a printer with no Bangla font of its own still prints.
          expect(RegExp(r'/Subtype\s*/Image').allMatches(String.fromCharCodes(page)), isNotEmpty);
        }
      }
    });
  });

  group('WhatsApp numbers', () {
    test('a Bangladeshi mobile however it was typed, or a number with its own country code', () {
      expect(whatsAppNumber('01711-223344'), '8801711223344');
      expect(whatsAppNumber('+880 1711 223344'), '8801711223344');
      expect(whatsAppNumber('০১৭১১২২৩৩৪৪'), '8801711223344');
      expect(whatsAppNumber('+44 7700 900123'), '447700900123');
      expect(whatsAppNumber('0044 7700 900123'), '447700900123');
      // Nothing WhatsApp could address: it asks which chat instead.
      expect(whatsAppNumber('12345'), isNull);
      expect(whatsAppNumber('02-9881234'), isNull);
      expect(whatsAppNumber(null), isNull);
    });
  });

  group('the receipt printer', () {
    Future<(ProviderContainer, _FakeChannel, List<Object>)> make(_FakeChannel channel, {Map<String, Object>? prefs}) async {
      SharedPreferences.setMockInitialValues(prefs ?? _printerPrefs());
      final preferences = await SharedPreferences.getInstance();
      final drawn = <Object>[];
      final container = ProviderContainer(overrides: [
        preferencesProvider.overrideWithValue(preferences),
        printerChannelProvider.overrideWithValue(channel),
        pdfRasterizerProvider.overrideWithValue((pdf, dpi) async {
          drawn.add(dpi);
          return RasterImage(_picture(PrinterDots.roll58, 3, (x, _) => x < 8), PrinterDots.roll58, 3);
        }),
      ]);
      addTearDown(container.dispose);
      return (container, channel, drawn);
    }

    test('draws the roll layout at the head width and sends it to the chosen printer', () async {
      final (container, channel, drawn) = await make(_FakeChannel());
      final asked = <InvoiceFormat>[];
      await container.read(receiptPrinterProvider).print((format) async {
        asked.add(format);
        return Uint8List.fromList([1, 2, 3]);
      });
      expect(asked, [InvoiceFormat.roll58]);
      // 384 dots across a 57 mm page.
      expect(drawn.single as double, closeTo(PrinterDots.roll58 * 72 / InvoiceFormat.roll58.page.width, 0.001));
      final (address, bytes) = channel.sent.single;
      expect(address, '66:22:01:AA:BB:CC');
      expect(_rasters(bytes).single.$1, 48, reason: '384 dots are 48 bytes a row');
    });

    test('80 mm paper prints the 80 mm layout', () async {
      final (container, _, _) = await make(_FakeChannel(), prefs: {..._printerPrefs(), 'printer.paper': 'mm80'});
      final asked = <InvoiceFormat>[];
      await container.read(receiptPrinterProvider).print((format) async {
        asked.add(format);
        return Uint8List(0);
      });
      expect(asked, [InvoiceFormat.roll80]);
    });

    test('asks for "Nearby devices" first, and says why it cannot print', () async {
      final (container, channel, _) = await make(_FakeChannel(permitted: false));
      await container.read(receiptPrinterProvider).print((_) async => Uint8List(0));
      expect(channel.asked, ['permission']);
      expect(channel.sent, hasLength(1));

      Future<String> code(_FakeChannel channel, {Map<String, Object>? prefs}) async {
        final (container, _, _) = await make(channel, prefs: prefs);
        try {
          await container.read(receiptPrinterProvider).print((_) async => Uint8List(0));
          return 'printed';
        } on PrinterException catch (error) {
          return error.code;
        }
      }

      expect(await code(_FakeChannel(permitted: false, grant: false)), 'NO_PERMISSION');
      expect(await code(_FakeChannel(enabled: false)), 'BT_OFF');
      expect(await code(_FakeChannel(available: false)), 'NO_BLUETOOTH');
      expect(await code(_FakeChannel(), prefs: const {}), 'NO_PRINTER');
    });
  });

  group('on screen', () {
    testWidgets('App settings offers the printer only where Bluetooth printing is built', (tester) async {
      await _pump(tester, const AppSettingsScreen(), extra: [bluetoothPrintingSupportedProvider.overrideWithValue(true)]);
      await tester.scrollUntilVisible(find.text('Bluetooth printer'), 200);
      expect(find.text("Not chosen · Print uses the phone's print menu"), findsOneWidget);
      await tester.tap(find.text('Bluetooth printer'));
      await settleApp(tester);
      expect(find.text('opened /settings/printer'), findsOneWidget);

      await _pump(tester, const AppSettingsScreen(), extra: [bluetoothPrintingSupportedProvider.overrideWithValue(false)]);
      expect(find.text('Bluetooth printer'), findsNothing);
    });

    testWidgets('the printer is chosen from the paired list, with its paper, the copy after a sale and a test print', (tester) async {
      final channel = _FakeChannel(devices: const [
        PairedPrinter(name: 'MTP-II', address: '66:22:01:AA:BB:CC', isPrinter: true),
        PairedPrinter(name: 'Rahim Buds', address: '11:22:33:44:55:66'),
      ]);
      final log = <String>[];
      await _pump(tester, const PrinterSettingsScreen(), extra: [
        printerChannelProvider.overrideWithValue(channel),
        receiptPrinterProvider.overrideWith((ref) => _FakePrinter(ref, log)),
      ]);
      expect(find.text('MTP-II'), findsOneWidget);
      expect(find.text('Rahim Buds'), findsOneWidget);
      // Nothing chosen yet: no copy after a sale, no test print.
      final testPrint = find.ancestor(of: find.text('Test print'), matching: find.byWidgetPredicate((w) => w is FilledButton));
      expect(tester.widget<FilledButton>(testPrint).onPressed, isNull);

      await tester.tap(find.text('MTP-II'));
      await settleApp(tester);
      final container = ProviderScope.containerOf(tester.element(find.byType(PrinterSettingsScreen)));
      final prefs = container.read(preferencesProvider);
      expect(prefs.getString('printer.address'), '66:22:01:AA:BB:CC');
      expect(prefs.getString('printer.name'), 'MTP-II');

      await tester.tap(find.text('80 mm'));
      await settleApp(tester);
      expect(prefs.getString('printer.paper'), 'mm80');

      await tester.tap(find.text('Print each memo after the sale'));
      await settleApp(tester);
      expect(prefs.getBool('printer.autoPrint'), isTrue);

      await tester.tap(find.text('Test print'));
      await settleApp(tester);
      expect(log, ['print']);
      expect(find.text('Sent to the printer'), findsOneWidget);

      // Pairing happens in the phone's own Bluetooth settings.
      await tester.tap(find.text('Pair a new printer'));
      await settleApp(tester);
      expect(channel.asked, ['settings']);

      await tester.tap(find.text('Stop using this printer'));
      await settleApp(tester);
      expect(prefs.getString('printer.address'), isNull);
      expect(prefs.getBool('printer.autoPrint'), isNull);
    });

    testWidgets('without "Nearby devices" it asks; with Bluetooth off it says so', (tester) async {
      final channel = _FakeChannel(permitted: false, devices: const [PairedPrinter(name: 'MTP-II', address: '66:22:01:AA:BB:CC')]);
      await _pump(tester, const PrinterSettingsScreen(), extra: [printerChannelProvider.overrideWithValue(channel)]);
      expect(find.text('Allow "Nearby devices" so the app can reach the printer.'), findsOneWidget);
      expect(find.text('MTP-II'), findsNothing, reason: 'Android says nothing about paired devices without it');
      await tester.tap(find.text('Allow'));
      await settleApp(tester);
      expect(channel.asked, ['permission']);
      expect(find.text('MTP-II'), findsOneWidget);

      await _pump(tester, const PrinterSettingsScreen(), extra: [printerChannelProvider.overrideWithValue(_FakeChannel(enabled: false))]);
      expect(find.text('Bluetooth is off on this phone.'), findsOneWidget);
      expect(find.text('Bluetooth settings'), findsOneWidget);
    });

    testWidgets('a memo prints straight to the printer; a failure says why and tries again', (tester) async {
      final log = <String>[];
      await _pump(
        tester,
        const SaleDetailScreen(id: 'sa3'),
        extraRoutes: {'/sales/sa3/invoice': (_) => {'data': <String, Object>{'type': 'sale', 'id': 'sa3', 'referenceNumber': 'INV-1046'}}},
        prefs: _printerPrefs(),
        extra: [
          bluetoothPrintingSupportedProvider.overrideWithValue(true),
          receiptPrinterProvider.overrideWith((ref) => _FakePrinter(ref, log, ['CONNECT_FAILED'])),
        ],
      );
      await tester.tap(find.byTooltip('Print'));
      await settleApp(tester);
      expect(log, ['print']);
      expect(find.text("Didn't print"), findsOneWidget);
      expect(find.text("Couldn't reach the printer. Check that it is on, has paper and is near the phone."), findsOneWidget);
      expect(find.text('Print another way'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await settleApp(tester);
      expect(log, ['print', 'print']);
      expect(find.text('Sent to the printer'), findsOneWidget);

      // Any other paper stays one tap away.
      await tester.tap(find.byIcon(AppIcons.dotsVertical), warnIfMissed: false);
      await settleApp(tester);
      expect(find.text('Print another way'), findsOneWidget);
    });

    testWidgets('with Bluetooth off the failure offers its settings', (tester) async {
      final channel = _FakeChannel();
      await _pump(
        tester,
        const SaleDetailScreen(id: 'sa3'),
        extraRoutes: {'/sales/sa3/invoice': (_) => {'data': <String, Object>{'type': 'sale', 'id': 'sa3'}}},
        prefs: _printerPrefs(),
        extra: [
          bluetoothPrintingSupportedProvider.overrideWithValue(true),
          printerChannelProvider.overrideWithValue(channel),
          receiptPrinterProvider.overrideWith((ref) => _FakePrinter(ref, [], ['BT_OFF'])),
        ],
      );
      await tester.tap(find.byTooltip('Print'));
      await settleApp(tester);
      expect(find.text('Bluetooth is off. Turn it on and try again.'), findsOneWidget);
      await tester.tap(find.text('Bluetooth settings'));
      await settleApp(tester);
      expect(channel.asked, ['settings']);
    });

    testWidgets('without a printer the memo menu has no "Print another way"', (tester) async {
      await _pump(tester, const SaleDetailScreen(id: 'sa3'), extra: [bluetoothPrintingSupportedProvider.overrideWithValue(true)]);
      await tester.tap(find.byIcon(AppIcons.dotsVertical), warnIfMissed: false);
      await settleApp(tester);
      expect(find.text('Print another way'), findsNothing);
    });

    testWidgets('a money receipt prints on the Bluetooth printer', (tester) async {
      final log = <String>[];
      final payment = payments().first;
      final paymentRoutes = <String, Object Function(RequestOptions)>{'/payments/pay1': (_) => {'data': payment}};
      await _pump(tester, const PaymentDetailScreen(id: 'pay1'), extraRoutes: paymentRoutes, extra: [bluetoothPrintingSupportedProvider.overrideWithValue(true)]);
      expect(find.byTooltip('Print receipt'), findsNothing, reason: 'no printer chosen: Share receipt as before');

      await _pump(
        tester,
        const PaymentDetailScreen(id: 'pay1'),
        extraRoutes: paymentRoutes,
        prefs: _printerPrefs(),
        extra: [
          bluetoothPrintingSupportedProvider.overrideWithValue(true),
          receiptPrinterProvider.overrideWith((ref) => _FakePrinter(ref, log)),
        ],
      );
      await tester.tap(find.byTooltip('Print receipt'));
      await settleApp(tester);
      expect(log, ['print']);
      expect(find.text('Sent to the printer'), findsOneWidget);
    });

    testWidgets("the memo goes to the customer's own chat; with both WhatsApps it asks which", (tester) async {
      final whatsApp = _FakeWhatsApp(const [WhatsAppApp.personal, WhatsAppApp.business]);
      await _pump(
        tester,
        Scaffold(
          body: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => sendInvoiceOnWhatsApp(context, ref, () async => {
                    'type': 'sale',
                    'id': 'sa1',
                    'referenceNumber': 'INV-1041',
                    'date': '2026-10-13T09:30:00.000Z',
                    'partyName': 'Karim Traders',
                    'customerPhone': '01711-223344',
                    'items': [
                      {'id': 'l1', 'name': 'Anker 33W Charger', 'quantity': 1, 'unitPrice': 1650, 'total': 1650, 'extras': <String, String>{}},
                    ],
                    'subtotal': 1650,
                    'discount': 0,
                    'tax': 0,
                    'total': 1650,
                    'paidAmount': 1650,
                    'paymentStatus': 'paid',
                    'status': 'completed',
                  }),
              child: const Text('send'),
            ),
          ),
        ),
        extra: [
          whatsAppDirectSupportedProvider.overrideWithValue(true),
          whatsAppChannelProvider.overrideWithValue(whatsApp),
        ],
      );
      await tester.tap(find.text('send'));
      await _until(tester, () => find.text('Send with').evaluate().isNotEmpty);
      expect(find.text('Send with'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      await tester.tap(find.text('WhatsApp Business'));
      await settleApp(tester);
      final (filename, app, number, _) = whatsApp.sent.single;
      expect(filename, 'INV-1041.pdf');
      expect(app, WhatsAppApp.business);
      expect(number, '8801711223344', reason: "the customer's chat opens, the seller only taps Send");
    });

    testWidgets('after a sale one copy prints by itself, and WhatsApp sends the memo', (tester) async {
      final log = <String>[];
      final whatsApp = _FakeWhatsApp(const [WhatsAppApp.personal]);
      final base = routes();
      final list = base['/sales']!;
      final router = await pumpRoutedApp(
        tester,
        routes: {
          ...base,
          // No internet: the memo is kept on the phone, with its number.
          '/sales': (o) => o.method == 'POST' ? throw DioException(requestOptions: o, type: DioExceptionType.connectionError) : list(o),
          '/sales/memo-numbers': (_) => (201, {'data': {'numbers': ['ক-1', 'ক-2']}}),
        },
        prefs: {...posDraftPrefs(), ..._printerPrefs(autoPrint: true)},
        extra: [
          bluetoothPrintingSupportedProvider.overrideWithValue(true),
          receiptPrinterProvider.overrideWith((ref) => _FakePrinter(ref, log)),
          whatsAppDirectSupportedProvider.overrideWithValue(true),
          whatsAppChannelProvider.overrideWithValue(whatsApp),
        ],
      );
      unawaited(router.push('/pos'));
      await settleApp(tester);
      await tester.tap(find.text('Collect'));
      await settleApp(tester);
      await tester.ensureVisible(find.text('Complete sale'));
      await tester.tap(find.text('Complete sale'));
      await settleApp(tester);

      expect(find.text('Saved on this phone'), findsOneWidget);
      expect(log, ['print'], reason: 'one copy, by itself');
      expect(find.text('Printed'), findsOneWidget);
      expect(find.text('Share invoice'), findsNothing);

      await tester.tap(find.text('Send on WhatsApp'));
      await _until(tester, () => whatsApp.sent.isNotEmpty);
      final (filename, app, number, size) = whatsApp.sent.single;
      expect(filename, 'ক-1.pdf');
      expect(app, WhatsAppApp.personal);
      expect(number, isNull, reason: 'a walk-in with no number: WhatsApp asks which chat');
      expect(size, greaterThan(1000), reason: 'the memo PDF');
    });
  });
}
