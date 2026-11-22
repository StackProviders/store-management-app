import '../../core/models/models.dart';
import '../../l10n/l10n.dart';

/// The Items list's stock filter.
///
/// [low] and [out] are the two states a row's stock dot shows, the same two
/// badges the web's products workspace draws: low is "at or below the alert
/// level, with some left", out is "nothing left". [restock] is both at once.
/// It is what the home page's "Low stock" card lists and what a low-stock
/// notification counts, because the server asks both for items at or below
/// their alert level, and an item with nothing left is at or below any level.
enum StockFilter {
  low,
  out,
  restock,
  inStock;

  /// A filter by name (`/items/stock/<name>`), or null for anything else.
  static StockFilter? parse(String? value) {
    for (final filter in values) {
      if (filter.name == value) return filter;
    }
    return null;
  }

  bool matches(Item item) => switch (this) {
        low => item.isLowStock,
        out => item.isOutOfStock,
        restock => item.isLowStock || item.isOutOfStock,
        inStock => item.tracksStock && item.currentStock > 0,
      };

  /// A filter for items running short, whose rows say where their alert
  /// level is so the reason they are listed is on the row.
  bool get isShortage => this != inStock;

  String label(AppLocalizations l10n) => switch (this) {
        low => l10n.lowStock,
        out => l10n.outOfStock,
        restock => l10n.stockLowOrOut,
        inStock => l10n.inStock,
      };

  /// The Items list opened on this filter, as a page over the tabs. The
  /// router opens it on active items only, which is how the home card and
  /// the server's notification count them.
  String get route => '/items/stock/$name';
}
