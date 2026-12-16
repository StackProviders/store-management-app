import 'package:store_management_app/core/widgets/app_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/notifications/deep_links.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import '../items/item_sort.dart';
import '../items/stock_filter.dart';
import '../parties/party_screens.dart';
import '../sales/sale_detail_screen.dart';
import '../sms/sms_actions.dart';
import '../sms/sms_providers.dart';
import 'notifications_screen.dart';

/// One notification, in full, with what it is about.
///
/// The list can only show three lines, and a promised payment is exactly the
/// kind of notice someone needs the detail of: who, how much is still owed,
/// by when, and the number to ring. So when the notice points at a sale, this
/// loads that sale and puts the customer, the balance and the promise on the
/// page — with the invoice, the customer's page and a collect button one tap
/// away — instead of dropping the reader into the invoice and leaving them to
/// work out why they are there.
class NotificationDetailScreen extends ConsumerWidget {
  const NotificationDetailScreen({super.key, required this.id, this.initial});

  final String id;

  /// The row tapped in the list, so the page draws before anything loads.
  /// Absent when the screen is opened cold (a deep link).
  final AppNotification? initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(notificationProvider(id));
    final notification = async.value ?? initial;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.notificationTitle)),
      body: notification == null
          ? AsyncValueView<AppNotification?>(
              value: async,
              onRetry: () => ref.invalidate(notificationProvider(id)),
              data: (_) => EmptyState(icon: AppIcons.bellOff, title: l10n.notificationGone),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, Insets.xxl),
              children: [
                _Header(notification: notification),
                const SizedBox(height: Insets.md),
                // What it is about, when that is a sale this store can read.
                _SaleContext(
                  link: notification.link,
                  offerSms: notification.offersDueSms,
                  ask: notification.asksAboutPayment,
                  buySms: notification.offersBuySms,
                ),
                // Or the items a stock alert counted.
                _StockContext(link: notification.link),
                const SizedBox(height: Insets.md),
                _OpenLink(link: notification.link),
              ],
            ),
    );
  }
}

/// The notice itself: what it says, and when it arrived.
class _Header extends StatelessWidget {
  const _Header({required this.notification});
  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    final tone = switch (notification.type) {
      'success' => Tone.success,
      'warning' => Tone.warning,
      'error' => Tone.danger,
      _ => Tone.info,
    };
    final color = toneColor(context, tone);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(
              switch (notification.type) {
                'success' => AppIcons.checkCircle,
                'warning' => AppIcons.warning,
                'error' => AppIcons.error,
                _ => AppIcons.bell,
              },
              color: color,
              size: 42,
            ),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(notification.title, style: context.text.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    timeAgo(notification.createdAt),
                    style: context.text.labelSmall?.copyWith(color: context.palette.subtle),
                  ),
                ],
              ),
            ),
          ]),
          const SizedBox(height: Insets.md),
          Text(notification.message, style: context.text.bodyMedium),
        ],
      ),
    );
  }
}

/// The sale a notice points at: the customer, what is still owed, and what
/// they promised — with the three things someone would do next.
class _SaleContext extends ConsumerWidget {
  const _SaleContext({required this.link, this.offerSms = false, this.ask = false, this.buySms = false});
  final String? link;

  /// A promised payment's day, when the customer's text did not go by
  /// itself: it can be sent from here, by a tap.
  final bool offerSms;

  /// The shop is asked whether the money came: got it, got part, or a new
  /// date (NEXT_TASKS ১০).
  final bool ask;

  /// The text did not go because the month's SMS are used up.
  final bool buySms;

  /// The sale id in a web link like `/sales/<id>`, if that is what this is.
  String? get _saleId {
    final route = appRouteForWebLink(link);
    final match = RegExp(r'^/sales/([a-f\d]{24})$').firstMatch(route ?? '');
    return match?.group(1);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saleId = _saleId;
    if (saleId == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);

    return ref.watch(saleDetailProvider(saleId)).when(
          loading: () => const SkeletonBox(height: 150),
          // A sale that was deleted, or that this member may not read, is not
          // an error worth shouting about: the notice still stands on its own.
          error: (_, _) => const SizedBox.shrink(),
          data: (sale) => SectionCard(
            title: l10n.sale,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KeyValueRow(l10n.invoice, sale.invoiceNumber),
                KeyValueRow(l10n.customer, sale.partyName),
                if (sale.customerPhone != null) KeyValueRow(l10n.phone, sale.customerPhone),
                KeyValueRow(l10n.total, null, valueWidget: MoneyText(sale.total, style: context.text.titleSmall)),
                if (sale.due > 0)
                  KeyValueRow(
                    l10n.due,
                    null,
                    valueWidget: MoneyText(
                      sale.due,
                      style: context.text.titleSmall?.copyWith(color: context.status.danger),
                      weight: FontWeight.w800,
                    ),
                  ),
                if (sale.dueDate != null)
                  KeyValueRow(
                    l10n.salePromisedToPay,
                    null,
                    valueWidget: Text(
                      formatStoreDateTime(sale.dueDate),
                      style: context.text.titleSmall?.copyWith(color: context.status.warning, fontWeight: FontWeight.w700),
                    ),
                  ),
                const SizedBox(height: Insets.md),
                Wrap(
                  spacing: Insets.sm,
                  runSpacing: Insets.sm,
                  children: [
                    if (sale.customerPhone != null)
                      OutlinedButton.icon(
                        onPressed: () => callPhone(sale.customerPhone!),
                        icon: const Icon(AppIcons.call, size: 18),
                        label: Text(l10n.call),
                      ),
                    if (sale.partyId != null)
                      OutlinedButton.icon(
                        onPressed: () => context.push('/parties/${sale.partyId}'),
                        icon: const Icon(AppIcons.person, size: 18),
                        label: Text(l10n.customer),
                      ),
                    if (offerSms && sale.due > 0 && !sale.isCancelled && sale.partyId != null && (ref.watch(storeProvider)?.can('parties', 'update') ?? false))
                      OutlinedButton.icon(
                        onPressed: () => sendSms(
                          context,
                          ref,
                          SmsTarget.dueToday(saleId: sale.id, partyId: sale.partyId!, partyName: sale.partyName),
                        ),
                        icon: const Icon(AppIcons.sms, size: 18),
                        label: Text(l10n.sendDueSms),
                      ),
                    if (buySms)
                      OutlinedButton.icon(
                        onPressed: () => context.push('/billing'),
                        icon: const Icon(AppIcons.sms, size: 18),
                        label: Text(l10n.buySms),
                      ),
                    // Asked whether the money came, the answers below replace this.
                    if (!ask && sale.due > 0 && !sale.isCancelled && sale.partyId != null && (store?.can('payment', 'create') ?? false))
                      FilledButton.icon(
                        onPressed: () => context.push('/payments/new?type=IN&partyId=${sale.partyId}&saleId=${sale.id}'),
                        icon: const Icon(AppIcons.moneyIn, size: 18),
                        label: Text(l10n.collectPayment),
                      ),
                  ],
                ),
                if (ask && sale.due > 0 && !sale.isCancelled) ...[
                  const Divider(height: Insets.xl),
                  Text(l10n.duePaidQuestion, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: Insets.sm),
                  if (sale.partyId != null && (store?.can('payment', 'create') ?? false)) ...[
                    // The bill's whole due, ready to save.
                    FilledButton.icon(
                      onPressed: () => context.push('/payments/new?type=IN&partyId=${sale.partyId}&saleId=${sale.id}'),
                      icon: const Icon(AppIcons.check, size: 18),
                      label: Text(l10n.duePaidFull(formatMoney(sale.due))),
                    ),
                    const SizedBox(height: Insets.sm),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/payments/new?type=IN&partyId=${sale.partyId}&saleId=${sale.id}&part=1'),
                      icon: const Icon(AppIcons.moneyIn, size: 18),
                      label: Text(l10n.duePaidPart),
                    ),
                    const SizedBox(height: Insets.sm),
                  ],
                  if (store?.can('sales', 'update') ?? false)
                    OutlinedButton.icon(
                      onPressed: () => _newDate(context, ref, sale),
                      icon: const Icon(AppIcons.event, size: 18),
                      label: Text(l10n.dueNewDate),
                    ),
                ],
              ],
            ),
          ),
        );
  }
}

/// "A new date": the customer asked for more time. Saved on the memo
/// (`POST /sales/:id/promise`), and the chase starts over for that date.
Future<void> _newDate(BuildContext context, WidgetRef ref, Sale sale) async {
  // Texting them on the new day is offered only where a text can go.
  final canText = (ref.read(storeProvider)?.has(PlanFeature.dueAutoSms) ?? false) &&
      sale.partyId != null &&
      await smsAvailable(ref, kind: 'payment_due_today', phone: sale.customerPhone);
  if (!context.mounted) return;
  final answer = await showAppModal<({DateTime date, bool text})>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _NewDateSheet(customer: sale.partyName, canText: canText),
  );
  if (answer == null || !context.mounted) return;
  final done = await runTask(
    context,
    () => ref.read(apiClientProvider).post('/sales/${sale.id}/promise', body: {
      'dueDate': answer.date.toUtc().toIso8601String(),
      if (canText) 'notifyCustomerOnDue': answer.text,
    }),
    success: context.l10n.dueNewDateSaved,
  );
  if (!done) return;
  ref.invalidate(saleDetailProvider(sale.id));
  ref.notifyChanged(['sales']);
}

class _NewDateSheet extends StatefulWidget {
  const _NewDateSheet({required this.customer, required this.canText});
  final String customer;
  final bool canText;

  @override
  State<_NewDateSheet> createState() => _NewDateSheetState();
}

class _NewDateSheetState extends State<_NewDateSheet> {
  // The next midday in the shop's own timezone: never a moment already gone.
  DateTime _date = nextStoreNoon();
  late bool _text = widget.canText;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final past = !_date.isAfter(DateTime.now());
    return Padding(
      padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(context).bottom + Insets.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.dueNewDateTitle, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: Insets.xs),
          Text(widget.customer, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
          const SizedBox(height: Insets.lg),
          DateTimeField(
            label: l10n.salePromisedToPay,
            value: _date,
            firstDate: DateTime.now(),
            onChanged: (value) => setState(() => _date = value),
          ),
          if (past) ...[
            const SizedBox(height: Insets.sm),
            Text(l10n.dueNewDatePast, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          ],
          if (widget.canText)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: IconTile(AppIcons.sms, size: 36, color: context.colors.primary),
              title: Text(l10n.dueNewDateSms, style: context.text.titleSmall),
              value: _text,
              onChanged: (value) => setState(() => _text = value),
            ),
          const SizedBox(height: Insets.lg),
          GradientButton(
            onPressed: past ? null : () => Navigator.pop(context, (date: _date, text: _text)),
            icon: AppIcons.check,
            label: l10n.save,
          ),
        ],
      ),
    );
  }
}

/// The items a stock alert is about: what each has left, where its alert is
/// set, and a tap through to it.
///
/// The notice itself only counts them ("5 items have reached the reorder
/// level") or strings their names into a sentence, and the shop needs the
/// list. It is read from the on-device catalog, so it is there at once and
/// offline, and it is today's stock rather than the stock when the notice
/// was written: an item restocked since drops off.
class _StockContext extends ConsumerWidget {
  const _StockContext({required this.link});
  final String? link;

  /// Enough to act on; the full list is one tap away.
  static const _rows = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final route = appRouteForWebLink(link);
    final itemId = RegExp(r'^/items/([a-f\d]{24})$').firstMatch(route ?? '')?.group(1);
    final isDigest = route == lowStockRoute;
    if (!isDigest && itemId == null) return const SizedBox.shrink();
    if (!(ref.watch(storeProvider)?.can('items', 'read') ?? false)) return const SizedBox.shrink();

    final catalog = ref.watch(catalogProvider);
    final l10n = context.l10n;
    if (!catalog.loaded) {
      return const Padding(padding: EdgeInsets.only(top: Insets.md), child: SkeletonBox(height: 150));
    }

    final List<Item> short;
    if (isDigest) {
      short = sortItems(
        catalog.items.where((i) => i.status == 'active' && StockFilter.restock.matches(i)),
        ItemSort.stockLow,
      );
    } else {
      final item = catalog.byId(itemId!);
      // One item, still in the catalog: show its stock even if it has been
      // topped up since, because that is what this notice is about.
      short = item == null || !item.tracksStock ? const [] : [item];
    }
    if (short.isEmpty) {
      if (!isDigest) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: Insets.md),
        child: AppCard(
          child: Row(children: [
            IconTile(AppIcons.checkCircle, color: context.status.success, size: 40),
            const SizedBox(width: Insets.md),
            Expanded(child: Text(l10n.stockLooksGood, style: context.text.titleSmall)),
          ]),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: AppCard(
        padding: const EdgeInsets.only(bottom: Insets.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // In line with the rows' own inset, which AppListRow sets.
            Padding(
              padding: const EdgeInsets.fromLTRB(14, Insets.lg, 14, Insets.xs),
              child: Text(
                isDigest ? l10n.stockLowOrOutCount(short.length) : l10n.stock,
                style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.1),
              ),
            ),
            for (var i = 0; i < short.length && i < _rows; i++) ...[
              if (i > 0) Divider(height: 1, indent: 68, color: context.palette.hairline),
              StockAlertRow(item: short[i]),
            ],
          ],
        ),
      ),
    );
  }
}

/// One item running short: its name, what is left in its own unit, and
/// where its alert is set.
class StockAlertRow extends StatelessWidget {
  const StockAlertRow({super.key, required this.item});
  final Item item;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final out = item.isOutOfStock;
    return AppListRow(
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 40),
      title: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: item.minStockAlert > 0 ? Text(l10n.alertAt(stockAmount(item, item.minStockAlert))) : null,
      trailing: StatusChip(
        out ? 'out' : (item.isLowStock ? 'low' : 'active'),
        label: out ? l10n.outOfStock : l10n.leftInStock(stockAmount(item, item.currentStock)),
        dense: true,
      ),
      onTap: () => context.push('/items/${item.id}'),
    );
  }
}

/// Wherever the notice points, for the notices that are not about a sale.
class _OpenLink extends StatelessWidget {
  const _OpenLink({required this.link});
  final String? link;

  @override
  Widget build(BuildContext context) {
    final route = appRouteForWebLink(link);
    if (route == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final label = route.startsWith('/sales/')
        ? l10n.viewSale
        : route == lowStockRoute
            ? l10n.stockFullList
            : l10n.notificationOpen;
    return FilledButton.tonalIcon(
      onPressed: () => context.push(route),
      icon: const Icon(AppIcons.openExternal, size: 18),
      label: Text(label),
    );
  }
}
