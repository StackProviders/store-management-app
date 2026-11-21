import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/scan_lookup.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/hardware_scanner.dart';
import '../../core/widgets/highlight_text.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import 'item_sort.dart';

enum StockFilter { low, out, inStock }

/// How a product's stock is kept: one serial per unit, or a plain count.
/// Serial-tracked items are the ones a shop chases by IMEI, so they are worth
/// listing on their own (and the rest are what a quick count covers).
enum TrackingFilter { serial, quantity }

/// Items tab. Lists from the on-device catalog, so search and filters are instant
/// and work offline; pull to refresh re-syncs.
class ItemsScreen extends ConsumerStatefulWidget {
  const ItemsScreen({super.key});

  @override
  ConsumerState<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends ConsumerState<ItemsScreen> {
  String _query = '';
  String _type = 'product';
  String? _categoryId;
  StockFilter? _stock;
  TrackingFilter? _tracking;
  String? _status;
  final _search = TextEditingController();

  /// The order the shop picked last, on this device.
  late ItemSort _sort;

  @override
  void initState() {
    super.initState();
    _sort = ItemSort.parse(ref.read(preferencesProvider).getString(ItemSort.prefKey));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickSort() async {
    final picked = await pickOption<ItemSort>(
      context,
      title: context.l10n.sortBy,
      options: ItemSort.forType(_type),
      label: (s) => s.label(context),
      icon: (s) => s.icon,
      selected: _sort.effectiveFor(_type),
    );
    if (picked == null || !mounted) return;
    setState(() => _sort = picked);
    unawaited(ref.read(preferencesProvider).setString(ItemSort.prefKey, picked.name));
  }

  List<Item> _filtered(CatalogState catalog) {
    var items = catalog.search(_query, type: _type, limit: 100000);
    if (_categoryId != null) items = items.where((i) => i.categoryIds.contains(_categoryId)).toList();
    if (_status != null) items = items.where((i) => i.status == _status).toList();
    switch (_tracking) {
      case TrackingFilter.serial:
        items = items.where((i) => i.serialNoTracking).toList();
      case TrackingFilter.quantity:
        items = items.where((i) => i.tracksStock && !i.serialNoTracking).toList();
      case null:
        break;
    }
    switch (_stock) {
      case StockFilter.low:
        items = items.where((i) => i.isLowStock).toList();
      case StockFilter.out:
        items = items.where((i) => i.isOutOfStock).toList();
      case StockFilter.inStock:
        items = items.where((i) => i.tracksStock && i.currentStock > 0).toList();
      case null:
        break;
    }
    final sort = _sort.effectiveFor(_type);
    // A search lists its best matches first, unless the shop picked an order
    // of its own: then the matches follow that order.
    if (_query.trim().isNotEmpty && sort == ItemSort.fallback) return items;
    return sortItems(items, sort);
  }

  /// A scanned code opens its item; unknown codes go to search with an offer
  /// to create the item (docs/UI_UX.md §5.6).
  Future<void> _openCode(String code) async {
    ScanMatch? match;
    try {
      match = await resolveScannedCode(ref, code);
    } catch (_) {}
    if (!mounted) return;
    if (match != null) {
      await context.push('/items/${match.item.id}');
      return;
    }
    _search.text = code;
    setState(() => _query = code);
    if (!(ref.read(storeProvider)?.can('items', 'create') ?? false)) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.l10n.noItemWithCode(code)),
        action: SnackBarAction(label: context.l10n.createItem, onPressed: () => context.push('/items/new?type=$_type&code=${Uri.encodeComponent(code)}')),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final store = ref.watch(storeProvider);
    final items = _filtered(catalog);
    return HardwareScanListener(
      onScan: (code) => unawaited(_openCode(code)),
      child: _buildList(context, catalog, store, items),
    );
  }

  Widget _buildList(BuildContext context, CatalogState catalog, StoreContext? store, List<Item> items) {
    final l10n = context.l10n;
    final isProduct = _type == 'product';
    final subtitle = [
      isProduct ? l10n.productsCount(items.length) : l10n.servicesCount(items.length),
      if (catalog.lastSyncedAt != null) l10n.syncedAgo(timeAgo(catalog.lastSyncedAt)),
    ].join(' · ');
    return Scaffold(
      appBar: AppBar(
        title: LargeTitle(l10n.navItems, subtitle: catalog.loaded ? subtitle : null),
        actions: [
          TonalIconButton(
            tooltip: l10n.findByPhoto,
            icon: AppIcons.photoSearch,
            onPressed: () async {
              final item = await findItemByPhoto(context, ref);
              if (item != null && context.mounted) await context.push('/items/${item.id}');
            },
          ),
          const SizedBox(width: Insets.sm),
          PopupMenuButton<String>(
            tooltip: l10n.navMore,
            position: PopupMenuPosition.under,
            onSelected: (route) => context.push(route),
            itemBuilder: (context) => [
              PopupMenuItem(value: '/categories', child: MenuRow(icon: AppIcons.category, label: l10n.categories)),
              PopupMenuItem(value: '/units', child: MenuRow(icon: AppIcons.units, label: l10n.units)),
              if (store?.can('items', 'update') ?? false)
                PopupMenuItem(value: '/item-settings', child: MenuRow(icon: AppIcons.filter, label: l10n.itemSettings)),
            ],
            child: const IgnorePointer(child: TonalIconButton(icon: AppIcons.dotsVertical, onPressed: null)),
          ),
          const SizedBox(width: Insets.lg),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, 0),
            child: PillSegments<String>(
              expand: true,
              segments: [('product', l10n.products), ('service', l10n.services)],
              selected: _type,
              onChanged: (value) => setState(() {
                _type = value;
                _stock = null;
                _tracking = null;
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
            child: SearchField(
              controller: _search,
              hint: l10n.searchNameOrCode,
              onChanged: (v) => setState(() => _query = v),
              trailing: IconButton(
                tooltip: l10n.scan,
                icon: const Icon(AppIcons.scan),
                onPressed: () async {
                  final code = await scanOnce(context, title: l10n.findItem);
                  if (code != null && context.mounted) await _openCode(code);
                },
              ),
            ),
          ),
          FilterBar(children: [
            // First, so it is always in reach however many filters follow.
            Builder(builder: (context) {
              final sort = _sort.effectiveFor(_type);
              return FilterPill(
                icon: AppIcons.sort,
                label: sort == ItemSort.fallback ? l10n.sortBy : sort.label(context),
                active: sort != ItemSort.fallback,
                onTap: _pickSort,
              );
            }),
            if (_type == 'product')
              OptionFilterChip<StockFilter>(
                label: l10n.stock,
                value: _stock,
                options: StockFilter.values,
                optionLabel: (s) => switch (s) {
                  StockFilter.low => l10n.lowStock,
                  StockFilter.out => l10n.outOfStock,
                  StockFilter.inStock => l10n.inStock,
                },
                onChanged: (v) => setState(() => _stock = v),
              ),
            if (_type == 'product')
              OptionFilterChip<TrackingFilter>(
                label: l10n.tracking,
                value: _tracking,
                options: TrackingFilter.values,
                optionLabel: (t) => switch (t) {
                  TrackingFilter.serial => l10n.serialTracked,
                  TrackingFilter.quantity => l10n.quantityTracked,
                },
                onChanged: (v) => setState(() => _tracking = v),
              ),
            OptionFilterChip<String>(
              label: l10n.category,
              value: _categoryId,
              options: catalog.categories.map((c) => c.id).toList(),
              optionLabel: catalog.categoryName,
              onChanged: (v) => setState(() => _categoryId = v),
            ),
            OptionFilterChip<String>(
              label: l10n.status,
              value: _status,
              options: const ['active', 'draft', 'inactive'],
              optionLabel: statusLabel,
              onChanged: (v) => setState(() => _status = v),
            ),
          ]),
          if (catalog.error != null && catalog.items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
              child: AppCard(
                padding: const EdgeInsets.fromLTRB(Insets.md, Insets.xs, Insets.xs, Insets.xs),
                color: context.status.warning.withValues(alpha: 0.1),
                border: false,
                child: Row(children: [
                  Icon(AppIcons.cloudOff, size: 18, color: context.status.warning),
                  const SizedBox(width: Insets.sm),
                  Expanded(child: Text(l10n.showingSavedItems(catalog.error!), style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
                  TextButton(onPressed: () => ref.read(catalogProvider.notifier).sync(), child: Text(l10n.retry)),
                ]),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.read(catalogProvider.notifier).sync(full: true),
              child: !catalog.loaded
                  ? const SkeletonList()
                  : items.isEmpty
                      ? ListView(children: [
                          const SizedBox(height: 80),
                          catalog.error != null && catalog.items.isEmpty
                              ? ErrorView(error: catalog.error!, onRetry: () => ref.read(catalogProvider.notifier).sync())
                              : EmptyState(
                                  icon: AppIcons.items,
                                  title: _query.isEmpty ? (isProduct ? l10n.noProductsYet : l10n.noServicesYet) : l10n.noMatch,
                                  message: _query.isEmpty ? (isProduct ? l10n.addFirstProduct : l10n.addFirstService) : null,
                                ),
                        ])
                      : ListView.builder(
                          // A new order starts at the top of the list, not
                          // wherever the old one was scrolled to.
                          key: ValueKey(_sort.effectiveFor(_type)),
                          padding: EdgeInsets.only(top: Insets.xs, bottom: tabScrollInset(context)),
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final row = ListRowCard(child: ItemTile(item: items[index], showCost: store?.viewPurchasePrice ?? false));
                            return index < 12 ? FadeSlideIn(index: index, child: row) : row;
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}

class ItemTile extends StatelessWidget {
  const ItemTile({super.key, required this.item, this.showCost = false, this.onTap, this.highlight});
  final Item item;
  final bool showCost;
  final VoidCallback? onTap;

  /// Search text to pick out in the name and code.
  final String? highlight;

  @override
  Widget build(BuildContext context) {
    final stockColor = item.isOutOfStock
        ? context.status.danger
        : item.isLowStock
            ? context.status.warning
            : context.status.success;
    return AppListRow(
      leading: AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 50),
      title: HighlightText(item.name, query: highlight, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Wrap(
        spacing: Insets.sm,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (item.tracksStock)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 7, height: 7, decoration: BoxDecoration(color: stockColor, shape: BoxShape.circle)),
              const SizedBox(width: 5),
              // A long unit name (or large text) shortens rather than
              // spilling out of the row (docs/UI_UX.md §7).
              Flexible(
                child: Text(
                  item.isOutOfStock ? statusLabel('out') : context.l10n.quantityInStock(stockAmount(item, item.currentStock)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(color: item.isOutOfStock || item.isLowStock ? stockColor : null, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          if (item.itemCode != null) HighlightText(item.itemCode!, query: highlight, style: context.text.bodySmall),
          // One serial per unit: says at a glance why this row answers the
          // Tracking filter, and that its stock moves serial by serial.
          if (item.serialNoTracking)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(AppIcons.qrCode, size: 13, color: context.palette.muted),
              const SizedBox(width: 3),
              Text(context.l10n.serialTag, style: context.text.bodySmall),
            ]),
          if (showCost && item.purchasePrice != null) Text(context.l10n.costAmount(formatMoney(item.purchasePrice!)), style: context.text.bodySmall),
        ],
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          MoneyText(item.salePrice, style: context.text.titleSmall, weight: FontWeight.w800),
          if (item.status != 'active') ...[const SizedBox(height: 4), StatusChip(item.status, dense: true)],
        ],
      ),
      onTap: onTap ?? () => context.push('/items/${item.id}'),
    );
  }
}
