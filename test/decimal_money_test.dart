// Money to the paisa and quantities to a thousandth.
//
// Prices like ৳4.20 or ৳5.08 and quantities like 1.5 kg or 250 g could not
// be entered while every amount was an int. These pin down what replaced
// that, and that whole numbers — every record a shop already has — come
// through it exactly as before.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/amount_words.dart';
import 'package:store_management_app/core/utils/digit_input.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/utils/sms_text.dart';
import 'package:store_management_app/core/widgets/premium.dart';
import 'package:store_management_app/features/finance/loan_screens.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/l10n/app_localizations_bn.dart';
import 'package:store_management_app/l10n/app_localizations_en.dart';

TextEditingValue _type(TextInputFormatter formatter, String text) =>
    formatter.formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length)));

void main() {
  setUp(() => setMoneyLanguage('en'));

  group('rounding', () {
    test('money keeps the paisa and loses the binary noise', () {
      expect(roundMoney(4.2), 4.2);
      expect(roundMoney(5.08), 5.08);
      expect(roundMoney(0.1 + 0.2), 0.3);
      expect(roundMoney(1.005), 1.01);
      expect(roundMoney(-1.005), -1.01);
    });

    test('a quantity keeps a thousandth', () {
      expect(roundQty(1.5), 1.5);
      expect(roundQty(0.1 * 3), 0.3);
      expect(roundQty(1.0005), 1.001);
    });

    test('whole numbers are untouched', () {
      for (final value in [0, 1, 42, 1250, 637145, -500]) {
        expect(roundMoney(value), value);
        expect(roundQty(value), value);
      }
    });

    test('a whole number goes to the server as an int, as it always did', () {
      expect(jsonNumber(42.0), isA<int>());
      expect(jsonNumber(42.0), 42);
      expect(jsonNumber(42.5), 42.5);
      expect(jsonQty(2.0), isA<int>());
      expect(jsonQty(0.25), 0.25);
    });
  });

  group('showing money and quantities', () {
    test('whole taka read as before; paisa show both places', () {
      expect(formatMoney(125000), '৳1,25,000');
      expect(formatMoney(42), '৳42');
      expect(formatMoney(42.5), '৳42.50');
      expect(formatMoney(5.08), '৳5.08');
      expect(formatMoneyPlain(1250.5), '1,250.50');
    });

    test('quantities drop trailing zeros and keep up to three places', () {
      expect(formatQuantity(2), '2');
      expect(formatQuantity(1.5), '1.5');
      expect(formatQuantity(0.25), '0.25');
      expect(formatQuantity(1.125), '1.125');
    });

    test('a value written back into a box reads as typed, never 42.0', () {
      expect(moneyInputText(42), '42');
      expect(moneyInputText(42.5), '42.5');
      expect(moneyInputText(5.08), '5.08');
      expect(quantityInputText(2), '2');
      expect(quantityInputText(0.25), '0.25');
      expect(quantityInputText(1.125), '1.125');
    });

    test('Bangla digits with paisa', () {
      setMoneyLanguage('bn');
      addTearDown(() => setMoneyLanguage('en'));
      expect(formatMoney(42.5), '৳৪২.৫০');
      expect(formatQuantity(1.5), '১.৫');
    });
  });

  group('the big totals', () {
    test('are read at a glance: whole taka, to the nearest', () {
      expect(formatWholeMoney(41583.3), '৳41,583');
      expect(formatWholeMoney(41583.5), '৳41,584');
      expect(formatWholeMoney(1250), '৳1,250');
      expect(formatWholeMoney(0.4), '৳0');
      expect(formatWholeMoney(-12.6), '-৳13');
      setMoneyLanguage('bn');
      expect(formatWholeMoney(41583.3), '৳৪১,৫৮৩');
      // What somebody pays or owes keeps its paisa.
      expect(formatMoney(41583.3), '৳৪১,৫৮৩.৩০');
    });

    testWidgets('on the Sales page, with what is received and due beside them', (tester) async {
      Future<void> show({required bool whole}) async {
        await tester.pumpWidget(MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Scaffold(
            body: SummaryStrip(
              key: UniqueKey(),
              label: 'Total',
              amount: 41583.3,
              whole: whole,
              stats: const [SummaryStat('Received', 41000.25), SummaryStat('Due', 583.05)],
            ),
          ),
        ));
        await tester.pumpAndSettle();
      }

      await show(whole: true);
      for (final text in ['৳41,583', '৳41,000', '৳583']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      // Every other list's total is exact, as it was.
      await show(whole: false);
      for (final text in ['৳41,583.30', '৳41,000.25', '৳583.05']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });
  });

  group('typing money and quantities', () {
    test('money takes a point and two places', () {
      expect(_type(DigitsInputFormatter.money, '42.509').text, '42.50');
      expect(_type(DigitsInputFormatter.money, '4.2').text, '4.2');
      expect(_type(DigitsInputFormatter.money, '১২.৫').text, '12.5');
      expect(_type(DigitsInputFormatter.money, '1.2.3').text, '1.23');
    });

    test('a quantity takes a point and three places', () {
      expect(_type(DigitsInputFormatter.quantity, '1.5').text, '1.5');
      expect(_type(DigitsInputFormatter.quantity, '0.2505').text, '0.250');
    });

    test('whole fields stay whole', () {
      expect(_type(DigitsInputFormatter.whole, '1.5').text, '15');
    });

    test('parsers read what was typed', () {
      expect(parseMoney('৳ 1,250.50'), 1250.5);
      expect(parseMoney('abc'), 0);
      expect(parseQuantity('0.25'), 0.25);
      expect(parseQuantity(''), isNull);
    });
  });

  group('reading the server', () {
    test('old whole-number records and new decimal ones both read', () {
      final item = Item.fromJson({
        'id': 'i1',
        'name': 'Rice',
        'salePrice': 42.5,
        'purchasePrice': 38,
        'currentStock': 12.25,
        'conversionRate': 1000,
      });
      expect(item.salePrice, 42.5);
      expect(item.purchasePrice, 38);
      expect(item.currentStock, 12.25);
      expect(item.conversionRate, 1000);
    });

    test('money as text reads too', () {
      final json = <String, dynamic>{'amount': '5.08', 'qty': '1.5'};
      expect(json.money('amount'), 5.08);
      expect(json.qty('qty'), 1.5);
    });

    test('a gram of a ৳120 kilo costs ৳0.12, not nothing', () {
      const item = Item(
        id: 'i1',
        name: 'Sugar',
        salePrice: 120,
        conversionRate: 1000,
        unit: Unit(id: 'kg', fullName: 'Kilogram', shortName: 'kg'),
        secondaryUnit: Unit(id: 'g', fullName: 'Gram', shortName: 'g'),
      );
      expect(item.secondaryUnitPrice, 0.12);
    });
  });

  group('the till', () {
    test('1.5 kg at ৳42.50 is ৳63.75, sent as the server reads it', () {
      final line = CartLine(item: const Item(id: 'i1', name: 'Rice', salePrice: 42.5), quantity: 1.5, unitPrice: 42.5);
      expect(line.total, 63.75);
      final payload = line.toPayload();
      expect(payload['quantity'], 1.5);
      expect(payload['unitPrice'], 42.5);
    });

    test('250 g sold by the gram moves 250 g of stock', () {
      const item = Item(
        id: 'i1',
        name: 'Sugar',
        salePrice: 120,
        conversionRate: 1000,
        unit: Unit(id: 'kg', fullName: 'Kilogram', shortName: 'kg'),
        secondaryUnit: Unit(id: 'g', fullName: 'Gram', shortName: 'g'),
      );
      final byGram = CartLine(item: item, quantity: 250, unitPrice: 0.12, useSecondaryUnit: true);
      expect(byGram.baseQuantity, 250);
      expect(byGram.total, 30);
      final byKilo = CartLine(item: item, quantity: 1.5, unitPrice: 120);
      expect(byKilo.baseQuantity, 1500);
      expect(byKilo.total, 180);
    });

    test('a whole-number line still sends whole numbers', () {
      final line = CartLine(item: const Item(id: 'i1', name: 'Bulb', salePrice: 120), quantity: 2, unitPrice: 120);
      final payload = line.toPayload();
      expect(payload['quantity'], isA<int>());
      expect(payload['unitPrice'], isA<int>());
      expect(line.total, 240);
    });

    test('a percentage discount stays whole on a whole bill, and keeps paisa otherwise', () {
      expect(percentOf(105, 10), 11);
      expect(percentOf(42.5, 10), 4.25);
    });
  });

  group('words and messages', () {
    test('an invoice reads its paisa out', () {
      final en = AppLocalizationsEn();
      final bn = AppLocalizationsBn();
      expect(moneyInWords(1250, bangla: false, l10n: en), 'One thousand two hundred fifty taka only');
      expect(moneyInWords(42.5, bangla: false, l10n: en), 'Forty-two taka and fifty paisa only');
      expect(moneyInWords(42.5, bangla: true, l10n: bn), 'বিয়াল্লিশ টাকা পঞ্চাশ পয়সা মাত্র');
    });

    test('an SMS writes paisa only when there are some', () {
      expect(smsMoney(1250, 'en'), 'Tk 1,250');
      expect(smsMoney(42.5, 'en'), 'Tk 42.50');
      expect(smsMoney(125000.08, 'bn'), '৳১,২৫,০০০.০৮');
    });
  });

  group('loan preview', () {
    test('a whole-taka loan still splits in whole taka', () {
      final schedule = buildLoanSchedule(type: 'installment', totalAmount: 1000, count: 3, frequency: 'monthly', start: DateTime(2026));
      expect(schedule.map((e) => e.amount), [334, 333, 333]);
    });

    test('a loan with paisa splits to the paisa and sums exactly', () {
      final schedule = buildLoanSchedule(type: 'installment', totalAmount: 10.01, count: 3, frequency: 'monthly', start: DateTime(2026));
      expect(schedule.map((e) => e.amount), [3.34, 3.34, 3.33]);
      expect(roundMoney(schedule.fold<double>(0, (s, e) => s + e.amount)), 10.01);
    });

    test('percent interest is kept to the paisa', () {
      final schedule = buildLoanSchedule(type: 'bank', totalAmount: 1234, count: 1, frequency: 'monthly', start: DateTime(2026), interestType: 'percent', interestValue: 1.5);
      expect(schedule.single.amount, 18.51);
    });
  });
}
