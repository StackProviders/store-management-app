import '../models/models.dart';
import 'money.dart';

/// Reading a two-unit item's shelf.
///
/// Stock is counted in the smallest unit the item is kept in — the secondary
/// one once there is a conversion (see [Item.stockUnit]): 1.5 kg of rice is
/// kept as 1500 gm. People think in the unit they buy and price in, though,
/// so a count is shown in that one ("1.5 kg") once it comes to at least one
/// of it, and in the small unit below that ("500 gm"). The exact figure in
/// the counting unit stays available ([exactStockAmount]) for the places
/// where every gram matters.

/// "1.5 kg" / "500 gm" / "12 pcs" — a stock figure as a person reads it.
///
/// [quantity] is in the counting unit (grams for a kg/gm item). From one
/// primary unit up it is shown in the primary unit, when that unit holds it
/// exactly to a thousandth: 1500 gm is "1.5 kg". Under one primary unit, or
/// when the primary unit could only hold it rounded (498 m of cable is
/// 1.6328 boxes of 305 m), it stays in the counting unit, exactly — a shelf
/// count is never shown rounded. An item kept in one unit reads as before.
String stockAmount(Item item, num quantity) {
  final rate = _shownInPrimary(item, quantity);
  if (rate != null) return '${formatQuantity(toPrimaryUnit(quantity, rate))} ${item.unit!.shortName}';
  return exactStockAmount(item, quantity);
}

/// The unit an item's prices are for, where that needs saying: it is kept in
/// two. Prices are per the first one (a box, not a piece).
String? priceUnit(Item item) => item.hasSecondaryUnit ? item.unit?.shortName : null;

/// [price] of [item] with that unit, "৳120 / Box".
String formatItemPrice(Item item, num price) => [formatMoney(price), ?priceUnit(item)].join(' / ');

/// The conversion rate when [stockAmount] shows [quantity] in the primary
/// unit, else null.
num? _shownInPrimary(Item item, num quantity) {
  if (!item.hasSecondaryUnit || item.unit == null) return null;
  final rate = item.conversionRate!;
  return quantity.abs() >= rate && fitsPrimaryUnit(quantity, rate) ? rate : null;
}

/// "1,500.5 gm" — the exact count, in the unit stock is counted in. Falls
/// back to the bare number for an item set up without any unit.
String exactStockAmount(Item item, num quantity) {
  final unit = item.stockUnit?.shortName;
  final count = formatQuantity(quantity);
  return unit == null ? count : '$count $unit';
}

/// "= 1,500.5 gm" — the exact count beside a figure [stockAmount] showed in
/// the primary unit, or null when that figure already was the exact count.
String? stockInCountingUnit(Item item, num quantity) =>
    _shownInPrimary(item, quantity) == null ? null : '= ${exactStockAmount(item, quantity)}';

/// "≈ 1.63 Box" — the same count in the unit the item is bought and priced
/// in, to two places. Approximate, because the remainder is rarely a whole
/// box; "= 0.3 kg" when two places say it exactly (300 gm).
///
/// Null when there is nothing worth saying: an item kept in one unit, or an
/// amount too small to show as a fraction of one. A metre of cable is
/// 0.003 of a box, and "≈ 0 Box" beside it only reads as an error.
String? stockInPrimaryUnits(Item item, num quantity) {
  final units = item.inPrimaryUnits(quantity);
  final unit = item.unit?.shortName;
  if (units == null || unit == null) return null;
  if (units.abs() < 0.005) return null;
  final shown = roundTo(units, 2);
  final exact = roundQty(shown * item.conversionRate!) == roundQty(quantity);
  return '${exact ? '=' : '≈'} ${formatQuantity(shown)} $unit';
}

/// A stock figure typed in one of an item's two units, carried to the unit
/// stock is counted in: 1.5 typed in kg is 1500 gm. [rate] is how many of
/// the counting unit make one primary unit; null or 0 means one unit only.
Qty toCountingUnit(num typed, {required bool inPrimary, num? rate}) =>
    inPrimary && rate != null && rate > 0 ? roundQty(typed * rate) : roundQty(typed);

/// The other way: a count in the counting unit, as the primary unit holds it.
Qty toPrimaryUnit(num counted, num rate) => roundQty(counted / rate);

/// Whether [counted] can be shown in the primary unit without losing a gram:
/// 1500 gm is 1.5 kg exactly, 1500.5 gm is not (1.5005 kg).
bool fitsPrimaryUnit(num counted, num rate) => roundQty(toPrimaryUnit(counted, rate) * rate) == roundQty(counted);
