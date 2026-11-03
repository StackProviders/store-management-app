/// Items counted by option: the rules that need no server
/// (docs/VARIANT_STOCK_PLAN.md).
///
/// An item's `variantFields` name the option custom fields its stock splits by
/// ("Color", "Size"); each combination it comes in is an [ItemVariant] whose
/// options map those fields to one option each. The server decides stock, so
/// everything here is for showing and for building a write it will accept —
/// the keys and labels are spelled exactly as `lib/item-variants.ts` spells
/// them, so the two always agree on what one combination is.
library;

import 'models/models.dart';

/// The most option fields one item's stock may split by.
const int maxVariantFields = 3;

/// The most combinations one item may have.
const int maxVariants = 200;

/// "color=green|size=m": one per combination, whatever the spelling or the
/// order the options were typed in.
String variantKeyOf(List<String> fields, Map<String, String> options) => fields
    .map((field) => '${field.trim().toLowerCase()}=${(options[field] ?? '').trim().toLowerCase()}')
    .join('|');

/// "Green / M", in the order of the item's fields.
String variantLabelOf(List<String> fields, Map<String, String> options) =>
    fields.map((field) => options[field] ?? '').join(' / ');

/// "Color and Size", for a message asking the shop to choose.
String variantFieldList(List<String> fields) {
  if (fields.length <= 1) return fields.join();
  return '${fields.sublist(0, fields.length - 1).join(', ')} and ${fields.last}';
}

/// Every combination of the options chosen per field, in field order
/// (Green/M, Green/L, Black/M…). [chosen] keys that are not in [fields] are
/// ignored, and a field with nothing chosen yields no combination at all.
List<Map<String, String>> variantCombinationsOf(List<String> fields, Map<String, Set<String>> chosen) {
  var rows = <Map<String, String>>[{}];
  for (final field in fields) {
    final options = chosen[field] ?? const <String>{};
    if (options.isEmpty) return const [];
    rows = [
      for (final row in rows)
        for (final option in options) {...row, field: option},
    ];
  }
  return rows;
}

extension ItemVariantLookup on Item {
  /// The combination whose options are exactly [options], archived ones too:
  /// re-picking a combination the item used to come in brings that one back
  /// with the stock and serials it still holds.
  ItemVariant? variantWithOptions(Map<String, String> options) {
    final key = variantKeyOf(variantFields, options);
    return variants.where((v) => variantKeyOf(variantFields, v.options) == key).firstOrNull;
  }

  /// The options this item comes in for [field], in the order the store's
  /// setting offers them when it still has the field.
  List<String> optionsFor(String field, {List<String> storeOptions = const []}) {
    final mine = <String>[];
    for (final variant in sellableVariants) {
      final option = variant.option(field);
      if (option != null && !mine.contains(option)) mine.add(option);
    }
    if (storeOptions.isEmpty) return mine;
    final ordered = storeOptions.where(mine.contains).toList();
    // An option the store has since renamed or dropped still shows, so a
    // combination on record never disappears from the picker.
    return [...ordered, ...mine.where((o) => !ordered.contains(o))];
  }
}
