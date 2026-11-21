import 'package:flutter/widgets.dart';

import '../../app/icons.dart';
import '../../core/models/models.dart';
import '../../l10n/l10n.dart';

/// How the Items list is ordered.
///
/// The choice is kept on the device ([prefKey]), so the list opens the way
/// the shop left it. [nameAsc] is the default, the order the list always had.
enum ItemSort {
  nameAsc,
  nameDesc,
  newest,
  oldest,
  recentlyUpdated,
  priceLow,
  priceHigh,
  stockLow,
  stockHigh;

  static const fallback = ItemSort.nameAsc;

  /// Where the choice is kept in shared preferences.
  static const prefKey = 'items.sort';

  /// The stored value back to a sort; anything unknown is the default, so a
  /// value written by a later build never breaks this one.
  static ItemSort parse(String? value) => values.firstWhere((s) => s.name == value, orElse: () => fallback);

  /// Stock orders only mean something for products, which keep stock.
  bool get byStock => this == stockLow || this == stockHigh;

  /// The orders that apply to a tab: services have no stock to sort by.
  static List<ItemSort> forType(String type) => type == 'service' ? values.where((s) => !s.byStock).toList() : values;

  /// [this], or the default where it does not apply (a stock order on the
  /// services tab). The stored choice stays as it was for the products tab.
  ItemSort effectiveFor(String type) => byStock && type == 'service' ? fallback : this;

  String label(BuildContext context) {
    final l10n = context.l10n;
    return switch (this) {
      nameAsc => l10n.sortNameAsc,
      nameDesc => l10n.sortNameDesc,
      newest => l10n.sortNewest,
      oldest => l10n.sortOldest,
      recentlyUpdated => l10n.sortRecentlyUpdated,
      priceLow => l10n.sortPriceLow,
      priceHigh => l10n.sortPriceHigh,
      stockLow => l10n.sortStockLow,
      stockHigh => l10n.sortStockHigh,
    };
  }

  IconData get icon => switch (this) {
        nameAsc || nameDesc => AppIcons.textName,
        newest || oldest => AppIcons.addedDate,
        recentlyUpdated => AppIcons.updatedTime,
        priceLow || priceHigh => AppIcons.priceTag,
        stockLow || stockHigh => AppIcons.stockBox,
      };
}

/// [items] in [sort] order, as a new list.
///
/// Ties, and anything a key cannot place, fall back to the name (A–Z), so the
/// order never shuffles between rebuilds. Items with nothing to sort by go
/// last in both directions: one with no stock count under a stock order, one
/// with no date under a date order. A shop looking for the newest item, or
/// the emptiest shelf, never has to scroll past the blanks first.
List<Item> sortItems(Iterable<Item> items, ItemSort sort) {
  int byName(Item a, Item b) {
    final named = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return named != 0 ? named : a.id.compareTo(b.id);
  }

  // Compares two keys, nulls last whatever the direction, then by name.
  int keyed<K extends Comparable<Object>>(Item a, Item b, K? Function(Item) key, {required bool descending}) {
    final ka = key(a);
    final kb = key(b);
    if (ka == null || kb == null) {
      if (ka == null && kb == null) return byName(a, b);
      return ka == null ? 1 : -1;
    }
    final compared = descending ? kb.compareTo(ka) : ka.compareTo(kb);
    return compared != 0 ? compared : byName(a, b);
  }

  // A two-unit item's stock in the unit it is bought in (1.5 kg, not 1500 gm),
  // so rice and phones line up by how much of a sellable unit is left.
  num? stockKey(Item item) => item.tracksStock ? (item.inPrimaryUnits(item.currentStock) ?? item.currentStock) : null;

  final list = items.toList();
  list.sort(switch (sort) {
    ItemSort.nameAsc => byName,
    ItemSort.nameDesc => (a, b) => byName(b, a),
    ItemSort.newest => (a, b) => keyed(a, b, (i) => i.createdAt, descending: true),
    ItemSort.oldest => (a, b) => keyed(a, b, (i) => i.createdAt, descending: false),
    // An item never edited since it was added was last touched when it was made.
    ItemSort.recentlyUpdated => (a, b) => keyed(a, b, (i) => i.updatedAt ?? i.createdAt, descending: true),
    ItemSort.priceLow => (a, b) => keyed(a, b, (i) => i.salePrice, descending: false),
    ItemSort.priceHigh => (a, b) => keyed(a, b, (i) => i.salePrice, descending: true),
    ItemSort.stockLow => (a, b) => keyed(a, b, stockKey, descending: false),
    ItemSort.stockHigh => (a, b) => keyed(a, b, stockKey, descending: true),
  });
  return list;
}
