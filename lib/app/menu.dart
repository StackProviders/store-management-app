import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/models.dart';
import '../core/providers.dart';
import '../features/online_orders/online_order_screens.dart';
import '../l10n/l10n.dart';
import 'theme.dart';

/// One page in the app menu: a row on the phone's More screen, a line in the
/// desktop sidebar.
class MenuEntry {
  const MenuEntry(this.label, this.icon, this.color, this.route, {this.resource, this.action = 'read', this.badge = 0});
  final String label;
  final IconData icon;
  final Color color;
  final String route;

  /// Hidden unless the role may [action] it; null shows it to everyone.
  final String? resource;
  final String action;
  final int badge;

  bool allowedFor(StoreContext? store) => resource == null || (store?.can(resource!, action) ?? false);
}

class MenuGroup {
  const MenuGroup(this.label, this.entries);
  final String label;
  final List<MenuEntry> entries;
}

const _pink = Color(0xFFDB2777);
const _orange = Color(0xFFEA580C);

/// Everything off the main tabs, grouped like the web sidebar and filtered
/// by what the role may open. Groups with nothing left in them are dropped.
///
/// [withParties]: the phone has no Parties tab (its center button is Sell),
/// so Parties leads the list there; the desktop sidebar shows it up top.
List<MenuGroup> appMenu(BuildContext context, WidgetRef ref, {required bool withParties}) {
  final store = ref.watch(storeProvider);
  final pendingOrders = ref.watch(pendingOrdersProvider).value ?? 0;
  final l10n = context.l10n;
  final s = context.status;
  final brand = context.colors.primary;

  final groups = [
    MenuGroup(l10n.groupTransactions, [
      if (withParties) MenuEntry(l10n.navParties, AppIcons.partiesTab, _pink, '/parties', resource: 'parties'),
      MenuEntry(l10n.purchases, AppIcons.purchase, s.info, '/purchases', resource: 'purchase'),
      MenuEntry(l10n.salesReturns, AppIcons.returns, _orange, '/sales-returns', resource: 'sales'),
      MenuEntry(l10n.purchaseReturns, AppIcons.returnIn, s.violet, '/purchase-returns', resource: 'purchase'),
      MenuEntry(l10n.paymentsIn, AppIcons.moneyIn, s.success, '/payments?type=IN', resource: 'payment'),
      MenuEntry(l10n.paymentsOut, AppIcons.moneyOut, s.danger, '/payments?type=OUT', resource: 'payment'),
      MenuEntry(l10n.expenses, AppIcons.expense, s.warning, '/expenses', resource: 'expenses'),
      MenuEntry(l10n.loans, AppIcons.bank, AppColors.teal, '/loans', resource: 'expenses'),
    ]),
    MenuGroup(l10n.groupTools, [
      MenuEntry(l10n.priceChecker, AppIcons.priceTag, _orange, '/price-checker', resource: 'items'),
      MenuEntry(l10n.warrantyChecker, AppIcons.warranty, s.success, '/warranty', resource: 'sales'),
      MenuEntry(l10n.warrantyService, AppIcons.shieldStar, s.violet, '/warranty/claims', resource: 'warranty'),
      MenuEntry(l10n.warrantyStock, AppIcons.purchase, s.warning, '/warranty/stock', resource: 'purchase'),
    ]),
    MenuGroup(l10n.groupOnlineStore, [
      MenuEntry(l10n.onlineOrders, AppIcons.orders, _pink, '/online-orders', resource: 'onlineOrders', badge: pendingOrders),
    ]),
    MenuGroup(l10n.groupWorkspace, [
      MenuEntry(l10n.staff, AppIcons.badge, s.info, '/staff', resource: 'staff'),
      MenuEntry(l10n.leaves, AppIcons.leave, s.violet, '/leaves', resource: 'staff'),
      MenuEntry(l10n.reports, AppIcons.chart, AppColors.teal, '/reports', resource: 'report'),
    ]),
    MenuGroup(l10n.groupStore, [
      MenuEntry(l10n.storeSettings, AppIcons.store, brand, '/store-settings'),
      MenuEntry(l10n.members, AppIcons.group, s.info, '/members'),
      MenuEntry(l10n.categories, AppIcons.category, s.warning, '/categories', resource: 'categories'),
      MenuEntry(l10n.units, AppIcons.units, AppColors.teal, '/units', resource: 'units'),
      MenuEntry(l10n.itemSettings, AppIcons.filter, s.violet, '/item-settings', resource: 'items', action: 'update'),
      MenuEntry(l10n.invoiceSettingsTitle, AppIcons.receipt, s.info, '/invoice-settings'),
      MenuEntry(l10n.smsSettingsTitle, AppIcons.sms, _pink, '/sms-settings', resource: 'parties', action: 'update'),
    ]),
    MenuGroup(l10n.groupYou, [
      MenuEntry(l10n.account, AppIcons.person, brand, '/account'),
      MenuEntry(l10n.notifications, AppIcons.bell, s.danger, '/notifications'),
      MenuEntry(l10n.notificationSettingsTitle, AppIcons.bellOff, s.warning, '/notification-settings'),
      MenuEntry(l10n.signedInDevices, AppIcons.devices, s.info, '/devices'),
      MenuEntry(l10n.appSettings, AppIcons.settings, context.palette.muted, '/settings'),
    ]),
  ];

  return [
    for (final group in groups)
      if (group.entries.where((e) => e.allowedFor(store)).toList() case final visible when visible.isNotEmpty) MenuGroup(group.label, visible),
  ];
}
