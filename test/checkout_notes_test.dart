// NEXT_TASKS ৭: the note chips on the payment sheet follow the bill.
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';

void main() {
  test('notes round the bill up, above it, at most four', () {
    expect(notesFor(20), [50, 100, 500, 1000]);
    expect(notesFor(1270), [1300, 1500, 2000, 5000]);
    expect(notesFor(500), [1000, 5000]);
    expect(notesFor(2480), [2500, 3000, 5000]);
    expect(notesFor(7200), [7500, 8000, 10000]);
    expect(notesFor(7230), [7250, 7300, 7500, 8000]);
    expect(notesFor(0), isEmpty);
    expect(notesFor(12.5), [50, 100, 500, 1000]);
  });

  test('a box for 0 starts empty, anything else shows its digits', () {
    expect(moneyFieldText(0), '');
    expect(moneyFieldText(0.001), '');
    expect(moneyFieldText(1250), '1250');
    expect(moneyFieldText(42.5), '42.5');
    expect(quantityFieldText(0), '');
    expect(quantityFieldText(1.5), '1.5');
  });
}
