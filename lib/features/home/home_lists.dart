import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/features.dart' show openCustomerDues;
import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/party_balance.dart';
import '../../l10n/l10n.dart';
import '../items/stock_filter.dart';
import '../parties/party_directory.dart';

/// How many rows each of Home's lists shows before "See all".
const homeListRows = 5;

/// Customers who owe the shop, the most first (NEXT_TASKS ৫৬): on a computer
/// in Home's right column, on a phone under the latest memos. Read from the
/// same whole customer list the Parties tab keeps, so no request of its own
/// once that list is loaded; nothing while it loads, or when nobody owes.
class DuesHomeCard extends ConsumerWidget {
  const DuesHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(storeProvider)?.can('parties', 'read') ?? false)) return const SizedBox.shrink();
    final customers = ref.watch(partyDirectoryProvider('customer')).value;
    if (customers == null) return const SizedBox.shrink();
    // A customer who is also bought from (both ways) counts only while owing.
    final owing = [for (final party in customers) if (party.isCustomer && party.hasDue) party]..sort((a, b) => b.due.compareTo(a.due));
    if (owing.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    final total = owing.fold<double>(0, (sum, party) => sum + party.due);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(l10n.homeWhoOwes, actionLabel: l10n.seeAll, onAction: () => openCustomerDues(context, ref)),
      AppCard(
        padding: const EdgeInsets.only(bottom: Insets.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // How many owe, and how much in all, before the first few names.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Row(children: [
              Expanded(
                child: Text(
                  l10n.homeOwingCount(formatNumber(owing.length)),
                  style: context.text.bodyMedium?.copyWith(color: context.palette.muted),
                ),
              ),
              Text(
                formatMoney(total),
                style: moneyStyle(context.text.titleMedium, weight: FontWeight.w800).copyWith(color: context.status.danger),
              ),
            ]),
          ),
          for (final party in owing.take(homeListRows)) ...[
            Divider(height: 1, indent: 14, endIndent: 14, color: context.palette.hairline),
            _DueRow(party: party),
          ],
        ]),
      ),
    ]);
  }
}

class _DueRow extends StatelessWidget {
  const _DueRow({required this.party});
  final Party party;

  @override
  Widget build(BuildContext context) {
    final where = party.phone ?? party.address;
    return AppListRow(
      onTap: () => context.push('/parties/${party.id}'),
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: AppAvatar(imageUrl: party.image, label: party.name, size: 42),
      title: Text(party.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: where == null ? null : Text(where, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: PartyBalance(party),
    );
  }
}

/// What has run out, and what is at or below its alert level (NEXT_TASKS
/// ৫৬): each its own short list, "See all" opening the Items list on that
/// filter (with its "buy these" button). From the on-device catalog, the
/// same active items the stock pills and the Items filters count.
class StockListsHomeCard extends ConsumerWidget {
  const StockListsHomeCard({super.key, this.only});

  /// Just this one of the two lists: on a computer each has its own column.
  final StockFilter? only;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(storeProvider)?.can('items', 'read') ?? false)) return const SizedBox.shrink();
    final catalog = ref.watch(catalogProvider);
    if (!catalog.loaded) return const SizedBox.shrink();
    final active = catalog.items.where((item) => item.status == 'active');
    final out = only == StockFilter.low ? const <Item>[] : outOfStockFirst(active.where(StockFilter.out.matches));
    final low = only == StockFilter.out ? const <Item>[] : lowStockFirst(active.where(StockFilter.low.matches));
    if (out.isEmpty && low.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (out.isNotEmpty) _StockList(filter: StockFilter.out, items: out, color: context.status.danger),
      if (low.isNotEmpty) _StockList(filter: StockFilter.low, items: low, color: context.status.warning),
    ]);
  }
}

/// Run out: the ones the shop set an alert on first (it watches those), then
/// the most lately changed (most likely just sold out), then by name.
List<Item> outOfStockFirst(Iterable<Item> items) => items.toList()
  ..sort((a, b) {
    final watched = (b.minStockAlert > 0 ? 1 : 0) - (a.minStockAlert > 0 ? 1 : 0);
    if (watched != 0) return watched;
    final changed = (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0));
    return changed != 0 ? changed : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });

/// Running low: the furthest under its alert level first (2 of 10 before 4 of 5).
List<Item> lowStockFirst(Iterable<Item> items) => items.toList()
  ..sort((a, b) {
    final share = (a.currentStock / a.minStockAlert).compareTo(b.currentStock / b.minStockAlert);
    return share != 0 ? share : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });

class _StockList extends StatelessWidget {
  const _StockList({required this.filter, required this.items, required this.color});
  final StockFilter filter;
  final List<Item> items;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(
        '${filter.label(l10n)} · ${formatNumber(items.length)}',
        actionLabel: l10n.seeAll,
        onAction: () => context.push(filter.route),
      ),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: Insets.xs),
        child: Column(children: [
          for (var i = 0; i < items.length && i < homeListRows; i++) ...[
            if (i > 0) Divider(height: 1, indent: 70, endIndent: 14, color: context.palette.hairline),
            _StockRow(item: items[i], color: color),
          ],
        ]),
      ),
    ]);
  }
}

class _StockRow extends StatelessWidget {
  const _StockRow({required this.item, required this.color});
  final Item item;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppListRow(
      onTap: () => context.push('/items/${item.id}'),
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 42),
      title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      // Why it is listed: where its alert is set.
      subtitle: item.minStockAlert > 0 ? Text(l10n.alertAt(stockAmount(item, item.minStockAlert)), maxLines: 1, overflow: TextOverflow.ellipsis) : null,
      trailing: Text(
        item.isOutOfStock ? statusLabel('out') : l10n.quantityInStock(stockAmount(item, item.currentStock)),
        style: context.text.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
