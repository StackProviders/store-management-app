// A line typed straight onto the bill (docs/INVOICE_PLAN.md): it prints and
// counts towards the total, but it is not in the catalog, so the payload
// carries no itemId and the server moves no stock for it.
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';

void main() {
  group('a one-off cart line', () {
    test('sends its name and no itemId, so no stock moves', () {
      final line = CartLine(item: CartLine.oneOffItem('Repair charge', 500), quantity: 2, unitPrice: 500);

      expect(line.isOneOff, isTrue);
      final payload = line.toPayload();
      expect(payload.containsKey('itemId'), isFalse, reason: 'an itemId would make the server move stock');
      expect(payload['itemName'], 'Repair charge');
      expect(payload['quantity'], 2);
      expect(payload['unitPrice'], 500);
      expect(line.total, 1000);
    });

    test('is not something the till counts', () {
      final item = CartLine.oneOffItem('Delivery', 120);

      expect(item.tracksStock, isFalse);
      expect(item.isOutOfStock, isFalse);
      expect(item.isLowStock, isFalse);
      expect(item.serialNoTracking, isFalse);
    });

    test('a catalog line still carries its itemId', () {
      const product = Item(id: 'i1', name: 'Anker 33W Charger', salePrice: 1650);
      final line = CartLine(item: product, unitPrice: 1650);

      expect(line.isOneOff, isFalse);
      expect(line.toPayload()['itemId'], 'i1');
    });
  });
}
