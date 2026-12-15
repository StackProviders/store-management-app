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
import '../../core/utils/stock.dart' show formatItemPrice;
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/paged_list.dart' show SearchField;
import '../../l10n/l10n.dart';
import '../branches/branch_catalog.dart' show mayPushToBranches;

/// Plan step 5: the shop-type modules' pages (answers ঠ১–ঠ৭).

int _items(Ref ref) => ref.watch(changesProvider.select((c) => (c['items'] ?? 0) + (c['purchases'] ?? 0) + (c['sales'] ?? 0)));

bool _lotsOn(StoreContext? store) => store != null && (store.isOn('expiry') || store.isOn('batch')) && store.modules != null;

// ── Expiry (ঠ১, ঠ২) ────────────────────────────────────────────────────────

/// Lots running out within 90 days, and those already out; null when the module is off.
final expiringProvider = FutureProvider.autoDispose<Json?>((ref) async {
  ref.watch(activeStoreIdProvider);
  if (!ref.watch(storeProvider.select(_lotsOn))) return null;
  _items(ref);
  return ref.read(apiClientProvider).getJson('/modules/expiring', query: {'days': 90});
});

/// Products with an expired lot still on the shelf: the till warns (ঠ২).
final expiredItemIdsProvider = Provider.autoDispose<Set<String>>((ref) {
  final data = ref.watch(expiringProvider).value;
  return {
    for (final lot in data?.objList('lots') ?? const <Json>[])
      if (lot.boolean('expired')) lot.str('itemId'),
  };
});

final itemLotsProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, itemId) async {
  ref.watch(activeStoreIdProvider);
  _items(ref);
  return (await ref.read(apiClientProvider).getJson('/modules/lots/$itemId')).objList('lots');
});

/// "মেয়াদ শেষ হচ্ছে (n)" on Home.
class ExpiringCard extends ConsumerWidget {
  const ExpiringCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(expiringProvider).value;
    final count = data?.integer('count') ?? 0;
    if (count == 0) return const SizedBox.shrink();
    final expired = data!.integer('expired');
    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: AppCard(
        onTap: () => context.push('/items/expiring'),
        child: Row(
          children: [
            IconTile(AppIcons.timer, color: expired > 0 ? context.status.danger : context.status.warning, size: 36),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Text(
                expired > 0 ? context.l10n.expiringWithExpired(formatNumber(count), formatNumber(expired)) : context.l10n.expiringSoon(formatNumber(count)),
                style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(AppIcons.chevronRight, size: 18),
          ],
        ),
      ),
    );
  }
}

class ExpiringScreen extends ConsumerWidget {
  const ExpiringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final value = ref.watch(expiringProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.expiryTitle)),
      body: AsyncValueView<Json?>(
        value: value,
        onRetry: () => ref.invalidate(expiringProvider),
        data: (data) {
          final lots = data?.objList('lots') ?? const <Json>[];
          if (lots.isEmpty) return EmptyState(icon: AppIcons.checkCircle, title: l10n.nothingExpiring);
          return ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
            children: [
              Card(
                child: Column(
                  children: [
                    for (final lot in lots)
                      ListTile(
                        onTap: () => context.push('/items/${lot.str('itemId')}'),
                        title: Text(lot.str('name')),
                        subtitle: Text(
                          [
                            if (lot.strOrNull('batchNo') case final batch?) '${l10n.batch} $batch',
                            l10n.inStockCount(formatQuantity(lot.qty('left'))),
                          ].join(' · '),
                        ),
                        trailing: Text(
                          lot.boolean('expired') ? l10n.expiredOn(formatDate(lot.date('expiryDate'))) : formatDate(lot.date('expiryDate')),
                          style: TextStyle(fontWeight: FontWeight.w700, color: lot.boolean('expired') ? context.status.danger : context.status.warning),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A product's lots on its page: batch, expiry, how many left, soonest first.
class ItemLotsCard extends ConsumerWidget {
  const ItemLotsCard({super.key, required this.itemId});
  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!_lotsOn(ref.watch(storeProvider))) return const SizedBox.shrink();
    final lots = ref.watch(itemLotsProvider(itemId)).value ?? const <Json>[];
    if (lots.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    final now = DateTime.now();
    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: SectionCard(
        title: l10n.batchesAndExpiry,
        child: Column(
          children: [
            for (final lot in lots)
              KeyValueRow(
                [lot.strOrNull('batchNo') ?? l10n.noBatch, l10n.inStockCount(formatQuantity(lot.qty('left')))].join(' · '),
                null,
                valueWidget: Text(
                  lot.date('expiryDate') == null ? '—' : formatDate(lot.date('expiryDate')),
                  style: TextStyle(fontWeight: FontWeight.w600, color: (lot.date('expiryDate')?.isBefore(now) ?? false) ? context.status.danger : null),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Batch number and expiry for a purchase line (ঠ১).
class LotFields extends StatelessWidget {
  const LotFields({super.key, required this.batch, required this.expiry, required this.onExpiry});
  final TextEditingController batch;
  final DateTime? expiry;
  final ValueChanged<DateTime?> onExpiry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        Expanded(
          child: AppTextField(controller: batch, label: l10n.batch),
        ),
        const SizedBox(width: Insets.sm),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: expiry ?? now.add(const Duration(days: 365)),
                firstDate: DateTime(now.year - 1),
                lastDate: DateTime(now.year + 10),
              );
              onExpiry(picked);
            },
            icon: const Icon(AppIcons.calendar, size: 18),
            label: Text(expiry == null ? l10n.expiryDate : formatDate(expiry)),
          ),
        ),
      ],
    );
  }
}

// ── Generic name (ঠ৩) ─────────────────────────────────────────────────────

/// Other medicines with the same generic name, and their stock.
class SameGenericCard extends ConsumerWidget {
  const SameGenericCard({super.key, required this.item});
  final Item item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final generic = item.genericName?.trim().toLowerCase();
    if (generic == null || generic.isEmpty || !(ref.watch(storeProvider)?.isOn('generic') ?? false)) return const SizedBox.shrink();
    final others = ref.watch(catalogProvider).items.where((other) => other.id != item.id && other.genericName?.trim().toLowerCase() == generic).toList();
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: SectionCard(
        title: l10n.sameGeneric(item.genericName!),
        child: others.isEmpty
            ? Text(l10n.noSameGeneric, style: context.text.bodySmall?.copyWith(color: context.palette.muted))
            : Column(
                children: [
                  for (final other in others)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      onTap: () => context.push('/items/${other.id}'),
                      title: Text(other.nameWithShelf),
                      trailing: Text('${formatItemPrice(other, other.salePrice)} · ${l10n.inStockCount(formatQuantity(other.currentStock))}'),
                    ),
                ],
              ),
      ),
    );
  }
}

// ── Loose goods (ঠ৫) ──────────────────────────────────────────────────────

/// Weighed units: the 250 g / 500 g / 1 kg buttons make sense for these.
bool _byWeight(String? unit) => const {'kg', 'কেজি', 'kgs', 'kilogram'}.contains((unit ?? '').trim().toLowerCase());

/// "৳৫০-এর চাল": a quantity from money, or a quarter, half or whole kilo.
Future<Qty?> askLooseQuantity(BuildContext context, {required Money price, String? unit}) {
  final taka = TextEditingController();
  return showAppSheet<Qty>(
    context,
    title: context.l10n.looseSale,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheet) {
        final l10n = sheetContext.l10n;
        final amount = parseMoney(taka.text);
        final qty = price > 0 ? roundQty(amount / price) : 0.0;
        return Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_byWeight(unit))
                Wrap(
                  spacing: Insets.sm,
                  children: [
                    for (final (label, value) in const [('২৫০ গ্রাম', 0.25), ('৫০০ গ্রাম', 0.5), ('১ কেজি', 1.0)])
                      ActionChip(label: Text(label), onPressed: () => Navigator.pop(sheetContext, value)),
                  ],
                ),
              const SizedBox(height: Insets.md),
              MoneyField(controller: taka, label: l10n.byTaka, autofocus: true, onChanged: (_) => setSheet(() {})),
              const SizedBox(height: Insets.sm),
              Text(
                price > 0 ? l10n.looseQtyFor(formatQuantity(qty), unit ?? '', formatMoney(price)) : l10n.looseNeedsPrice,
                style: sheetContext.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: Insets.md),
              FilledButton(onPressed: qty > 0 ? () => Navigator.pop(sheetContext, qty) : null, child: Text(l10n.done)),
            ],
          ),
        );
      },
    ),
  );
}

// ── Quick sale (ঠ৬) ───────────────────────────────────────────────────────

final quickSaleProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  ref.watch(activeStoreIdProvider);
  if (!(ref.watch(storeProvider.select((s) => s?.isOn('quickSale') ?? false)) && ref.watch(storeProvider.select((s) => s?.modules != null)))) {
    return const [];
  }
  ref.watch(changesProvider.select((c) => c['items'] ?? 0));
  return (await ref.read(apiClientProvider).getJson('/modules/quick-sale')).objList('items');
});

/// Up to 12 buttons on the sale page: the owner's pins, then the best sellers.
/// A long press pins or unpins (who may change the store).
class QuickSaleGrid extends ConsumerWidget {
  const QuickSaleGrid({super.key, required this.onPick});
  final ValueChanged<Item> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(quickSaleProvider).value ?? const <Json>[];
    if (rows.isEmpty) return const SizedBox.shrink();
    final catalog = ref.watch(catalogProvider);
    final canPin = ref.watch(storeProvider)?.can('organization', 'update') ?? false;
    final tiles = [
      for (final row in rows.take(3))
        if (catalog.byId(row.str('itemId')) case final item?)
          _QuickSaleTile(
            item: item,
            pinned: row.boolean('pinned'),
            onTap: () => onPick(item),
            onLongPress: canPin ? () => _togglePin(context, ref, rows, row) : null,
          ),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Insets.sm),
      // Three beside each other; one under the other once the text is too
      // large for a name to read in a third of the width.
      child: context.textScale > 1.3
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final (i, tile) in tiles.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : Insets.sm), child: tile)],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: Insets.sm),
                    Expanded(child: i < tiles.length ? tiles[i] : const SizedBox.shrink()),
                  ],
                ],
              ),
            ),
    );
  }

  Future<void> _togglePin(BuildContext context, WidgetRef ref, List<Json> rows, Json row) async {
    final pins = [
      for (final r in rows)
        if (r.boolean('pinned')) r.str('itemId'),
    ];
    row.boolean('pinned') ? pins.remove(row.str('itemId')) : pins.add(row.str('itemId'));
    await runWithProgress(context, () => ref.read(apiClientProvider).put('/modules/quick-sale', body: {'pins': pins}));
    ref.invalidate(quickSaleProvider);
  }
}

class _QuickSaleTile extends StatelessWidget {
  const _QuickSaleTile({required this.item, required this.pinned, required this.onTap, required this.onLongPress});
  final Item item;
  final bool pinned;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(Insets.sm + 2),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              ),
              if (pinned) Icon(AppIcons.pin, size: 14, color: context.colors.primary),
            ]),
            const SizedBox(height: 2),
            Text(
              formatItemPrice(item, item.salePrice),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium?.copyWith(color: context.palette.muted),
            ),
          ],
        ),
      );
}

// ── Today's price (ঠ৭) ────────────────────────────────────────────────────

final dailyPricesProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['items'] ?? 0));
  return (await ref.read(apiClientProvider).getJson('/modules/daily-prices', cache: false)).objList('items');
});

class DailyPriceScreen extends ConsumerStatefulWidget {
  const DailyPriceScreen({super.key});

  @override
  ConsumerState<DailyPriceScreen> createState() => _DailyPriceScreenState();
}

class _DailyPriceScreenState extends ConsumerState<DailyPriceScreen> {
  final _controllers = <String, TextEditingController>{};
  final _key = IdempotencyKey();
  bool _toBranches = true;
  String _filter = '';

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(Json row) =>
      _controllers.putIfAbsent(row.str('id'), () => TextEditingController(text: moneyInputText(row.money('salePrice'))));

  List<Map<String, Object>> _changes(List<Json> rows) => [
    for (final row in rows)
      if (_controllers[row.str('id')] case final controller?)
        if (roundMoney(parseMoney(controller.text)) != roundMoney(row.money('salePrice')))
          {'itemId': row.str('id'), 'salePrice': jsonNumber(parseMoney(controller.text))},
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = ref.watch(dailyPricesProvider);
    final rows = value.value ?? const <Json>[];
    final store = ref.watch(storeProvider);
    final catalog = ref.watch(catalogProvider);
    final changes = _changes(rows);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.dailyPriceTitle)),
      body: AsyncValueView<List<Json>>(
        value: value,
        onRetry: () => ref.invalidate(dailyPricesProvider),
        data: (rows) {
          final shown = _filter.isEmpty ? rows : rows.where((row) => row.str('name').toLowerCase().contains(_filter)).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
            children: [
              SearchField(hint: l10n.searchNameOrCode, onChanged: (v) => setState(() => _filter = v.trim().toLowerCase())),
              const SizedBox(height: Insets.sm),
              if (mayPushToBranches(store))
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _toBranches,
                  onChanged: (v) => setState(() => _toBranches = v ?? false),
                  title: Text(l10n.pushToBranchesEdit),
                ),
              for (final row in shown)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.sm),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _history(row),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(row.str('name'), style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(
                                  l10n.yesterdayPrice(formatMoney(row.money('yesterday'))),
                                  style: context.text.bodySmall?.copyWith(color: context.palette.muted),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 160,
                          child: MoneyField(
                            controller: _controller(row),
                            label: l10n.today,
                            perUnit: catalog.byId(row.str('id'))?.unit?.shortName,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(onPressed: changes.isEmpty ? null : () => _save(changes, store), child: Text(l10n.savePricesCount(formatNumber(changes.length)))),
      ),
    );
  }

  Future<void> _save(List<Map<String, Object>> changes, StoreContext? store) async {
    final body = {'prices': changes, if (mayPushToBranches(store) && _toBranches) 'toBranches': true};
    final result = await runWithProgress<Json>(
      context,
      () async => Json.from(await ref.read(apiClientProvider).post('/modules/daily-prices', body: body, idempotencyKey: _key.forBody(body)) as Map),
    );
    if (result == null || !mounted) return;
    showSuccess(context, context.l10n.pricesSaved(formatNumber(result.integer('changed'))));
    ref.notifyChanged(['items']);
    await ref.read(catalogProvider.notifier).sync();
  }

  Future<void> _history(Json row) async {
    final data = await runWithProgress<Json>(context, () => ref.read(apiClientProvider).getJson('/modules/price-history/${row.str('id')}', cache: false));
    if (data == null || !mounted) return;
    final changes = data.objList('changes');
    await showAppSheet<void>(
      context,
      title: row.str('name'),
      subtitle: context.l10n.priceHistory,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(
          children: [
            if (changes.isEmpty) Text(sheetContext.l10n.noPriceChanges),
            for (final change in changes)
              KeyValueRow(formatDateTime(change.date('createdAt')), '${formatMoney(change.money('oldPrice'))} → ${formatMoney(change.money('newPrice'))}'),
          ],
        ),
      ),
    );
  }
}
