import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/common.dart';
import '../../l10n/l10n.dart';
import '../parties/party_screens.dart';
import '../sales/sale_detail_screen.dart';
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
                _SaleContext(link: notification.link),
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
  const _SaleContext({required this.link});
  final String? link;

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
                    if (sale.due > 0 && sale.partyId != null && (ref.watch(storeProvider)?.can('payment', 'create') ?? false))
                      FilledButton.icon(
                        onPressed: () => context.push('/payments/new?type=IN&partyId=${sale.partyId}&saleId=${sale.id}'),
                        icon: const Icon(AppIcons.moneyIn, size: 18),
                        label: Text(l10n.collectPayment),
                      ),
                  ],
                ),
              ],
            ),
          ),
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
    return FilledButton.tonalIcon(
      onPressed: () => context.push(route),
      icon: const Icon(AppIcons.openExternal, size: 18),
      label: Text(route.startsWith('/sales/') ? context.l10n.viewSale : context.l10n.notificationOpen),
    );
  }
}
