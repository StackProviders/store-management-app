import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/visual_search/look_index.dart' show forgetLooks;
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/master_detail.dart';
import '../../l10n/l10n.dart';
import '../labels/add_labels.dart' show labelsOn, showItemLabels;
import '../transfers/transfer_cards.dart' show ItemShopStockCard;
import '../warranty/claim_screens.dart' show ClaimTile, activeClaimStatuses;
import 'shop_modules.dart' show ItemLotsCard, SameGenericCard;
import 'stock_adjust_sheet.dart';

final itemDetailProvider = FutureProvider.autoDispose.family<Item, String>((ref, id) async {
  ref.watch(changesProvider.select(
      (c) => (c['items'] ?? 0) + (c['sales'] ?? 0) + (c['purchases'] ?? 0) + (c['returns'] ?? 0) + (c['warranty'] ?? 0)));
  return Item.fromJson(await ref.read(apiClientProvider).getJson('/items/$id'));
});

/// The item's open warranty claims: the unit brought in, or the one owed.
final _itemClaimsProvider = FutureProvider.autoDispose.family<PageResult<Json>, String>((ref, id) {
  ref.watch(changesProvider.select((c) => c['warranty'] ?? 0));
  return ref.read(apiClientProvider).getPage(
    '/warranty/claims',
    (json) => json,
    query: {'itemId': id, 'status': activeClaimStatuses, 'limit': 10},
  );
});

final _itemHistoryProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => c['items'] ?? 0));
  return ref.read(apiClientProvider).getList('/items/$id/transactions', query: {'limit': 30});
});

/// Asks, then deletes [item]; whether it is gone.
Future<bool> deleteItem(BuildContext context, WidgetRef ref, Item item) async {
  final l10n = context.l10n;
  final ok = await confirmAction(context, title: l10n.deleteItemTitle(item.name), message: l10n.deleteItemBody, confirmLabel: l10n.delete, destructive: true);
  if (!ok || !context.mounted) return false;
  final done = await runTask(context, () => ref.read(apiClientProvider).delete('/items/${item.id}'), success: l10n.itemDeleted);
  if (!done) return false;
  ref.notifyChanged(['items']);
  await ref.read(catalogProvider.notifier).sync();
  return true;
}

class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(itemDetailProvider(id));
    final store = ref.watch(storeProvider);
    final l10n = context.l10n;
    return DetailScaffold(
      title: item.value?.name ?? l10n.item,
      actions: [
        // Barcode labels (plan step 5, ঠ১৩).
        if (item.hasValue && !item.value!.isService && labelsOn(store)) ...[
          TonalIconButton(tooltip: l10n.labelsTitle, icon: AppIcons.barcode, onPressed: () => showItemLabels(context, ref, item.value!)),
          const SizedBox(width: Insets.sm),
        ],
        if (item.hasValue && (store?.can('items', 'update') ?? false)) ...[
          TonalIconButton(tooltip: l10n.edit, icon: AppIcons.edit, onPressed: () => context.push('/items/$id/edit')),
          const SizedBox(width: Insets.sm),
        ],
        if (item.hasValue && (store?.can('items', 'create') ?? false)) ...[
          TonalIconButton(tooltip: l10n.duplicateItem, icon: AppIcons.copy, onPressed: () => context.push('/items/new?copy=$id')),
          const SizedBox(width: Insets.sm),
        ],
        if (item.hasValue && (store?.can('items', 'delete') ?? false))
          TonalIconButton(
            tooltip: l10n.delete,
            icon: AppIcons.delete,
            onPressed: () async {
              // Shown beside the items list on desktop, so close it there.
              if (await deleteItem(context, ref, item.value!) && context.mounted) MasterDetail.close(context);
            },
          ),
        const SizedBox(width: Insets.lg),
      ],
      body: AsyncValueView<Item>(
        value: item,
        onRetry: () => ref.invalidate(itemDetailProvider(id)),
        data: (item) => _ItemBody(item: item, store: store),
      ),
      bottomBar: item.hasValue && item.value!.tracksStock && (store?.can('items', 'update') ?? false)
          ? BottomActionBar(
              child: GradientButton(
                onPressed: () => showStockAdjustment(context, ref, item.value!),
                icon: AppIcons.stockValueFilled,
                label: l10n.adjustStock,
              ),
            )
          : null,
    );
  }
}

class _ItemBody extends ConsumerWidget {
  const _ItemBody({required this.item, required this.store});
  final Item item;
  final StoreContext? store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showCost = ref.watch(showCostProvider);
    // Claims, units kept for them and the item's warranty: warranty's, shown
    // only while the store gives warranties.
    final warranty = ref.watch(warrantyProvider);
    final history = ref.watch(_itemHistoryProvider(item.id));
    final unit = item.unit?.shortName;
    final l10n = context.l10n;
    // Empty for a service: its charge is already above.
    final pricing = [
      if (showCost && item.purchasePrice != null) KeyValueRow(l10n.purchasePrice, formatItemPrice(item, item.purchasePrice!)),
      if (item.mrp > 0) KeyValueRow(l10n.mrp, formatItemPrice(item, item.mrp)),
      if (item.wholesalePrice > 0) KeyValueRow(l10n.wholesale, l10n.wholesaleWithMin(formatItemPrice(item, item.wholesalePrice), item.minWholesaleQty)),
      if (item.maxSalePrice > 0) KeyValueRow(l10n.maxSalePrice, formatItemPrice(item, item.maxSalePrice)),
      if (item.taxRate > 0) KeyValueRow(l10n.tax, '${item.taxRate}%'),
      if (item.secondaryUnit != null && item.conversionRate != null)
        KeyValueRow(l10n.units, '${formatQuantity(1)} ${item.unit?.shortName ?? ''} = ${formatQuantity(item.conversionRate!)} ${item.secondaryUnit!.shortName}'),
      if (warranty && item.defaultWarranty != null) KeyValueRow(l10n.warranty, item.defaultWarranty!.label),
      for (final field in item.customFieldValues.entries)
        if (field.value.isNotEmpty) KeyValueRow(field.key, field.value),
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        if (item.images.isNotEmpty) _ImageCarousel(images: item.images),
        Padding(
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(spacing: 6, runSpacing: 6, children: [
                StatusChip(item.status),
                if (item.isService) StatusChip('service', label: l10n.services, tone: Tone.info),
                if (item.serialNoTracking) StatusChip('serial', label: l10n.serialCount(item.availableSerials.length), tone: Tone.primary),
                if (item.openClaims > 0) StatusChip('claims', label: l10n.openClaimsCount(item.openClaims), tone: Tone.warning),
                for (final c in item.categories) StatusChip(c.name, label: c.name, tone: Tone.neutral),
              ]),
              const SizedBox(height: Insets.md),
              Text(item.name, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              if (item.itemCode != null) Text(l10n.codeLabel(item.itemCode!), style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
              const SizedBox(height: Insets.lg),
              Row(children: [
                Expanded(
                  child: KpiCard(
                    label: item.isService ? l10n.serviceCharge : l10n.salePrice,
                    // The unit sits right under the price it belongs to, and
                    // the rate the shop actually cuts at goes below both.
                    value: _UnitFigure(formatMoney(item.salePrice), other: unit == null ? null : l10n.perUnit(unit)),
                    caption: item.secondaryUnitPrice == null
                        ? null
                        : l10n.pricePerUnit(formatMoney(item.secondaryUnitPrice!), item.secondaryUnit!.shortName),
                  ),
                ),
                if (item.tracksStock) ...[
                  const SizedBox(width: Insets.sm),
                  Expanded(
                    child: KpiCard(
                      label: l10n.inStock,
                      tone: item.isOutOfStock ? Tone.danger : (item.isLowStock ? Tone.warning : Tone.success),
                      // Read in the primary unit ("1.5 kg"), with the exact
                      // count it stands for beneath ("= 1,500 gm"); under one
                      // primary unit the other way round ("500 gm", "≈ 0.5 kg").
                      value: _UnitFigure(
                        stockAmount(item, item.currentStock),
                        other: stockInCountingUnit(item, item.currentStock) ?? stockInPrimaryUnits(item, item.currentStock),
                      ),
                      // Units promised to a waiting customer are on the shelf
                      // but not for sale, so they come first.
                      caption: warranty && item.reservedStock > 0
                          ? l10n.reservedForClaims(stockAmount(item, item.reservedStock))
                          : (item.minStockAlert > 0 ? l10n.alertAt(stockAmount(item, item.minStockAlert)) : null),
                    ),
                  ),
                ],
              ]),
              // For a serial-tracked item one serial is one unit, so a count
              // that disagrees with the serials is a count the shop cannot
              // hand out. Say so rather than showing a number that is wrong.
              if (item.serialNoTracking && item.tracksStock && item.currentStock != item.availableSerials.length) ...[
                const SizedBox(height: Insets.md),
                _StockMismatchCard(item: item, canFix: store?.can('items', 'update') ?? false),
              ],
              if (warranty && item.openClaims > 0 && (store?.can('warranty', 'read') ?? false)) ...[
                const SizedBox(height: Insets.md),
                _ItemClaimsCard(item: item),
              ],
              if (item.countsByOption) ...[
                const SizedBox(height: Insets.md),
                _VariantStockCard(item: item),
              ],
              // Its count in the other shops of the group (plan step 5খ, ঝ২).
              if (item.tracksStock) ItemShopStockCard(itemId: item.id, unit: item.stockUnit?.shortName),
              // Plan step 5: lots and expiry (ঠ১), the same generic (ঠ৩).
              if (item.tracksStock) ItemLotsCard(itemId: item.id),
              SameGenericCard(item: item),
              if (pricing.isNotEmpty) ...[
                const SizedBox(height: Insets.md),
                SectionCard(title: l10n.pricing, child: Column(children: pricing)),
              ],
              if (item.taughtLooks > 0 && (store?.can('items', 'update') ?? false)) ...[
                const SizedBox(height: Insets.md),
                _TaughtLooksCard(item: item),
              ],
              // Only with online orders on (More features); a published item keeps it, to take it off.
              if ((store?.can('items', 'update') ?? false) && ((store?.isOn('onlineStore') ?? false) || item.publishOnline)) ...[
                const SizedBox(height: Insets.md),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                  child: SettingsSwitchRow(
                    icon: AppIcons.store,
                    title: l10n.showInOnlineStore,
                    subtitle: l10n.publishesToStorefront,
                    value: item.publishOnline,
                    onChanged: (value) async {
                      final ok = await runTask(
                        context,
                        () => ref.read(apiClientProvider).post('/items/${item.id}/publish', body: {'publishOnline': value}),
                        success: value ? l10n.publishedOnline : l10n.removedFromOnlineStore,
                      );
                      if (ok) {
                        ref.notifyChanged(['items']);
                        await ref.read(catalogProvider.notifier).sync();
                      }
                    },
                  ),
                ),
              ],
              if (item.serialNoTracking) ...[
                const SizedBox(height: Insets.md),
                Builder(builder: (context) {
                  // The card is about what the shop can still sell. Sold units,
                  // ones out at a supplier and write-offs live behind the
                  // button, so the count and the chips finally agree.
                  final available = item.availableSerials;
                  final others = item.serialNumbers.length - available.length;
                  return SectionCard(
                    title: l10n.serialNumbersInStock(available.length),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (available.isEmpty)
                        Text(item.serialNumbers.isEmpty ? l10n.noSerialNumbersYet : l10n.noSerialsInStock)
                      else
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final serial in available)
                            CopyOnHold(text: serial, child: Chip(label: Text(serial), avatar: const Icon(AppIcons.items, size: 16))),
                        ]),
                      if (item.serialNumbers.isNotEmpty) ...[
                        const SizedBox(height: Insets.sm),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => context.push('/items/${item.id}/serials'),
                            icon: const Icon(AppIcons.items, size: 18),
                            label: Text(
                              others > 0
                                  ? l10n.allSerialsWithOthers(formatNumber(item.serialNumbers.length), formatNumber(others))
                                  : l10n.allSerialNumbers,
                            ),
                          ),
                        ),
                      ],
                    ]),
                  );
                }),
              ],
              if (item.description != null) ...[
                const SizedBox(height: Insets.md),
                SectionCard(title: l10n.description, child: Text(item.description!)),
              ],
              // A service moves no stock; its history is the memos it was sold on.
              if (item.tracksStock || (item.isService && (store?.can('sales', 'read') ?? false))) ...[
                const SizedBox(height: Insets.md),
                SectionCard(
                  title: item.isService ? l10n.serviceHistory : l10n.stockHistory,
                  child: history.when(
                    loading: () => const SkeletonBox(height: 60),
                    error: (e, _) => ErrorView(error: e, compact: true),
                    data: (rows) => rows.isEmpty
                        ? Text(item.isService ? l10n.noSalesYet : l10n.noMovementsYet)
                        : Column(children: [
                            for (final row in rows) _MovementRow(item: item, row: row),
                          ]),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// What the live camera was told this product looks like (NEXT_TASKS ২২), and
/// a way to take it back when it was told wrongly.
class _TaughtLooksCard extends ConsumerWidget {
  const _TaughtLooksCard({required this.item});
  final Item item;

  Future<void> _forget(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.liveForget,
      message: l10n.liveForgetConfirm(item.name),
      confirmLabel: l10n.delete,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    if (await runTask(context, () => forgetLooks(ref, item.id), success: l10n.liveForgotten)) ref.invalidate(itemDetailProvider(item.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return SectionCard(
      child: Row(
        children: [
          const IconTile(AppIcons.sparkle, size: 40),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.liveTaught, style: context.text.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
                Text(l10n.liveTaughtViews(item.taughtLooks), style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
              ],
            ),
          ),
          IconButton(tooltip: l10n.liveForget, icon: const Icon(AppIcons.delete), onPressed: () => _forget(context, ref)),
        ],
      ),
    );
  }
}

/// Open warranty claims on this item, newest first.
class _ItemClaimsCard extends ConsumerWidget {
  const _ItemClaimsCard({required this.item});
  final Item item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claims = ref.watch(_itemClaimsProvider(item.id));
    final l10n = context.l10n;
    return SectionCard(
      title: l10n.openWarrantyClaims,
      trailing: StatusChip('claims', label: '${item.openClaims}', tone: Tone.warning, dense: true),
      child: claims.when(
        loading: () => const SkeletonBox(height: 60),
        error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(_itemClaimsProvider(item.id))),
        data: (page) => Column(children: [
          for (final claim in page.items) ClaimTile(claim: claim, contentPadding: EdgeInsets.zero),
          if (page.total > page.items.length)
            Padding(
              padding: const EdgeInsets.only(top: Insets.xs),
              child: Text(l10n.olderNotShown(page.total - page.items.length), style: context.text.bodySmall),
            ),
        ]),
      ),
    );
  }
}

/// The stock count and the serial numbers disagree.
///
/// One serial is one unit, so the serial count is the number the shop can
/// actually sell. Rather than silently showing either figure, this says what
/// each one is and offers to put the count right — the correction goes through
/// an ordinary stock adjustment, so it lands in the item's history with a
/// reason (server: `POST /items/:id/recount-stock`).
/// A KPI figure with the same thing in the item's other unit beneath it —
/// 498 meter over ≈ 1.63 Box. Plain [Text] when there is no second unit.
class _UnitFigure extends StatelessWidget {
  const _UnitFigure(this.value, {this.other});
  final String value;
  final String? other;

  @override
  Widget build(BuildContext context) {
    if (other == null) return Text(value, maxLines: 1, overflow: TextOverflow.ellipsis);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
        Text(
          other!,
          style: moneyStyle(context.text.bodySmall, weight: FontWeight.w600).copyWith(color: context.palette.muted),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _StockMismatchCard extends ConsumerWidget {
  const _StockMismatchCard({required this.item, required this.canFix});
  final Item item;
  final bool canFix;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final counted = item.availableSerials.length;
    return SectionCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(AppIcons.warning, size: 18, color: context.status.warning),
          const SizedBox(width: Insets.sm),
          Expanded(
            child: Text(l10n.stockDoesNotMatchSerials, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: Insets.sm),
        Text(
          l10n.stockMismatchDetail(formatQuantity(item.currentStock), formatNumber(counted)),
          style: context.text.bodyMedium,
        ),
        if (canFix) ...[
          const SizedBox(height: Insets.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: () => _recountStock(context, ref, item, counted),
              icon: const Icon(AppIcons.items, size: 18),
              label: Text(l10n.setStockTo(formatNumber(counted))),
            ),
          ),
        ],
      ]),
    );
  }
}

/// What each combination of this item holds (docs/VARIANT_STOCK_PLAN.md). The
/// item's own stock figure above is their sum, so this card is where a shop
/// sees that the Green ones are gone while the Black ones sit there.
class _VariantStockCard extends StatelessWidget {
  const _VariantStockCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final unassigned = item.unassignedVariant;
    return SectionCard(
      title: l10n.stockByOption,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          item.variantFields.join(' · '),
          style: context.text.bodySmall?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: Insets.sm),
        for (final variant in item.sellableVariants)
          KeyValueRow(
            variant.label,
            null,
            valueWidget: Row(mainAxisSize: MainAxisSize.min, children: [
              if (item.serialNoTracking) ...[
                Text(
                  l10n.serialsInStockCount(item.serialsOf(variant.id).length),
                  style: context.text.bodySmall?.copyWith(color: context.palette.muted),
                ),
                const SizedBox(width: Insets.sm),
              ],
              Text(
                stockAmount(item, variant.stock),
                style: context.text.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: variant.isOutOfStock ? context.status.warning : context.colors.onSurface,
                ),
              ),
            ]),
          ),
        // Units put back by a document recorded before this item was counted
        // by option: they are in stock but under no combination.
        if (unassigned != null) ...[
          const SizedBox(height: Insets.sm),
          Row(children: [
            Icon(AppIcons.warning, size: 15, color: context.status.warning),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.unassignedStockNote(unassigned.stock),
                style: context.text.bodySmall?.copyWith(color: context.status.warning, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}

Future<void> _recountStock(BuildContext context, WidgetRef ref, Item item, int counted) async {
  final ok = await confirmAction(
    context,
    title: context.l10n.recountStock,
    message: context.l10n.recountStockBody(formatQuantity(item.currentStock), formatNumber(counted)),
    confirmLabel: context.l10n.recountStock,
  );
  if (ok != true || !context.mounted) return;
  final done = await runTask(
    context,
    () => ref.read(apiClientProvider).create('/items/${item.id}/recount-stock', const {}),
    success: context.l10n.stockCorrected,
  );
  if (!done) return;
  ref.notifyChanged(['items']);
  await ref.read(catalogProvider.notifier).sync();
}

/// Rounded, swipeable item photos with page dots; tap for full screen.
class _ImageCarousel extends StatefulWidget {
  const _ImageCarousel({required this.images});
  final List<String> images;

  @override
  State<_ImageCarousel> createState() => _ImageCarouselState();
}

class _ImageCarouselState extends State<_ImageCarousel> {
  int _page = 0;

  void _open(String url) => showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(children: [
            InteractiveViewer(child: Center(child: CachedNetworkImage(imageUrl: url))),
            Positioned(
              top: 8,
              right: 8,
              child: SafeArea(
                child: IconButton.filled(onPressed: () => Navigator.pop(dialogContext), icon: const Icon(AppIcons.close)),
              ),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, 0),
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.xl),
          child: SizedBox(
            height: 260,
            child: PageView(
              onPageChanged: (page) => setState(() => _page = page),
              children: [
                for (final url in widget.images)
                  GestureDetector(
                    onTap: () => _open(url),
                    child: CachedNetworkImage(imageUrl: url, fit: BoxFit.cover, width: double.infinity),
                  ),
              ],
            ),
          ),
        ),
        if (widget.images.length > 1) ...[
          const SizedBox(height: Insets.sm),
          PageDots(count: widget.images.length, index: _page),
        ],
      ]),
    );
  }
}

/// One line of an item's history; tapping it opens the bill behind it.
class _MovementRow extends ConsumerWidget {
  const _MovementRow({required this.item, required this.row});
  final Item item;
  final Json row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final change = row.qty('change');
    final number = row.strOrNull('referenceNumber');
    final route = movementRoute(ref.watch(storeProvider), row);
    // What a service brought in, or a product's count: either way green is
    // what came to the shop.
    final gained = item.isService ? row.money('amount') >= 0 : change >= 0;
    final color = gained ? context.status.success : context.status.danger;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(gained ? AppIcons.moneyIn : AppIcons.moneyOut, color: color),
      title: Text('${movementLabel(l10n, row.str('type'))}${number == null ? '' : ' · $number'}'),
      subtitle: Text([
        formatDateTime(row.date('createdAt')),
        ?row.strOrNull('partyName'),
        if (item.isService && change.abs() != 1) l10n.serviceTimes(formatQuantity(change.abs())),
      ].join(' · ')),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(
          item.isService ? formatMoney(row.money('amount')) : '${change > 0 ? '+' : ''}${stockAmount(item, change)}',
          style: moneyStyle(context.text.bodyLarge).copyWith(color: color),
        ),
        if (route != null) Icon(AppIcons.chevronRight, size: 18, color: context.palette.subtle),
      ]),
      onTap: route == null ? null : () => context.push(route),
    );
  }
}

/// The bill a movement came from, or null when there is none to open: a stock
/// correction, a bill since deleted, or one this role may not see.
String? movementRoute(StoreContext? store, Json row) {
  final id = row.strOrNull('referenceId');
  if (id == null || store == null || row.str('reason').endsWith('deleted')) return null;
  final cameIn = row.qty('change') > 0;
  final (String resource, String path) = switch (row.str('type')) {
    // "return": the old lines of a memo that was corrected.
    'sale' || 'return' => ('sales', '/sales'),
    'sales-return' => ('sales', '/sales-returns'),
    'purchase' => ('purchase', '/purchases'),
    'purchase-return' => ('purchase', '/purchase-returns'),
    // A cancelled sale puts the goods back, a cancelled purchase takes them out.
    'cancel' => cameIn ? ('sales', '/sales') : ('purchase', '/purchases'),
    _ => ('', ''),
  };
  return path.isNotEmpty && store.can(resource, 'read') ? '$path/$id' : null;
}

/// A stock movement's kind, as the history lists it: every one the server
/// writes (its `InventoryTransactionType`), in the app's language.
String movementLabel(AppLocalizations l10n, String type) => switch (type) {
      'sale' => l10n.sale,
      'purchase' => l10n.purchase,
      'sales-return' => l10n.salesReturns,
      'purchase-return' => l10n.purchaseReturns,
      'cancel' => l10n.statusCancelled,
      'transfer-out' => l10n.movementTransferOut,
      'transfer-in' => l10n.movementTransferIn,
      'transfer-back' => l10n.movementTransferBack,
      'adjust-in' => l10n.movementAdjustIn,
      'adjust-out' => l10n.movementAdjustOut,
      // The old lines of a memo that was corrected.
      'return' => l10n.movementMemoEdited,
      'exchange-out' => l10n.movementExchangeOut,
      'exchange-in' => l10n.movementExchangeIn,
      'warranty-out' => l10n.movementWarrantyOut,
      'warranty-in' => l10n.movementWarrantyIn,
      'warranty-cancel' => l10n.movementWarrantyCancel,
      _ => humanize(type),
    };
