import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/memo_goods.dart';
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

/// The server's built-in designs (store-management lib/invoice-templates/
/// builtin), copied: the app gets them from the store context.
MemoTemplate _template(String key) =>
    MemoTemplate.tryParse(jsonDecode(File('test/fixtures/memo_templates/$key.json').readAsStringSync()))!;
const _templateKeys = ['memo_pad', 'warranty', 'showroom', 'rod_pad', 'rod_bill', 'rod_frame', 'boutique', 'fashion_pad', 'compact', 'grocery_pad', 'pharmacy_pad'];

int _pages(Uint8List pdf) => RegExp(r'/Type\s*/Page[^s]').allMatches(latin1.decode(pdf)).length;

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
  // The memo templates' headings.
  final serif = FontLoader('NotoSerifBengali')
    ..addFont(Future.value(ByteData.sublistView(File('assets/fonts/NotoSerifBengali-Variable.ttf').readAsBytesSync())));
  await serif.load();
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

  group('invoice settings', () {
    test('a template is a key; empty numbers are dropped; the memo language defaults to the app', () {
      final settings = InvoiceSettings.fromJson({
        'template': 'rod_cement_bill',
        'phones': [
          {'number': '01711-223344', 'bkash': true},
          {'number': ' '},
        ],
      });
      expect(settings.template, 'rod_cement_bill');
      // A server, or settings saved, before these two.
      expect(settings.addressFirst, isFalse);
      expect(settings.goods, isEmpty);
      expect(settings.language, MemoLanguage.app);
      expect(InvoiceSettings.fromJson(const {}).template, classicTemplate);
      expect(InvoiceSettings.fromJson(const {'language': 'fr'}).language, MemoLanguage.app);
      expect(settings.phones.single.bkash, isTrue);
      expect(settings.phones.single.whatsapp, isFalse);
      expect(settings.showContactIcons, isTrue);
      expect(settings.showVerifyQr, isFalse);
    });

    test('the new fields go back to the server as they came', () {
      const settings = InvoiceSettings(
        template: 'warranty',
        language: MemoLanguage.bn,
        phones: [InvoicePhone('01711', nagad: true)],
        facebook: 'shop',
        addressFirst: true,
        goods: [InvoiceGood('router', 'রাউটার'), InvoiceGood('from_a_newer_app', 'Drone')],
      );
      expect(settings.toJson()['headFirst'], 'address');
      final again = InvoiceSettings.fromJson(settings.toJson());
      expect(again.template, 'warranty');
      expect(again.language, MemoLanguage.bn);
      expect(again.toJson(), settings.toJson());
    });

    test('the store context carries the design only when it is the store\'s', () {
      final spec = jsonDecode(File('test/fixtures/memo_templates/compact.json').readAsStringSync());
      Map<String, Object?> context(String chosen, String sent) => {
            'organization': {'id': 'o1', 'name': 'Shop', 'slug': 'shop'},
            'member': {'role': 'owner'},
            'permissions': <String, Object?>{},
            'invoiceSettings': {'template': chosen},
            'invoiceTemplate': {'key': sent, 'spec': spec},
          };
      expect(StoreContext.fromJson(context('compact', 'compact')).invoiceTemplate?.key, 'compact');
      expect(StoreContext.fromJson(context('classic', 'compact')).invoiceTemplate, isNull);
    });
  });

  test('the total quantity only adds up lines in one unit', () {
    Map<String, Object?> line(num quantity, [String? unit]) => {'quantity': quantity, 'unit': ?unit};
    expect(invoiceTotalQuantity({'items': [line(2), line(1.5)]}), 3.5);
    expect(invoiceTotalQuantity({'items': [line(25, 'kg'), line(2, ' kg ')]}), 27);
    expect(invoiceTotalQuantity({'items': [line(500, 'kg'), line(100, 'bags')]}), isNull);
    expect(invoiceTotalQuantity({'items': [line(1, 'pcs'), line(2)]}), isNull);
    expect(invoiceTotalQuantity({'items': <Object?>[]}), 0);
  });

  group('memo template files', () {
    test('the six built-in designs read', () {
      for (final key in _templateKeys) {
        final template = _template(key);
        expect(template.key, key);
        expect(template.has(MemoBlockType.header) && template.has(MemoBlockType.items) && template.has(MemoBlockType.summary), isTrue);
        expect(template.name(true), isNotEmpty);
        expect(template.name(false), isNotEmpty);
      }
    });

    test('a file this app cannot draw reads as nothing (it prints classic)', () {
      Map<String, Object?> spec([Map<String, Object?> change = const {}]) => {
            ...jsonDecode(File('test/fixtures/memo_templates/compact.json').readAsStringSync()) as Map<String, Object?>,
            ...change,
          };
      List<Object?> blocks(Object? extra) => [...(spec()['blocks']! as List), extra];
      expect(MemoTemplate.tryParse(spec()), isNotNull);
      expect(MemoTemplate.tryParse(spec({'format': 2})), isNull);
      expect(MemoTemplate.tryParse(spec({'frame': 'wavy'})), isNull);
      expect(MemoTemplate.tryParse(spec({'key': 'classic'})), isNull);
      expect(MemoTemplate.tryParse(spec({'ink': 'blue'})), isNull);
      expect(MemoTemplate.tryParse(spec({'blocks': blocks({'type': 'map'})})), isNull);
      expect(MemoTemplate.tryParse(spec({'blocks': blocks({'type': 'header', 'style': 'pad'})})), isNull, reason: 'a block twice');
      expect(MemoTemplate.tryParse(spec({'blocks': blocks({'type': 'warranty_card', 'size': 3})})), isNull, reason: 'an unknown option');
      expect(MemoTemplate.tryParse(spec({'blocks': [{'type': 'header'}, {'type': 'items'}, {'type': 'notes'}]})), isNull, reason: 'no summary');
      expect(MemoTemplate.tryParse('not a map'), isNull);
      expect(MemoTemplate.tryParse(null), isNull);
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

    testWidgets('an English receipt with Latin names is all vector text', (tester) async {
      // Sheet memos draw their serif headings as pictures (memo templates);
      // a roll receipt has none, so Latin text stays text.
      _useLanguage('en');
      final pdf = await _build(tester, () => buildInvoicePdf(_invoice(), format: InvoiceFormat.roll80), 'invoice_roll80_en_vector');
      expect(_images(pdf), 0);
    });

    testWidgets('a sheet memo without a design prints with the memo pad (no classic)', (tester) async {
      _useLanguage('en');
      final none = await _build(tester, () => buildInvoicePdf(_invoice(), format: InvoiceFormat.a5), 'invoice_a5_fallback');
      final memoPad = await _build(
        tester,
        () => buildInvoicePdf(_invoice(), format: InvoiceFormat.a5, template: _template('memo_pad')),
        'invoice_a5_memo_pad',
      );
      expect(none.length, memoPad.length);
      // The app's copy of the memo pad is the server's file.
      expect(fallbackMemoTemplate.key, 'memo_pad');
      expect(jsonEncode(jsonDecode(File('test/fixtures/memo_templates/memo_pad.json').readAsStringSync())),
          jsonEncode(jsonDecode(File('lib/core/pdf/fallback_template.dart').readAsStringSync().split("r'''")[1].split("'''")[0])));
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

    // A paddy shop's purchase line carries its weighing (NEXT_TASKS ১৭): the
    // memo prints maunds at the maund rate, with the weights under the name.
    testWidgets('a weighed purchase prints on every paper, in both languages', (tester) async {
      final invoice = {
        ..._invoice(partyName: 'রহিম কৃষক', item: 'মিনিকেট ধান'),
        'type': 'purchase',
        'items': [
          {
            'id': 'l1',
            'name': 'মিনিকেট ধান',
            'quantity': 1950,
            'unitPrice': 36.38,
            'total': 70931.25,
            'paddy': {'grossKg': 2050, 'bags': 50, 'bagDeduct': 50, 'maundDeduct': 50, 'percentDeduct': 0, 'deductKg': 100, 'netKg': 1950, 'ratePerMaund': 1455, 'maundKg': 40, 'amount': 70931.25},
          },
        ],
        'subtotal': 70931.25,
        'discount': 0,
        'total': 70931.25,
        'paidAmount': 20000,
      };
      for (final language in ['en', 'bn']) {
        _useLanguage(language);
        for (final format in InvoiceFormat.values) {
          final pdf = await _build(tester, () => buildInvoicePdf(invoice, format: format), 'invoice_paddy_${format.name}_$language');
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

    testWidgets("the heading's texts on their own lines and the goods in pictures, in every design (NEXT_TASKS ৫৪, ৫৫)", (tester) async {
      for (final language in ['en', 'bn']) {
        _useLanguage(language);
        final bn = language == 'bn';
        final invoice = bn ? _invoice(partyName: 'মোঃ করিম মিয়া', item: 'রাউটার TP-Link Archer C6') : _invoice();
        for (final key in _templateKeys) {
          final template = _template(key);
          final plain = InvoiceSettings(
            template: key,
            proprietor: bn ? 'মোঃ আব্দুর রহমান' : 'Abdur Rahman',
            tagline: bn ? 'এখানে রাউটার, অনু, মোবাইল, ল্যাপটপ\nও সব ধরনের ইলেকট্রনিক পণ্য পাওয়া যায়' : 'Routers, ONU, mobiles, laptops\nand all electronic goods',
            storeAddress: bn ? 'কলেজ রোড, সাতমাথা, বগুড়া' : 'College Road, Satmatha, Bogura',
            phones: const [InvoicePhone('01799-000333', whatsapp: true), InvoicePhone('01819-556677')],
          );
          final full = plain.copyWith(
            goods: [
              for (final icon in ['router', 'onu', 'mobile', 'laptop', 'tv', 'cctv', 'washing_machine', 'fan'])
                InvoiceGood(icon, bn ? MemoGood.of(icon)!.bn : MemoGood.of(icon)!.en),
            ],
          );
          Future<Uint8List> draw(InvoiceSettings settings, String name, {Map<String, Object?>? of}) =>
              _build(tester, () => buildInvoicePdf(of ?? invoice, format: InvoiceFormat.a5, settings: settings, template: template), 'head_${key}_${name}_$language');
          final pdf = await draw(full, 'goods');
          expect(_pages(pdf), 1, reason: '$key $language');
          final without = await draw(plain, 'plain');
          expect(pdf.length, greaterThan(without.length + 2000), reason: '$key draws no pictures');
          expect(_pages(await draw(full.copyWith(addressFirst: true), 'address_first')), 1);
          // A picture from a newer app prints as its name.
          expect(await draw(plain.copyWith(goods: const [InvoiceGood('from_a_newer_app', 'Drone')]), 'unknown'), isNotEmpty);
          // A supplier's bill has no pictures.
          final bill = {...invoice, 'type': 'purchase'};
          final billPlain = await draw(plain, 'bill_plain', of: bill);
          expect((await draw(full, 'bill', of: bill)).length, closeTo(billPlain.length, 60), reason: '$key draws pictures on a purchase');
        }
      }
    });

    testWidgets('the memo templates render on both sheets, in both languages (NEXT_TASKS ৬)', (tester) async {
      for (final language in ['en', 'bn']) {
        _useLanguage(language);
        final bn = language == 'bn';
        final invoice = {
          ...(bn ? _invoice(partyName: 'মোঃ করিম মিয়া', item: 'স্যামসাং গ্যালাক্সি A15 (৮/২৫৬)') : _invoice()),
          'checkUrl': 'https://mystore.stackprovider.com/v/ax_P1BbuQ8eY_4d_prDxm_pSYUpOh7aw',
        };
        ((invoice['items'] as List).first as Map)['warrantyDays'] = 365;
        for (final key in _templateKeys) {
          final template = _template(key);
          final settings = InvoiceSettings(
            template: key,
            documentTitle: InvoiceDocumentTitle.cashMemo,
            topLine: bn ? 'বিসমিল্লাহির রাহমানির রাহিম' : '',
            proprietor: bn ? 'মোঃ আব্দুর রহিম' : 'Abdur Rahim',
            tagline: bn ? 'এখানে টিভি, ফ্রিজ, এসি, ফ্যান ও সব ধরনের ইলেকট্রিক মাল পাওয়া যায়' : 'TV, fridge, AC, fans and all electrical goods',
            storeAddress: bn ? 'সাতমাথা, বগুড়া-৫৮০০' : 'Satmatha, Bogura 5800',
            phones: const [InvoicePhone('01711-223344', whatsapp: true, bkash: true, nagad: true), InvoicePhone('01811-556677', bkash: true)],
            facebook: 'https://www.facebook.com/rahimelectronics/',
            website: 'https://rahim.com.bd/',
            showVerifyQr: true,
            termsNote: bn ? 'ভাঙা, পানি ঢোকা বা সিল খোলা হলে ওয়ারেন্টি থাকবে না।' : 'No warranty for broken, wet or opened units.',
            footerNote: bn ? 'বিক্রিত মাল ফেরত নেওয়া হয় না' : 'Goods once sold are not returned',
          );
          for (final format in [InvoiceFormat.a5, InvoiceFormat.a4]) {
            final pdf = await _build(
              tester,
              () => buildInvoicePdf(invoice, format: format, settings: settings, template: template),
              'memo_${key}_${format.name}_$language',
            );
            expect(_pages(pdf), 1, reason: '$key ${format.name} $language');
          }
          // The PDF that is sent: one page, as tall as the memo.
          final fit = await _build(
            tester,
            () => buildInvoicePdf(invoice, settings: settings, template: template, fit: true),
            'memo_${key}_fit_$language',
          );
          expect(_pages(fit), 1);
        }
      }
    });

    testWidgets('the memo prints in its own language, whatever the app is in', (tester) async {
      _useLanguage('bn');
      final invoice = _invoice();
      final template = _template('compact');
      Future<String> text(MemoLanguage language) async {
        final pdf = await _build(
          tester,
          () => buildInvoicePdf(invoice, settings: InvoiceSettings(template: 'compact', language: language), template: template),
          'memo_language_${language.wire}',
        );
        return latin1.decode(pdf);
      }

      // The page's text is in subset fonts; the document title is plain.
      final english = await text(MemoLanguage.en);
      final app = await text(MemoLanguage.app);
      expect(english, isNot(app));
      // Back outside the memo, the app's own words and numbers stay Bangla.
      expect(currentL10n.localeName, 'bn');
      expect(formatNumber(12), '১২');
      // (Dates: Bangla date symbols load at app start, not in tests.)
    });

    testWidgets('an A5 memo that runs over a page prints on A4', (tester) async {
      _useLanguage('en');
      final short = _invoice();
      final long = {
        ..._invoice(),
        'items': [
          for (var i = 0; i < 30; i++)
            {'id': 'l$i', 'name': 'Item ${i + 1}', 'quantity': 1, 'unitPrice': 100, 'total': 100, 'extras': <String, String>{}},
        ],
      };
      const settings = InvoiceSettings(template: 'compact');
      final template = _template('compact');
      await tester.runAsync(() async {
        expect(await fittedSheetFormat(short, InvoiceFormat.a5, settings, template), InvoiceFormat.a5);
        expect(await fittedSheetFormat(long, InvoiceFormat.a5, settings, template), InvoiceFormat.a4);
        expect(await fittedSheetFormat(long, InvoiceFormat.a4, settings, template), InvoiceFormat.a4);
        // Classic too.
        expect(await fittedSheetFormat(long, InvoiceFormat.a5, const InvoiceSettings(), null), InvoiceFormat.a4);
      });
    });

    testWidgets('a long memo runs onto more pages, and the icons can be off', (tester) async {
      _useLanguage('bn');
      final invoice = {
        ..._invoice(partyName: 'মোঃ করিম মিয়া'),
        'items': [
          for (var i = 0; i < 40; i++)
            {'id': 'l$i', 'name': 'পণ্য ${i + 1}', 'quantity': 1, 'unitPrice': 100, 'total': 100, 'extras': <String, String>{}},
        ],
      };
      const settings = InvoiceSettings(
        template: 'memo_pad',
        showContactIcons: false,
        phones: [InvoicePhone('01711-223344', whatsapp: true, bkash: true)],
        facebook: 'https://www.facebook.com/rahimelectronics/',
        website: 'rahim.com.bd',
      );
      final pdf = await _build(
        tester,
        () => buildInvoicePdf(invoice, format: InvoiceFormat.a5, settings: settings, template: _template('memo_pad')),
        'memo_long_a5_bn',
      );
      expect(_pages(pdf), greaterThan(1));
      // Sent rather than printed, the same memo is one tall page.
      final fit = await _build(
        tester,
        () => buildInvoicePdf(invoice, settings: settings, template: _template('memo_pad'), fit: true),
        'memo_long_fit_bn',
      );
      expect(_pages(fit), 1);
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
      // The list that goes to a supplier: two pages of it, so the rows break
      // across pages rather than run off the first.
      final goods = [
        for (var i = 1; i <= 40; i++)
          {
            'itemName': i.isOdd ? 'TP-Link Archer C6 AC1200' : 'ওয়ালটন ফ্যান ১৬',
            'serialNo': i.isOdd ? 'SN-2207$i' : null,
            'issue': i % 3 == 0 ? null : 'চালু হয় না',
            'claimNumber': 'WC-${1000 + i}',
            'quantity': i == 4 ? 3 : 1,
          },
      ];
      await _build(
        tester,
        () => buildWarrantyGoodsPdf(goods, storeName: 'সাকিব ইলেকট্রনিক্স', supplierName: 'Star Traders', slipNo: 'S-9'),
        'warranty_goods_bn',
      );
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
