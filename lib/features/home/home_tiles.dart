import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../l10n/app_localizations.dart';

/// One button on Home's grid (plan step 1, StockDesk's approved home): three
/// every shop has, the shop type's own two, then "আরও", until the person
/// using the phone picks their own (NEXT_TASKS ৩১). Everything else is in More.
@immutable
class HomeTile {
  const HomeTile(this.id, this.icon, this.route, {required this.resource, this.action = 'read', this.module});

  final String id;
  final IconData icon;
  final String route;

  /// The tile shows only for a role that may [action] on [resource].
  final String resource;
  final String action;

  /// Shown only while this module is on (API_CONTRACT 3.3).
  final String? module;

  String label(AppLocalizations l10n) => switch (id) {
        'purchase' => l10n.tilePurchase,
        'khata' => l10n.tileKhata,
        'stock' => l10n.tileStock,
        'sale' => l10n.navSales,
        'memo' => l10n.tileMemo,
        'payment' => l10n.payments,
        'cashClose' => l10n.cashClose,
        'priceChecker' => l10n.priceChecker,
        'restock' => l10n.featRestockTitle,
        'expense' => l10n.tileExpense,
        'report' => l10n.tileReport,
        'returns' => l10n.tileReturns,
        'serial' => l10n.qaScanSell,
        'warranty' => l10n.tileWarranty,
        'quickSale' => l10n.moduleQuickSale,
        'loose' => l10n.moduleLoose,
        'expiry' => l10n.tileExpiry,
        'generic' => l10n.tileGeneric,
        'dailyPrice' => l10n.moduleDailyPrice,
        'challan' => l10n.tileChallan,
        'emi' => l10n.installments,
        _ => id,
      };

  Color color(BuildContext context) {
    final s = context.status;
    return switch (id) {
      'purchase' => s.info,
      'khata' => s.danger,
      'stock' => s.violet,
      'memo' || 'sale' => context.colors.primary,
      'expense' || 'restock' => s.warning,
      'payment' || 'cashClose' => s.success,
      'report' => AppColors.teal,
      'returns' => const Color(0xFFEA580C),
      'serial' => AppColors.teal,
      'warranty' => s.success,
      _ => context.colors.primary,
    };
  }

  bool allowedFor(StoreContext store) =>
      store.can(resource, action) &&
      (module == null || store.isOn(module!)) &&
      // The same list by two names: "Sales" where Purchases has its tab.
      (id == 'memo' ? !store.buysFirst : id != 'sale' || store.buysFirst);

  /// Every tile Home can show. One a shop type names but the app has no page
  /// for is missing here, and Home fills its place from [_fill].
  static const all = <HomeTile>[
    HomeTile('purchase', AppIcons.purchase, '/purchases', resource: 'purchase'),
    HomeTile('khata', AppIcons.khata, '/parties', resource: 'parties'),
    HomeTile('stock', AppIcons.items, '/items', resource: 'items'),
    HomeTile('sale', AppIcons.salesTab, '/sales', resource: 'sales'),
    HomeTile('memo', AppIcons.receipt, '/sales', resource: 'sales'),
    HomeTile('expense', AppIcons.expense, '/expenses', resource: 'expenses'),
    HomeTile('report', AppIcons.chart, '/reports', resource: 'report'),
    HomeTile('returns', AppIcons.returns, '/sales-returns', resource: 'sales', action: 'update'),
    // Scan & sell: a scanned serial puts its unit on a new sale. Finding an
    // IMEI stays in More (Warranty checker).
    HomeTile('serial', AppIcons.scan, '/pos?scan=1', resource: 'sales', action: 'create', module: 'serial'),
    HomeTile('warranty', AppIcons.warranty, '/warranty/claims', resource: 'warranty', module: 'warranty'),
    // Plan step 5: the shop types' own tiles.
    HomeTile('quickSale', AppIcons.bolt, '/pos', resource: 'sales', action: 'create', module: 'quickSale'),
    HomeTile('loose', AppIcons.scales, '/pos', resource: 'sales', action: 'create', module: 'loose'),
    HomeTile('expiry', AppIcons.timer, '/items/expiring', resource: 'items', module: 'expiry'),
    HomeTile('generic', AppIcons.pill, '/items', resource: 'items', module: 'generic'),
    HomeTile('dailyPrice', AppIcons.priceTag, '/items/daily-price', resource: 'items', action: 'update', module: 'dailyPrice'),
    // A challan goes from a memo: the tile opens the memos (ঠ৮).
    HomeTile('challan', AppIcons.transport, '/sales', resource: 'sales', module: 'challan'),
    HomeTile('emi', AppIcons.calendar, '/installments', resource: 'sales', module: 'emi'),
    HomeTile('payment', AppIcons.payments, '/payments', resource: 'payment'),
    HomeTile('cashClose', AppIcons.coins, '/cash-close', resource: 'sales', action: 'create'),
    HomeTile('priceChecker', AppIcons.priceTag, '/price-checker', resource: 'items'),
    HomeTile('restock', AppIcons.stockBox, '/items/stock/restock', resource: 'items'),
  ];

  static const _fixed = ['khata', 'stock'];

  /// What fills a missing type tile, in order.
  static const _fill = ['memo', 'expense', 'report', 'returns'];

  static HomeTile? byId(String id) {
    for (final tile in all) {
      if (tile.id == id) return tile;
    }
    return null;
  }

  /// Home's tiles for this store and role ("আরও" comes after): the [chosen]
  /// ones this member may open, or, with none chosen, at most five: buying
  /// (selling, where buying has the tab), dues, stock and the type's own two,
  /// and installments as a sixth where the shop sells on them (NEXT_TASKS ১৮).
  static List<HomeTile> forStore(StoreContext store, {List<String>? chosen}) {
    final mine = [
      for (final id in chosen ?? const <String>[])
        if (byId(id) case final tile? when tile.allowedFor(store)) tile,
    ];
    if (mine.isNotEmpty) return mine;
    final ids = <String>[store.buysFirst ? 'sale' : 'purchase', ..._fixed, ...?store.shopProfile?.def.homeTiles];
    final tiles = <HomeTile>[];
    for (final id in [...ids, ..._fill]) {
      if (tiles.length == 5) break;
      final tile = byId(id);
      if (tile == null || !tile.allowedFor(store) || tiles.contains(tile)) continue;
      tiles.add(tile);
    }
    if (byId('emi') case final tile? when store.modules != null && tile.allowedFor(store)) tiles.add(tile);
    return tiles;
  }
}

/// The tiles picked on this phone for the shop it is in, in their order; null
/// until someone picks, and the shop's own stand ([HomeTile.forStore]).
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
}

final homeTilesProvider = NotifierProvider<HomeTilesController, List<String>?>(HomeTilesController.new);
