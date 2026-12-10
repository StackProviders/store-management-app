import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/providers.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../l10n/l10n.dart';
import 'transfer_models.dart';
import 'transfer_screens.dart' show TransferTile;

// Where step 5খ shows outside its own pages: Home's "মাল আসছে" bar (ঝ৩), the
// godown's Home (ঝ১৪), a product's count in every shop (ঝ২) and the goods on
// the way under the all-shops stock (ঝ১৫).

/// "মাল আসছে (n)" on Home until the goods are counted in (ঝ৩). One challan
/// opens it; more open the list.
class IncomingGoodsBar extends ConsumerWidget {
  const IncomingGoodsBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(transferSummaryProvider).value;
    if (summary == null || summary.incomingCount == 0) return const SizedBox.shrink();
    final l10n = context.l10n;
    final first = summary.incoming.firstOrNull;
    final color = context.status.info;
    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: AppCard(
        onTap: () => summary.incomingCount == 1 && first != null ? context.push('/transfers/${first.id}') : context.push('/transfers'),
        child: Row(children: [
          IconTile(AppIcons.transport, color: color, size: 40),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.goodsComing(formatNumber(summary.incomingCount)), style: context.text.titleSmall?.copyWith(color: color)),
              if (first != null)
                Text(
                  summary.incomingCount == 1
                      ? l10n.goodsComingFrom(first.from.name, first.number)
                      : summary.incoming.map((row) => row.from.name).toSet().join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall,
                ),
            ]),
          ),
          const Icon(AppIcons.chevronRight, size: 18),
        ]),
      ),
    );
  }
}

/// A godown's day (ঝ১৪): the challans it sent and received today.
class GodownTodayCard extends ConsumerWidget {
  const GodownTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final summary = ref.watch(transferSummaryProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (title, pick) in [
        (l10n.receivedToday, (TransferSummary s) => s.receivedToday),
        (l10n.sentToday, (TransferSummary s) => s.sentToday),
      ]) ...[
        SectionHeader(title, actionLabel: l10n.seeAll, onAction: () => context.push('/transfers')),
        summary.when(
          skipLoadingOnReload: true,
          loading: () => const SkeletonBox(height: 72),
          error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(transferSummaryProvider)),
          data: (data) {
            final rows = data == null ? const <TransferRow>[] : pick(data);
            if (rows.isEmpty) return AppCard(child: Text(l10n.nothingToday, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)));
            return AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.xs),
              child: Column(children: [
                for (final (i, row) in rows.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: 70, endIndent: 14, color: context.palette.hairline),
                  TransferTile(row: row),
                ],
              ]),
            );
          },
        ),
      ],
    ]);
  }
}

/// "অন্য শাখায় কত আছে" on a product's page (ঝ২): its count in every shop of
/// the group, and for the main store's owner a button that starts a challan
/// with it. Counts only.
class ItemShopStockCard extends ConsumerWidget {
  const ItemShopStockCard({super.key, required this.itemId, this.unit});
  final String itemId;
  final String? unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(storeProvider)?.inGroup ?? false)) return const SizedBox.shrink();
    final l10n = context.l10n;
    final value = ref.watch(itemShopStockProvider(itemId));
    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: SectionCard(
        title: l10n.stockInShops,
        trailing: (value.value?.canSend ?? false)
            ? TextButton.icon(
                onPressed: () => context.push('/transfers/new?itemId=$itemId'),
                icon: const Icon(AppIcons.transport, size: 18),
                label: Text(l10n.sendGoods),
              )
            : null,
        child: value.when(
          skipLoadingOnReload: true,
          loading: () => const SkeletonBox(height: 60),
          error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(itemShopStockProvider(itemId))),
          data: (data) => Column(children: [
            for (final shop in data.shops)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        [shop.label, if (shop.isGodown) l10n.godown, if (shop.isCurrent) l10n.thisShop].join(' · '),
                        style: context.text.bodyMedium?.copyWith(fontWeight: shop.isCurrent ? FontWeight.w700 : null),
                      ),
                      if (shop.variants.isNotEmpty)
                        Text(
                          shop.variants.map((v) => '${v.$1} ${formatQuantity(v.$2)}').join(' · '),
                          style: context.text.bodySmall?.copyWith(color: context.palette.muted),
                        ),
                    ]),
                  ),
                  const SizedBox(width: Insets.sm),
                  Text(
                    shop.stock == null ? l10n.notInShop : countLabel(shop.stock!, unit),
                    style: context.text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: shop.stock == null ? context.palette.muted : (shop.stock! <= 0 ? context.status.danger : null),
                    ),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

/// "পথে আছে: N টি চালান, ৳X" under the all-shops stock (ঝ১৫). The money only
/// for whoever may see cost, on a device that doesn't hide it.
class OnTheWayLine extends ConsumerWidget {
  const OnTheWayLine({super.key, required this.count, this.value});
  final int count;
  final Money? value;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final showValue = value != null && ref.watch(showCostProvider);
    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: AppCard(
        onTap: () => context.push('/transfers'),
        child: Row(children: [
          IconTile(AppIcons.transport, color: context.status.info, size: 36),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Text(
              showValue ? l10n.onTheWaySummary(formatNumber(count), formatMoney(value!)) : l10n.onTheWayCount(formatNumber(count)),
              style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const Icon(AppIcons.chevronRight, size: 18),
        ]),
      ),
    );
  }
}
