// NEXT_TASKS ৫৮: labels fill one sheet before the next begins, whatever
// product each is for, and any code a shop has typed can be printed.
//
// `PDF_OUT=<dir> flutter test test/labels_pdf_test.dart` writes the PDFs there to look at.
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/pdf/invoice_pdf.dart' show InvoiceFormat;
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/features/labels/label_models.dart';
import 'package:store_management_app/features/labels/label_pdf.dart';
import 'package:store_management_app/l10n/l10n.dart';

final _out = Platform.environment['PDF_OUT'];

Future<Uint8List> _draw(WidgetTester tester, String name, Future<Uint8List> Function() build) async {
  final pdf = (await tester.runAsync(build))!;
  expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
  if (_out case final out?) File('$out/labels_$name.pdf').writeAsBytesSync(pdf);
  return pdf;
}

int _pages(Uint8List pdf) => RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(pdf)).length;

/// A clothing shop's delivery: eight kinds, thirty labels.
const _goods = [
  LabelLine(name: 'কটন পাঞ্জাবি', variantLabel: 'সাদা / L', price: 1250, mrp: 1400, code: '2261218409216', copies: 5, day: '2026-12-18'),
  LabelLine(name: 'কটন পাঞ্জাবি', variantLabel: 'সাদা / XL', price: 1250, code: '2261218409223', copies: 3, day: '2026-12-18'),
  LabelLine(name: 'মেয়েদের থ্রি-পিস, হাতের কাজ করা, সুতি কাপড়, ঈদ কালেকশন ২০২৬, ওড়নাসহ', variantLabel: 'নীল / M', price: 2450, code: '2261218409353', copies: 4, day: '2026-12-18'),
  LabelLine(name: 'জামদানি শাড়ি', variantLabel: 'লাল', price: 6500, code: '2261218410021', copies: 2, day: '2026-12-18'),
  LabelLine(name: "Denim jeans, men's regular fit", variantLabel: '32', price: 1680, code: 'JNS-32-BLU', copies: 6, day: '2026-12-18'),
  LabelLine(name: 'টি-শার্ট', price: 450, code: '1234567890123', copies: 5), // 13 digits, but no EAN-13
  LabelLine(name: 'কলম', price: 10, unit: 'pcs', small: true, code: '2261218410588', copies: 3),
  LabelLine(name: 'লেদার বেল্ট', price: 550, code: null, copies: 2), // no barcode yet
];

void main() {
  setUpAll(() async {
    for (final (family, files) in [
      ('NotoSansBengali', ['NotoSansBengali-Regular', 'NotoSansBengali-Bold']),
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
      }
      await loader.load();
    }
    setCurrentL10n(lookupAppLocalizations(const Locale('bn')));
    setMoneyLanguage('bn');
  });

  test('a code prints as EAN-13 only when it is one', () {
    expect(labelBarcode('2261218409216').name, pw.Barcode.ean13().name);
    expect(labelBarcode('2261218409217').name, pw.Barcode.code128().name);
    expect(labelBarcode('JNS-32').name, pw.Barcode.code128().name);
  });

  test('every paper fits on its page, with labels wide enough for an EAN-13', () {
    for (final paper in LabelPaperKind.values) {
      final sheet = LabelSettings(paper: paper).sheet;
      expect(sheet.left * 2 + sheet.columns * sheet.width + (sheet.columns - 1) * sheet.gapX, closeTo(sheet.pageWidth, 0.05), reason: paper.name);
      expect(sheet.top * 2 + sheet.rows * sheet.height, closeTo(sheet.pageHeight, 0.05), reason: paper.name);
      // 29.83 mm with its white is the smallest GS1 allows at a till.
      expect(sheet.width, greaterThan(29.83), reason: paper.name);
      expect(labelTooSmall('2261218409216', sheet), isFalse, reason: paper.name);
    }
    expect(const LabelSettings(paper: LabelPaperKind.a4x65).sheet.perPage, 65);
    expect(labelTooSmall('A-VERY-LONG-CODE-OF-SOMEONES-OWN', const LabelSettings(paper: LabelPaperKind.a4x65).sheet), isTrue);
    expect(labelTooSmall('2261218409216', const LabelSettings(paper: LabelPaperKind.a4Custom, columns: 8, rows: 10).sheet), isTrue);
  });

  test('pages and empty places, also on a sheet used before', () {
    final sheet = const LabelSettings().sheet; // 30
    expect((sheet.pages(0), sheet.empty(0)), (0, 0));
    expect((sheet.pages(5), sheet.empty(5)), (1, 25));
    expect((sheet.pages(30), sheet.empty(30)), (1, 0));
    expect((sheet.pages(31), sheet.empty(31)), (2, 29));
    expect((sheet.pages(5, from: 26), sheet.empty(5, from: 26)), (1, 0));
    expect((sheet.pages(6, from: 26), sheet.empty(6, from: 26)), (2, 29));
  });

  test('a sheet is filled up evenly from the top', () {
    final lines = filledUp([const LabelLine(name: 'a', copies: 3), const LabelLine(name: 'b', copies: 4)], 5);
    expect([for (final line in lines) line.copies], [6, 6]);
    expect(filledUp(const [], 5), isEmpty);
  });

  test('a purchase gives a label for each piece, not each box', () {
    final purchase = Purchase.fromJson({
      'id': 'p1',
      'partyName': 'x',
      'total': 1,
      'paidAmount': 0,
      'due': 1,
      'status': 'completed',
      'paymentStatus': 'unpaid',
      'invoiceDate': '2026-12-18T06:00:00.000Z',
      'items': [
        {'id': 'l1', 'itemId': 'shirt', 'itemName': 'Shirt', 'variantId': 'v1', 'variantLabel': 'L', 'quantity': 5, 'costPrice': 1, 'total': 5},
        {'id': 'l2', 'itemId': 'pen', 'itemName': 'Pen', 'quantity': 2, 'conversionRate': 12, 'unit': {'id': 'b', 'shortName': 'Box', 'fullName': 'Box'}, 'secondaryUnit': {'id': 'p', 'shortName': 'pcs', 'fullName': 'Piece'}, 'costPrice': 1, 'total': 2},
        {'id': 'l3', 'itemId': 'pen2', 'itemName': 'Pen', 'quantity': 7, 'useSecondaryUnit': true, 'conversionRate': 12, 'unit': {'id': 'b', 'shortName': 'Box', 'fullName': 'Box'}, 'secondaryUnit': {'id': 'p', 'shortName': 'pcs', 'fullName': 'Piece'}, 'costPrice': 1, 'total': 2},
        {'id': 'l4', 'itemId': 'rice', 'itemName': 'Rice', 'quantity': 2.5, 'conversionRate': 1000, 'unit': {'id': 'k', 'shortName': 'kg', 'fullName': 'Kilogram'}, 'secondaryUnit': {'id': 'g', 'shortName': 'gm', 'fullName': 'Gram'}, 'costPrice': 1, 'total': 2},
        {'id': 'l5', 'itemId': 'back', 'itemName': 'Replaced', 'quantity': 1, 'warrantyReturnId': 'r1', 'costPrice': 0, 'total': 0},
      ],
    });
    expect([for (final label in purchaseLabels(purchase)) label.toJson()], [
      {'itemId': 'shirt', 'variantId': 'v1', 'copies': 5, 'day': '2026-12-18'},
      {'itemId': 'pen', 'small': true, 'copies': 24, 'day': '2026-12-18'},
      {'itemId': 'pen2', 'small': true, 'copies': 7, 'day': '2026-12-18'},
      {'itemId': 'rice', 'copies': 3, 'day': '2026-12-18'},
    ]);
  });

  testWidgets('thirty labels of eight products are one page; five more begin the next', (tester) async {
    Future<Uint8List> sheets(String name, LabelSettings settings, {List<LabelLine> lines = _goods, int from = 1, int? onlyPage}) =>
        _draw(tester, name, () => buildLabelSheets(shop: 'রহমান ফ্যাশন হাউস', lines: lines, settings: settings, from: from, onlyPage: onlyPage));
    expect(_pages(await sheets('a4x30', const LabelSettings())), 1);
    expect(_pages(await sheets('a4x30_from6', const LabelSettings(), from: 6)), 2);
    expect(_pages(await sheets('a4x30_page2', const LabelSettings(), from: 6, onlyPage: 2)), 1);
    expect(_pages(await sheets('a4x24', const LabelSettings(paper: LabelPaperKind.a4x24, showMrp: true))), 2);
    expect(_pages(await sheets('a4x40', const LabelSettings(paper: LabelPaperKind.a4x40))), 1);
    expect(_pages(await sheets('a4x65', const LabelSettings(paper: LabelPaperKind.a4x65))), 1);
    expect(_pages(await sheets('custom', const LabelSettings(paper: LabelPaperKind.a4Custom, columns: 2, rows: 5))), 3);
    expect(_pages(await sheets('roll', const LabelSettings(paper: LabelPaperKind.roll50x25))), 30);
    expect(_pages(await sheets('roll38', const LabelSettings(paper: LabelPaperKind.roll38x25))), 30);
    expect(_pages(await sheets('bars_only', const LabelSettings(showShop: false, showName: false, showVariant: false, showPrice: false, showDate: false))), 1);
    expect(_pages(await _draw(tester, 'bluetooth', () => buildLabelRoll(shop: 'x', lines: _goods, settings: const LabelSettings(), format: InvoiceFormat.roll58))), 1);
  });

  testWidgets('a thousand labels are drawn in reasonable time', (tester) async {
    final watch = Stopwatch()..start();
    final pdf = await _draw(tester, 'thousand', () => buildLabelSheets(shop: 'Shop', lines: [_goods.first.copyWith(copies: 1000)], settings: const LabelSettings()));
    expect(_pages(pdf), 34);
    printOnFailure('${watch.elapsedMilliseconds} ms, ${pdf.length ~/ 1024} KB');
    expect(watch.elapsed, lessThan(const Duration(seconds: 60)));
    // ignore: avoid_print
    if (_out != null) print('1000 labels: ${watch.elapsedMilliseconds} ms, ${pdf.length ~/ 1024} KB');
  });
}
