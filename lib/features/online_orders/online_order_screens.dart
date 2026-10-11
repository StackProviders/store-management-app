import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart';
import '../../l10n/l10n.dart';
import '../parties/party_screens.dart' show callPhone, openWhatsApp;

const orderStatuses = ['pending', 'confirmed', 'processing', 'shipped', 'delivered', 'cancelled'];

final pendingOrdersProvider = FutureProvider.autoDispose<int>((ref) async {
  final store = ref.watch(storeProvider);
  ref.watch(changesProvider.select((c) => c['onlineOrders'] ?? 0));
  if (store == null || !store.can('onlineOrders', 'read')) return 0;
  final json = await ref.read(apiClientProvider).getJson('/online-orders/count', query: {'status': 'pending'});
  return json.integer('count');
});

class OnlineOrdersScreen extends ConsumerStatefulWidget {
  const OnlineOrdersScreen({super.key});

  @override
  ConsumerState<OnlineOrdersScreen> createState() => _OnlineOrdersScreenState();
}

class _OnlineOrdersScreenState extends ConsumerState<OnlineOrdersScreen> {
  String? _status = 'pending';
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final api = ref.read(apiClientProvider);
    final reload = Object.hash(_status, _search, ref.changes(['onlineOrders']));
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.onlineOrders)),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: 6),
            children: [
              for (final status in <String?>[null, ...orderStatuses])
                Padding(
                  padding: const EdgeInsets.only(right: Insets.sm),
                  child: ChoiceChip(
                    label: Text(status == null ? context.l10n.all : statusLabel(status)),
                    selected: _status == status,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _status = status),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
          child: SearchField(hint: context.l10n.orderSearchHint, onChanged: (v) => setState(() => _search = v)),
        ),
        Expanded(
          child: PagedListView<OnlineOrder>(
            reloadKey: reload,
            fetch: (offset, limit) => api.getPage('/online-orders', OnlineOrder.fromJson, query: {'status': _status, 'search': _search, 'offset': offset, 'limit': limit}),
            empty: EmptyState(icon: Icons.shopping_bag_outlined, title: context.l10n.noOrdersHere, message: context.l10n.ordersEmptyHelp),
            itemBuilder: (context, o, _) => ListTile(
              leading: const CircleAvatar(child: Icon(Icons.shopping_bag_outlined)),
              title: Text('${o.orderNumber} · ${o.customerName}', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text([context.l10n.itemCount(o.items.length), timeAgo(o.createdAt), ?o.city].join(' · ')),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [MoneyText(o.total, style: context.text.bodyLarge), StatusChip(o.status, dense: true)],
              ),
              onTap: () => context.push('/online-orders/${o.id}'),
            ),
          ),
        ),
      ]),
    );
  }
}

final _orderProvider = FutureProvider.autoDispose.family<OnlineOrder, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => c['onlineOrders'] ?? 0));
  return OnlineOrder.fromJson(await ref.read(apiClientProvider).getJson('/online-orders/$id'));
});

class OnlineOrderDetailScreen extends ConsumerWidget {
  const OnlineOrderDetailScreen({super.key, required this.id});
  final String id;

  Future<void> _update(BuildContext context, WidgetRef ref, Map<String, String> body) async {
    if (await runTask(context, () => ref.read(apiClientProvider).patch('/online-orders/$id/status', body: body), success: context.l10n.orderUpdated)) {
      ref.notifyChanged(['onlineOrders']);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(_orderProvider(id));
    final store = ref.watch(storeProvider);
    final canUpdate = store?.can('onlineOrders', 'update') ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(order.value?.orderNumber ?? context.l10n.order),
        actions: [
          if (order.hasValue && (store?.can('onlineOrders', 'delete') ?? false))
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                final ok = await confirmAction(context, title: context.l10n.deleteOrderTitle, confirmLabel: context.l10n.delete, destructive: true);
                if (!ok || !context.mounted) return;
                if (await runTask(context, () => ref.read(apiClientProvider).delete('/online-orders/$id'), success: context.l10n.orderDeleted)) {
                  ref.notifyChanged(['onlineOrders']);
                  if (context.mounted) context.pop();
                }
              },
            ),
        ],
      ),
      body: AsyncValueView<OnlineOrder>(
        value: order,
        onRetry: () => ref.invalidate(_orderProvider(id)),
        data: (o) => ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
          children: [
            SectionCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(o.customerName, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                  StatusChip(o.status),
                ]),
                Text(formatDateTime(o.createdAt), style: context.text.bodySmall),
                const SizedBox(height: Insets.md),
                Text(o.address),
                if (o.city != null) Text(o.city!),
                if (o.note != null) ...[const SizedBox(height: Insets.sm), Text(context.l10n.noteLine(o.note!), style: context.text.bodySmall)],
                const SizedBox(height: Insets.md),
                Wrap(spacing: Insets.sm, children: [
                  ActionChip(avatar: const Icon(Icons.call_outlined, size: 18), label: Text(o.customerPhone), onPressed: () => callPhone(o.customerPhone)),
                  ActionChip(avatar: const Icon(Icons.chat_outlined, size: 18), label: Text(context.l10n.whatsapp), onPressed: () => openWhatsApp(o.customerPhone, text: context.l10n.orderWhatsapp(o.customerName, o.orderNumber))),
                  ActionChip(
                    avatar: const Icon(Icons.map_outlined, size: 18),
                    label: Text(context.l10n.map),
                    onPressed: () => launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('${o.address} ${o.city ?? ''}')}'), mode: LaunchMode.externalApplication),
                  ),
                ]),
              ]),
            ),
            const SizedBox(height: Insets.md),
            SectionCard(
              title: context.l10n.navItems,
              child: Column(children: [
                for (final line in o.items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AppAvatar(imageUrl: line.image, label: line.name, size: 40, square: true),
                    title: Text(line.name),
                    subtitle: Text('${line.quantity} × ${formatMoney(line.price)}'),
                    trailing: MoneyText(line.total, style: context.text.bodyLarge),
                  ),
                const Divider(),
                KeyValueRow(context.l10n.subtotal, formatMoney(o.subtotal)),
                KeyValueRow(context.l10n.delivery, formatMoney(o.deliveryFee)),
                KeyValueRow(context.l10n.total, formatMoney(o.total), emphasize: true),
                KeyValueRow(context.l10n.payment, null, valueWidget: StatusChip(o.paymentStatus)),
              ]),
            ),
            if (canUpdate) ...[
              SectionLabel(context.l10n.updateStatus, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
              Wrap(spacing: Insets.sm, runSpacing: Insets.sm, children: [
                for (final status in orderStatuses)
                  ChoiceChip(
                    label: Text(statusLabel(status)),
                    selected: o.status == status,
                    showCheckmark: false,
                    onSelected: o.status == status ? null : (_) => _update(context, ref, {'status': status}),
                  ),
              ]),
              const SizedBox(height: Insets.md),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.l10n.markedAsPaid),
                value: o.paymentStatus == 'paid',
                onChanged: (v) => _update(context, ref, {'paymentStatus': v ? 'paid' : 'unpaid'}),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
