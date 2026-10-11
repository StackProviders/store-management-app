import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../l10n/l10n.dart';
import '../online_orders/online_order_screens.dart';

class _Entry {
  const _Entry(this.label, this.icon, this.route, {this.resource, this.action = 'read', this.badge});
  final String label;
  final IconData icon;
  final String route;
  final String? resource;
  final String action;
  final int? badge;
}

/// Everything not on the bottom bar, grouped like the web sidebar.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    final session = ref.watch(sessionProvider);
    final pendingOrders = ref.watch(pendingOrdersProvider).value ?? 0;
    final l10n = context.l10n;

    final groups = <String, List<_Entry>>{
      l10n.groupTransactions: [
        _Entry(l10n.purchases, Icons.local_shipping_outlined, '/purchases', resource: 'purchase'),
        _Entry(l10n.salesReturns, Icons.assignment_return_outlined, '/sales-returns', resource: 'sales'),
        _Entry(l10n.purchaseReturns, Icons.assignment_returned_outlined, '/purchase-returns', resource: 'purchase'),
        _Entry(l10n.paymentsIn, Icons.south_west_rounded, '/payments?type=IN', resource: 'payment'),
        _Entry(l10n.paymentsOut, Icons.north_east_rounded, '/payments?type=OUT', resource: 'payment'),
        _Entry(l10n.expenses, Icons.receipt_outlined, '/expenses', resource: 'expenses'),
        _Entry(l10n.loans, Icons.account_balance_outlined, '/loans', resource: 'expenses'),
      ],
      l10n.groupTools: [
        _Entry(l10n.priceChecker, Icons.sell_outlined, '/price-checker', resource: 'items'),
        _Entry(l10n.warrantyChecker, Icons.verified_user_outlined, '/warranty', resource: 'sales'),
      ],
      l10n.groupOnlineStore: [
        _Entry(l10n.onlineOrders, Icons.shopping_bag_outlined, '/online-orders', resource: 'onlineOrders', badge: pendingOrders),
      ],
      l10n.groupWorkspace: [
        _Entry(l10n.staff, Icons.badge_outlined, '/staff', resource: 'staff'),
        _Entry(l10n.leaves, Icons.event_busy_outlined, '/leaves', resource: 'staff'),
        _Entry(l10n.reports, Icons.insert_chart_outlined_rounded, '/reports', resource: 'report'),
      ],
      l10n.groupStore: [
        _Entry(l10n.storeSettings, Icons.storefront_outlined, '/store-settings'),
        _Entry(l10n.members, Icons.group_outlined, '/members'),
        _Entry(l10n.categories, Icons.category_outlined, '/categories', resource: 'categories'),
        _Entry(l10n.units, Icons.straighten_rounded, '/units', resource: 'units'),
        _Entry(l10n.itemSettings, Icons.tune_rounded, '/item-settings', resource: 'items', action: 'update'),
      ],
      l10n.groupYou: [
        _Entry(l10n.account, Icons.person_outline_rounded, '/account'),
        _Entry(l10n.notifications, Icons.notifications_none_rounded, '/notifications'),
        _Entry(l10n.signedInDevices, Icons.devices_other_outlined, '/devices'),
        _Entry(l10n.appSettings, Icons.settings_outlined, '/settings'),
      ],
    };

    bool allowed(_Entry e) => e.resource == null || (store?.can(e.resource!, e.action) ?? false);

    return Scaffold(
      appBar: AppBar(title: const StoreSwitcherTitle(), actions: const [NotificationBell()]),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Insets.xxl),
        children: [
          if (session.user != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
              child: Card(
                child: ListTile(
                  leading: AppAvatar(imageUrl: session.user!.image, label: session.user!.name, size: 44),
                  title: Text(session.user!.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${humanize(store?.role ?? '')} · ${session.activeStore?.name ?? ''}'),
                  trailing: TextButton(onPressed: () => context.push('/stores/switch'), child: Text(l10n.switchStore)),
                  onTap: () => context.push('/account'),
                ),
              ),
            ),
          for (final group in groups.entries)
            if (group.value.any(allowed)) ...[
              SectionLabel(group.key),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
                child: Card(
                  child: Column(children: [
                    for (final entry in group.value.where(allowed))
                      ListTile(
                        leading: Icon(entry.icon),
                        title: Text(entry.label),
                        trailing: (entry.badge ?? 0) > 0
                            ? Badge(label: Text('${entry.badge}'))
                            : const Icon(Icons.chevron_right_rounded),
                        onTap: () => context.push(entry.route),
                      ),
                  ]),
                ),
              ),
            ],
        ],
      ),
    );
  }
}
