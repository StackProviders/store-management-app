import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/installment_terms.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/pdf/invoice_pdf.dart' show InvoiceFormat;
import 'package:store_management_app/features/items/barcode_labels.dart';
import 'package:store_management_app/features/sales/sale_modules.dart';
import 'package:store_management_app/l10n/l10n.dart';

/// Plan step 5 (ঠ৪, ঠ৮, ঠ১০, ঠ১৩): the pieces of the shop-type modules
/// that work without a server.
Future<void> _loadBanglaFont() async {
  final loader = FontLoader('NotoSansBengali');
  for (final weight in ['Regular', 'Bold']) {
    final bytes = File('assets/fonts/NotoSansBengali-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

Item _item(String id, String name, {String? code, String? shelf}) => Item.fromJson({
      'id': id,
      'name': name,
      'type': 'product',
      'salePrice': 120,
      'itemCode': ?code,
      'shelf': ?shelf,
    });

Future<Uint8List> _pdf(WidgetTester tester, Future<Uint8List> Function() build) async {
  final bytes = (await tester.runAsync(build))!;
  expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  return bytes;
}

void main() {
  setUpAll(() async {
    await _loadBanglaFont();
    setCurrentL10n(lookupAppLocalizations(const Locale('en')));
  });

  test('a product shows its shelf beside its name, when it has one (ঠ৪)', () {
    expect(_item('i1', 'Napa 500', shelf: 'A-3').nameWithShelf, 'Napa 500 · A-3');
    expect(_item('i2', 'Napa 500').nameWithShelf, 'Napa 500');
    expect(_item('i3', 'Napa 500', shelf: '').nameWithShelf, 'Napa 500');
  });

  group('installment preview (ঠ১০)', () {
    test('a percent charge is on the due, and the monthly amount rounds up', () {
      final plan = previewPlan(10000, 6, 10, true);
      expect(plan.charge, 1000);
      expect(plan.financed, 11000);
      expect(plan.monthly, 1834);
    });

    test('a taka charge is added as is; none leaves the due alone', () {
      expect(previewPlan(5000, 5, 250, false).financed, 5250);
      final none = previewPlan(3000, 3, 0, true);
      expect(none.charge, 0);
      expect(none.monthly, 1000);
    });
  });

  testWidgets('the delivery challan builds, with and without a fare line (ঠ৮)', (tester) async {
    final l10n = currentL10n;
    final sale = Sale.fromJson({
      'id': 's1',
      'invoiceNumber': 'ক-৮০',
      'date': '2026-12-11T09:30:00.000Z',
      'partyName': 'Jamal Hossain',
      'total': 1300,
      'items': [
        {'id': 'l1', 'itemId': 'i1', 'itemName': 'Rod 10mm', 'quantity': 10, 'unitPrice': 100, 'total': 1000},
        {'id': 'l2', 'itemId': null, 'itemName': l10n.lorryFare, 'quantity': 1, 'unitPrice': 300, 'total': 300},
      ],
    });
    await _pdf(
      tester,
      () => buildDeliveryChallanPdf(
        shop: 'local-shop',
        sale: sale,
        delivery: {'vehicle': 'Dhaka Metro T-12', 'driverName': 'Rafiq', 'driverPhone': '01700000000', 'address': 'Mirpur 10', 'fare': 300, 'farePaidBy': 'customer'},
      ),
    );
    await _pdf(tester, () => buildDeliveryChallanPdf(shop: 'local-shop', sale: sale, delivery: const {}));
  });

  testWidgets('labels build on A4 and on a receipt roll, EAN-13 or not (ঠ১৩)', (tester) async {
    final jobs = [
      LabelJob(item: _item('i1', 'Shirt', code: '2000000000015'), copies: 3),
      LabelJob(item: _item('i2', 'Panjabi', code: 'PJ-7'), variantLabel: 'L', copies: 2),
    ];
    final codes = {'i1': '2000000000015', 'i2': 'PJ-7'};
    await _pdf(tester, () => buildLabelsPdf(shop: 'local-shop', jobs: jobs, codes: codes, format: InvoiceFormat.a4));
    await _pdf(tester, () => buildLabelsPdf(shop: 'local-shop', jobs: jobs, codes: codes, format: InvoiceFormat.roll58));
  });
}
