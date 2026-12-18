import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/features.dart';
import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../l10n/app_localizations.dart';

/// One button on Home's grid (plan step 1, StockDesk's approved home): three
/// every shop has, the shop type's own two, then "আরও", until the person
/// using the phone picks their own (NEXT_TASKS ৩১, ৫৭).
///
/// The buttons are the app's features ([appFeatures]) that are on and that
/// the member may open, so a new feature can be put on Home without a word
/// here.
@immutable
class HomeTile {
  const HomeTile._(this.id, this.icon, this.label, this.line, this.route, this.group);

  final String id;
  final IconData icon;
  final String label;

  /// What it does, in one line.
  final String line;
  final String route;
  final FeatureGroup group;

  /// The most Home holds beside "আরও": three rows on a phone (the owner's
  /// pick, 2026-12-19). Someone who had more keeps them.
  static const most = 8;

  Color color(BuildContext context) {
    final s = context.status;
    // As the same page is coloured in the menu, where it is in it.
    return switch (id) {
      'purchase' || 'siteDue' || 'transfers' || 'salary' || 'appSettings' => s.info,
      'khata' => s.danger,
      'stock' || 'leaves' || 'purchaseReturns' || 'account' => s.violet,
      'expense' || 'restock' => s.warning,
      'payment' || 'cashClose' || 'warranty' || 'moreFeatures' || 'plan' => s.success,
      'report' || 'serial' || 'shopLoan' || 'goodsRequests' => AppColors.teal,
      'returns' || 'feedback' => const Color(0xFFEA580C),
      'onlineStore' => const Color(0xFFDB2777),
      _ => context.colors.primary,
    };
  }

  /// A button's name is shorter than the feature's where that one is long.
  static String? _shortName(AppLocalizations l10n, String id) => switch (id) {
        'expense' => l10n.tileExpense,
        'report' => l10n.tileReport,
        'returns' => l10n.tileReturns,
        'serial' => l10n.qaScanSell,
        'warranty' => l10n.tileWarranty,
        'expiry' => l10n.tileExpiry,
        'generic' => l10n.tileGeneric,
        'challan' => l10n.tileChallan,
        'emi' => l10n.installments,
        'shopLoan' => l10n.loans,
        'siteDue' => l10n.sites,
        'onlineStore' => l10n.onlineOrders,
        'salary' => l10n.staff,
        _ => null,
      };

  /// Every button this member's Home can show, group by group. A new sale is
  /// not among them: it has its own big button on every page.
  static List<HomeTile> all(AppLocalizations l10n, StoreContext store) => [
        for (final feature in appFeatures(l10n, store))
          if (!feature.off && feature.hasOwnPage && feature.id != 'newSale')
            // Where Purchases has the memos' tab, theirs is a page: "Sales".
            if (feature.id == 'memo' && store.buysFirst)
              HomeTile._('sale', AppIcons.salesTab, l10n.navSales, feature.line, feature.route, feature.group)
            else
              HomeTile._(
                feature.id,
                // Scan & sell, not a product's barcode.
                feature.id == 'serial' ? AppIcons.scan : feature.icon,
                _shortName(l10n, feature.id) ?? feature.title,
                feature.line,
                feature.route,
                feature.group,
              ),
      ];

  static const _fixed = ['khata', 'stock'];

  /// What fills the place of a type's button that is off, or that has no page
  /// of its own, in order.
  static const _fill = ['memo', 'expense', 'report', 'returns'];

  /// Home's tiles for this store and role ("আরও" comes after): the [chosen]
  /// ones this member may open, or, with none chosen, at most five: buying
  /// (selling, where buying has the tab), dues, stock and the type's own two,
  /// and installments as a sixth where the shop sells on them (NEXT_TASKS ১৮).
  static List<HomeTile> forStore(AppLocalizations l10n, StoreContext store, {List<String>? chosen}) {
    final all = {for (final tile in HomeTile.all(l10n, store)) tile.id: tile};
    final mine = [for (final id in {...?chosen}) ?all[id]];
    if (mine.isNotEmpty) return mine;
    final ids = {store.buysFirst ? 'sale' : 'purchase', ..._fixed, ...?store.shopProfile?.def.homeTiles, ..._fill};
    return [
      ...[for (final id in ids) ?all[id]].take(5),
      if (store.modules != null) ?all['emi'],
    ];
  }

  /// How many of them stand in a row on a phone: three, big, where "আরও" then
  /// ends a full row or the second one, otherwise four.
  static int phoneColumns(int tiles) => tiles <= 5 || tiles == most ? 3 : 4;
}

/// The tiles picked on this phone for the shop it is in, in their order; null
/// until someone picks, and the shop's own stand ([HomeTile.forStore]).
///
/// One whose feature was switched off since stays in the list, unseen, so it
/// is back in its place once the feature is on again.
class HomeTilesController extends Notifier<List<String>?> {
  String get _key => 'pref.homeTiles.${ref.read(activeStoreIdProvider)}';

  @override
  List<String>? build() {
    ref.watch(activeStoreIdProvider);
    return ref.read(preferencesProvider).getStringList(_key);
  }

  /// Null goes back to the shop's own.
  Future<void> set(List<String>? ids) async {
    state = ids;
    final prefs = ref.read(preferencesProvider);
    ids == null ? await prefs.remove(_key) : await prefs.setStringList(_key, ids);
  }

  /// What is kept while Home shows [shown]: the picked ones, seen or not.
  List<String> _kept(List<String> shown) {
    final kept = {...?state}.toList();
    return kept.any(shown.contains) ? kept : [...shown, ...kept];
  }

  Future<void> add(List<String> shown, String id) => set([..._kept(shown)..remove(id), id]);

  Future<void> remove(List<String> shown, String id) => set(_kept(shown)..remove(id));

  /// [order] is [shown] in its new order; the unseen ones keep their places.
  Future<void> arrange(List<String> shown, List<String> order) {
    final next = order.iterator;
    return set([for (final id in _kept(shown)) shown.contains(id) ? (next..moveNext()).current : id]);
  }
}

final homeTilesProvider = NotifierProvider<HomeTilesController, List<String>?>(HomeTilesController.new);
