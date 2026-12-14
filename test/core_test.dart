import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/barcode.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_exception.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/digit_input.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/features/auth/otp_screen.dart';
import 'package:store_management_app/features/finance/loan_screens.dart';
import 'package:store_management_app/features/items/category_picker.dart';
import 'package:store_management_app/features/notifications/notifications_screen.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';

Item _item(String id, String name, {String? code, Money price = 100, String type = 'product', Qty stock = 5, Qty? rate, Unit? secondary, Json? custom}) =>
    Item(
      id: id,
      name: name,
      itemCode: code,
      salePrice: price,
      type: type,
      currentStock: stock,
      minStockAlert: 2,
      conversionRate: rate,
      unit: const Unit(id: 'u1', fullName: 'Box', shortName: 'box'),
      secondaryUnit: secondary,
      customFields: custom,
    );

void main() {
  group('money', () {
    test('formats taka with South-Asian grouping and no decimals', () {
      expect(formatMoney(125000), '৳1,25,000');
      expect(formatNumber(1250), '1,250');
    });

    test('parses user input into whole taka', () {
      expect(parseMoney('৳ 1,250'), 1250);
      expect(parseMoney(''), 0);
      expect(parseMoney('abc'), 0);
    });
  });

  // A phone set to বাংলা types ০-৯ on its number row, and an amount
  // pasted out of an invoice or an SMS this app sent carries them too. A
  // numeric field that drops them leaves the shop owner typing into a box
  // where nothing appears; one that keeps them shows a number its own
  // validator then rejects.
  group('compact money', () {
    test('leads with the symbol in both languages', () {
      setMoneyLanguage('en');
      addTearDown(() => setMoneyLanguage('en'));
      expect(formatMoneyCompact(147000), '৳1.47L');
      expect(formatMoneyCompact(-147000), '-৳1.47L');
      // Below a lakh it is the plain amount, not a compact one.
      expect(formatMoneyCompact(99999), '৳99,999');

      setMoneyLanguage('bn');
      // Bangla's currency pattern puts the symbol last, which left a lakh
      // reading "১.৪৭ লা৳" — the sign looking like the end of the word.
      expect(formatMoneyCompact(147000), startsWith('৳'));
      expect(formatMoneyCompact(147000).contains('৳'), isTrue);
      expect(formatMoneyCompact(147000).endsWith('৳'), isFalse);
    });
  });

  group('numbers typed in Bangla', () {
    test('reads Bangla digits as the numbers they are', () {
      expect(toWesternDigits('১,২৫০'), '1,250');
      expect(parseMoney('৳২,৫০০'), 2500);
      expect(parseWholeNumber('১০০'), 100);
      expect(parseDecimal('১২.৫'), 12.5);
    });

    test('tells an empty field from one that holds no number', () {
      expect(parseWholeNumber(''), isNull);
      expect(parseWholeNumber('   '), isNull);
      expect(parseWholeNumber('abc'), isNull);
      expect(parseWholeNumber('0'), 0);
      expect(parseDecimal('.'), isNull);
    });

    test('keeps a minus, so an advance balance survives', () {
      expect(parseWholeNumber('-500'), -500);
      expect(parseWholeNumber('-৫০০'), -500);
      expect(parseDecimal('-2.5'), -2.5);
    });

    test('an amount field rewrites Bangla digits as they are typed', () {
      const formatter = DigitsInputFormatter.whole;
      final result = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '২৫০০', selection: TextSelection.collapsed(offset: 4)),
      );
      expect(result.text, '2500');
      expect(result.selection.baseOffset, 4);
    });

    test('an amount field drops what it cannot hold', () {
      const formatter = DigitsInputFormatter.whole;
      expect(
        formatter
            .formatEditUpdate(
              TextEditingValue.empty,
              const TextEditingValue(text: '৳২,৫০০', selection: TextSelection.collapsed(offset: 6)),
            )
            .text,
        '2500',
      );
      // A minus and a decimal point only where the field allows them.
      expect(
        formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '-12.5')).text,
        '125',
      );
      expect(
        DigitsInputFormatter.wholeSigned
            .formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '-500'))
            .text,
        '-500',
      );
      expect(
        DigitsInputFormatter.decimalNumber
            .formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '12.5.7'))
            .text,
        '12.57',
      );
    });
  });

  // A promised payment time means a time in the shop, not on whatever
  // timezone the phone is set to. The emulator runs on UTC, so this is the
  // difference between "noon" and "6 pm" to a customer.
  group("the store's clock", () {
    test('reads a UTC moment as the shop reads it', () {
      // 06:00 UTC is midday in Dhaka.
      final wall = storeWallClock(DateTime.utc(2026, 11, 12, 6));
      expect(wall.hour, 12);
      expect(wall.day, 12);
      // And just before midnight Dhaka is still the same day there.
      expect(storeWallClock(DateTime.utc(2026, 11, 12, 17, 30)).day, 12);
      expect(storeWallClock(DateTime.utc(2026, 11, 12, 18, 30)).day, 13);
    });

    test('turns the shop wall clock back into the moment it names', () {
      final utc = fromStoreWallClock(DateTime(2026, 11, 12, 12));
      expect(utc.isUtc, isTrue);
      expect(utc, DateTime.utc(2026, 11, 12, 6));
      // Round trip.
      expect(storeWallClock(utc).hour, 12);
    });

    test('offers the next midday in the shop, never one already gone', () {
      // 09:00 Dhaka: midday today is still ahead.
      final morning = nextStoreNoon(DateTime.utc(2026, 11, 12, 3));
      expect(storeWallClock(morning), DateTime.utc(2026, 11, 12, 12));

      // 15:00 Dhaka: midday has passed, so tomorrow.
      final afternoon = nextStoreNoon(DateTime.utc(2026, 11, 12, 9));
      expect(storeWallClock(afternoon), DateTime.utc(2026, 11, 13, 12));

      // Exactly midday counts as passed, so the promise is never "now".
      expect(storeWallClock(nextStoreNoon(DateTime.utc(2026, 11, 12, 6))), DateTime.utc(2026, 11, 13, 12));
    });

    test('shows a promised moment in the shop reading, whatever the device', () {
      expect(formatStoreDateTime(DateTime.utc(2026, 11, 12, 6)), contains('12:00'));
      expect(formatStoreDateTime(null), '\u2014');
    });
  });

  group('dates', () {
    test('date range query uses yyyy-MM-dd', () {
      final range = DateRangeValue(from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 12), customLabel: 'x');
      expect(range.toQuery(), {'from': '2026-10-01', 'to': '2026-10-12'});
      expect(DateRangeValue.all().toQuery(), isEmpty);
    });

    test('the days a summary counted open under the name they have', () {
      // A report notification carries dates, not the name of a range. The
      // screen it opens should say "Today", not two dates — and should say
      // "Yesterday" once the night has passed, because the same link read in
      // the morning is about yesterday.
      final today = DateTime.now();
      final midnight = DateTime(today.year, today.month, today.day);
      final yesterday = midnight.subtract(const Duration(days: 1));

      expect(DateRangeValue.named(midnight, midnight).preset, DateRangePreset.today);
      expect(DateRangeValue.named(yesterday, yesterday).preset, DateRangePreset.yesterday);

      final lastMonth = DateRangeValue.lastMonth();
      expect(DateRangeValue.named(lastMonth.from!, lastMonth.to!).preset, DateRangePreset.lastMonth);

      // Days that spell out no preset stay a custom range, keeping its dates.
      final odd = DateRangeValue.named(DateTime(2026, 3, 7), DateTime(2026, 3, 9));
      expect(odd.preset, DateRangePreset.custom);
      expect(odd.toQuery(), {'from': '2026-03-07', 'to': '2026-03-09'});
    });

    test('ages read as an age however old they are', () {
      String ago(Duration since) => timeAgo(DateTime.now().subtract(since));
      expect(ago(const Duration(seconds: 5)), 'just now');
      expect(ago(const Duration(minutes: 20)), '20m ago');
      expect(ago(const Duration(hours: 5)), '5h ago');
      expect(ago(const Duration(days: 3)), '3d ago');
      expect(ago(const Duration(days: 21)), '3w ago');
      expect(ago(const Duration(days: 90)), '3mo ago');
      expect(ago(const Duration(days: 800)), '2y ago');
      expect(timeAgo(null), '—');
    });

    test('Bangla ages use Bangla digits and words', () async {
      await initializeDateFormatting('bn');
      setDateLanguage('bn');
      addTearDown(() => setDateLanguage('en'));
      expect(timeAgo(DateTime.now().subtract(const Duration(days: 90))), '৩ মাস আগে');
      expect(timeAgo(DateTime.now().subtract(const Duration(days: 21))), '৩ সপ্তাহ আগে');
    });
  });

  group('json helpers', () {
    test('are lenient about types', () {
      final json = <String, dynamic>{'a': '12', 'b': 3.7, 'c': null, 'd': 'true', 'list': ['x', 1]};
      expect(json.integer('a'), 12);
      expect(json.integer('b'), 4);
      expect(json.str('c', 'fallback'), 'fallback');
      expect(json.boolean('d'), isTrue);
      expect(json.strList('list'), ['x', '1']);
    });
  });

  group('catalog search', () {
    final state = CatalogState(
      loaded: true,
      items: [
        _item('1', 'Redmi Note 13', code: '8901'),
        _item('2', 'Samsung A15', code: '8902'),
        _item('3', 'Screen guard Redmi', code: 'SG-1'),
        _item('4', 'Repair service', type: 'service'),
      ],
    );

    test('matches every token, ranks exact code first', () {
      expect(state.search('redmi').map((i) => i.id), containsAll(['1', '3']));
      expect(state.search('8902').first.id, '2');
      expect(state.search('redmi guard').single.id, '3');
    });

    test('filters by type and finds barcodes exactly', () {
      expect(state.search('', type: 'service').single.id, '4');
      expect(state.byCode('sg-1')?.id, '3');
      expect(state.byCode('89'), isNull);
    });

    test('barcode lookup ignores scanner noise and UPC-A/EAN-13 spelling', () {
      final upc = CatalogState(
        loaded: true,
        items: [
          _item('1', 'Charger', code: '012345678905'),
          _item('2', 'Cable', code: '5901234123457'),
        ],
      );
      expect(upc.byCode('0012345678905')?.id, '1');
      expect(upc.byCode('5901234123457\u001d')?.id, '2');
      expect(upc.byCode(' 012345678905\r\n')?.id, '1');
      expect(barcodeKeys('012345678905'), {'012345678905', '0012345678905'});
      expect(barcodeKeys('\u200b'), isEmpty);
    });
  });

  group('item form category ranking', () {
    Item withCategories(String id, List<String> categoryIds) =>
        Item(id: id, name: 'Item $id', salePrice: 10, type: 'product', categoryIds: categoryIds);

    const all = [
      Category(id: 'c1', name: 'Zinc'),
      Category(id: 'c2', name: 'Audio'),
      Category(id: 'c3', name: 'Cables'),
      Category(id: 'c4', name: 'Rare'),
    ];
    final catalog = CatalogState(
      loaded: true,
      categories: all,
      items: [
        withCategories('1', ['c3']),
        withCategories('2', ['c3']),
        withCategories('3', ['c3']),
        withCategories('4', ['c2']),
      ],
    );

    test('puts the item\'s own categories first, then the most-used', () {
      expect(rankCategories(catalog, {'c1'}).map((c) => c.id).toList(), ['c1', 'c3', 'c2', 'c4']);
    });

    test('falls back to name order when nothing uses a category', () {
      expect(rankCategories(const CatalogState(loaded: true, categories: all), {}).map((c) => c.id).toList(),
          ['c2', 'c3', 'c4', 'c1']);
    });
  });

  group('POS cart line', () {
    test('payload carries units, serials and warranty like the web form', () {
      final line = CartLine(
        item: _item('1', 'Charger', price: 650, rate: 10, secondary: const Unit(id: 'u2', fullName: 'Piece', shortName: 'pcs')),
        quantity: 2,
        unitPrice: 650,
        serials: ['A1', 'A2'],
        warrantyLabel: '1 Year',
        warrantyDays: 365,
      );
      final payload = line.toPayload();
      expect(payload['quantity'], 2);
      expect(payload['unitPrice'], 650);
      expect(payload['serialNo'], 'A1,A2');
      expect(payload['unit'], 'box');
      expect(payload['secondaryUnit'], 'pcs');
      expect(payload['secondaryUnitPrice'], 65);
      expect(payload['warrantyDays'], 365);
      expect(line.total, 1300);
      // Primary unit consumes stock in base (secondary) units.
      expect(line.baseQuantity, 20);
    });

    test('custom secondary price wins over the conversion', () {
      final line = CartLine(
        item: _item('1', 'Tile', price: 1000, rate: 4, secondary: const Unit(id: 'u2', fullName: 'Piece', shortName: 'pc'), custom: {'secondarySalePrice': 300}),
        unitPrice: 1000,
      );
      expect(line.secondaryPrice, 300);
    });
  });

  group('loan schedule preview (mirrors web buildSchedule)', () {
    test('splits the amount so it sums exactly', () {
      final schedule = buildLoanSchedule(type: 'installment', totalAmount: 1000, count: 3, frequency: 'monthly', start: DateTime(2026, 1, 31));
      expect(schedule.map((e) => e.amount), [334, 333, 333]);
      expect(schedule.fold<double>(0, (s, e) => s + e.amount), 1000);
    });

    test('interest-only loans charge per-period interest', () {
      final schedule = buildLoanSchedule(type: 'bank', totalAmount: 100000, count: 2, frequency: 'monthly', start: DateTime(2026), interestType: 'percent', interestValue: 2);
      expect(schedule.map((e) => e.amount), [2000, 2000]);
    });
  });

  group('notification deep links', () {
    test('map web paths to app routes', () {
      expect(appRouteForWebLink('/sales/0123456789abcdef01234567'), '/sales/0123456789abcdef01234567');
      expect(appRouteForWebLink('/items/products/edit/0123456789abcdef01234567'), '/items/0123456789abcdef01234567');
      expect(appRouteForWebLink('/expenses/loans/0123456789abcdef01234567'), '/loans/0123456789abcdef01234567');
      expect(appRouteForWebLink(null), isNull);
    });
  });

  group('api errors', () {
    test('parse the server envelope including field errors', () {
      final response = Response<dynamic>(
        requestOptions: RequestOptions(path: '/items'),
        statusCode: 422,
        data: {
          'error': {
            'code': 'VALIDATION_FAILED',
            'message': 'Some fields are invalid',
            'details': {
              'fieldErrors': {
                'name': ['Item name is required'],
              },
            },
          },
        },
      );
      final error = ApiException.fromResponse(response);
      expect(error.code, 'VALIDATION_FAILED');
      expect(error.isValidation, isTrue);
      expect(error.fieldError('name'), 'Item name is required');
    });

    test('connection problems are network errors', () {
      final error = ApiException.from(DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError));
      expect(error.isNetwork, isTrue);
    });
  });

  group('store context', () {
    test('can() follows the permission matrix', () {
      final store = StoreContext.fromJson({
        'store': {'id': 's1', 'name': 'Shop'},
        'role': 'seller',
        'memberId': 'm1',
        'permissions': {
          'sales': ['create', 'read', 'delete'],
          'purchase': <String>[],
        },
        'criteria': {'viewPurchasePrice': false},
        'itemSettings': <String, dynamic>{},
      });
      expect(store.can('sales', 'create'), isTrue);
      expect(store.can('purchase', 'read'), isFalse);
      expect(store.viewPurchasePrice, isFalse);
    });

    test('a seller may delete a sale without managing every invoice', () {
      final seller = StoreContext.fromJson({
        'store': {'id': 's1', 'name': 'Shop'},
        'role': 'seller',
        'memberId': 'm1',
        'permissions': {
          'sales': ['create', 'update', 'delete', 'read'],
        },
        'criteria': {'viewPurchasePrice': false, 'manageAllSales': false},
        'itemSettings': <String, dynamic>{},
      });
      expect(seller.can('sales', 'delete'), isTrue);
      expect(seller.manageAllSales, isFalse);
    });

    test('manageAllSales is off when the server does not send it', () {
      final store = StoreContext.fromJson({
        'store': {'id': 's1', 'name': 'Shop'},
        'role': 'owner',
        'memberId': 'm1',
        'permissions': <String, dynamic>{},
        'criteria': <String, dynamic>{},
        'itemSettings': <String, dynamic>{},
      });
      expect(store.manageAllSales, isFalse);
    });
  });

  group('sign-in code entry', () {
    test('finds the code in pasted email text', () {
      expect(extractOtp('Your My Store code is 482913. It expires in 10 minutes.'), '482913');
      expect(extractOtp('482 913'), '482913');
      expect(extractOtp('৪৮২৯১৩'), '482913');
      expect(extractOtp('Order 20261013 shipped'), isNull);
      expect(extractOtp('hello'), isNull);
    });

    TextEditingValue type(String before, String after) =>
        const OtpInputFormatter().formatEditUpdate(TextEditingValue(text: before), TextEditingValue(text: after));

    test('keeps typed digits and replaces a paste with the code in it', () {
      expect(type('48', '482').text, '482');
      expect(type('', 'Code: 482913 (valid 10 min)').text, '482913');
      expect(type('12', '12482913').text, '124829');
      expect(type('', '৪৮২').text, '482');
      expect(type('482913', '4829137').text, '482913');
    });
  });

  group('payment methods', () {
    // All six, card under bank (plan answer ঘ৫).
    test('offers cash, bKash, Nagad, Rocket, Bangla QR, bank or card', () {
      expect(paymentMethods, ['cash', 'bkash', 'nogod', 'bangla_qr', 'bank_transfer']);
      expect(paymentMethodLabel('rocket'), 'Rocket');
      expect(paymentMethodLabel('bank_transfer'), 'Bank / Card');
    });

    test('labels every stored spelling, including retired methods', () {
      expect(paymentMethodLabel('nagad'), 'Nagad');
      expect(paymentMethodLabel('bank'), 'Bank / Card');
      expect(paymentMethodLabel('bangla_qr'), 'Bangla QR');
      expect(paymentMethodLabel('card'), 'Card');
      expect(paymentMethodLabel('mobile_banking'), 'Mobile banking');
      expect(paymentMethodLabel(null), '—');
      expect(normalizePaymentMethod(' Nagad '), 'nogod');
    });

    test('asks for a transaction ID only where one is issued', () {
      expect(paymentMethodNeedsReference('bkash'), isTrue);
      expect(paymentMethodNeedsReference('bangla_qr'), isTrue);
      expect(paymentMethodNeedsReference('rocket'), isTrue);
      expect(paymentMethodLogo('nogod'), 'assets/payment/nagad.png');
      expect(paymentMethodLogo('nagad'), 'assets/payment/nagad.png');
      expect(paymentMethodLogo('bkash'), 'assets/payment/bkash.png');
      expect(paymentMethodLogo('cash'), isNull);
      expect(paymentMethodNeedsReference('cash'), isFalse);
    });
  });

  group('invoice payment history', () {
    test('splits what came in at the sale from later payments', () {
      final sale = Sale.fromJson({
        'id': 's1',
        'invoiceNumber': 'INV-1',
        'total': 1000,
        'receivedAmount': 700,
        'due': 300,
        'payments': [
          {'id': 'p1', 'amount': 300, 'paymentAmount': 500, 'paymentMethod': 'bkash'},
        ],
      });
      expect(sale.receivedAtSale, 400);
      expect(sale.payments.single.paymentAmount, 500);
    });

    test('reads how a payment was split', () {
      final payment = Payment.fromJson({
        'id': 'p1',
        'type': 'IN',
        'partyId': 'c1',
        'amount': 500,
        'allocations': [
          {'invoiceId': 's1', 'invoiceNumber': 'INV-1', 'amount': 300},
        ],
        'unallocated': 200,
      });
      expect(payment.allocations.single.invoiceNumber, 'INV-1');
      expect(payment.unallocated, 200);
    });
  });

  testWidgets('status chips show text, not just color', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const Scaffold(body: Row(children: [StatusChip('partial'), MoneyText(1500)])),
    ));
    expect(find.text('Partial'), findsOneWidget);
    expect(find.text('৳1,500'), findsOneWidget);
  });

  testWidgets('trend badges keep the sign of the change', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const Scaffold(body: Column(children: [TrendBadge(percent: -44.2), TrendBadge(percent: 12.5)])),
    ));
    expect(find.text('-44.2%'), findsOneWidget);
    expect(find.text('+12.5%'), findsOneWidget);
  });
}
