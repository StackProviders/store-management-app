import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import '../warranty/claim_screens.dart' show ClaimTile, activeClaimStatuses;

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

class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(itemDetailProvider(id));
    final store = ref.watch(storeProvider);
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(item.value?.name ?? l10n.item, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (item.hasValue && (store?.can('items', 'update') ?? false)) ...[
            TonalIconButton(tooltip: l10n.edit, icon: AppIcons.edit, onPressed: () => context.push('/items/$id/edit')),
            const SizedBox(width: Insets.sm),
          ],
          if (item.hasValue && (store?.can('items', 'delete') ?? false))
            TonalIconButton(
              tooltip: l10n.delete,
              icon: AppIcons.delete,
              onPressed: () async {
                final ok = await confirmAction(
                  context,
                  title: l10n.deleteItemTitle(item.value!.name),
                  message: l10n.deleteItemBody,
                  confirmLabel: l10n.delete,
                  destructive: true,
                );
                if (!ok || !context.mounted) return;
                final done = await runTask(context, () => ref.read(apiClientProvider).delete('/items/$id'), success: l10n.itemDeleted);
                if (done) {
                  ref.notifyChanged(['items']);
                  await ref.read(catalogProvider.notifier).sync();
                  if (context.mounted) context.pop();
                }
              },
            ),
          const SizedBox(width: Insets.lg),
        ],
      ),
      body: AsyncValueView<Item>(
        value: item,
        onRetry: () => ref.invalidate(itemDetailProvider(id)),
        data: (item) => _ItemBody(item: item, store: store),
      ),
      bottomNavigationBar: item.hasValue && item.value!.tracksStock && (store?.can('items', 'update') ?? false)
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
    final showCost = store?.viewPurchasePrice ?? false;
    final history = ref.watch(_itemHistoryProvider(item.id));
    final unit = item.unit?.shortName;
    final l10n = context.l10n;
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
                Expanded(child: KpiCard(label: l10n.salePrice, value: Text(formatMoney(item.salePrice)), caption: unit == null ? null : l10n.perUnit(unit))),
                if (item.tracksStock) ...[
                  const SizedBox(width: Insets.sm),
                  Expanded(
                    child: KpiCard(
                      label: l10n.inStock,
                      tone: item.isOutOfStock ? Tone.danger : (item.isLowStock ? Tone.warning : Tone.success),
                      value: Text('${item.currentStock}${unit == null ? '' : ' $unit'}'),
                      // Units promised to a waiting customer are on the shelf
                      // but not for sale, so they come first.
                      caption: item.reservedStock > 0
                          ? l10n.reservedForClaims(item.reservedStock)
                          : (item.minStockAlert > 0 ? l10n.alertAt(item.minStockAlert) : null),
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
              if (item.openClaims > 0 && (store?.can('warranty', 'read') ?? false)) ...[
                const SizedBox(height: Insets.md),
                _ItemClaimsCard(item: item),
              ],
              const SizedBox(height: Insets.md),
              SectionCard(
                title: l10n.pricing,
                child: Column(children: [
                  if (showCost && item.purchasePrice != null) KeyValueRow(l10n.purchasePrice, formatMoney(item.purchasePrice!)),
                  if (item.mrp > 0) KeyValueRow(l10n.mrp, formatMoney(item.mrp)),
                  if (item.wholesalePrice > 0) KeyValueRow(l10n.wholesale, l10n.wholesaleWithMin(formatMoney(item.wholesalePrice), item.minWholesaleQty)),
                  if (item.maxSalePrice > 0) KeyValueRow(l10n.maxSalePrice, formatMoney(item.maxSalePrice)),
                  if (item.taxRate > 0) KeyValueRow(l10n.tax, '${item.taxRate}%'),
                  if (item.secondaryUnit != null && item.conversionRate != null)
                    KeyValueRow(l10n.units, '1 ${item.unit?.shortName ?? ''} = ${item.conversionRate} ${item.secondaryUnit!.shortName}'),
                  if (item.defaultWarranty != null) KeyValueRow(l10n.warranty, item.defaultWarranty!.label),
                  for (final field in item.customFieldValues.entries)
                    if (field.value.isNotEmpty) KeyValueRow(field.key, field.value),
                ]),
              ),
              if (store?.can('items', 'update') ?? false) ...[
                const SizedBox(height: Insets.md),
                Card(
                  child: SwitchListTile(
                    secondary: const Icon(AppIcons.store),
                    title: Text(l10n.showInOnlineStore),
                    subtitle: Text(l10n.publishesToStorefront),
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
                            Chip(label: Text(serial), avatar: const Icon(AppIcons.items, size: 16)),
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
              if (item.tracksStock) ...[
                const SizedBox(height: Insets.md),
                SectionCard(
                  title: l10n.stockHistory,
                  child: history.when(
                    loading: () => const SkeletonBox(height: 60),
                    error: (e, _) => ErrorView(error: e, compact: true),
                    data: (rows) => rows.isEmpty
                        ? Text(l10n.noMovementsYet)
                        : Column(children: [
                            for (final row in rows)
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  row.integer('change') >= 0 ? AppIcons.moneyIn : AppIcons.moneyOut,
                                  color: row.integer('change') >= 0 ? context.status.success : context.status.danger,
                                ),
                                title: Text('${humanize(row.str('type'))}${row.strOrNull('referenceNumber') == null ? '' : ' · ${row.str('referenceNumber')}'}'),
                                subtitle: Text([formatDateTime(row.date('createdAt')), if (row.strOrNull('partyName') != null) row.str('partyName')].join(' · ')),
                                trailing: Text(
                                  '${row.integer('change') > 0 ? '+' : ''}${row.integer('change')}',
                                  style: moneyStyle(context.text.bodyLarge).copyWith(
                                    color: row.integer('change') >= 0 ? context.status.success : context.status.danger,
                                  ),
                                ),
                              ),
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
          l10n.stockMismatchDetail(formatNumber(item.currentStock), formatNumber(counted)),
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

Future<void> _recountStock(BuildContext context, WidgetRef ref, Item item, int counted) async {
  final ok = await confirmAction(
    context,
    title: context.l10n.recountStock,
    message: context.l10n.recountStockBody(formatNumber(item.currentStock), formatNumber(counted)),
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

/// Add/remove stock with a reason; serial-tracked items scan the affected serials.
Future<void> showStockAdjustment(BuildContext context, WidgetRef ref, Item item) async {
  var mode = 'add';
  final qty = TextEditingController(text: '1');
  final reason = TextEditingController();
  final serials = <String>[];
  final key = IdempotencyKey();
  final showCost = ref.read(storeProvider)?.viewPurchasePrice ?? false;
  final price = TextEditingController(text: showCost ? '${item.purchasePrice ?? 0}' : '');

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(sheetContext.l10n.adjustStock, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              Text(sheetContext.l10n.nowInStock(item.name, item.currentStock), style: sheetContext.text.bodyMedium),
              const SizedBox(height: Insets.lg),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'add', label: Text(sheetContext.l10n.addStock), icon: const Icon(AppIcons.add)),
                  ButtonSegment(value: 'reduce', label: Text(sheetContext.l10n.reduceStock), icon: const Icon(AppIcons.remove)),
                ],
                selected: {mode},
                onSelectionChanged: (s) => setSheet(() => mode = s.first),
              ),
              const SizedBox(height: Insets.lg),
              if (item.serialNoTracking) ...[
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final s in serials) InputChip(label: Text(s), onDeleted: () => setSheet(() => serials.remove(s))),
                  ActionChip(
                    avatar: const Icon(AppIcons.scan, size: 18),
                    label: Text(mode == 'add' ? sheetContext.l10n.scanNewSerials : sheetContext.l10n.scanSerialsToRemove),
                    onPressed: () async {
                      await scanContinuous(sheetContext, title: sheetContext.l10n.scanSerials, onScan: (code) {
                        if (serials.contains(code)) return false;
                        setSheet(() => serials.add(code));
                        return true;
                      });
                    },
                  ),
                ]),
                const SizedBox(height: Insets.sm),
                Text(sheetContext.l10n.serialsEqualQuantity(serials.length), style: sheetContext.text.bodySmall),
              ] else
                IntField(controller: qty, label: sheetContext.l10n.quantity),
              if (mode == 'add' && showCost) ...[
                const SizedBox(height: Insets.md),
                MoneyField(controller: price, label: sheetContext.l10n.costPerUnit),
              ],
              const SizedBox(height: Insets.md),
              AppTextField(controller: reason, label: sheetContext.l10n.reason, hint: mode == 'add' ? sheetContext.l10n.addStockReasonHint : sheetContext.l10n.reduceStockReasonHint),
              const SizedBox(height: Insets.xl),
              FilledButton(
                onPressed: () async {
                  final quantity = item.serialNoTracking ? serials.length : int.tryParse(qty.text) ?? 0;
                  if (quantity <= 0) {
                    showInfo(sheetContext, sheetContext.l10n.enterQuantity);
                    return;
                  }
                  final body = {
                    'mode': mode,
                    'quantity': quantity,
                    if (reason.text.trim().isNotEmpty) 'reason': reason.text.trim(),
                    if (mode == 'add' && price.text.isNotEmpty) 'pricePerUnit': parseMoney(price.text),
                    if (serials.isNotEmpty) 'serialNumbers': [...serials],
                  };
                  final ok = await runTask(
                    sheetContext,
                    () => ref.read(apiClientProvider).create('/items/${item.id}/stock-adjustments', body, idempotencyKey: key.forBody(body)),
                    success: sheetContext.l10n.stockUpdated,
                  );
                  if (ok) {
                    ref.notifyChanged(['items']);
                    await ref.read(catalogProvider.notifier).sync();
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                  }
                },
                child: Text(mode == 'add' ? sheetContext.l10n.addStockAction : sheetContext.l10n.reduceStockAction),
              ),
            ],
          ),
        ),
      ),
    ),
  );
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
