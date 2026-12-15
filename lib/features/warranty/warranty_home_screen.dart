import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import '../tools/tools_screens.dart' show WarrantyScreen;
import 'claim_screens.dart';
import 'warranty_stock_screens.dart';

/// The three piles of warranty work, in the order the goods move.
enum WarrantyPile {
  /// Customers the shop still owes something.
  customer,

  /// Faulty units in the shop, to go to their supplier.
  toSend,

  /// Units a supplier has.
  atSupplier;

  String label(AppLocalizations l10n) => switch (this) {
        WarrantyPile.customer => l10n.forTheCustomer,
        WarrantyPile.toSend => l10n.toSendToSupplier,
        WarrantyPile.atSupplier => l10n.atTheSupplier,
      };
}

/// Warranty, the one page of it in the menu (NEXT_TASKS ৪৪): find something a
/// customer brought back, and the three piles of work with one next step on
/// each row.
///
/// It replaces three menu entries (checker, claims, warranty stock). The full
/// registers are still here behind the ⋮, and every old link still opens.
class WarrantyHomeScreen extends ConsumerStatefulWidget {
  const WarrantyHomeScreen({super.key, this.initialPile});

  /// `?pile=toSend`, from a link.
  final String? initialPile;

  @override
  ConsumerState<WarrantyHomeScreen> createState() => _WarrantyHomeScreenState();
}

class _WarrantyHomeScreenState extends ConsumerState<WarrantyHomeScreen> {
  late WarrantyPile _pile =
      WarrantyPile.values.where((p) => p.name == widget.initialPile).firstOrNull ?? WarrantyPile.customer;

  Future<void> _scan() async {
    final code = await scanOnce(context, title: context.l10n.scanSerialImei);
    if (code == null || !mounted) return;
    await context.push('$claimsPath/new?q=${Uri.encodeQueryComponent(code.trim())}');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    // Roles shaped by the owner may see only one side of it.
    if (!(store?.can('warranty', 'read') ?? false)) {
      return (store?.can('sales', 'read') ?? false) ? const WarrantyScreen() : const WarrantyStockScreen();
    }
    final seesSuppliers = store?.can('purchase', 'read') ?? false;
    final pile = seesSuppliers ? _pile : WarrantyPile.customer;
    final live = ref.changes(['warranty', 'items', 'returns', 'purchases']);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.warranty),
        actions: [
          PopupMenuButton<String>(
            onSelected: (route) => context.push(route),
            itemBuilder: (_) => [
              PopupMenuItem(value: claimsPath, child: MenuRow(icon: AppIcons.shieldStar, label: l10n.warrantyClaims)),
              if (seesSuppliers)
                PopupMenuItem(value: '/warranty/stock', child: MenuRow(icon: AppIcons.purchase, label: l10n.warrantyStock)),
            ],
            icon: const Icon(AppIcons.dotsVertical),
          ),
          const SizedBox(width: Insets.sm),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.md),
          child: _FindRow(onFind: () => context.push('$claimsPath/new'), onScan: _scan),
        ),
        if (seesSuppliers)
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
            child: _Piles(selected: pile, liveKey: live, onSelected: (p) => setState(() => _pile = p)),
          ),
        Expanded(child: _PileList(key: ValueKey(pile), pile: pile, liveKey: live)),
      ]),
    );
  }
}

/// Looks like a search box and opens the page that searches; the scan button
/// goes straight to the camera, which is how most units are found.
class _FindRow extends StatelessWidget {
  const _FindRow({required this.onFind, required this.onScan});
  final VoidCallback onFind;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(children: [
      Expanded(
        child: Semantics(
          button: true,
          label: l10n.claimLookupHint,
          excludeSemantics: true,
          child: Pressable(
            onTap: onFind,
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
              decoration: BoxDecoration(
                color: context.palette.card,
                borderRadius: BorderRadius.circular(Radii.md + 2),
                border: Border.all(color: context.palette.hairline),
              ),
              child: Row(children: [
                Icon(AppIcons.search, size: 20, color: context.palette.muted),
                const SizedBox(width: Insets.md),
                Expanded(
                  child: Text(
                    l10n.claimLookupHint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodyMedium?.copyWith(color: context.palette.subtle),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
      const SizedBox(width: Insets.sm),
      Tooltip(
        message: l10n.scanSerialImei,
        child: Semantics(
          button: true,
          label: l10n.scanSerialImei,
          child: Pressable(
            onTap: onScan,
            haptic: true,
            child: const IconTile(AppIcons.scan, size: 52, radius: Radii.md + 2, solid: true),
          ),
        ),
      ),
    ]);
  }
}

typedef _Counts = ({int customer, int toSend, int atSupplier, int late});

final _countsProvider = FutureProvider.autoDispose.family<_Counts, Object>((ref, _) async {
  final api = ref.read(apiClientProvider);
  final (claims, goods) = await (api.getJson('$claimsPath/summary'), api.getJson('/warranty/stock/summary')).wait;
  return (
    customer: ['open', 'inRepair', 'awaitingStock', 'withSupplier', 'readyForHandover']
        .fold(0, (sum, key) => sum + claims.integer(key)),
    toSend: goods.integer('pending'),
    atSupplier: goods.integer('sent'),
    late: goods.integer('overdue'),
  );
});

/// The three piles with how many are in each; tapping one shows its list.
class _Piles extends ConsumerWidget {
  const _Piles({required this.selected, required this.liveKey, required this.onSelected});
  final WarrantyPile selected;
  final Object liveKey;
  final ValueChanged<WarrantyPile> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(_countsProvider(liveKey)).value;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final pile in WarrantyPile.values) ...[
          if (pile.index > 0) const SizedBox(width: Insets.sm),
          Expanded(
            child: _PileTile(
              label: pile.label(context.l10n),
              count: counts == null
                  ? null
                  : switch (pile) {
                      WarrantyPile.customer => counts.customer,
                      WarrantyPile.toSend => counts.toSend,
                      WarrantyPile.atSupplier => counts.atSupplier,
                    },
              alarm: pile == WarrantyPile.atSupplier && (counts?.late ?? 0) > 0,
              selected: pile == selected,
              onTap: () => onSelected(pile),
            ),
          ),
        ],
      ]),
    );
  }
}

class _PileTile extends StatelessWidget {
  const _PileTile({required this.label, required this.count, required this.alarm, required this.selected, required this.onTap});
  final String label;
  final int? count;

  /// Something in it is late.
  final bool alarm;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? context.colors.onPrimaryContainer : context.colors.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable(
        onTap: onTap,
        haptic: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: Insets.xs, vertical: Insets.sm + 2),
          decoration: BoxDecoration(
            color: selected ? context.colors.primaryContainer : context.palette.card,
            borderRadius: BorderRadius.circular(Radii.md + 2),
            border: Border.all(color: selected ? context.colors.primary : context.palette.hairline),
          ),
          child: Column(children: [
            Text(
              count == null ? '–' : formatNumber(count!),
              style: moneyStyle(context.text.titleLarge, weight: FontWeight.w800)
                  .copyWith(color: alarm ? context.status.danger : fg),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium?.copyWith(
                color: selected ? fg : context.palette.muted,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _PileList extends ConsumerWidget {
  const _PileList({super.key, required this.pile, required this.liveKey});
  final WarrantyPile pile;
  final Object liveKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final api = ref.read(apiClientProvider);
    final (path, query, icon, title, hint) = switch (pile) {
      WarrantyPile.customer => (
          claimsPath,
          {'status': activeClaimStatuses, 'sort': 'ready'},
          AppIcons.checkCircle,
          l10n.nobodyWaiting,
          l10n.nobodyWaitingHint,
        ),
      WarrantyPile.toSend => ('/warranty/stock', {'status': 'pending'}, AppIcons.stockBox, l10n.noUnitsToSend, l10n.noUnitsToSendHint),
      WarrantyPile.atSupplier => ('/warranty/stock', {'status': 'sent'}, AppIcons.purchase, l10n.nothingAtSuppliers, null),
    };
    return PagedListView<Json>(
      liveKey: liveKey,
      fetch: (offset, limit) => api.getPage(path, (j) => j, query: {...query, 'offset': offset, 'limit': limit}),
      empty: EmptyState(icon: icon, title: title, message: hint),
      itemBuilder: (context, row, _) => switch (pile) {
        WarrantyPile.customer => _CustomerRow(claim: row),
        WarrantyPile.toSend => _UnitRow(row: row, sent: false),
        WarrantyPile.atSupplier => _UnitRow(row: row, sent: true),
      },
    );
  }
}

/// One row of a pile: what it is, one line saying where it stands, and the one
/// thing to do next.
class _WorkRow extends StatelessWidget {
  const _WorkRow({
    required this.icon,
    required this.tone,
    required this.title,
    required this.who,
    required this.state,
    required this.onTap,
    this.late = false,
    this.next,
    this.nextIcon,
    this.onNext,
    this.urgent = false,
  });
  final IconData icon;
  final Tone tone;
  final String title;
  final String who;
  final String state;
  final bool late;
  final VoidCallback onTap;
  final String? next;
  final IconData? nextIcon;
  final VoidCallback? onNext;

  /// The customer can have it now: the button is the filled one.
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final color = toneColor(context, tone);
    final button = next == null || onNext == null
        ? null
        : urgent
            ? FilledButton.icon(onPressed: onNext, icon: Icon(nextIcon, size: 18), label: Text(next!))
            : OutlinedButton.icon(onPressed: onNext, icon: Icon(nextIcon, size: 18), label: Text(next!));
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(Insets.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(icon, color: color),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                if (who.isNotEmpty) Text(who, style: context.text.bodySmall),
                Text(
                  state,
                  style: context.text.labelMedium?.copyWith(
                    // Amber and blue are hard to read at this size: the icon
                    // carries the colour, and only good and late news is tinted.
                    color: late
                        ? context.status.danger
                        : tone == Tone.success
                            ? color
                            : context.palette.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ]),
            ),
            Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
          ]),
          if (button != null) ...[const SizedBox(height: Insets.md), button],
        ]),
      ),
    );
  }
}

String _itemTitle(Json row) {
  final quantity = row.qty('quantity');
  return quantity > 1 ? '${row.str('itemName')} × ${formatQuantity(quantity)}' : row.str('itemName');
}

class _CustomerRow extends ConsumerWidget {
  const _CustomerRow({required this.claim});
  final Json claim;

  /// The list carries a claim's status; its free serials and what it may do
  /// next come with the claim itself.
  Future<void> _next(BuildContext context, WidgetRef ref, ClaimAction action) async {
    final path = '$claimsPath/${claim.str('id')}';
    Json? full;
    final ok = await runTask(context, () async => full = await ref.read(apiClientProvider).getJson(path));
    if (!ok || !context.mounted) return;
    await runClaimAction(context, ref, full!, action);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final status = claim.str('status');
    final mayAct = ref.watch(storeProvider)?.can('warranty', 'update') ?? false;
    final days = DateTime.now().difference(claim.date('createdAt') ?? DateTime.now()).inDays;
    final (icon, tone, state) = switch (status) {
      'ready_for_handover' => (AppIcons.checkCircle, Tone.success, l10n.claimGoodsIn),
      'in_repair' => (
          AppIcons.build,
          Tone.info,
          days < 1 ? l10n.claimRepairToday : l10n.claimRepairDays(formatNumber(days)),
        ),
      'awaiting_stock' => (AppIcons.timer, Tone.warning, l10n.claimWaitsForStock),
      'with_supplier' => (AppIcons.purchase, Tone.warning, l10n.claimSentToSupplier),
      _ => (AppIcons.warranty, Tone.info, l10n.claimUndecided),
    };
    final promised = claim.date('promisedDate');
    final waiting = status == 'awaiting_stock' || status == 'with_supplier';
    final open = '$claimsPath/${claim.str('id')}';
    final (next, nextIcon, onNext) = switch (status) {
      _ when !mayAct => (null, null, null),
      'ready_for_handover' => (
          l10n.giveToCustomer,
          AppIcons.checkCircle,
          () => _next(context, ref, ClaimAction.fulfill),
        ),
      'in_repair' => (l10n.completeRepair, AppIcons.check, () => _next(context, ref, ClaimAction.completeRepair)),
      'open' => (l10n.decideNow, AppIcons.chevronRight, () => context.push(open)),
      _ => (null, null, null),
    };
    return _WorkRow(
      icon: icon,
      tone: tone,
      title: _itemTitle(claim),
      who: [claim.strOrNull('customerName') ?? claim.strOrNull('customerPhone'), claim.strOrNull('serialNo')].nonNulls.join(' · '),
      state: [state, if (waiting && promised != null) l10n.promisedBy(formatDateShort(promised))].join(' · '),
      late: waiting && promised != null && promised.isBefore(DateTime.now()),
      urgent: status == 'ready_for_handover',
      next: next,
      nextIcon: nextIcon,
      onNext: onNext,
      onTap: () => context.push(open),
    );
  }
}

class _UnitRow extends ConsumerWidget {
  const _UnitRow({required this.row, required this.sent});
  final Json row;
  final bool sent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final canSend = row.boolean('canSendToSupplier') && (store?.can('warranty', 'update') ?? false);
    final canReceive = row.boolean('canReceive') && (store?.can('purchase', 'create') ?? false);
    final overdue = row.boolean('overdue');
    final expected = row.date('expectedAt');
    final since = formatDateShort(row.date('since') ?? row.date('sentAt'));
    return _WorkRow(
      icon: sent ? AppIcons.purchase : AppIcons.stockBox,
      tone: sent ? Tone.warning : Tone.info,
      title: _itemTitle(row),
      who: [
        if (sent) row.strOrNull('supplierName'),
        row.strOrNull('serialNo'),
        if (!sent) row.strOrNull('customerName'),
      ].nonNulls.join(' · '),
      state: !sent
          ? '${l10n.inYourShop} · $since'
          : overdue
              ? l10n.daysLate(row.integer('daysOverdue'))
              : expected != null
                  ? '${l10n.expectedBack}: ${formatDateShort(expected)}'
                  : '${l10n.sentToSupplier} · $since',
      late: overdue,
      next: canSend
          ? l10n.sendToSupplier
          : canReceive
              ? l10n.goodsArrived
              : null,
      nextIcon: canSend ? AppIcons.purchase : AppIcons.returnIn,
      onNext: canSend
          ? () => sendClaimToSupplierSheet(context, ref, row.str('claimId'))
          : canReceive
              ? () => receiveWarrantyReturn(context, ref, row.str('purchaseReturnId'))
              : null,
      onTap: () => showWarrantyStockSheet(context, ref, row),
    );
  }
}
