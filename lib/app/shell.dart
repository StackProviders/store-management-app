import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/models/models.dart';
import '../core/providers.dart';
import '../core/utils/money.dart';
import '../core/widgets/common.dart';
import '../core/widgets/feedback.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/update/update_banner.dart';
import '../l10n/l10n.dart';
import 'theme.dart';

class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon, {this.resource});
  final String Function(AppLocalizations) label;
  final IconData icon;
  final IconData selectedIcon;
  final String? resource;
}

/// The shell's branches, in router order.
final _tabs = [
  _Tab((l) => l.navHome, AppIcons.homeTab, AppIcons.homeTabActive),
  _Tab((l) => l.navSales, AppIcons.salesTab, AppIcons.salesTabActive, resource: 'sales'),
  _Tab((l) => l.navParties, AppIcons.partiesTab, AppIcons.partiesTabActive, resource: 'parties'),
  _Tab((l) => l.navItems, AppIcons.itemsTab, AppIcons.itemsTabActive, resource: 'items'),
  _Tab((l) => l.navMore, AppIcons.moreTab, AppIcons.moreTabActive),
];

const _homeBranch = 0;
const _salesBranch = 1;
const _partiesBranch = 2;
const _itemsBranch = 3;

/// The "+" button's height, folded or not.
const _fabSize = 52.0;

/// Room a tab screen's content must leave at the bottom so its last row
/// clears the floating tab bar, including the gesture inset under it.
double floatingNavHeight(BuildContext context) => context.scaled(68) + 12;

/// Bottom padding for a scroll view inside a tab: past the tab bar, the
/// system gesture area below it and the "+" button above it, so the last
/// row (its amount on the right) can always be scrolled clear of both.
double tabScrollInset(BuildContext context) =>
    floatingNavHeight(context) + MediaQuery.paddingOf(context).bottom + _fabSize + Insets.lg + Insets.sm;

/// Scrolls every vertical list under [context] back to its start, and says
/// whether any had somewhere to go.
///
/// For the tab bar's "tap the tab you are on": the lists inside a tab own
/// their controllers (paged lists, the home dashboard), so the shell finds
/// them rather than asking each screen to expose one. Sideways scrollers
/// (filter chips, the low-stock rail) are left where they are.
bool scrollToTop(BuildContext? context, {Duration duration = Motion.slow}) {
  if (context == null) return false;
  var moved = false;
  void visit(Element element) {
    if (element is StatefulElement) {
      final state = element.state;
      if (state is ScrollableState) {
        final position = state.position;
        if (position.axis == Axis.vertical && position.hasPixels && position.pixels > position.minScrollExtent) {
          moved = true;
          unawaited(position.animateTo(position.minScrollExtent, duration: duration, curve: Motion.emphasized));
        }
      }
    }
    element.visitChildren(visit);
  }

  context.visitChildElements(visit);
  return moved;
}

/// Which list the Parties tab has in front, so its "+" adds that kind of
/// party. The tab writes it when it switches; the shell reads it.
class PartiesTabType extends Notifier<String> {
  @override
  String build() => 'customer';

  void set(String type) => state = type;
}

final partiesTabTypeProvider = NotifierProvider<PartiesTabType, String>(PartiesTabType.new);

/// What the "+" does on the tab in front.
typedef _FabAction = ({String label, VoidCallback onPressed});

/// Phones: a floating, translucent tab bar (Home · Sales · Parties · Items ·
/// More) with a "+" at the bottom right for the thing each tab adds.
/// Tablets: a navigation rail and the same "+". Desktop: no navigation of its
/// own, because `AppFrame`'s sidebar frames every page (docs/UI_UX.md §3).
/// Each tab keeps its own navigation stack.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  /// The "+" shows its label until the list under it is scrolled down, and
  /// again once it is scrolled back up or another tab comes to the front.
  final _fabOpen = ValueNotifier(true);

  StatefulNavigationShell get shell => widget.shell;

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shell.currentIndex != shell.currentIndex) _fabOpen.value = true;
  }

  @override
  void dispose() {
    _fabOpen.dispose();
    super.dispose();
  }

  /// Switch to a tab; on the tab already shown, go back to its start
  /// (docs/UI_UX.md §3): pop anything stacked on it, or, at its root, scroll
  /// its list back to the top.
  void _go(int index) {
    HapticFeedback.selectionClick();
    if (index != shell.currentIndex) {
      shell.goBranch(index);
      return;
    }
    final navigator = shell.route.branches[index].navigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      shell.goBranch(index, initialLocation: true);
    } else {
      scrollToTop(navigator?.context);
    }
  }

  /// Down a list folds the "+" to its icon, so it covers less of the rows;
  /// back up opens it again. Sideways scrollers don't count.
  bool _onScroll(UserScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    switch (notification.direction) {
      case ScrollDirection.reverse:
        _fabOpen.value = false;
      case ScrollDirection.forward:
        _fabOpen.value = true;
      case ScrollDirection.idle:
        break;
    }
    return false;
  }

  /// The one thing people add on the tab in front (docs/UI_UX.md §3): a sale
  /// on Home and Sales, a customer or supplier on Parties (whichever list is
  /// showing), an item on Items. Where the role may not add that, it gets the
  /// create sheet with whatever it may add; on More, nothing.
  _FabAction? _fabAction(StoreContext? store) {
    final l10n = context.l10n;
    bool can(String resource) => store?.can(resource, 'create') ?? false;
    void open(String route) => context.push(route);
    final own = switch (shell.currentIndex) {
      _homeBranch || _salesBranch when can('sales') => (label: l10n.qaNewSale, onPressed: () => open('/pos')),
      _partiesBranch when can('parties') => switch (ref.watch(partiesTabTypeProvider)) {
          'supplier' => (label: l10n.addSupplier, onPressed: () => open('/parties/new?type=supplier')),
          _ => (label: l10n.addCustomer, onPressed: () => open('/parties/new?type=customer')),
        },
      _itemsBranch when can('items') => (label: l10n.qaAddItem, onPressed: () => open('/items/new')),
      _ => null,
    };
    if (own != null) return own;
    final onMore = shell.currentIndex == _tabs.length - 1;
    if (onMore || QuickAction.available(store).isEmpty) return null;
    return (label: l10n.create, onPressed: () => showQuickCreate(context, ref));
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    final l10n = context.l10n;
    final visible = [
      for (var i = 0; i < _tabs.length; i++)
        if (_tabs[i].resource == null || store == null || store.can(_tabs[i].resource!, 'read')) i,
    ];
    final selected = visible.indexOf(shell.currentIndex).clamp(0, visible.length - 1);

    if (context.isExpanded) {
      return Scaffold(body: UpdateBanner(child: Column(children: [const AdminAccessBar(), Expanded(child: shell)])));
    }

    final action = _fabAction(store);
    final fab = AnimatedSwitcher(
      duration: Motion.base,
      transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
      child: action == null
          ? const SizedBox.shrink()
          : ContextFab(
              key: const ValueKey('fab'),
              label: action.label,
              open: _fabOpen,
              onPressed: action.onPressed,
              onLongPress: () => showQuickCreate(context, ref),
            ),
    );
    // The admin bar takes the top of the screen rather than floating over a
    // tab: in someone else's store it should be the first thing read, and it
    // pushes the screens down instead of covering their headers. A normal
    // update's banner goes above it, on the tabs only: screens opened from a
    // tab go on the root navigator, over all of this.
    final body = NotificationListener<UserScrollNotification>(
      onNotification: _onScroll,
      child: UpdateBanner(child: Column(children: [const AdminAccessBar(), Expanded(child: shell)])),
    );

    if (context.isWide) {
      return Scaffold(
        floatingActionButton: fab,
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: selected,
              labelType: NavigationRailLabelType.all,
              groupAlignment: -0.85,
              onDestinationSelected: (i) => _go(visible[i]),
              destinations: [
                for (final i in visible)
                  NavigationRailDestination(icon: Icon(_tabs[i].icon), selectedIcon: Icon(_tabs[i].selectedIcon), label: Text(_tabs[i].label(l10n))),
              ],
            ),
            VerticalDivider(width: 1, color: context.palette.hairline),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      // Content scrolls under the translucent bar.
      extendBody: true,
      body: body,
      floatingActionButton: fab,
      bottomNavigationBar: _FloatingNavBar(
        selected: selected,
        onSelected: (i) => _go(visible[i]),
        items: [for (final i in visible) _tabs[i]],
        labels: [for (final i in visible) _tabs[i].label(l10n)],
      ),
    );
  }
}

/// The "+" at the bottom right of the tabs: one tap adds the tab's own thing
/// ([label]), a long press opens the whole create sheet. It folds to just
/// the "+" while [open] is false (a list scrolled down) and unfolds again,
/// its width easing between the two and between one tab's label and the
/// next.
class ContextFab extends StatelessWidget {
  const ContextFab({super.key, required this.label, required this.open, required this.onPressed, required this.onLongPress});
  final String label;
  final ValueListenable<bool> open;
  final VoidCallback onPressed;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final reduce = context.reduceMotion;
    // A long name in large text ends in "…" rather than crossing the screen.
    final labelWidth = MediaQuery.sizeOf(context).width * 0.6;
    return Semantics(
      button: true,
      label: label,
      hint: context.l10n.fabHoldForMore,
      onTap: onPressed,
      onLongPress: onLongPress,
      excludeSemantics: true,
      child: Pressable(
        onTap: () {
          HapticFeedback.mediumImpact();
          onPressed();
        },
        onLongPress: onLongPress,
        scale: 0.94,
        child: Container(
          constraints: const BoxConstraints(minWidth: _fabSize, minHeight: _fabSize),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.brandBright, AppColors.brand, AppColors.brandDark],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [BoxShadow(color: AppColors.brand.withValues(alpha: 0.4), blurRadius: 18, offset: const Offset(0, 8))],
          ),
          child: ValueListenableBuilder<bool>(
            valueListenable: open,
            builder: (context, open, _) => AnimatedSize(
              duration: reduce ? Duration.zero : Motion.base,
              curve: Motion.emphasized,
              alignment: AlignmentDirectional.centerEnd,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(AppIcons.add, color: Colors.white, size: 24),
                  if (open) ...[
                    const SizedBox(width: Insets.sm),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: labelWidth),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: context.text.labelLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 2),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Up for as long as the app is working inside a store the signed-in user is
/// not a member of, because a platform admin opened it from the console
/// (API_CONTRACT 16.1).
///
/// It reads two sources on purpose: the store the session was handed
/// (`adminStoreProvider`, known at once) and the server's own answer in the
/// store context (`adminAccess`, authoritative). Either one puts the bar up, so
/// it cannot be missing while the app is editing somebody else's shop.
class AdminAccessBar extends ConsumerWidget {
  const AdminAccessBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entered = ref.watch(adminStoreProvider);
    final store = ref.watch(storeProvider);
    if (entered == null && !(store?.adminAccess ?? false)) return const SizedBox.shrink();

    final l10n = context.l10n;
    final name = entered?.name ?? store?.name ?? '';
    return Material(
      color: context.status.violet,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, 6, Insets.sm, 6),
          child: Row(
            children: [
              const Icon(AppIcons.shieldStar, size: 18, color: Colors.white),
              const SizedBox(width: Insets.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.adminAccessBanner(name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      l10n.adminAccessBannerHelp,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelSmall?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _leave(context, ref),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: Text(l10n.adminExitStore, style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Back to the user's own store (or the picker, if they have none). The
  /// router follows the session, so nothing here needs to know which.
  Future<void> _leave(BuildContext context, WidgetRef ref) async {
    final router = GoRouter.of(context);
    await ref.read(sessionProvider.notifier).exitAdminStores();
    if (context.mounted) showInfo(context, context.l10n.adminLeftStore);
    router.go('/home');
  }
}

class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({required this.items, required this.labels, required this.selected, required this.onSelected});

  final List<_Tab> items;
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Insets.md, 0, Insets.md, 4),
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), boxShadow: palette.shadow),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: Container(
                height: context.scaled(68),
                decoration: BoxDecoration(
                  color: palette.card.withValues(alpha: context.isDark ? 0.82 : 0.88),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: palette.hairline.withValues(alpha: 0.8)),
                ),
                child: Semantics(
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _NavItem(
                            tab: items[i],
                            label: labels[i],
                            position: MaterialLocalizations.of(context).tabLabel(tabIndex: i + 1, tabCount: items.length),
                            selected: i == selected,
                            onTap: () => onSelected(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One tab: the whole cell is the target (a fifth of the bar, its full
/// height), and it answers a press at once so a tap never feels missed.
///
/// What says "selected" is the indicator pill, the filled icon and the
/// colour. The label keeps one weight either way, so switching tab never
/// changes a label's width and nothing in the bar shifts.
class _NavItem extends StatefulWidget {
  const _NavItem({required this.tab, required this.label, required this.position, required this.selected, required this.onTap});

  final _Tab tab;
  final String label;

  /// "Tab 2 of 5", for screen readers.
  final String position;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _pressed = false;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final primary = context.colors.primary;
    final muted = context.palette.muted;
    final indicator = selected
        ? context.colors.primaryContainer
        : _pressed
            ? context.colors.primaryContainer.withValues(alpha: 0.55)
            : context.colors.primaryContainer.withValues(alpha: 0);
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        button: true,
        inMutuallyExclusiveGroup: true,
        label: widget.position,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: _pressed ? 0.92 : 1,
                duration: Motion.fast,
                curve: Motion.easeOut,
                child: AnimatedContainer(
                  duration: Motion.base,
                  curve: Motion.easeOut,
                  width: 56,
                  height: 32,
                  decoration: BoxDecoration(color: indicator, borderRadius: BorderRadius.circular(16)),
                  child: AnimatedSwitcher(
                    duration: Motion.fast,
                    transitionBuilder: (child, animation) => ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(animation), child: child),
                    child: Icon(
                      selected ? widget.tab.selectedIcon : widget.tab.icon,
                      key: ValueKey(selected),
                      size: 22,
                      color: selected ? primary : muted,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: Motion.fast,
                style: context.text.labelSmall!.copyWith(
                  color: selected ? primary : muted,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
                child: Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false),
              ),
            ],
          ),
        ),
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
    QuickAction('new_sale', 'New sale', AppIcons.pos, '/pos', 'sales', 'create'),
    QuickAction('scan_sell', 'Scan & sell', AppIcons.scan, '/pos?scan=1', 'sales', 'create'),
    QuickAction('payment_in', 'Payment in', AppIcons.moneyIn, '/payments/new?type=IN', 'payment', 'create'),
    QuickAction('payment_out', 'Payment out', AppIcons.moneyOut, '/payments/new?type=OUT', 'payment', 'create'),
    QuickAction('expense', 'Add expense', AppIcons.expenseAction, '/expenses/new', 'expenses', 'create'),
    QuickAction('purchase', 'New purchase', AppIcons.purchase, '/purchases/new', 'purchase', 'create'),
    QuickAction('item', 'Add item', AppIcons.addItem, '/items/new', 'items', 'create'),
    QuickAction('party', 'Add party', AppIcons.personAdd, '/parties/new', 'parties', 'create'),
    QuickAction('price_check', 'Price check', AppIcons.priceTag, '/price-checker', 'items', 'read'),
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

  /// Each action keeps one color everywhere (sheet, Home, shortcuts).
  Color color(BuildContext context) {
    final s = context.status;
    return switch (id) {
      'new_sale' => context.colors.primary,
      'scan_sell' => AppColors.teal,
      'payment_in' => s.success,
      'payment_out' => s.danger,
      'expense' => s.warning,
      'purchase' => s.info,
      'item' => s.violet,
      'party' => const Color(0xFFDB2777),
      'price_check' => const Color(0xFFEA580C),
      _ => context.colors.primary,
    };
  }

  static List<QuickAction> available(StoreContext? store) {
    if (store == null) return const [];
    return all.where((a) => store.can(a.resource, a.action)).toList();
  }
}

Future<void> showQuickCreate(BuildContext context, WidgetRef ref) {
  final actions = QuickAction.available(ref.read(storeProvider));
  final sale = actions.where((a) => a.id == 'new_sale').firstOrNull;
  final others = actions.where((a) => a.id != 'new_sale').toList();
  void open(BuildContext sheetContext, QuickAction action) {
    Navigator.pop(sheetContext);
    context.push(action.route);
  }

  return showAppSheet<void>(
    context,
    title: context.l10n.create,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sale != null)
            FadeSlideIn(
              child: Pressable(
                onTap: () => open(sheetContext, sale),
                haptic: true,
                child: HeroCard(
                  padding: const EdgeInsets.all(Insets.lg),
                  radius: Radii.lg,
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16)),
                        child: const Icon(AppIcons.pos, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: Insets.md),
                      Expanded(
                        child: Text(
                          sale.localizedLabel(sheetContext.l10n),
                          style: sheetContext.text.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const Icon(AppIcons.arrowForward, color: Colors.white, size: 20),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: Insets.lg),
          GridView.count(
            shrinkWrap: true,
            crossAxisCount: 4,
            mainAxisSpacing: Insets.md,
            crossAxisSpacing: Insets.sm,
            childAspectRatio: 0.82,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < others.length; i++)
                FadeSlideIn(
                  index: i + 1,
                  child: QuickActionTile(action: others[i], onTap: () => open(sheetContext, others[i])),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Colored icon tile with a label under it: bare on the create sheet, on a
/// card of its own in Home's grid ([boxed]).
class QuickActionTile extends StatelessWidget {
  const QuickActionTile({super.key, required this.action, required this.onTap, this.boxed = false});
  final QuickAction action;
  final VoidCallback onTap;

  /// Its own card, the icon and label centred in it ([QuickActionGrid]),
  /// with narrow side padding so four fit across a 320-wide phone.
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final color = action.color(context);
    final label = Text(
      action.localizedLabel(context.l10n),
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.2, color: context.colors.onSurface),
    );
    return Semantics(
      button: true,
      child: Pressable(
        onTap: onTap,
        haptic: true,
        scale: boxed ? 0.96 : 0.94,
        child: boxed
            ? AppCard(
                radius: Radii.lg,
                padding: const EdgeInsets.fromLTRB(2, Insets.md, 2, Insets.md),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconTile(action.icon, color: color, size: 44, radius: 14, iconSize: 22),
                    const SizedBox(height: Insets.sm),
                    label,
                  ],
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconTile(action.icon, color: color, size: 56, radius: 18, iconSize: 25),
                  const SizedBox(height: Insets.sm),
                  label,
                ],
              ),
      ),
    );
  }
}

/// Create actions, each on its own card: Home's "Quick actions".
///
/// Four to a row on a phone, 320 wide included (three once the text is
/// large, two past 1.6×); on a wider screen as many as fit, spread over rows
/// of near-equal length so no tile is left alone on the last one. Tiles in a
/// row share a height, and a short row keeps the full rows' tile width.
class QuickActionGrid extends StatelessWidget {
  const QuickActionGrid({super.key, required this.actions});

  /// From [QuickAction.available], so the role's permissions, the order and
  /// the colours are the create sheet's and the two never drift apart.
  final List<QuickAction> actions;

  static const _gap = Insets.sm;

  static int _columns(BuildContext context, double width, int count) {
    final scale = context.textScale;
    if (width < 560) {
      if (scale > 1.6) return 2;
      if (scale > 1.3) return 3;
      return 4;
    }
    // Wide: the most that fit at a comfortable size, then balanced.
    final fit = ((width + _gap) / (96 * scale + _gap)).floor().clamp(2, count);
    final rows = (count / fit).ceil();
    return (count / rows).ceil();
  }

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, constraints) {
      final columns = _columns(context, constraints.maxWidth, actions.length);
      final rows = <Widget>[];
      for (var start = 0; start < actions.length; start += columns) {
        final row = actions.sublist(start, (start + columns).clamp(0, actions.length));
        rows.add(IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < columns; i++) ...[
                if (i > 0) const SizedBox(width: _gap),
                Expanded(
                  child: i < row.length
                      ? QuickActionTile(action: row[i], boxed: true, onTap: () => context.push(row[i].route))
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ));
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: _gap),
            FadeSlideIn(index: i, child: rows[i]),
          ],
        ],
      );
    });
  }
}

/// Store name with a switcher (logo, name, ▾).
class StoreSwitcherTitle extends ConsumerWidget {
  const StoreSwitcherTitle({super.key, this.fallback = 'My Store', this.onHero = false});
  final String fallback;
  final bool onHero;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final store = session.activeStore;
    final fg = onHero ? Colors.white : context.colors.onSurface;
    return Pressable(
      onTap: () => context.push('/stores/switch'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppAvatar(imageUrl: store?.logo, label: store?.name ?? fallback, size: 34, square: true, glass: onHero),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                store?.name ?? fallback,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: fg, letterSpacing: -0.3),
              ),
            ),
            if (session.stores.length > 1) ...[
              const SizedBox(width: 4),
              Icon(AppIcons.caretUpDown, size: 16, color: fg.withValues(alpha: 0.7)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bell with unread badge; opens notifications.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key, this.onHero = false});
  final bool onHero;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(unreadCountProvider).value ?? 0;
    return TonalIconButton(
      tooltip: context.l10n.notifications,
      icon: AppIcons.bell,
      onHero: onHero,
      badge: count > 0 ? (count > 99 ? '${formatNumber(99)}+' : formatNumber(count)) : null,
      onPressed: () => context.push('/notifications'),
    );
  }
}
