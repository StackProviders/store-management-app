import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
import '../account/account_screens.dart';
import '../online_orders/online_order_screens.dart';
import '../store/store_screens.dart';

class _Entry {
  const _Entry(this.label, this.icon, this.color, this.route, {this.resource, this.action = 'read', this.badge});
  final String label;
  final IconData icon;
  final Color color;
  final String route;
  final String? resource;
  final String action;
  final int? badge;
}

/// Everything not on the bottom bar, grouped like the web sidebar, styled as
/// a settings hub: profile card, then colored icon rows per group.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    final session = ref.watch(sessionProvider);
    final pendingOrders = ref.watch(pendingOrdersProvider).value ?? 0;
    final device = ref.watch(deviceProfileProvider);
    final l10n = context.l10n;
    final s = context.status;
    const pink = Color(0xFFDB2777);
    const orange = Color(0xFFEA580C);
    final brand = context.colors.primary;

    final groups = <String, List<_Entry>>{
      l10n.groupTransactions: [
        _Entry(l10n.purchases, AppIcons.purchase, s.info, '/purchases', resource: 'purchase'),
        _Entry(l10n.salesReturns, AppIcons.returns, orange, '/sales-returns', resource: 'sales'),
        _Entry(l10n.purchaseReturns, AppIcons.returnIn, s.violet, '/purchase-returns', resource: 'purchase'),
        _Entry(l10n.paymentsIn, AppIcons.moneyIn, s.success, '/payments?type=IN', resource: 'payment'),
        _Entry(l10n.paymentsOut, AppIcons.moneyOut, s.danger, '/payments?type=OUT', resource: 'payment'),
        _Entry(l10n.expenses, AppIcons.expense, s.warning, '/expenses', resource: 'expenses'),
        _Entry(l10n.loans, AppIcons.bank, AppColors.teal, '/loans', resource: 'expenses'),
      ],
      l10n.groupTools: [
        _Entry(l10n.priceChecker, AppIcons.priceTag, orange, '/price-checker', resource: 'items'),
        _Entry(l10n.warrantyChecker, AppIcons.warranty, s.success, '/warranty', resource: 'sales'),
        _Entry(l10n.warrantyService, AppIcons.shieldStar, s.violet, '/warranty/claims', resource: 'warranty'),
        _Entry(l10n.warrantyStock, AppIcons.purchase, s.warning, '/warranty/stock', resource: 'purchase'),
      ],
      l10n.groupOnlineStore: [
        _Entry(l10n.onlineOrders, AppIcons.orders, pink, '/online-orders', resource: 'onlineOrders', badge: pendingOrders),
      ],
      l10n.groupWorkspace: [
        _Entry(l10n.staff, AppIcons.badge, s.info, '/staff', resource: 'staff'),
        _Entry(l10n.leaves, AppIcons.leave, s.violet, '/leaves', resource: 'staff'),
        _Entry(l10n.reports, AppIcons.chart, AppColors.teal, '/reports', resource: 'report'),
      ],
      l10n.groupStore: [
        _Entry(l10n.storeSettings, AppIcons.store, brand, '/store-settings'),
        _Entry(l10n.members, AppIcons.group, s.info, '/members'),
        _Entry(l10n.categories, AppIcons.category, s.warning, '/categories', resource: 'categories'),
        _Entry(l10n.units, AppIcons.units, AppColors.teal, '/units', resource: 'units'),
        _Entry(l10n.itemSettings, AppIcons.filter, s.violet, '/item-settings', resource: 'items', action: 'update'),
        _Entry(l10n.invoiceSettingsTitle, AppIcons.receipt, s.info, '/invoice-settings'),
        _Entry(l10n.smsSettingsTitle, AppIcons.sms, pink, '/sms-settings', resource: 'parties', action: 'update'),
      ],
      l10n.groupYou: [
        _Entry(l10n.account, AppIcons.person, brand, '/account'),
        _Entry(l10n.notifications, AppIcons.bell, s.danger, '/notifications'),
        _Entry(l10n.notificationSettingsTitle, AppIcons.bellOff, s.warning, '/notification-settings'),
        _Entry(l10n.signedInDevices, AppIcons.devices, s.info, '/devices'),
        _Entry(l10n.appSettings, AppIcons.settings, context.palette.muted, '/settings'),
      ],
    };

    bool allowed(_Entry e) => e.resource == null || (store?.can(e.resource!, e.action) ?? false);
    final visibleGroups = groups.entries.where((g) => g.value.any(allowed)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navMore, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        actions: const [NotificationBell(), SizedBox(width: Insets.lg)],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, tabScrollInset(context)),
        children: [
          if (session.user != null)
            FadeSlideIn(
              child: Pressable(
                onTap: () => context.push('/account'),
                child: HeroCard(
                  padding: const EdgeInsets.all(Insets.lg),
                  radius: Radii.lg + 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          AppAvatar(imageUrl: session.user!.image, label: session.user!.name, size: 56, glass: true),
                          const SizedBox(width: Insets.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  session.user!.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  session.user!.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.8)),
                                ),
                              ],
                            ),
                          ),
                          Icon(AppIcons.chevronRight, color: Colors.white.withValues(alpha: 0.8), size: 18),
                        ],
                      ),
                      const SizedBox(height: Insets.lg),
                      Row(
                        children: [
                          if (store != null) ...[
                            InfoPill(
                              icon: AppIcons.shieldStar,
                              label: roleLabel(store.role),
                              color: Colors.white,
                              background: Colors.white.withValues(alpha: 0.16),
                            ),
                            const SizedBox(width: Insets.sm),
                          ],
                          // The store name takes whatever is left rather than
                          // being squeezed to "Shaki…" by a spacer.
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: InfoPill(
                                icon: AppIcons.store,
                                label: session.activeStore?.name ?? '',
                                color: Colors.white,
                                background: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                          ),
                          const SizedBox(width: Insets.sm),
                          InfoPill(
                            icon: AppIcons.swap,
                            label: l10n.switchStore,
                            color: AppColors.brandDeep,
                            background: Colors.white,
                            onTap: () => context.push('/stores/switch'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          for (var g = 0; g < visibleGroups.length; g++) ...[
            SectionLabel(visibleGroups[g].key, padding: const EdgeInsets.fromLTRB(Insets.xs, Insets.xl, Insets.xs, Insets.sm)),
            FadeSlideIn(
              index: g + 1,
              child: AppCard(
                padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                child: Column(children: [
                  for (final (i, entry) in visibleGroups[g].value.where(allowed).indexed) ...[
                    if (i > 0) Divider(indent: 64, endIndent: Insets.lg, color: context.palette.hairline),
                    _MoreRow(entry: entry),
                  ],
                ]),
              ),
            ),
          ],
          const SizedBox(height: Insets.xl),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Insets.xs),
            child: ListTile(
              leading: IconTile(AppIcons.logout, color: s.danger, size: 36),
              title: Text(l10n.signOut, style: context.text.titleSmall?.copyWith(color: s.danger, fontWeight: FontWeight.w700)),
              onTap: () async {
                final ok = await confirmAction(context, title: l10n.signOutThisDevice, confirmLabel: l10n.signOut, destructive: true);
                if (ok) await signOutEverywhere(ref);
              },
            ),
          ),
          const SizedBox(height: Insets.lg),
          Center(
            child: Text(
              '${l10n.appTitle} · ${l10n.appVersionShort(device.appVersion)}',
              style: context.text.labelSmall?.copyWith(color: context.palette.subtle),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({required this.entry});
  final _Entry entry;

  @override
  Widget build(BuildContext context) {
    final badge = entry.badge ?? 0;
    return ListTile(
      leading: IconTile(entry.icon, color: entry.color, size: 36),
      title: Text(entry.label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: context.status.danger, borderRadius: BorderRadius.circular(999)),
              child: Text('$badge', style: context.text.labelSmall?.copyWith(color: Colors.white)),
            ),
          const SizedBox(width: Insets.xs),
          Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
        ],
      ),
      onTap: () => context.push(entry.route),
    );
  }
}
