import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/pdf/documents_pdf.dart';
import 'package:store_management_app/core/pdf/invoice_pdf.dart';
import 'package:store_management_app/core/pdf/pdf_kit.dart';
import 'package:store_management_app/core/sync/outbox.dart';
import 'package:store_management_app/core/utils/amount_words.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/features/sales/unsent_screens.dart' show localInvoice;
import 'package:store_management_app/features/transfers/challan_pdf.dart';
import 'package:store_management_app/features/transfers/transfer_models.dart';
import 'package:store_management_app/l10n/l10n.dart';


/// `PDF_OUT=<dir> flutter test test/pdf_test.dart` also writes the PDFs there to look at.
final _out = Platform.environment['PDF_OUT'];

Map<String, Object?> _invoice({String partyName = 'Karim Traders', String item = 'Redmi Note 13 (8/256)'}) => {
      'type': 'sale',
      'id': 'sa1',
      'referenceNumber': 'INV-1041',
      'date': '2026-10-13T09:30:00.000Z',
      'partyName': partyName,
      'customerPhone': '01711-223344',
      'billingAddress': 'Chowmatha Bazar, Nandigram, Bogura',
      'items': [
        {
          'id': 'l1',
          'name': item,
          'quantity': 2,
          'unitPrice': 24500,
          'total': 49000,
          'serialNo': '862345067891234, 862345067891242',
          'unit': 'pcs',
          'extras': {'Warranty': '1 year'},
        },
        {'id': 'l2', 'name': 'Anker 33W Charger', 'quantity': 1, 'unitPrice': 1650, 'total': 1650, 'extras': <String, String>{}},
      ],
      'subtotal': 50650,
      'discount': 650,
      'tax': 0,
      'total': 50000,
      'paidAmount': 30000,
      'paymentStatus': 'partial',
      'paymentMethod': 'bkash',
      'status': 'completed',
      'notes': null,
      'orgName': 'Shakib Electronics',
    };

/// The font the shaped (Bangla) text is drawn with, from the repo: tests
/// otherwise render with a placeholder font. Nothing from the Flutter SDK's
/// cache, which CI runners don't have.
Future<void> _loadBanglaFont() async {
  final loader = FontLoader('NotoSansBengali');
  for (final weight in ['Regular', 'Bold']) {
    final bytes = File('assets/fonts/NotoSansBengali-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

void _useLanguage(String code) {
  setCurrentL10n(lookupAppLocalizations(Locale(code)));
  setMoneyLanguage(code);
  setDateLanguage(code);
}

/// Image XObjects in a PDF: where shaped (Bangla) text was drawn.
int _images(Uint8List pdf) => RegExp('/Subtype\\s*/Image').allMatches(String.fromCharCodes(pdf)).length;

Future<Uint8List> _build(WidgetTester tester, Future<Uint8List> Function() build, String name) async {
  final bytes = (await tester.runAsync(build))!;
  expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  if (_out != null) File('$_out/$name.pdf').writeAsBytesSync(bytes);
  return bytes;
}

void main() {
  setUpAll(_loadBanglaFont);
  tearDown(() => _useLanguage('en'));

  group('text that needs shaping', () {
    test('Bangla letters do; digits, ৳ and Latin do not', () {
      expect(needsShaping('রহিম স্টোর'), isTrue);
      expect(needsShaping('কি'), isTrue);
      expect(needsShaping('Karim Traders'), isFalse);
      expect(needsShaping('৳১২,৫০০'), isFalse);
      expect(needsShaping('INV-1041 · ১৩ অক্টো'), isTrue);
    });
  });

  group('amount in words', () {
    test('English, Bangladeshi grouping', () {
      expect(amountInWords(0, bangla: false), 'Zero');
      expect(amountInWords(1250, bangla: false), 'One thousand two hundred fifty');
      expect(amountInWords(50000, bangla: false), 'Fifty thousand');
      expect(amountInWords(125000, bangla: false), 'One lakh twenty-five thousand');
      expect(amountInWords(10000001, bangla: false), 'One crore one');
      expect(amountInWords(1234567890, bangla: false), 'One hundred twenty-three crore forty-five lakh sixty-seven thousand eight hundred ninety');
    });

    test('Bangla', () {
      expect(amountInWords(0, bangla: true), 'শূন্য');
      expect(amountInWords(1250, bangla: true), 'এক হাজার দুইশত পঞ্চাশ');
      expect(amountInWords(50000, bangla: true), 'পঞ্চাশ হাজার');
      expect(amountInWords(125000, bangla: true), 'এক লক্ষ পঁচিশ হাজার');
      expect(amountInWords(99, bangla: true), 'নিরানব্বই');
      expect(amountInWords(15000000, bangla: true), 'এক কোটি পঞ্চাশ লক্ষ');
    });
  });

  group('documents', () {
    testWidgets('a memo still on the phone renders from its own copy, with no server (plan step 4খ)', (tester) async {
      for (final language in ['en', 'bn']) {
        _useLanguage(language);
        final entry = OutboxEntry.sale(storeId: 's1', body: {
          'invoiceNumber': 'খ-৩',
          'billingName': 'করিম মিয়া',
          'customerPhone': '01799000444',
          'items': [
            {'itemId': 'i1', 'itemName': 'Walton Fan 16', 'quantity': 1, 'unitPrice': 2500, 'warrantyLabel': '1 year'},
          ],
          'discount': 100,
          'paymentMethod': 'cash',
          'receivedAmount': 2000,
          'status': 'completed',
        });
        final invoice = localInvoice(entry);
        await _build(tester, () => buildInvoicePdf(invoice, format: InvoiceFormat.a4), 'invoice_offline_$language');
        await _build(tester, () => buildInvoicePdf(invoice, format: InvoiceFormat.roll80), 'invoice_offline_roll_$language');
      }
    });

    testWidgets('an English invoice with Latin names is all vector text', (tester) async {
      _useLanguage('en');
      final pdf = await _build(tester, () => buildInvoicePdf(_invoice(), format: InvoiceFormat.a4), 'invoice_a4_en');
      expect(_images(pdf), 0);
    });

    testWidgets('every paper renders, in both languages', (tester) async {
      for (final language in ['en', 'bn']) {
        _useLanguage(language);
        final invoice = language == 'bn'
            ? _invoice(partyName: 'মোঃ রহিম উদ্দিন', item: 'স্মার্টফোন চার্জার (দ্রুত)')
            : _invoice();
        for (final format in InvoiceFormat.values) {
          final pdf = await _build(tester, () => buildInvoicePdf(invoice, format: format), 'invoice_${format.name}_$language');
          expect(pdf, isNotEmpty, reason: '${format.name} in $language');
        }
      }
    });

    testWidgets('Bangla text is drawn shaped, on the sheet and the 80 mm receipt', (tester) async {
      _useLanguage('bn');
      final invoice = _invoice(partyName: 'মোঃ রহিম উদ্দিন', item: 'স্মার্টফোন চার্জার (দ্রুত)');
      final a4 = await _build(tester, () => buildInvoicePdf(invoice, format: InvoiceFormat.a4), 'invoice_a4_bn');
      final roll = await _build(tester, () => buildInvoicePdf(invoice, format: InvoiceFormat.roll80), 'invoice_roll_bn');
      expect(_images(a4), greaterThan(10));
      expect(_images(roll), greaterThan(10));
    });

    testWidgets('a cash memo is titled and trimmed by the store settings', (tester) async {
      _useLanguage('en');
      const settings = InvoiceSettings(
        documentTitle: InvoiceDocumentTitle.cashMemo,
        showSignatures: false,
        showPaymentStatusStamp: false,
        showBarcode: false,
        storePhone: '01711-000000',
        storeAddress: 'Bogura',
        footerNote: 'Goods once sold are not returnable.',
      );
      final memo = await _build(
        tester,
        () => buildInvoicePdf(_invoice(), format: InvoiceFormat.a5, settings: settings),
        'cash_memo_a5_en',
      );
      final roll = await _build(
        tester,
        () => buildInvoicePdf(_invoice(), format: InvoiceFormat.roll58, settings: settings),
        'cash_memo_roll58_en',
      );
      expect(memo, isNotEmpty);
      expect(roll, isNotEmpty);
    });

    testWidgets('a receipt and a statement in Bangla', (tester) async {
      _useLanguage('bn');
      final payment = Payment.fromJson({
        'id': 'pay1',
        'type': 'IN',
        'party': {'id': 'p2', 'name': 'নুসরাত জাহান', 'phone': '01819-556677'},
        'amount': 5000,
        'paymentMethod': 'bkash',
        'receiptNo': 'RCPT-301',
        'paymentDate': '2026-10-13T09:30:00.000Z',
      });
      final receipt = await _build(tester, () => buildPaymentReceiptPdf(payment, storeName: 'সাকিব ইলেকট্রনিক্স'), 'receipt_bn');
      expect(_images(receipt), greaterThan(3));

      final party = Party.fromJson({'id': 'p1', 'type': 'customer', 'name': 'নুসরাত জাহান', 'balance': 5800, 'contactInfo': {'phone': '01819-556677'}});
      final rows = [
        StatementRow(date: DateTime(2026, 10, 12), type: 'sale', reference: 'INV-1043', amount: 15800, status: 'partial'),
        StatementRow(date: DateTime(2026, 10, 13), type: 'payment', reference: 'RCPT-301', amount: 5000),
      ];
      final statement = await _build(tester, () => buildPartyStatementPdf(party, rows, storeName: 'Shakib Electronics'), 'statement_bn');
      expect(_images(statement), greaterThan(3));
    });

    testWidgets('a warranty claim slip, and the handover slip once a unit went out', (tester) async {
      final claim = <String, dynamic>{
        'id': 'wc1',
        'claimNumber': 'WC-1001',
        'status': 'awaiting_stock',
        'coverage': 'in_warranty',
        'createdAt': '2026-10-13T09:30:00.000Z',
        'customerName': 'Karim Traders',
        'customerPhone': '01711-223344',
        'itemName': 'Redmi Note 13 (8/256)',
        'serialNo': '862345067891234',
        'invoiceNumber': 'INV-1041',
        'soldAt': '2026-06-01T09:30:00.000Z',
        'issue': 'No power after charging',
        'accessories': 'Box, charger',
        'warrantyLabel': '1 Year',
        'warrantyDays': 365,
        'expiryDate': '2027-06-01T09:30:00.000Z',
        'promisedDate': '2026-10-20T09:30:00.000Z',
      };
      final handover = {
        ...claim,
        'status': 'resolved',
        'resolution': 'replaced',
        'handedOverAt': '2026-10-18T11:00:00.000Z',
        'replacementItemName': 'Redmi Note 13 (8/256)',
        'replacementSerialNo': '862345067899999',
        'replacementExpiryDate': '2027-06-01T09:30:00.000Z',
      };

      _useLanguage('en');
      final slip = await _build(tester, () => buildClaimSlipPdf(claim, storeName: 'Shakib Electronics'), 'claim_slip_en');
      expect(_images(slip), 0);
      await _build(tester, () => buildClaimSlipPdf(handover, storeName: 'Shakib Electronics'), 'handover_slip_en');

      _useLanguage('bn');
      final bangla = await _build(tester, () => buildClaimSlipPdf({...handover, 'customerName': 'মোঃ রহিম উদ্দিন'}, storeName: 'সাকিব ইলেকট্রনিক্স'), 'handover_slip_bn');
      expect(_images(bangla), greaterThan(5));
    });

    testWidgets('an exchange slip: returned vs taken vs the difference', (tester) async {
      // GET /sales-returns/:id of an exchange (API_CONTRACT.md §7).
      Map<String, dynamic> exchange({required int difference, int received = 0, String? partyId = 'p1', String partyName = 'Karim Traders'}) => {
            'id': 'r1',
            'type': 'exchange',
            'refundMode': 'goods',
            'returnDate': '2026-10-18T11:00:00.000Z',
            'totalRefundAmount': 24500,
            'exchangeDifference': difference,
            'sale': {'id': 'sa1', 'invoiceNumber': 'INV-1041', 'partyId': partyId, 'partyName': partyName, 'customerPhone': '01711-223344'},
            'items': [
              {
                'id': 'ri1',
                'quantity': 1,
                'unitPrice': 24500,
                'refundAmount': 24500,
                'condition': 'resellable',
                'serialNo': '862345067891234',
                'item': {'name': 'Redmi Note 13 (8/256)'},
              },
            ],
            'exchangeSale': {
              'id': 'sa9',
              'invoiceNumber': 'INV-1050',
              'kind': 'exchange',
              'total': 24500 + difference,
              'receivedAmount': received,
              'paymentMethod': 'bkash',
              'items': [
                {
                  'id': 'l9',
                  'itemName': 'Samsung Galaxy A35',
                  'quantity': 1,
                  'price': 24500 + difference - 1650,
                  'total': 24500 + difference - 1650,
                  'serialNo': '356789012345678',
                  'unit': 'pcs',
                  'warrantyLabel': '1 Year',
                },
                {'id': 'l10', 'itemName': 'Anker 33W Charger', 'quantity': 1, 'price': 1650, 'total': 1650},
              ],
            },
          };

      _useLanguage('en');
      // The customer pays more: part now, the rest left on their account.
      final pays = await _build(tester, () => buildExchangeSlipPdf(exchange(difference: 14400, received: 10000), storeName: 'Shakib Electronics'), 'exchange_slip_pays_en');
      expect(_images(pays), 0);
      // The new goods cost less: kept as credit for a known customer, and a walk-in.
      await _build(tester, () => buildExchangeSlipPdf(exchange(difference: -3000), storeName: 'Shakib Electronics'), 'exchange_slip_owed_en');
      await _build(tester, () => buildExchangeSlipPdf(exchange(difference: 0, partyId: null), storeName: 'Shakib Electronics'), 'exchange_slip_even_en');

      _useLanguage('bn');
      final bangla = await _build(
        tester,
        () => buildExchangeSlipPdf(exchange(difference: 14400, received: 10000, partyName: 'মোঃ রহিম উদ্দিন'), storeName: 'সাকিব ইলেকট্রনিক্স'),
        'exchange_slip_bn',
      );
      expect(_images(bangla), greaterThan(8));
    });
  });

  // Plan step 5খ (ঝ১০): both shops, date, number, products and quantities,
  // the units' serial numbers, the total count and two signatures. No price.
  group('a transfer challan', () {
    Transfer challan({required String from, required String product}) => Transfer.fromJson({
          'id': 't1',
          'number': 'চালান-১২',
          'status': 'on_the_way',
          'from': {'id': 's1', 'name': from},
          'to': {'id': 's2', 'name': 'Mirpur'},
          'direction': 'out',
          'lines': [
            for (final (index, name, quantity, serials) in [
              (0, product, 4, <String>[]),
              (1, 'Symphony Z10', 2, ['356789012345678', '356789012345679']),
            ])
              {
                'index': index,
                'fromItemId': 'i$index',
                'toItemId': null,
                'name': name,
                'unit': serials.isEmpty ? 'pcs' : null,
                'serialTracked': serials.isNotEmpty,
                'quantity': quantity,
                'received': 0,
                'returned': 0,
                'lost': 0,
                'pending': quantity,
                'serials': serials,
                'pendingSerials': serials,
                'unitCost': 2000,
                'value': quantity * 2000,
              },
          ],
          'totals': {'quantity': 6, 'received': 0, 'pending': 6, 'returned': 0, 'lost': 0, 'value': 12000},
          'createdBy': {'id': 'u1', 'name': 'Rahim Uddin'},
          'createdAt': '2026-12-10T05:00:00Z',
          'can': {'receive': false, 'cancel': true, 'settle': false},
        });

    testWidgets('renders in both languages, Bangla names shaped', (tester) async {
      _useLanguage('en');
      final english = await _build(tester, () => buildTransferChallanPdf(challan(from: 'Shakib Electronics', product: 'Walton Fan 16')), 'challan_en');
      _useLanguage('bn');
      final bangla = await _build(tester, () => buildTransferChallanPdf(challan(from: 'শাকিব ইলেকট্রনিক্স', product: 'ওয়ালটন ফ্যান ১৬')), 'challan_bn');
      expect(_images(bangla), greaterThan(_images(english)));
    });
  });
}
