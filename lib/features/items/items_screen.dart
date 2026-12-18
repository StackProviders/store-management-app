import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/scan_lookup.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/desktop_table.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/hardware_scanner.dart';
import '../../core/widgets/highlight_text.dart';
import '../../core/widgets/master_detail.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import '../branches/branch_catalog.dart' show OwnItemsBanner;
import '../labels/add_labels.dart' show labelsOn, showItemLabels;
import 'item_detail_screen.dart';
import 'item_sort.dart';
import 'stock_adjust_sheet.dart';
import 'stock_filter.dart';

export 'stock_filter.dart';

/// How a product's stock is kept: one serial per unit, or a plain count.
/// Serial-tracked items are the ones a shop chases by IMEI, so they are worth
/// listing on their own (and the rest are what a quick count covers).
enum TrackingFilter { serial, quantity }

/// What the whole stock cost (NEXT_TASKS ৪৬), worked out by the server from
/// what the goods were bought for. Asked again when goods move, and only while
/// the Stock page is on screen: a paused listener asks for nothing.
final stockValueProvider = FutureProvider.autoDispose<Money>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select(
    (c) => const ['items', 'sales', 'purchases', 'returns', 'warranty'].fold(0, (sum, key) => sum + (c[key] ?? 0)),
  ));
  return (await ref.read(apiClientProvider).getJson('/items/stock-value')).money('value');
});

/// One tab's own search and filters, kept while the other tab is in front:
/// a search for "samsung" on Products is still there after a look at Services.
class _TabFilters {
  _TabFilters({this.stock, this.status});

  final search = TextEditingController();
  String query = '';
  String? categoryId;
  StockFilter? stock;
  TrackingFilter? tracking;
  String? status;

  /// Whether the list shows only some of the items.
  bool get isOn => query.isNotEmpty || stock != null || tracking != null || categoryId != null || status != null;
}

/// The owner's answer to "what is my stock worth?", above the products. Only
/// for a role that sees cost, on a device that does not hide it; without the
/// internet, or before the server knows how, it is not there.
class _StockValueCard extends ConsumerWidget {
  const _StockValueCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(stockValueProvider);
    if (value.hasError && !value.hasValue) return const SizedBox.shrink();
    final amount = value.value;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
        child: Row(children: [
          IconTile(AppIcons.stockValueFilled, color: context.colors.primary, size: 40),
          const SizedBox(width: Insets.md),
          Expanded(
            flex: 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.stockValueTotal, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(l10n.stockValueAtCostHint, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            ]),
          ),
          const SizedBox(width: Insets.sm),
          // At the edge, as every price under it; a long one is made smaller.
          Expanded(
            flex: 4,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(amount == null ? '…' : formatWholeMoney(amount), style: moneyStyle(context.text.titleMedium, weight: FontWeight.w800)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Items tab. Lists from the on-device catalog, so search and filters are instant
/// and work offline; pull to refresh re-syncs.
///
/// Products and Services are two pages the user can swipe between, each with
/// its own search, filters and scroll position.
class ItemsScreen extends ConsumerStatefulWidget {
  const ItemsScreen({super.key, this.initialStock, this.initialStatus});

  /// Opens on Products with this stock filter already applied, as a page of
  /// its own over the tabs (`/items/stock/<filter>`): the home page's "See
  /// all" and a low-stock notification land here. It is an ordinary filter
  /// once open: its chip shows it, and clears it.
  final StockFilter? initialStock;

  /// A status filter to open with, the same way (`active` for the stock
  /// pages, which is what the home card and the notification count).
  final String? initialStatus;

  @override
  ConsumerState<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends ConsumerState<ItemsScreen> with SingleTickerProviderStateMixin {
  static const _types = ['product', 'service'];

  late final TabController _tabs = TabController(length: _types.length, vsync: this)..addListener(_onTab);
  late final List<_TabFilters> _filters = [
    _TabFilters(stock: widget.initialStock, status: widget.initialStatus),
    _TabFilters(),
  ];

  /// The tab the app bar's count describes.
  int _shown = 0;

  /// The order the shop picked last, on this device.
  late ItemSort _sort;

  /// A page over the tabs rather than the Items tab itself: no tab bar to
  /// clear at the bottom.
  bool get _standalone => widget.initialStock != null;

  String get _type => _types[_tabs.index];
  _TabFilters get _current => _filters[_tabs.index];

  @override
  void initState() {
    super.initState();
    _sort = ItemSort.parse(ref.read(preferencesProvider).getString(ItemSort.prefKey));
  }

  @override
  void dispose() {
    _tabs.dispose();
    for (final filters in _filters) {
      filters.search.dispose();
    }
    super.dispose();
  }

  void _onTab() {
    if (_tabs.index != _shown && mounted) setState(() => _shown = _tabs.index);
  }

  /// A menu at the mouse from the table's title, a sheet from the filters.
  Future<void> _pickSort({Offset? at}) async {
    final picked = await pickOption<ItemSort>(
      context,
      title: context.l10n.sortBy,
      options: ItemSort.forType(_type),
      label: (s) => s.label(context),
      icon: (s) => s.icon,
      selected: _sort.effectiveFor(_type),
      at: at,
    );
    if (picked == null || !mounted) return;
    setState(() => _sort = picked);
    unawaited(ref.read(preferencesProvider).setString(ItemSort.prefKey, picked.name));
  }

  List<Item> _filtered(CatalogState catalog, String type, _TabFilters f) {
    var items = catalog.search(f.query, type: type, limit: 100000);
    if (f.categoryId != null) items = items.where((i) => i.categoryIds.contains(f.categoryId)).toList();
    if (f.status != null) items = items.where((i) => i.status == f.status).toList();
    // Stock and tracking are product filters; services keep no stock.
    if (type == 'product') {
      switch (f.tracking) {
        case TrackingFilter.serial:
          items = items.where((i) => i.serialNoTracking).toList();
        case TrackingFilter.quantity:
          items = items.where((i) => i.tracksStock && !i.serialNoTracking).toList();
        case null:
          break;
      }
      final stock = f.stock;
      if (stock != null) items = items.where(stock.matches).toList();
    }
    final sort = _sort.effectiveFor(type);
    // A search lists its best matches first, unless the shop picked an order
    // of its own: then the matches follow that order.
    if (f.query.trim().isNotEmpty && sort == ItemSort.fallback) return items;
    return sortItems(items, sort);
  }

  /// A scanned code opens its item; unknown codes go to search with an offer
  /// to create the item (docs/UI_UX.md §5.6). [context] is the list's, so
  /// on desktop the item opens beside it.
  Future<void> _openCode(BuildContext context, String code) async {
    ScanMatch? match;
    try {
      match = await resolveScannedCode(ref, code);
    } catch (_) {}
    if (!mounted || !context.mounted) return;
    if (match != null) {
      await MasterDetail.open(context, id: match.item.id, route: '/items/${match.item.id}');
      return;
    }
    final filters = _current;
    final type = _type;
    filters.search.text = code;
    setState(() => filters.query = code);
    if (!(ref.read(storeProvider)?.can('items', 'create') ?? false)) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.l10n.noItemWithCode(code)),
        action: SnackBarAction(label: context.l10n.createItem, onPressed: () => context.push('/items/new?type=$type&code=${Uri.encodeComponent(code)}')),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final store = ref.watch(storeProvider);
    final lists = [for (var i = 0; i < _types.length; i++) _filtered(catalog, _types[i], _filters[i])];
    final l10n = context.l10n;
    final shown = lists[_tabs.index];
    final subtitle = [
      _type == 'product' ? l10n.productsCount(shown.length) : l10n.servicesCount(shown.length),
      if (catalog.lastSyncedAt != null) l10n.syncedAgo(timeAgo(catalog.lastSyncedAt)),
    ].join(' · ');
    // Desktop: the picked item open beside the list. The list builds under
    // the Builder so its context finds the pane.
    return MasterDetail(
      detail: (id) => ItemDetailScreen(id: id),
      openFirst: _standalone || !catalog.loaded ? null : shown.firstOrNull?.id,
      listKey: _type,
      master: Builder(builder: (context) => _list(context, catalog, store, lists, subtitle)),
    );
  }

  Widget _list(BuildContext context, CatalogState catalog, StoreContext? store, List<List<Item>> lists, String subtitle) {
    final l10n = context.l10n;
    return HardwareScanListener(
      onScan: (code) => unawaited(_openCode(context, code)),
      child: Scaffold(
        appBar: AppBar(
          title: LargeTitle(l10n.navItems, subtitle: catalog.loaded ? subtitle : null),
          actions: [
            // Phones and tablets add from the shell's "+"; the desktop has none (NEXT_TASKS ১৪).
            if (context.isExpanded && (store?.can('items', 'create') ?? false)) ...[
              HeaderAddButton(label: l10n.qaAddItem, icon: AppIcons.addItem, onPressed: () => context.push('/items/new')),
              const SizedBox(width: Insets.sm),
            ],
            if (ref.watch(photoSearchProvider)) ...[
              TonalIconButton(
                tooltip: l10n.findByPhoto,
                icon: AppIcons.photoSearch,
                onPressed: () async {
                  final item = await findItemByPhoto(context, ref);
                  if (item != null && context.mounted) await MasterDetail.open(context, id: item.id, route: '/items/${item.id}');
                },
              ),
              const SizedBox(width: Insets.sm),
            ],
            PopupMenuButton<String>(
              tooltip: l10n.navMore,
              position: PopupMenuPosition.under,
              onSelected: (route) => context.push(route),
              itemBuilder: (context) => [
                // The shop type's ready-made list (plan step 6, ড১).
                if (store?.can('items', 'create') ?? false)
                  PopupMenuItem(value: '/items/presets', child: MenuRow(icon: AppIcons.addItem, label: l10n.presetFromList)),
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
        // What is running short, straight onto a purchase (NEXT_TASKS ৯).
        bottomNavigationBar: _standalone &&
                _type == 'product' &&
                (_current.stock?.isShortage ?? false) &&
                lists.first.isNotEmpty &&
                (store?.can('purchase', 'create') ?? false)
            ? BottomActionBar(
                child: FilledButton.icon(
                  onPressed: () => context.push('/purchases/new?items=${lists.first.map((i) => i.id).join(',')}'),
                  icon: const Icon(AppIcons.purchase),
                  label: Text(l10n.buyShortItems(formatNumber(lists.first.length))),
                ),
              )
            : null,
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, 0),
              child: PillTabBar(
                controller: _tabs,
                labels: [l10n.products, l10n.services],
                icons: const [AppIcons.items, AppIcons.maintenance],
                // How many each tab lists under its own search and filters.
                badges: catalog.loaded ? [for (final list in lists) formatNumber(list.length)] : null,
              ),
            ),
            // "শাখার নিজের পণ্য (n)" for the main store's owner (plan step 5গ, ঞ৮).
            OwnItemsBanner(onOpen: () => context.push('/branches/own-items')),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  for (var i = 0; i < _types.length; i++)
                    KeepAlivePage(child: _page(context, catalog, store, _types[i], _filters[i], lists[i])),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One tab: its search, its filters and its list.
  Widget _page(BuildContext context, CatalogState catalog, StoreContext? store, String type, _TabFilters f, List<Item> items) {
    final l10n = context.l10n;
    final isProduct = type == 'product';
    final sort = _sort.effectiveFor(type);
    final bottom = _standalone ? MediaQuery.paddingOf(context).bottom + Insets.xl : tabScrollInset(context);
    // Of the whole stock, so not over a list that shows only some of it.
    final value = isProduct && !_standalone && !f.isOn && ref.watch(showCostProvider);
    // A table on a computer. Cards still on a list of items running short,
    // which says where each alert is set.
    final shape = MasterDetail.isSplit(context) && f.stock?.isShortage != true
        ? (open: MasterDetail.selectedOf(context) != null, cost: ref.watch(showCostProvider), product: isProduct)
        : null;
    final names = {for (final category in catalog.categories) category.id: category.name};
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
          child: SearchField(
            voice: true,
            controller: f.search,
            hint: l10n.searchNameOrCode,
            onChanged: (v) => setState(() => f.query = v),
            trailing: ref.watch(itemScanProvider)
                ? IconButton(
                    tooltip: l10n.scan,
                    icon: const Icon(AppIcons.scan),
                    onPressed: () async {
                      final code = await scanOnce(context, title: l10n.findItem);
                      if (code != null && context.mounted) await _openCode(context, code);
                    },
                  )
                : null,
          ),
        ),
        FilterBar(children: [
          // First, so it is always in reach however many filters follow.
          FilterPill(
            icon: AppIcons.sort,
            label: sort == ItemSort.fallback ? l10n.sortBy : sort.label(context),
            active: sort != ItemSort.fallback,
            onTap: _pickSort,
          ),
          if (isProduct)
            OptionFilterChip<StockFilter>(
              label: l10n.stock,
              value: f.stock,
              options: StockFilter.values,
              optionLabel: (s) => s.label(l10n),
              onChanged: (v) => setState(() => f.stock = v),
            ),
          // Beside Stock: the stock pages open with both set, and a filter
          // in force must be on screen, not scrolled off the end of the row.
          OptionFilterChip<String>(
            label: l10n.status,
            value: f.status,
            options: const ['active', 'draft', 'inactive'],
            optionLabel: statusLabel,
            onChanged: (v) => setState(() => f.status = v),
          ),
          if (isProduct)
            OptionFilterChip<TrackingFilter>(
              label: l10n.tracking,
              value: f.tracking,
              options: TrackingFilter.values,
              optionLabel: (t) => switch (t) {
                TrackingFilter.serial => l10n.serialTracked,
                TrackingFilter.quantity => l10n.quantityTracked,
              },
              onChanged: (v) => setState(() => f.tracking = v),
            ),
          OptionFilterChip<String>(
            label: l10n.category,
            value: f.categoryId,
            options: catalog.categories.map((c) => c.id).toList(),
            optionLabel: catalog.categoryName,
            onChanged: (v) => setState(() => f.categoryId = v),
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
        if (shape != null && catalog.loaded && items.isNotEmpty) TableHead(itemColumns(l10n, shape, onSort: (at) => _pickSort(at: at))),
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
                            : _empty(context, isProduct, f),
                      ])
                    : ListView.builder(
                        // A new order starts at the top of the list, not
                        // wherever the old one was scrolled to.
                        key: ValueKey('$type-${sort.name}'),
                        padding: EdgeInsets.only(top: Insets.xs, bottom: bottom),
                        itemCount: items.length + (value ? 1 : 0),
                        itemBuilder: (context, at) {
                          if (value && at == 0) return const _StockValueCard();
                          final index = value ? at - 1 : at;
                          if (shape != null) return ItemTableLine(item: items[index], shape: shape, category: names[items[index].categoryIds.firstOrNull]);
                          final row = ListRowCard(
                            child: ItemTile(
                              item: items[index],
                              showCost: ref.watch(showCostProvider),
                              showAlertLevel: isProduct && (f.stock?.isShortage ?? false),
                            ),
                          );
                          return index < 12 ? FadeSlideIn(index: index, child: row) : row;
                        },
                      ),
          ),
        ),
      ],
    );
  }

  Widget _empty(BuildContext context, bool isProduct, _TabFilters f) {
    final l10n = context.l10n;
    // Nothing short of stock is good news, not an empty shop.
    if (isProduct && f.query.isEmpty && (f.stock?.isShortage ?? false)) {
      return EmptyState(icon: AppIcons.checkCircle, title: l10n.stockLooksGood);
    }
    final filtered = f.isOn;
    return EmptyState(
      icon: AppIcons.items,
      title: filtered ? l10n.noMatch : (isProduct ? l10n.noProductsYet : l10n.noServicesYet),
      message: filtered ? null : (isProduct ? l10n.addFirstProduct : l10n.addFirstService),
      // No products yet: the shop type's ready-made list (plan step 6, ড১).
      action: !filtered && isProduct && (ref.watch(storeProvider)?.can('items', 'create') ?? false)
          ? FilledButton.icon(onPressed: () => context.push('/items/presets'), icon: const Icon(AppIcons.addItem), label: Text(l10n.presetFromList))
          : null,
    );
  }
}

class ItemTile extends StatelessWidget {
  const ItemTile({super.key, required this.item, this.showCost = false, this.onTap, this.highlight, this.showAlertLevel = false});
  final Item item;
  final bool showCost;
  final VoidCallback? onTap;

  /// Search text to pick out in the name and code.
  final String? highlight;

  /// Say where the item's low-stock alert is set, on a list of items running
  /// short: "3 pcs in stock · Alert at 5 pcs" is the reason it is listed.
  final bool showAlertLevel;

  @override
  Widget build(BuildContext context) {
    final stockColor = item.isOutOfStock
        ? context.status.danger
        : item.isLowStock
            ? context.status.warning
            : context.status.success;
    // None for most services: their name and charge are all there is.
    final facts = [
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
      if (showAlertLevel && item.tracksStock && item.minStockAlert > 0)
        Text(context.l10n.alertAt(stockAmount(item, item.minStockAlert)), style: context.text.bodySmall),
      if (item.itemCode != null) HighlightText(item.itemCode!, query: highlight, style: context.text.bodySmall),
      // One serial per unit: says at a glance why this row answers the
      // Tracking filter, and that its stock moves serial by serial.
      if (item.serialNoTracking)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(AppIcons.qrCode, size: 13, color: context.palette.muted),
          const SizedBox(width: 3),
          Text(context.l10n.serialTag, style: context.text.bodySmall),
        ]),
      if (showCost && item.purchasePrice != null) Text(context.l10n.costAmount(formatItemPrice(item, item.purchasePrice!)), style: context.text.bodySmall),
    ];
    final row = AppListRow(
      leading: AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 50),
      title: HighlightText(item.name, query: highlight, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: facts.isEmpty ? null : Wrap(spacing: Insets.sm, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: facts),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          ItemPrice(item, style: context.text.titleSmall, weight: FontWeight.w800),
          if (item.status != 'active') ...[const SizedBox(height: 4), StatusChip(item.status, dense: true)],
        ],
      ),
      // Beside the list on desktop, as its own page otherwise.
      onTap: onTap ?? () => MasterDetail.open(context, id: item.id, route: '/items/${item.id}'),
    );
    if (MasterDetail.selectedOf(context) != item.id) return row;
    return Semantics(
      selected: true,
      child: ColoredBox(color: context.colors.primaryContainer.withValues(alpha: context.isDark ? 0.35 : 0.55), child: row),
    );
  }
}

// ── Desktop table ──────────────────────────────────────────────────────────

/// What can be done with an item from its line, by a right click.
Future<void> showItemActions(BuildContext context, WidgetRef ref, Item item, {Offset? at}) async {
  final store = ref.read(storeProvider);
  final l10n = context.l10n;
  final canEdit = store?.can('items', 'update') ?? false;
  final action = await pickOption<String>(
    context,
    title: item.name,
    at: at,
    options: [
      'view',
      if ((store?.can('sales', 'create') ?? false) && item.status == 'active') 'sell',
      if (canEdit) 'edit',
      if (canEdit && item.tracksStock) 'stock',
      if (store?.can('items', 'create') ?? false) 'copy',
      if (!item.isService && labelsOn(store)) 'labels',
      if (store?.can('items', 'delete') ?? false) 'delete',
    ],
    label: (o) => switch (o) {
      'sell' => l10n.sellThisItem,
      'edit' => l10n.edit,
      'stock' => l10n.adjustStock,
      'copy' => l10n.duplicateItem,
      'labels' => l10n.labelsTitle,
      'delete' => l10n.delete,
      _ => l10n.view,
    },
    icon: (o) => switch (o) {
      'sell' => AppIcons.pos,
      'edit' => AppIcons.edit,
      'stock' => AppIcons.stockValue,
      'copy' => AppIcons.copy,
      'labels' => AppIcons.barcode,
      'delete' => AppIcons.delete,
      _ => AppIcons.items,
    },
    destructive: (o) => o == 'delete',
  );
  if (!context.mounted) return;
  switch (action) {
    case 'view':
      await MasterDetail.open(context, id: item.id, route: '/items/${item.id}');
    case 'sell':
      await context.push('/pos?item=${item.id}');
    case 'edit':
      await context.push('/items/${item.id}/edit');
    case 'stock':
      await showStockAdjustment(context, ref, item);
    case 'copy':
      await context.push('/items/new?copy=${item.id}');
    case 'labels':
      await showItemLabels(context, ref, item);
    case 'delete':
      if (await deleteItem(context, ref, item) && context.mounted) MasterDetail.forget(context, item.id);
  }
}

/// What the table has room and reason for: with an item open beside the list,
/// only its price and how much is left; a service has no stock, code or cost.
typedef ItemTableShape = ({bool open, bool cost, bool product});

List<TableCol> itemColumns(AppLocalizations l10n, ItemTableShape shape, {void Function(Offset at)? onSort}) => [
      TableCol(shape.product ? l10n.product : l10n.service, flex: 5, onSort: onSort),
      if (!shape.open) TableCol(l10n.category, flex: 2),
      if (!shape.open && shape.product) TableCol(l10n.codeColumn, flex: 2),
      if (shape.product) TableCol(l10n.stock, width: 104, end: true),
      if (shape.product && shape.cost) TableCol(l10n.purchasePrice, width: 104, end: true),
      TableCol(shape.product ? l10n.salePrice : l10n.serviceCharge, width: 124, end: true),
    ];

/// An item as one line of the desktop table.
class ItemTableLine extends ConsumerWidget {
  const ItemTableLine({super.key, required this.item, required this.shape, this.category});
  final Item item;
  final ItemTableShape shape;
  final String? category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final muted = context.text.bodySmall?.copyWith(color: context.palette.muted);
    Widget text(String? value, [TextStyle? style]) => Text(value ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: style ?? muted);
    return TableLine(
      id: item.id,
      columns: itemColumns(l10n, shape),
      onOpen: () => MasterDetail.open(context, id: item.id, route: '/items/${item.id}'),
      onMenu: (at) => showItemActions(context, ref, item, at: at),
      cells: [
        Row(children: [
          AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 34),
          const SizedBox(width: Insets.md),
          Flexible(child: text(item.name, context.text.titleSmall)),
          if (item.serialNoTracking) ...[
            const SizedBox(width: Insets.sm),
            Tooltip(message: l10n.serialTag, child: Icon(AppIcons.qrCode, size: 14, color: context.palette.muted)),
          ],
          if (item.status != 'active') ...[const SizedBox(width: Insets.sm), StatusChip(item.status, dense: true)],
        ]),
        if (!shape.open) text(category),
        if (!shape.open && shape.product) text(item.itemCode),
        if (shape.product) _stock(context, text),
        if (shape.product && shape.cost) text(item.purchasePrice == null ? null : formatItemPrice(item, item.purchasePrice!)),
        ItemPrice(item, style: context.text.titleSmall, weight: FontWeight.w800),
      ],
    );
  }

  Widget _stock(BuildContext context, Widget Function(String?, [TextStyle?]) text) {
    if (!item.tracksStock) return text(null);
    final tone = item.isOutOfStock ? context.status.danger : (item.isLowStock ? context.status.warning : context.status.success);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 7, height: 7, decoration: BoxDecoration(color: tone, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Flexible(
        child: text(
          item.isOutOfStock ? statusLabel('out') : stockAmount(item, item.currentStock),
          context.text.bodySmall?.copyWith(color: item.isOutOfStock || item.isLowStock ? tone : context.colors.onSurface, fontWeight: FontWeight.w700),
        ),
      ),
    ]);
  }
}
