import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/hardware_scanner.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';

enum StockFilter { low, out, inStock }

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
  String? _status;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Item> _filtered(CatalogState catalog) {
    var items = catalog.search(_query, type: _type, limit: 100000);
    if (_categoryId != null) items = items.where((i) => i.categoryIds.contains(_categoryId)).toList();
    if (_status != null) items = items.where((i) => i.status == _status).toList();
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
    return items;
  }

  /// A scanned code opens its item; unknown codes go to search with an offer
  /// to create the item (docs/UI_UX.md §5.6).
  Future<void> _openCode(String code) async {
    final match = ref.read(catalogProvider).byCode(code);
    if (match != null) {
      await context.push('/items/${match.id}');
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
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navItems),
        actions: [
          IconButton(
            tooltip: l10n.findByPhoto,
            icon: const Icon(Icons.image_search_rounded),
            onPressed: () async {
              final item = await findItemByPhoto(context, ref);
              if (item != null && context.mounted) await context.push('/items/${item.id}');
            },
          ),
          IconButton(tooltip: l10n.categories, icon: const Icon(Icons.category_outlined), onPressed: () => context.push('/categories')),
          IconButton(tooltip: l10n.units, icon: const Icon(Icons.straighten_rounded), onPressed: () => context.push('/units')),
          if (store?.can('items', 'update') ?? false)
            IconButton(tooltip: l10n.itemSettings, icon: const Icon(Icons.tune_rounded), onPressed: () => context.push('/item-settings')),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'product', label: Text(l10n.products), icon: const Icon(Icons.inventory_2_outlined)),
                ButtonSegment(value: 'service', label: Text(l10n.services), icon: const Icon(Icons.handyman_outlined)),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _stock = null;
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
                icon: const Icon(Icons.qr_code_scanner_rounded),
                onPressed: () async {
                  final code = await scanOnce(context, title: l10n.findItem);
                  if (code != null && context.mounted) await _openCode(code);
                },
              ),
            ),
          ),
          FilterBar(children: [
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
            MaterialBanner(
              content: Text(l10n.showingSavedItems(catalog.error!)),
              leading: const Icon(Icons.cloud_off_rounded),
              actions: [TextButton(onPressed: () => ref.read(catalogProvider.notifier).sync(), child: Text(l10n.retry))],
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
                                  icon: Icons.inventory_2_outlined,
                                  title: _query.isEmpty ? (isProduct ? l10n.noProductsYet : l10n.noServicesYet) : l10n.noMatch,
                                  message: _query.isEmpty ? (isProduct ? l10n.addFirstProduct : l10n.addFirstService) : null,
                                ),
                        ])
                      : ListView.separated(
                          padding: const EdgeInsets.only(bottom: 96),
                          itemCount: items.length + 1,
                          separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.xs),
                                child: Text(
                                  [
                                    isProduct ? l10n.productsCount(items.length) : l10n.servicesCount(items.length),
                                    if (catalog.lastSyncedAt != null) l10n.syncedAgo(timeAgo(catalog.lastSyncedAt)),
                                  ].join(' · '),
                                  style: context.text.labelSmall,
                                ),
                              );
                            }
                            return ItemTile(item: items[index - 1], showCost: store?.viewPurchasePrice ?? false);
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
  const ItemTile({super.key, required this.item, this.showCost = false, this.onTap});
  final Item item;
  final bool showCost;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 46),
      title: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text([
        if (item.itemCode != null) item.itemCode!,
        if (item.tracksStock) context.l10n.quantityInStock('${item.currentStock}${item.unit == null ? '' : ' ${item.unit!.shortName}'}'),
        if (showCost && item.purchasePrice != null) context.l10n.costAmount(formatMoney(item.purchasePrice!)),
      ].join(' · ')),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          MoneyText(item.salePrice, style: context.text.bodyLarge),
          if (item.isOutOfStock)
            const StatusChip('out', dense: true)
          else if (item.isLowStock)
            const StatusChip('low', dense: true)
          else if (item.status != 'active')
            StatusChip(item.status, dense: true),
        ],
      ),
      onTap: onTap ?? () => context.push('/items/${item.id}'),
    );
  }
}
