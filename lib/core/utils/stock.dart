import '../models/models.dart';
import 'money.dart';

/// Reading a two-unit item's shelf.
///
/// Stock is counted in the smallest unit the item is kept in — the secondary
/// one once there is a conversion (see [Item.stockUnit]). A shop that buys
/// cable by the box and sells it by the metre needs both numbers: the exact
/// length it can still cut, and what that is worth in the unit it reorders
/// and prices in. Showing one without the other is how 121 metres came to
/// read as 121 boxes.

/// "498 meter" — the exact count, in the unit stock is counted in. Falls back
/// to the bare number for an item set up without any unit.
String stockAmount(Item item, num quantity) {
  final unit = item.stockUnit?.shortName;
  final count = formatQuantity(quantity);
  return unit == null ? count : '$count $unit';
}

/// "≈ 1.63 Box" — the same count in the unit the item is bought and priced
/// in. Approximate, because the remainder is rarely a whole box.
///
/// Null when there is nothing worth saying: an item kept in one unit, or an
/// amount too small to show as a fraction of one. A metre of cable is
/// 0.003 of a box, and "≈ 0 Box" beside it only reads as an error.
String? stockInPrimaryUnits(Item item, num quantity) {
  final units = item.inPrimaryUnits(quantity);
  final unit = item.unit?.shortName;
  if (units == null || unit == null) return null;
  if (units.abs() < 0.005) return null;
  // An approximation, so two places are plenty (1.63 Box), as it always was.
  return '≈ ${formatQuantity(roundTo(units, 2))} $unit';
}
