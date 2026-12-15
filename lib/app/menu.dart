import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/models.dart';
import '../core/providers.dart';
import '../features/billing/billing_screen.dart';
import '../features/home/getting_started.dart' show simpleMenuRoutes, simpleModeProvider;
import '../features/online_orders/online_order_screens.dart';
import '../l10n/l10n.dart';
import 'theme.dart';

/// One page in the app menu: a tile or a settings row on the phone's More
/// screen, a line in the desktop sidebar.
class MenuEntry {
  const MenuEntry(
    this.label,
    this.icon,
    this.color,
    this.route, {
    this.resource,
    this.action = 'read',
    this.badge = 0,
    this.hint,
    this.covers = const [],
    this.module,
  });
  final String label;
  final IconData icon;
  final Color color;
  final String route;

  /// Hidden unless the role may [action] it; null shows it to everyone.
  final String? resource;
  final String action;
  final int badge;

  /// What a settings hub holds ("Profile, members, invoice, SMS"), under its
  /// name on More.
  final String? hint;

  /// Pages opened from this one that count as being on it, for the desktop
  /// sidebar's highlight (Members → Store settings).
  final List<String> covers;

  /// Shown only while this module is on (API_CONTRACT 3.3): a page the shop
  /// doesn't use stays out of the menu until it is switched on in More
  /// features.
  final String? module;

  bool allowedFor(StoreContext? store) =>
      (resource == null || (store?.can(resource!, action) ?? false)) && (module == null || (store?.isOn(module!) ?? true));
}

class MenuGroup {
  const MenuGroup(this.label, this.entries, {this.settings = false});
  final String label;
  final List<MenuEntry> entries;

  /// Drawn as rows with a line of what each holds, not as tiles.
  final bool settings;
}

const _pink = Color(0xFFDB2777);
const _orange = Color(0xFFEA580C);

/// Everything off the main tabs, filtered by what the role may open; groups
/// with nothing left in them are dropped (docs/UI_UX.md §3).
///
/// Two groups of pages (Business; Tools and team), then Settings: three hubs,
/// each holding the pages it names, so a setting is never more than two taps
/// from More and never in two places. Parties isn't here: it is a tab on
/// phones and tablets, and the desktop sidebar lists it up top.
List<MenuGroup> appMenu(BuildContext context, WidgetRef ref) {
  final store = ref.watch(storeProvider);
  // Simple mode keeps buying, money, expenses and reports (plan step 6, ড৪).
  final simple = ref.watch(simpleModeProvider);
  // Warranty's three pages exist only while the store gives warranties.
  final warranty = ref.watch(warrantyProvider);
  final pendingOrders = ref.watch(pendingOrdersProvider).value ?? 0;
  final l10n = context.l10n;
  final s = context.status;
  final brand = context.colors.primary;

  final groups = [
    MenuGroup(l10n.groupBusiness, [
      MenuEntry(l10n.purchases, AppIcons.purchase, s.info, '/purchases', resource: 'purchase'),
      // Money in and out are the two tabs of one page.
      MenuEntry(l10n.payments, AppIcons.payments, s.success, '/payments', resource: 'payment'),
      // Who pays an installment today, and who is late (NEXT_TASKS ১৮).
      MenuEntry(l10n.installments, AppIcons.calendar, s.violet, '/installments', resource: 'sales', module: 'emi'),
      MenuEntry(l10n.expenses, AppIcons.expense, s.warning, '/expenses', resource: 'expenses'),
      // Everyone who sells counts their own drawer (plan step 4গ).
      MenuEntry(l10n.cashClose, AppIcons.coins, s.success, '/cash-close', resource: 'sales', action: 'create'),
      // Loans are the owner's and manager's: writing expenses alone does not
      // open them (plan answer ঘ৫).
      MenuEntry(l10n.loans, AppIcons.bank, AppColors.teal, '/loans', resource: 'expenses', action: 'update', module: 'shopLoan'),
      // Goods between the shops of a group (plan step 5খ, ঝ২): anyone who
      // handles stock, to count in what arrives.
      if (store?.inGroup ?? false) MenuEntry(l10n.transfers, AppIcons.transport, s.info, '/transfers', resource: 'items'),
      MenuEntry(l10n.salesReturns, AppIcons.returns, _orange, '/sales-returns', resource: 'sales'),
      MenuEntry(l10n.purchaseReturns, AppIcons.returnIn, s.violet, '/purchase-returns', resource: 'purchase'),
      MenuEntry(l10n.onlineOrders, AppIcons.orders, _pink, '/online-orders', resource: 'onlineOrders', badge: pendingOrders, module: 'onlineStore'),
      MenuEntry(l10n.reports, AppIcons.chart, AppColors.teal, '/reports', resource: 'report'),
      // A paddy shop's own pages (docs/SHOP_TYPES.md); no other shop has them.
      if (store?.isPaddy ?? false) ...[
        MenuEntry(l10n.paddyTrucks, AppIcons.transport, s.info, '/paddy/trucks', resource: 'sales'),
        MenuEntry(l10n.dailyPriceTitle, AppIcons.priceTag, _orange, '/items/daily-price', resource: 'items', action: 'update', module: 'dailyPrice'),
        MenuEntry(l10n.paddyDayBook, AppIcons.grains, AppColors.teal, '/paddy/report', resource: 'report'),
      ],
    ]),
    MenuGroup(l10n.groupToolsTeam, [
      MenuEntry(l10n.priceChecker, AppIcons.priceTag, _orange, '/price-checker', resource: 'items'),
      if (warranty) ...[
        MenuEntry(l10n.warrantyChecker, AppIcons.warranty, s.success, '/warranty', resource: 'sales'),
        MenuEntry(l10n.warrantyService, AppIcons.shieldStar, s.violet, '/warranty/claims', resource: 'warranty'),
        MenuEntry(l10n.warrantyStock, AppIcons.purchase, s.warning, '/warranty/stock', resource: 'purchase'),
      ],
      MenuEntry(l10n.staff, AppIcons.badge, s.info, '/staff', resource: 'staff', module: 'salary'),
      MenuEntry(l10n.leaves, AppIcons.leave, s.violet, '/leaves', resource: 'staff', module: 'salary'),
    ]),
    MenuGroup(l10n.groupSettings, settings: true, [
      MenuEntry(l10n.whatYouCanDo, AppIcons.idea, s.warning, '/what-you-can-do', hint: l10n.whatYouCanDoHint),
      MenuEntry(
        l10n.storeSettings,
        AppIcons.store,
        brand,
        '/store-settings',
        hint: l10n.storeSettingsHint,
        covers: const ['/members', '/roles', '/branches', '/categories', '/units', '/item-settings', '/invoice-settings', '/sms-settings', '/api-keys'],
      ),
      // The kind of shop and its switches (plan step 1). Everyone sees what
      // is on; only the owner switches.
      MenuEntry(l10n.moreFeatures, AppIcons.toggle, s.success, '/more-features', hint: l10n.moreFeaturesHint),
      if (store?.billingAvailable ?? false)
        MenuEntry(
          l10n.planAndBilling,
          AppIcons.sparkle,
          s.success,
          '/billing',
          resource: 'organization',
          action: 'update',
          hint: planHint(l10n, store!.billing),
        ),
      MenuEntry(
        l10n.appSettings,
        AppIcons.settings,
        s.info,
        '/settings',
        hint: l10n.appSettingsHint,
        covers: const ['/notification-settings', '/admin'],
      ),
      MenuEntry(l10n.account, AppIcons.person, s.violet, '/account', hint: l10n.accountHint, covers: const ['/devices']),
      // To the developer as a GitHub issue (plan round থ); everyone may send.
      MenuEntry(l10n.feedback, AppIcons.feedback, _orange, '/feedback', hint: l10n.feedbackHint),
    ]),
  ];

  return [
    for (final group in groups)
      if (group.entries.where((e) => e.allowedFor(store) && (!simple || group.settings || simpleMenuRoutes.contains(e.route))).toList() case final visible when visible.isNotEmpty)
        MenuGroup(group.label, visible, settings: group.settings),
  ];
}
