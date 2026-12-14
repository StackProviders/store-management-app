import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/providers.dart';
import '../core/utils/money.dart';
import '../core/widgets/common.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/store/store_screens.dart';
import '../l10n/l10n.dart';
import 'keyboard_shortcuts.dart';
import 'menu.dart';
import 'router.dart';
import 'theme.dart';

/// Pages that stand alone, without the sidebar: signing in, the lock and
/// store picker, a blocked app.
const barePages = {'', '/welcome', '/otp', '/lock', '/stores', '/blocked'};

/// The desktop window: a grouped sidebar beside every page once the app is
/// open in a store (docs/UI_UX.md §3, "Sidebar and split view").
///
/// It sits above the router, in `MaterialApp.router`'s builder, so it stays
/// put whatever page is open: the tabs and every page pushed over them.
/// Below [Layout.medium] it adds nothing and the shell's own tab bar or rail
/// navigates.
///
/// Being above the router it has no [GoRouter] in its context and no
/// [Overlay]: it navigates through [routerProvider] and uses no tooltips or
/// popup menus.
class AppFrame extends ConsumerStatefulWidget {
  const AppFrame({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppFrame> createState() => _AppFrameState();
}

class _AppFrameState extends ConsumerState<AppFrame> {
  // The pages keep their state (the router, every open page) when the
  // sidebar comes or goes: signing in, a window resized past the breakpoint.
  final _pagesKey = GlobalKey();
  late final GoRouter _router = ref.read(routerProvider);
  late Uri _location = _current();

  @override
  void initState() {
    super.initState();
    _router.routerDelegate.addListener(_routeChanged);
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_routeChanged);
    super.dispose();
  }

  Uri _current() => _router.routerDelegate.currentConfiguration.uri;

  void _routeChanged() {
    if (!mounted || _current() == _location) return;
    // The router can report its first page while it is itself being built,
    // under this widget. Rebuilding an ancestor then is not allowed, so the
    // change waits for the end of a frame. That includes the very first
    // build at start, which runs outside a frame: a window reopened on a page
    // otherwise came up without its sidebar.
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) setState(() => _location = _current());
      })
      ..scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    final pages = KeyedSubtree(key: _pagesKey, child: widget.child);
    // Read, not watched: a session that ends or starts moves the router (to
    // Welcome, to a store), and that route change rebuilds this.
    final ready = ref.read(sessionProvider).status == SessionStatus.ready;
    if (!context.isExpanded || !ready || barePages.contains(_location.path)) return pages;
    return Row(
      children: [
        SizedBox(width: Layout.sidebar, child: _Sidebar(location: _location, router: _router)),
        VerticalDivider(width: 1, thickness: 1, color: context.palette.hairline),
        Expanded(child: pages),
      ],
    );
  }
}

class _Sidebar extends ConsumerStatefulWidget {
  const _Sidebar({required this.location, required this.router});
  final Uri location;
  final GoRouter router;

  @override
  ConsumerState<_Sidebar> createState() => _SidebarState();
}

class _SidebarState extends ConsumerState<_Sidebar> {
  /// Groups the user opened or closed. The rest start open if they are the
  /// first group or hold the open page, and closed otherwise.
  final _toggled = <String, bool>{};

  bool _isOpen(MenuGroup group, int index, MenuEntry? current) =>
      _toggled[group.label] ?? (index == 0 || group.entries.contains(current));

  void _go(String route) {
    HapticFeedback.selectionClick();
    widget.router.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    final l10n = context.l10n;
    final groups = appMenu(context, ref);
    // In the phone's tab order.
    final main = [
      MenuEntry(l10n.navHome, AppIcons.homeTab, context.colors.primary, '/home'),
      MenuEntry(l10n.navItems, AppIcons.itemsTab, context.colors.primary, '/items', resource: 'items'),
      MenuEntry(l10n.navSales, AppIcons.salesTab, context.colors.primary, '/sales', resource: 'sales'),
      MenuEntry(l10n.navParties, AppIcons.partiesTab, context.colors.primary, '/parties', resource: 'parties'),
    ].where((e) => e.allowedFor(store)).toList();
    final current = _currentEntry([...main, for (final g in groups) ...g.entries], widget.location);
    final canSell = store?.can('sales', 'create') ?? false;

    return Material(
      color: context.palette.card,
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StoreHeader(onSwitch: () => widget.router.push('/stores/switch')),
            if (canSell)
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.md, Insets.xs, Insets.md, Insets.sm),
                child: GradientButton(
                  height: 46,
                  icon: AppIcons.pos,
                  label: l10n.newSale,
                  trailing: const KeyCap('F2', onHero: true),
                  onPressed: () => widget.router.push('/pos'),
                ),
              ),
            _SearchBox(onTap: () => widget.router.push('/search')),
            const SizedBox(height: Insets.sm),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Insets.sm, 0, Insets.sm, Insets.md),
                children: [
                  for (final entry in main) _NavLine(entry: entry, selected: entry == current, plain: true, onTap: () => _go(entry.route)),
                  for (final (i, group) in groups.indexed) ...[
                    _GroupHeader(
                      label: group.label,
                      open: _isOpen(group, i, current),
                      onTap: () => setState(() => _toggled[group.label] = !_isOpen(group, i, current)),
                    ),
                    if (_isOpen(group, i, current))
                      for (final entry in group.entries) _NavLine(entry: entry, selected: entry == current, onTap: () => _go(entry.route)),
                  ],
                  _ShortcutsLine(onTap: () {
                    final context = widget.router.routerDelegate.navigatorKey.currentContext;
                    if (context != null) showKeyboardShortcuts(context, canSell: canSell);
                  }),
                ],
              ),
            ),
            Divider(height: 1, color: context.palette.hairline),
            _AccountFooter(
              onAccount: () => _go('/more'),
              onNotifications: () => _go('/notifications'),
              selected: widget.location.path == '/more',
            ),
          ],
        ),
      ),
    );
  }
}

/// The entry the open page belongs to: the longest route that the location
/// is, or sits under (`/sales/123` → Sales, `/warranty/claims/9` → Warranty
/// service), counting the pages a settings hub [MenuEntry.covers]
/// (`/members` → Store settings).
MenuEntry? _currentEntry(List<MenuEntry> entries, Uri location) {
  MenuEntry? best;
  var bestLength = -1;
  bool under(String path) => location.path == path || location.path.startsWith('$path/');
  for (final entry in entries) {
    for (final path in [Uri.parse(entry.route).path, ...entry.covers]) {
      if (under(path) && path.length > bestLength) {
        best = entry;
        bestLength = path.length;
      }
    }
  }
  return best;
}

class _StoreHeader extends ConsumerWidget {
  const _StoreHeader({required this.onSwitch});
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final store = session.activeStore;
    final canSwitch = session.stores.length > 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.sm, Insets.md, Insets.sm, Insets.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.md),
        onTap: onSwitch,
        child: Padding(
          padding: const EdgeInsets.all(Insets.sm),
          child: Row(
            children: [
              AppAvatar(imageUrl: store?.logo, label: store?.name ?? context.l10n.appTitle, size: 36, square: true),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Text(
                  store?.name ?? context.l10n.appTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.2),
                ),
              ),
              if (canSwitch) Icon(AppIcons.caretUpDown, size: 16, color: context.palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.md),
      child: Semantics(
        button: true,
        label: context.l10n.search,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Radii.md),
          child: Ink(
            height: 40,
            decoration: BoxDecoration(
              color: palette.canvas,
              borderRadius: BorderRadius.circular(Radii.md),
              border: Border.all(color: palette.hairline),
            ),
            child: Row(children: [
              const SizedBox(width: Insets.md),
              Icon(AppIcons.search, size: 18, color: palette.muted),
              const SizedBox(width: Insets.sm),
              Expanded(
                child: Text(
                  context.l10n.search,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyMedium?.copyWith(color: palette.subtle),
                ),
              ),
              const KeyCap('Ctrl K'),
              const SizedBox(width: Insets.sm),
            ]),
          ),
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.label, required this.open, required this.onTap});
  final String label;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.subtle;
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.md, Insets.lg, Insets.sm, Insets.xs),
          child: Row(children: [
            Expanded(
              child: Text(
                label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelSmall?.copyWith(color: muted, fontWeight: FontWeight.w800, letterSpacing: 0.6),
              ),
            ),
            AnimatedRotation(
              turns: open ? 0 : -0.25,
              duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
              child: Icon(AppIcons.expandMore, size: 14, color: muted),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The list of keyboard shortcuts (F1), at the foot of the menu.
class _ShortcutsLine extends StatelessWidget {
  const _ShortcutsLine({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: Insets.sm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Radii.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Insets.sm, vertical: Insets.sm),
            child: Row(children: [
              Icon(AppIcons.keyboard, size: 18, color: context.palette.muted),
              const SizedBox(width: Insets.md),
              Expanded(child: Text(context.l10n.keyboardShortcuts, style: context.text.bodySmall?.copyWith(color: context.palette.muted))),
              const KeyCap('F1'),
            ]),
          ),
        ),
      );
}

/// One page in the sidebar. The open page's line is tinted with the brand,
/// and keeps the entry's own colour on its icon tile.
class _NavLine extends StatelessWidget {
  const _NavLine({required this.entry, required this.selected, required this.onTap, this.plain = false});
  final MenuEntry entry;
  final bool selected;
  final VoidCallback onTap;

  /// The four main pages: a plain icon, not a coloured tile, so they read as
  /// the app's spine rather than as one more group.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final primary = context.colors.primary;
    final fg = selected ? primary : context.colors.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Semantics(
        selected: selected,
        button: true,
        label: entry.label,
        excludeSemantics: true,
        child: Material(
          color: selected ? context.colors.primaryContainer.withValues(alpha: context.isDark ? 0.5 : 0.7) : Colors.transparent,
          borderRadius: BorderRadius.circular(Radii.md),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(Radii.md),
            child: SizedBox(
              height: context.scaled(40),
              child: Row(
                children: [
                  const SizedBox(width: Insets.sm),
                  if (plain)
                    SizedBox(width: 28, child: Icon(entry.icon, size: 20, color: selected ? primary : context.palette.muted))
                  else
                    IconTile(entry.icon, color: entry.color, size: 28, radius: 8, iconSize: 16),
                  const SizedBox(width: Insets.md),
                  Expanded(
                    child: Text(
                      entry.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium?.copyWith(color: fg, fontWeight: selected ? FontWeight.w800 : FontWeight.w600),
                    ),
                  ),
                  if (entry.badge > 0) ...[
                    _Badge(count: entry.badge),
                    const SizedBox(width: Insets.sm),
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

class _Badge extends StatelessWidget {
  const _Badge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(color: context.status.danger, borderRadius: BorderRadius.circular(999)),
        child: Text(
          count > 99 ? '${formatNumber(99)}+' : formatNumber(count),
          style: context.text.labelSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
        ),
      );
}

/// Who is signed in (opens More: account, store, sign out) and the bell.
class _AccountFooter extends ConsumerWidget {
  const _AccountFooter({required this.onAccount, required this.onNotifications, required this.selected});
  final VoidCallback onAccount;
  final VoidCallback onNotifications;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    final store = ref.watch(storeProvider);
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.all(Insets.sm),
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: selected ? context.colors.primaryContainer.withValues(alpha: context.isDark ? 0.5 : 0.7) : Colors.transparent,
              borderRadius: BorderRadius.circular(Radii.md),
              child: InkWell(
                onTap: onAccount,
                borderRadius: BorderRadius.circular(Radii.md),
                child: Padding(
                  padding: const EdgeInsets.all(Insets.sm),
                  child: Row(children: [
                    AppAvatar(imageUrl: user?.image, label: user?.name ?? '?', size: 34),
                    const SizedBox(width: Insets.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(user?.name ?? l10n.account, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                          if (store != null)
                            Text(roleLabel(store.role), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: Insets.xs),
          Semantics(
            button: true,
            label: l10n.notifications,
            child: InkWell(
              onTap: onNotifications,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Stack(alignment: Alignment.center, children: [
                  Icon(AppIcons.bell, size: 22, color: context.palette.muted),
                  if (unread > 0) Positioned(top: 4, right: 2, child: _Badge(count: unread)),
                ]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
