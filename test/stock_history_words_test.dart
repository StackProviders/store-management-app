// The stock history names every movement in the app's language: the ones the
// shop makes by hand read "Adjust in" in a Bangla app until 3.9.0.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

void main() {
  // `InventoryTransactionType` in the server's queries/inventory.ts.
  const types = [
    'sale', 'purchase', 'sales-return', 'purchase-return', 'adjust-in', 'adjust-out', 'cancel', 'return', //
    'warranty-out', 'warranty-in', 'warranty-cancel', 'exchange-out', 'exchange-in', 'transfer-out', 'transfer-in', 'transfer-back',
  ];
  test('every movement has a Bangla name, and no two share one', () {
    final names = [for (final type in types) movementLabel(lookupAppLocalizations(const Locale('bn')), type)];
    for (final name in names) {
      expect(name, isNot(matches(RegExp('[A-Za-z]'))), reason: name);
    }
    expect(names.toSet(), hasLength(types.length));
  });
}
