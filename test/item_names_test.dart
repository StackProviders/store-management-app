// NEXT_TASKS ৫: names that are the same item.
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/utils/item_names.dart';

void main() {
  bool same(String a, String b) => itemNameKey(a) == itemNameKey(b);

  test('word order, case and spaces do not matter', () {
    expect(same('ওসাকা 15 ওয়াট', '15 ওয়াট ওসাকা'), isTrue);
    expect(same('Osaka 15 Watt', 'osaka   15 watt'), isTrue);
  });

  test('৫ and 5, and a unit glued on or spelled out', () {
    expect(same('ওসাকা ১৫ ওয়াট', 'ওসাকা 15 ওয়াট'), isTrue);
    expect(same('Osaka 15W', 'Osaka 15 watt'), isTrue);
    expect(same('Osaka 15W', 'ওসাকা 15 ওয়াট'), isTrue);
    expect(same('Napa 500mg', 'Napa 500 mg'), isTrue);
  });

  test('either script', () {
    expect(same('ওসাকা 15 ওয়াট', 'Osaka 15W'), isTrue);
    expect(same('ফ্যান', 'Fan'), isTrue);
  });

  test('different items stay different', () {
    expect(same('Osaka 15W', 'Osaka 20W'), isFalse);
    expect(same('Osaka 15W', 'Osaka 15W LED'), isFalse);
    expect(same('Walton Fan 16', 'Walton Fan 18'), isFalse);
    expect(same('Napa 500mg', 'Napa Extra 500mg'), isFalse);
  });

  test('the same keys as the server (tests/unit/item-name-key.test.ts)', () {
    expect(itemNameKey('ওসাকা 15 ওয়াট'), '15 osaka w');
    expect(itemNameKey('Walton Fan 16'), '16 fan ualton');
  });

  test('findSameName skips the item being edited', () {
    final items = ['Osaka 15W', 'Walton Fan 16'];
    expect(findSameName(items, '15 ওয়াট ওসাকা', (s) => s), 'Osaka 15W');
    expect(findSameName(items, '15 ওয়াট ওসাকা', (s) => s, except: (s) => s == 'Osaka 15W'), isNull);
    expect(findSameName(items, 'Something new', (s) => s), isNull);
  });
}
