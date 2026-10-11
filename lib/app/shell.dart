import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/models/models.dart';
import '../core/providers.dart';
import '../core/widgets/common.dart';
import '../features/notifications/notifications_screen.dart';
import '../l10n/l10n.dart';
import 'theme.dart';

class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon, {this.resource});
  final String Function(AppLocalizations) label;
  final IconData icon;
  final IconData selectedIcon;
  final String? resource;
}

final _tabs = [
  _Tab((l) => l.navHome, Icons.home_outlined, Icons.home_rounded),
  _Tab((l) => l.navSales, Icons.receipt_long_outlined, Icons.receipt_long_rounded, resource: 'sales'),
  _Tab((l) => l.navItems, Icons.inventory_2_outlined, Icons.inventory_2_rounded, resource: 'items'),
  _Tab((l) => l.navParties, Icons.people_outline_rounded, Icons.people_rounded, resource: 'parties'),
  _Tab((l) => l.navMore, Icons.menu_rounded, Icons.menu_rounded),
];

/// Bottom navigation on phones, navigation rail on tablets/desktop
/// (docs/UI_UX.md §3). Each tab keeps its own navigation stack.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  void _go(int index) {
    HapticFeedback.selectionClick();
    shell.goBranch(index, initialLocation: index == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    final l10n = context.l10n;
    final visible = [
      for (var i = 0; i < _tabs.length; i++)
        if (_tabs[i].resource == null || store == null || store.can(_tabs[i].resource!, 'read')) i,
    ];
    final selected = visible.indexOf(shell.currentIndex).clamp(0, visible.length - 1);
    final showFab = shell.currentIndex != 4 && QuickAction.available(store).isNotEmpty;
    final fab = showFab
        ? FloatingActionButton(
            heroTag: 'quick-create',
            tooltip: l10n.create,
            onPressed: () => showQuickCreate(context, ref),
            child: const Icon(Icons.add_rounded, size: 30),
          )
        : null;

    if (context.isWide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: selected,
              labelType: NavigationRailLabelType.all,
              leading: Padding(padding: const EdgeInsets.symmetric(vertical: Insets.md), child: fab),
              onDestinationSelected: (i) => _go(visible[i]),
              destinations: [
                for (final i in visible)
                  NavigationRailDestination(icon: Icon(_tabs[i].icon), selectedIcon: Icon(_tabs[i].selectedIcon), label: Text(_tabs[i].label(l10n))),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: shell),
          ],
        ),
      );
    }

    return Scaffold(
      body: shell,
      floatingActionButton: fab,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (i) => _go(visible[i]),
        destinations: [
          for (final i in visible)
            NavigationDestination(icon: Icon(_tabs[i].icon), selectedIcon: Icon(_tabs[i].selectedIcon), label: _tabs[i].label(l10n)),
        ],
      ),
    );
  }
}

/// A create shortcut shown in the FAB sheet, Home grid and app-icon menu.
class QuickAction {
  const QuickAction(this.id, this.label, this.icon, this.route, this.resource, this.action);
  final String id;
  final String label;
  final IconData icon;
  final String route;
  final String resource;
  final String action;

  static const all = [
    QuickAction('new_sale', 'New sale', Icons.point_of_sale_rounded, '/pos', 'sales', 'create'),
    QuickAction('scan_sell', 'Scan & sell', Icons.qr_code_scanner_rounded, '/pos?scan=1', 'sales', 'create'),
    QuickAction('payment_in', 'Payment in', Icons.south_west_rounded, '/payments/new?type=IN', 'payment', 'create'),
    QuickAction('payment_out', 'Payment out', Icons.north_east_rounded, '/payments/new?type=OUT', 'payment', 'create'),
    QuickAction('expense', 'Add expense', Icons.receipt_rounded, '/expenses/new', 'expenses', 'create'),
    QuickAction('purchase', 'New purchase', Icons.local_shipping_outlined, '/purchases/new', 'purchase', 'create'),
    QuickAction('item', 'Add item', Icons.add_box_outlined, '/items/new', 'items', 'create'),
    QuickAction('party', 'Add party', Icons.person_add_alt_1_outlined, '/parties/new', 'parties', 'create'),
    QuickAction('price_check', 'Price check', Icons.sell_outlined, '/price-checker', 'items', 'read'),
  ];

  /// The label in the app language.
  String localizedLabel(AppLocalizations l10n) => switch (id) {
        'new_sale' => l10n.qaNewSale,
        'scan_sell' => l10n.qaScanSell,
        'payment_in' => l10n.qaPaymentIn,
        'payment_out' => l10n.qaPaymentOut,
        'expense' => l10n.qaAddExpense,
        'purchase' => l10n.qaNewPurchase,
        'item' => l10n.qaAddItem,
        'party' => l10n.qaAddParty,
        'price_check' => l10n.qaPriceCheck,
        _ => label,
      };

  static List<QuickAction> available(StoreContext? store) {
    if (store == null) return const [];
    return all.where((a) => store.can(a.resource, a.action)).toList();
  }
}

Future<void> showQuickCreate(BuildContext context, WidgetRef ref) {
  final actions = QuickAction.available(ref.read(storeProvider));
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(sheetContext.l10n.create, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Insets.md),
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 3,
              mainAxisSpacing: Insets.sm,
              crossAxisSpacing: Insets.sm,
              childAspectRatio: 1.05,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final action in actions)
                  QuickActionTile(
                    action: action,
                    onTap: () {
                      Navigator.pop(sheetContext);
                      context.push(action.route);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class QuickActionTile extends StatelessWidget {
  const QuickActionTile({super.key, required this.action, required this.onTap});
  final QuickAction action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Insets.sm),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: context.colors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                child: Icon(action.icon, color: context.colors.primary),
              ),
              const SizedBox(height: Insets.sm),
              Text(action.localizedLabel(context.l10n), textAlign: TextAlign.center, maxLines: 2, style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

/// App-bar store name with a switcher.
class StoreSwitcherTitle extends ConsumerWidget {
  const StoreSwitcherTitle({super.key, this.fallback = 'Store Management'});
  final String fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final store = session.activeStore;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => context.push('/stores/switch'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppAvatar(imageUrl: store?.logo, label: store?.name ?? fallback, size: 30, square: true),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                store?.name ?? fallback,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (session.stores.length > 1) const Icon(Icons.expand_more_rounded, size: 20),
          ],
        ),
      ),
    );
  }
}

/// Bell with unread badge; opens notifications.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(unreadCountProvider).value ?? 0;
    return IconButton(
      tooltip: context.l10n.notifications,
      onPressed: () => context.push('/notifications'),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        child: const Icon(Icons.notifications_none_rounded),
      ),
    );
  }
}
