// A line typed straight onto the bill (docs/INVOICE_PLAN.md): it prints and
// counts towards the total, but it is not in the catalog, so the payload
// carries no itemId and the server moves no stock for it.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';

void main() {
  group('an additional cart line', () {
    test('sends its name and no itemId, so no stock moves', () {
      final line = CartLine(item: CartLine.additionalItem('Repair charge', 500), quantity: 2, unitPrice: 500);

      expect(line.isAdditional, isTrue);
      final payload = line.toPayload();
      expect(payload.containsKey('itemId'), isFalse, reason: 'an itemId would make the server move stock');
      expect(payload['itemName'], 'Repair charge');
      expect(payload['quantity'], 2);
      expect(payload['unitPrice'], 500);
      expect(line.total, 1000);
    });

    test('is not something the till counts', () {
      final item = CartLine.additionalItem('Delivery', 120);

      expect(item.tracksStock, isFalse);
      expect(item.isOutOfStock, isFalse);
      expect(item.isLowStock, isFalse);
      expect(item.serialNoTracking, isFalse);
    });

    test('a catalog line still carries its itemId', () {
      const product = Item(id: 'i1', name: 'Anker 33W Charger', salePrice: 1650);
      final line = CartLine(item: product, unitPrice: 1650);

      expect(line.isAdditional, isFalse);
      expect(line.toPayload()['itemId'], 'i1');
    });
  });

  group('the autosaved cart', () {
    /// Several additional lines have to stay apart through the draft that the
    /// till writes on every change — they all have an empty item id, so
    /// anything keyed on that id would collapse them into one.
    test('keeps every additional line separate across a save and restore', () {
      final draft = PosDraft(
        lines: [
          CartLine(item: CartLine.additionalItem('Repair charge', 500), quantity: 2, unitPrice: 500),
          CartLine(item: const Item(id: 'i1', name: 'Anker 33W Charger', salePrice: 1650), unitPrice: 1650),
          CartLine(item: CartLine.additionalItem('Delivery', 120), quantity: 3, unitPrice: 120),
        ],
        walkInName: 'Karim',
      );

      final restored = PosDraft.fromJson(jsonDecode(jsonEncode(draft.toJson())) as Map<String, dynamic>);

      expect(restored.lines, hasLength(3));
      expect(restored.walkInName, 'Karim');

      final first = restored.lines[0];
      expect(first.isAdditional, isTrue);
      expect(first.item.name, 'Repair charge');
      expect(first.quantity, 2);
      expect(first.unitPrice, 500);

      expect(restored.lines[1].isAdditional, isFalse);
      expect(restored.lines[1].item.id, 'i1');

      final third = restored.lines[2];
      expect(third.isAdditional, isTrue);
      expect(third.item.name, 'Delivery');
      expect(third.quantity, 3);
      expect(third.unitPrice, 120);
    });

    test('a restored additional item is still not something the till counts', () {
      final draft = PosDraft(lines: [CartLine(item: CartLine.additionalItem('Labour', 300), unitPrice: 300)]);

      final restored = PosDraft.fromJson(jsonDecode(jsonEncode(draft.toJson())) as Map<String, dynamic>);

      expect(restored.lines.single.item.tracksStock, isFalse);
      expect(restored.lines.single.toPayload().containsKey('itemId'), isFalse);
    });
  });
}
