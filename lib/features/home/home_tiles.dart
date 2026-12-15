import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../l10n/app_localizations.dart';
import 'getting_started.dart' show simpleHomeTiles;

/// One button on Home's grid (plan step 1, StockDesk's approved home): three
/// every shop has, the shop type's own two, then "আরও". Everything else is
/// in More.
@immutable
class HomeTile {
  const HomeTile(this.id, this.icon, this.route, {required this.resource, this.action = 'read', this.module, this.tab = false});

  final String id;
  final IconData icon;
  final String route;

  /// The tile shows only for a role that may [action] on [resource].
  final String resource;
  final String action;

  /// Shown only while this module is on (API_CONTRACT 3.3).
  final String? module;

  /// [route] is a tab of the shell, so the tile switches to it rather than
  /// pushing a page over it.
  final bool tab;

  String label(AppLocalizations l10n) => switch (id) {
        'purchase' => l10n.tilePurchase,
        'khata' => l10n.tileKhata,
        'stock' => l10n.tileStock,
        'memo' => l10n.tileMemo,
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
        'paddyTruck' => l10n.paddyTrucks,
        _ => id,
      };

  Color color(BuildContext context) {
    final s = context.status;
    return switch (id) {
      'purchase' => s.info,
      'khata' => s.danger,
      'stock' => s.violet,
      'memo' => context.colors.primary,
      'expense' => s.warning,
      'report' => AppColors.teal,
      'returns' => const Color(0xFFEA580C),
      'serial' => AppColors.teal,
      'warranty' => s.success,
      _ => context.colors.primary,
    };
  }

  bool allowedFor(StoreContext store) => store.can(resource, action) && (module == null || store.isOn(module!));

  /// Every tile Home can show. Tiles a shop type names but the app has no
  /// page for yet (quick sale, loose goods, expiry, generic names, today's
  /// price, challan: plan step 5) are missing here, and Home fills their
  /// place from [_fill].
  static const all = <HomeTile>[
    HomeTile('purchase', AppIcons.purchase, '/purchases', resource: 'purchase'),
    HomeTile('khata', AppIcons.khata, '/parties', resource: 'parties', tab: true),
    HomeTile('stock', AppIcons.items, '/items', resource: 'items', tab: true),
    HomeTile('memo', AppIcons.receipt, '/sales', resource: 'sales', tab: true),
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
    HomeTile('generic', AppIcons.pill, '/items', resource: 'items', module: 'generic', tab: true),
    HomeTile('dailyPrice', AppIcons.priceTag, '/items/daily-price', resource: 'items', action: 'update', module: 'dailyPrice'),
    // A challan goes from a memo: the tile opens the memos (ঠ৮).
    HomeTile('challan', AppIcons.transport, '/sales', resource: 'sales', module: 'challan', tab: true),
    HomeTile('emi', AppIcons.calendar, '/installments', resource: 'sales', module: 'emi'),
    // The paddy shop's trucks to mills; only that type names the tile.
    HomeTile('paddyTruck', AppIcons.transport, '/paddy/trucks', resource: 'sales'),
  ];

  static const _fixed = ['purchase', 'khata', 'stock'];

  /// What fills a missing type tile, in order.
  static const _fill = ['memo', 'expense', 'report', 'returns'];

  static HomeTile? byId(String id) {
    for (final tile in all) {
      if (tile.id == id) return tile;
    }
    return null;
  }

  /// Home's tiles for this store and role, at most five ("আরও" comes after),
  /// and installments as a sixth where the shop sells on them: the type's own
  /// two keep their places (NEXT_TASKS ১৮).
  /// [simple]: only dues, buying stock, expenses and today's report (plan step 6, ড৪).
  static List<HomeTile> forStore(StoreContext store, {bool simple = false}) {
    if (simple) return [for (final id in simpleHomeTiles) if (byId(id) case final tile? when tile.allowedFor(store)) tile];
    final ids = <String>[..._fixed, ...?store.shopProfile?.def.homeTiles];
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
