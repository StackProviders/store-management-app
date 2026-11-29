import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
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

/// The shell's branches, in router order. Parties is a page opened from More
/// (and the desktop sidebar): its slot went to the Sell button.
final _tabs = [
  _Tab((l) => l.navHome, AppIcons.homeTab, AppIcons.homeTabActive),
  _Tab((l) => l.navSales, AppIcons.salesTab, AppIcons.salesTabActive, resource: 'sales'),
  _Tab((l) => l.navItems, AppIcons.itemsTab, AppIcons.itemsTabActive, resource: 'items'),
  _Tab((l) => l.navMore, AppIcons.moreTab, AppIcons.moreTabActive),
];

const _moreBranch = 3;

/// How far the Sell button stands above the tab bar.
const _sellLift = 20.0;

/// Room a tab screen's content must leave at the bottom so its last row
/// clears the floating tab bar (and the Sell button raised above it),
/// including the gesture inset under it.
double floatingNavHeight(BuildContext context) => context.scaled(68) + 12 + _sellLift;

/// Bottom padding for a scroll view inside a tab, clearing the tab bar and
/// the system gesture area below it.
double tabScrollInset(BuildContext context) => floatingNavHeight(context) + MediaQuery.paddingOf(context).bottom + Insets.xl;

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

/// Phones: a floating, translucent tab bar with Sell raised in its middle.
/// Tablets: a navigation rail. Desktop: no navigation of its own, because
/// `AppFrame`'s sidebar frames every page (docs/UI_UX.md §3). Each tab keeps
/// its own navigation stack.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    final l10n = context.l10n;
    final visible = [
      for (var i = 0; i < _tabs.length; i++)
        if (_tabs[i].resource == null || store == null || store.can(_tabs[i].resource!, 'read')) i,
    ];
    final selected = visible.indexOf(shell.currentIndex).clamp(0, visible.length - 1);
    final canSell = store?.can('sales', 'create') ?? false;
    // A role that can't sell still gets the "+" for whatever it may create.
    final showFab = !canSell && shell.currentIndex != _moreBranch && QuickAction.available(store).isNotEmpty;
    void sell() => context.push('/pos');
    void createMenu() => showQuickCreate(context, ref);

    if (context.isExpanded) {
      return Scaffold(body: UpdateBanner(child: Column(children: [const AdminAccessBar(), Expanded(child: shell)])));
    }

    if (context.isWide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: selected,
              labelType: NavigationRailLabelType.all,
              groupAlignment: -0.85,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: Insets.md),
                child: canSell
                    ? SellButton(onPressed: sell, onLongPress: createMenu)
                    : showFab
                        ? _CreateButton(onPressed: createMenu)
                        : const SizedBox(height: 56),
              ),
              onDestinationSelected: (i) => _go(visible[i]),
              destinations: [
                for (final i in visible)
                  NavigationRailDestination(icon: Icon(_tabs[i].icon), selectedIcon: Icon(_tabs[i].selectedIcon), label: Text(_tabs[i].label(l10n))),
              ],
            ),
            VerticalDivider(width: 1, color: context.palette.hairline),
            Expanded(child: UpdateBanner(child: Column(children: [const AdminAccessBar(), Expanded(child: shell)]))),
          ],
        ),
      );
    }

    return Scaffold(
      // Content scrolls under the translucent bar.
      extendBody: true,
      // The admin bar takes the top of the screen rather than floating over a
      // tab: in someone else's store it should be the first thing read, and it
      // pushes the screens down instead of covering their headers. A normal
      // update's banner goes above it, on the tabs only: screens opened from
      // a tab go on the root navigator, over all of this.
      body: UpdateBanner(child: Column(children: [const AdminAccessBar(), Expanded(child: shell)])),
      floatingActionButton: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
        child: showFab ? _CreateButton(key: const ValueKey('fab'), onPressed: createMenu) : const SizedBox.shrink(),
      ),
      bottomNavigationBar: _FloatingNavBar(
        selected: selected,
        onSelected: (i) => _go(visible[i]),
        items: [for (final i in visible) _tabs[i]],
        labels: [for (final i in visible) _tabs[i].label(l10n)],
        onSell: canSell ? sell : null,
        onSellLongPress: createMenu,
      ),
    );
  }
}

/// The raised Sell button: a new sale in one tap from any tab, the full
/// create menu on a long press (docs/UI_UX.md §1, "Two taps to money").
class SellButton extends StatefulWidget {
  const SellButton({super.key, required this.onPressed, required this.onLongPress, this.size = 58});
  final VoidCallback onPressed;
  final VoidCallback onLongPress;
  final double size;

  @override
  State<SellButton> createState() => _SellButtonState();
}

class _SellButtonState extends State<SellButton> {
  bool _down = false;

  void _setDown(bool down) {
    if (down == _down) return;
    setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final reduce = context.reduceMotion;
    // Pressed, it sinks into the bar and its glow tightens; released, it
    // lifts back. A firm haptic says the sale has started.
    return Semantics(
      button: true,
      label: l10n.sell,
      hint: l10n.sellHoldForMore,
      child: Tooltip(
        message: l10n.sellHoldForMore,
        child: GestureDetector(
          onTapDown: (_) => _setDown(true),
          onTapCancel: () => _setDown(false),
          onTapUp: (_) => _setDown(false),
          onTap: () {
            HapticFeedback.mediumImpact();
            widget.onPressed();
          },
          onLongPress: () {
            _setDown(false);
            HapticFeedback.heavyImpact();
            widget.onLongPress();
          },
          child: AnimatedContainer(
            duration: reduce ? Duration.zero : const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            width: widget.size,
            height: widget.size,
            transform: Matrix4.translationValues(0, _down ? 3 : 0, 0),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.brandBright, AppColors.brand, AppColors.brandDark],
              ),
              borderRadius: BorderRadius.circular(widget.size * 0.36),
              border: Border.all(color: context.palette.card, width: 3),
              boxShadow: [
                BoxShadow(
                  color: AppColors.brand.withValues(alpha: _down ? 0.28 : 0.42),
                  blurRadius: _down ? 8 : 18,
                  offset: Offset(0, _down ? 3 : 8),
                ),
              ],
            ),
            child: Icon(AppIcons.pos, color: Colors.white, size: widget.size * 0.44),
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
  const _FloatingNavBar({
    required this.items,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.onSell,
    this.onSellLongPress,
  });

  final List<_Tab> items;
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  /// Null for a role that can't sell: the bar is then tabs only.
  final VoidCallback? onSell;
  final VoidCallback? onSellLongPress;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final sell = onSell;
    // Sell sits in the middle: Home · Sales · Sell · Items · More.
    final half = (items.length / 2).ceil();
    Widget tab(int i) => Expanded(
          child: _NavItem(
            tab: items[i],
            label: labels[i],
            position: MaterialLocalizations.of(context).tabLabel(tabIndex: i + 1, tabCount: items.length),
            selected: i == selected,
            onTap: () => onSelected(i),
          ),
        );
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Insets.md, 0, Insets.md, 4),
        // The raised button stands [_sellLift] above the bar. That space is
        // inside the stack, not outside it: a tap only reaches what lies
        // within its parent's bounds.
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Padding(
              padding: EdgeInsets.only(top: sell == null ? 0 : _sellLift),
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
                            for (var i = 0; i < (sell == null ? items.length : half); i++) tab(i),
                            if (sell != null) ...[
                              // The slot under the raised button: just its label.
                              Expanded(
                                child: ExcludeSemantics(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Padding(
                                      padding: EdgeInsets.only(bottom: context.scaled(10)),
                                      child: Text(
                                        context.l10n.sell,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        softWrap: false,
                                        style: context.text.labelSmall!.copyWith(color: context.colors.primary, fontWeight: FontWeight.w700, fontSize: 11),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              for (var i = half; i < items.length; i++) tab(i),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (sell != null) SellButton(onPressed: sell, onLongPress: onSellLongPress ?? () {}),
          ],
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

/// The gradient "+" that opens the quick-create sheet.
class _CreateButton extends StatelessWidget {
  const _CreateButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.l10n.create,
      child: Pressable(
        onTap: onPressed,
        haptic: true,
        scale: 0.92,
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.brandBright, AppColors.brand, AppColors.brandDark],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: AppColors.brand.withValues(alpha: 0.4), blurRadius: 20, offset: const Offset(0, 8))],
          ),
          child: const Icon(AppIcons.add, color: Colors.white, size: 28),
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

/// Colored icon tile with a label under it (quick-create sheet, Home).
class QuickActionTile extends StatelessWidget {
  const QuickActionTile({super.key, required this.action, required this.onTap, this.onHero = false});
  final QuickAction action;
  final VoidCallback onTap;

  /// White glass style for the Home gradient header.
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final color = action.color(context);
    return Pressable(
      onTap: onTap,
      haptic: true,
      scale: 0.94,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onHero)
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
              child: Icon(action.icon, color: Colors.white, size: 24),
            )
          else
            IconTile(action.icon, color: color, size: 56, radius: 18, iconSize: 25),
          const SizedBox(height: Insets.sm),
          Text(
            action.localizedLabel(context.l10n),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.2,
              color: onHero ? Colors.white : context.colors.onSurface,
            ),
          ),
        ],
      ),
    );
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
