// NEXT_TASKS ৫৮: labels are gathered on one list from products and purchases,
// changed there and printed together; a size's own barcode is that size at
// the till. (How they print: labels_pdf_test.dart.)
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
// ignore: implementation_imports
import 'package:printing/src/interface.dart';
import 'package:store_management_app/app/icons.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/pdf/pdf_kit.dart';
import 'package:store_management_app/core/widgets/common.dart' show AppListRow;
import 'package:store_management_app/core/widgets/qty_stepper.dart';
import 'package:store_management_app/features/labels/labels_screen.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _shop = {
  'store': {'id': 's1', 'name': 'Rahman Fashion'},
  'role': 'owner',
  'permissions': {
    'organization': ['read', 'update'],
    'items': ['create', 'read', 'update'],
    'purchase': ['create', 'read', 'update'],
    'sales': ['create', 'read'],
    'parties': ['read'],
  },
  'shopProfile': {'type': 'clothing'},
  'modules': ['barcodeLabel', 'variants'],
};

final _panjabi = {
  'id': 'i1',
  'name': 'Cotton panjabi',
  'type': 'product',
  'status': 'active',
  'salePrice': 1250,
  'currentStock': 8,
  'stockManagement': true,
  'itemCode': '2261218409001',
  'variantFields': ['Size'],
  'variants': [
    {'id': 'v1', 'options': {'Size': 'L'}, 'label': 'L', 'code': '2261218409216', 'stock': 5, 'status': 'active'},
    {'id': 'v2', 'options': {'Size': 'XL'}, 'label': 'XL', 'stock': 3, 'status': 'active'},
  ],
};

/// A printer that prints at once, and keeps what it was given.
class _Printer extends PrintingPlatform {
  Uint8List? printed;
  PdfPageFormat? paper;

  @override
  Future<bool> layoutPdf(Object? printer, LayoutCallback onLayout, String name, PdfPageFormat format, bool dynamicLayout, bool usePrinterSettings,
      OutputType outputType, bool forceCustomPrintPaper, bool windowsModernDialog) async {
    printed = await onLayout(format);
    paper = format;
    return true;
  }

  @override
  Stream<PdfRaster> raster(Uint8List document, List<int>? pages, double dpi) => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The server's list, as it answers.
late List<Map<String, Object?>> _lines;
late Map<String, Object?> _settings;
final _sent = <(String, Map<String, Object?>)>[];

Map<String, Object> _view() => {
      'data': {'settings': _settings, 'lines': _lines},
    };

Map<String, Object Function(RequestOptions)> get _answers => {
      ...routes(),
      '/stores/current': (_) => {'data': _shop},
      '/items/i1': (_) => {'data': _panjabi},
      '/labels': (_) => _view(),
      '/labels/lines': (o) {
        final body = (o.data as Map).cast<String, Object?>();
        _sent.add(('add', body));
        for (final line in (body['lines']! as List).cast<Map<String, Object?>>()) {
          _lines = [
            ..._lines,
            {'id': 'n${_lines.length}', 'itemId': line['itemId'], 'variantId': line['variantId'], 'name': line['name'] ?? 'Cotton panjabi', 'price': line['price'] ?? 1250, 'code': '2261218409216', 'copies': line['copies'], 'day': line['day']},
          ];
        }
        return _view();
      },
      for (final id in ['a', 'b', 'c'])
        '/labels/lines/$id': (o) {
          final copies = (o.data as Map)['copies'];
          _sent.add(('copies', {id: copies}));
          _lines = [for (final line in _lines) line['id'] == id ? {...line, 'copies': copies} : line];
          return _view();
        },
      '/labels/remove': (o) {
        final ids = (o.data as Map)['ids'] as List;
        _sent.add(('remove', {'ids': ids}));
        _lines = [for (final line in _lines) if (!ids.contains(line['id'])) line];
        return _view();
      },
      '/labels/settings': (o) {
        _settings = (o.data as Map).cast();
        _sent.add(('settings', _settings));
        return {'data': _settings};
      },
    };

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder.first);
  await settleApp(tester);
}

/// Past the pause after which a change is sent.
Future<void> _later(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 700));
  await settleApp(tester);
}

Future<void> _open(WidgetTester tester, String path, {Size size = const Size(412, 3400)}) async {
  final router = await pumpRoutedApp(tester, size: size, store: StoreContext.fromJson(_shop), routes: _answers);
  unawaited(router.push(path));
  await settleApp(tester);
}

Map<String, Object?> _line(String id, String name, int copies, {String? code = '2261218409353'}) =>
    {'id': id, 'itemId': 'x$id', 'name': name, 'price': 500, 'code': code, 'copies': copies, 'day': '2026-12-18'};

void main() {
  late _Printer printer;
  setUpAll(() async {
    await loadAppFonts();
    await PdfKit.load();
  });
  setUp(() {
    _lines = [];
    _settings = {'paper': 'a4_30'};
    _sent.clear();
    demoCatalogItems = [_panjabi];
    PrintingPlatform.instance = printer = _Printer();
  });
  tearDown(() => demoCatalogItems = const []);

  test("a size's own barcode is that size; the product's asks", () {
    final catalog = CatalogState(items: [Item.fromJson(_panjabi)], loaded: true);
    expect(catalog.matchCode('2261218409216')!.$2!.label, 'L');
    expect(catalog.matchCode('2261218409001')!.$2, isNull);
    expect(catalog.byCode('2261218409216')!.id, 'i1');
    expect(catalog.matchCode('999'), isNull);
    // The code stays with the size in the phone's own copy of the catalog.
    expect(Item.fromJson(Item.fromJson(_panjabi).toCacheJson()).variants.first.code, '2261218409216');
  });

  testWidgets('from a product: each size by its stock, onto the list', (tester) async {
    await _open(tester, '/items/i1');
    await _tap(tester, find.byTooltip('Barcode labels'));
    expect(find.text('Add to labels (8)'), findsOneWidget);
    // One fewer of XL.
    await _tap(tester, find.descendant(of: find.byType(QtyStepper).last, matching: find.byIcon(AppIcons.remove)));
    await _tap(tester, find.text('Add to labels (7)'));
    final lines = (_sent.single.$2['lines']! as List).cast<Map<String, Object?>>();
    expect([for (final line in lines) (line['itemId'], line['variantId'], line['copies'])], [('i1', 'v1', 5), ('i1', 'v2', 2)]);
    expect(lines.first['day'], matches(RegExp(r'^\d{4}-\d\d-\d\d$')));
    expect(find.text('7 labels are waiting to be printed'), findsOneWidget);
    await _tap(tester, find.text('See'));
    expect(find.byType(LabelsScreen), findsOneWidget);
  });

  testWidgets('several products ticked at once come on by their stock', (tester) async {
    demoCatalogItems = [
      _panjabi,
      {'id': 'i3', 'name': 'Belt', 'type': 'product', 'status': 'active', 'salePrice': 300, 'currentStock': 4, 'stockManagement': true, 'itemCode': 'BELT-1'},
      {'id': 'i4', 'name': 'Cap', 'type': 'product', 'status': 'active', 'salePrice': 120, 'currentStock': 0, 'stockManagement': true, 'itemCode': 'CAP-1'},
    ];
    await _open(tester, '/labels', size: const Size(412, 915));
    await _tap(tester, find.text('Add a product'));
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Tick the products')).onPressed, isNull);
    for (final name in ['Belt', 'Cotton panjabi', 'Cap']) {
      await _tap(tester, find.text(name));
    }
    // One taken off again, then ticked by its box.
    await _tap(tester, find.text('Cap'));
    expect(find.text('Add products (2)'), findsOneWidget);
    await _tap(tester, find.descendant(of: find.widgetWithText(AppListRow, 'Cap'), matching: find.byType(Checkbox)));
    await _tap(tester, find.text('Add products (3)'));
    final lines = (_sent.single.$2['lines']! as List).cast<Map<String, Object?>>();
    expect({for (final line in lines) '${line['itemId']} ${line['variantId']}': line['copies']}, {'i3 null': 4, 'i1 v1': 5, 'i1 v2': 3, 'i4 null': 1});

    // Of one product it asks how many.
    _sent.clear();
    await _tap(tester, find.text('Add a product'));
    await _tap(tester, find.text('Belt').last);
    await _tap(tester, find.text('Add products (1)'));
    expect(find.text('Add to labels (4)'), findsOneWidget);
    expect(_sent, isEmpty);
  });

  testWidgets('the list says how the sheet comes out, and fills it', (tester) async {
    _lines = [_line('a', 'Shirt', 12), _line('b', 'Belt', 10), _line('c', 'Pen', 5, code: null)];
    await _open(tester, '/labels');
    expect(find.text('27 labels · Pages: 1 · 3 places empty'), findsOneWidget);
    expect(find.text('No barcode yet'), findsOneWidget);

    await _tap(tester, find.text('Fill the page'));
    expect(find.text('30 labels · Pages: 1 · no place empty'), findsOneWidget);
    await _later(tester);
    expect({for (final (kind, body) in _sent) if (kind == 'copies') ...body}, {'a': 13, 'b': 11, 'c': 6});

    // Two quick taps are one request, with the last count.
    _sent.clear();
    final plus = find.descendant(of: find.byType(QtyStepper).first, matching: find.byIcon(AppIcons.add));
    await tester.tap(plus);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(plus);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('32 labels · Pages: 2 · 28 places empty'), findsOneWidget);
    await _later(tester);
    expect(_sent.map((sent) => sent.$2), [{'a': 15}]);
    expect(find.text('32 labels · Pages: 2 · 28 places empty'), findsOneWidget);
  });

  testWidgets('what a label shows is kept for the shop; a used sheet starts further on', (tester) async {
    _lines = [_line('a', 'Shirt', 5)];
    await _open(tester, '/labels');
    await _tap(tester, find.text('Price'));
    await _later(tester);
    expect(_sent.single.$1, 'settings');
    expect(_settings['showPrice'], isFalse);
    expect(_settings['paper'], 'a4_30');

    // The last stepper is the place to start from.
    await _tap(tester, find.descendant(of: find.byType(QtyStepper).last, matching: find.byType(InkWell)));
    await tester.enterText(find.byType(TextField).last, '27');
    await _tap(tester, find.text('OK'));
    expect(find.text('5 labels · Pages: 2 · 29 places empty'), findsOneWidget);
    expect(_sent, hasLength(1), reason: 'where to start is for this print only');
  });

  testWidgets('printed ones come off the list when they came out well', (tester) async {
    _lines = [_line('a', 'Shirt', 5), _line('b', 'Belt', 2)];
    await _open(tester, '/labels');
    await _tap(tester, find.text('Print'));
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(printer.printed, isNotNull);
    expect(printer.paper!.width / PdfPageFormat.mm, closeTo(210, 0.1));
    expect(find.text('Did they print well?'), findsOneWidget);
    // Added on another phone while these printed.
    _lines = [..._lines, _line('c', 'Saree', 3)];
    await _tap(tester, find.widgetWithText(FilledButton, 'Empty the list'));
    expect(_sent.last, isA<(String, Map<String, Object?>)>().having((sent) => sent.$2['ids'], 'ids', ['a', 'b']));
    expect(find.text('Saree'), findsOneWidget);
    expect(find.text('Shirt'), findsNothing);
  });

  testWidgets('a label typed by hand, with a code only where it can be printed', (tester) async {
    await _open(tester, '/labels');
    expect(find.text('No labels waiting'), findsOneWidget);
    await _tap(tester, find.text('Type one'));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Sample box');
    await tester.enterText(fields.at(1), '99.5');
    await tester.enterText(fields.at(2), 'বক্স');
    await settleApp(tester);
    expect(find.textContaining('English letters and digits only'), findsOneWidget);
    await tester.enterText(fields.at(2), '');
    await settleApp(tester);
    await _tap(tester, find.text('Add to labels (1)'));
    final line = (_sent.single.$2['lines']! as List).single as Map;
    expect((line['name'], line['price'], line['code'], line['copies']), ('Sample box', 99.5, null, 1));
    expect(find.text('Sample box'), findsOneWidget);
  });

  testWidgets('a computer shows the list and the sheet side by side', (tester) async {
    _lines = [_line('a', 'Shirt', 35)];
    await _open(tester, '/labels', size: const Size(1440, 1100));
    expect(tester.takeException(), isNull);
    expect(tester.getTopLeft(find.byType(LabelSheetPreview)).dx, greaterThan(tester.getTopRight(find.text('Shirt')).dx));
    expect(find.text('Page 1 of 2'), findsOneWidget);
  });

  testWidgets("a bench reader on a size's barcode puts that size in the cart, unasked", (tester) async {
    await _open(tester, '/pos', size: const Size(412, 1000));
    for (final digit in '2261218409216'.split('')) {
      final key = LogicalKeyboardKey(digit.codeUnitAt(0));
      await tester.sendKeyDownEvent(key, character: digit);
      await tester.sendKeyUpEvent(key);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settleApp(tester);
    expect(find.textContaining('Choose'), findsNothing);
    expect(find.text('Cotton panjabi · L'), findsOneWidget);
  });

  testWidgets('goods just bought are offered as labels, one for each piece', (tester) async {
    demoCatalogItems = [
      {..._panjabi, 'id': 'i2', 'name': 'Napa', 'variantFields': <String>[], 'variants': <Object>[], 'itemCode': null, 'purchasePrice': 80,
        'unit': {'id': 'u1', 'name': 'Box', 'symbol': 'box'}, 'secondaryUnit': {'id': 'u2', 'name': 'Piece', 'symbol': 'pcs'}, 'conversionRate': 10},
    ];
    await _open(tester, '/purchases/new?items=i2');
    final plus = find.byIcon(AppIcons.add);
    expect(plus, findsWidgets);
    await _tap(tester, find.descendant(of: find.byType(QtyStepper).first, matching: plus));
    await _tap(tester, find.descendant(of: find.byType(QtyStepper).first, matching: plus));
    await _tap(tester, find.text('Receive stock'));
    await _tap(tester, find.text('Receive stock').last);
    await settleApp(tester);
    // Two boxes of ten.
    expect(find.text('Add to labels (20)'), findsOneWidget);
    await _tap(tester, find.text('Add to labels (20)'));
    final line = (_sent.single.$2['lines']! as List).single as Map;
    expect((line['itemId'], line['copies'], line['small']), ('i2', 20, true));
    // It says so, with a way to the list, and goes by itself.
    expect(find.text('20 labels are waiting to be printed'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await settleApp(tester);
    expect(find.text('20 labels are waiting to be printed'), findsNothing);
  });

  testWidgets('the offer after a purchase goes by itself when nobody wants it', (tester) async {
    demoCatalogItems = [
      {..._panjabi, 'id': 'i2', 'name': 'Napa', 'variantFields': <String>[], 'variants': <Object>[], 'itemCode': null, 'purchasePrice': 80},
    ];
    await _open(tester, '/purchases/new?items=i2');
    await _tap(tester, find.descendant(of: find.byType(QtyStepper).first, matching: find.byIcon(AppIcons.add)));
    await _tap(tester, find.text('Receive stock'));
    await _tap(tester, find.text('Receive stock').last);
    expect(find.text('Add to labels (1)'), findsOneWidget);
    await tester.pump(const Duration(seconds: 13));
    await settleApp(tester);
    expect(find.text('Add to labels (1)'), findsNothing);
    expect(_sent, isEmpty);
  });
}
