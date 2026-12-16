import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/app_gate.dart';
import '../core/app_prefs.dart';
import '../core/catalog.dart';
import '../core/providers.dart';
import '../core/sync/live_sync.dart';
import '../core/utils/money.dart';
import '../core/widgets/common.dart';
import '../core/window/native_window.dart';
import '../features/notifications/notifications_screen.dart';
import '../l10n/l10n.dart';
import 'app_frame.dart';
import 'keyboard_shortcuts.dart';
import 'menu.dart';
import 'theme.dart';

/// Everything the shop shows, read again (the bar's refresh button, F5).
void refreshShop(WidgetRef ref) {
  ref.read(liveSyncProvider.notifier).nudge();
  unawaited(ref.read(catalogProvider.notifier).sync());
  ref.invalidate(storeContextProvider);
  ref.read(changesProvider.notifier).bumpAll();
}

/// The bar across the top of a computer window (the owner's pick ক,
/// 2026-12-17): the shop, back and refresh; search in the middle; and what is
/// wanted from any page on the right: online or not, light or dark, the keys,
/// the bell, settings and who is signed in.
///
/// In the Windows app it is the window's own bar, with minimize, maximize and
/// close: Windows' bar is gone (`NativeWindow`), because it followed Windows'
/// colours and not the app's. There it is on every page, also before sign-in
/// and in a narrow window, with only the name and those three buttons. In a
/// browser it shows with the sidebar.
///
/// It is above the router and above the offline line, so it brings its own
/// [Overlay] for tooltips and the settings menu.
class WindowBar extends ConsumerStatefulWidget {
  const WindowBar({super.key, required this.router, required this.child});
  final GoRouter router;
  final Widget child;

  static const height = 48.0;

  @override
  ConsumerState<WindowBar> createState() => _WindowBarState();
}

class _WindowBarState extends ConsumerState<WindowBar> {
  // The app keeps its state when the bar comes or goes.
  final _childKey = GlobalKey();
  final _left = GlobalKey();
  final _middle = GlobalKey();
  final _right = GlobalKey();
  final _maximize = GlobalKey();

  late Uri _location = _current();
  bool _canPop = false;
  bool? _dark;

  Uri _current() => widget.router.routerDelegate.currentConfiguration.uri;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_routeChanged);
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_routeChanged);
    super.dispose();
  }

  /// As in [AppFrame]: the router may report while it is being built.
  void _routeChanged() {
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        final canPop = widget.router.canPop();
        if (_current() == _location && canPop == _canPop) return;
        setState(() {
          _location = _current();
          _canPop = canPop;
        });
      })
      ..scheduleFrame();
  }

  /// Tells Windows which parts of the bar move the window: all of it but the
  /// groups of buttons.
  void _reportAreas() {
    if (!mounted || !NativeWindow.hasFrame) return;
    final ratio = View.of(context).devicePixelRatio;
    Rect? rectOf(GlobalKey key) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return null;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      return Rect.fromLTRB(rect.left * ratio, rect.top * ratio, rect.right * ratio, rect.bottom * ratio);
    }

    final solid = [for (final key in [_left, _middle, _right]) ?rectOf(key)]..sort((a, b) => a.left.compareTo(b.left));
    final width = MediaQuery.sizeOf(context).width * ratio;
    final drag = <Rect>[];
    var from = 0.0;
    for (final rect in [...solid, Rect.fromLTWH(width, 0, 0, 0)]) {
      if (rect.left > from) drag.add(Rect.fromLTRB(from, 0, rect.left, WindowBar.height * ratio));
      if (rect.right > from) from = rect.right;
    }
    NativeWindow.setAreas(drag: drag, maximize: rectOf(_maximize));
  }

  @override
  Widget build(BuildContext context) {
    final child = KeyedSubtree(key: _childKey, child: widget.child);
    final ready = ref.watch(sessionProvider.select((s) => s.status == SessionStatus.ready));
    final full = ready && context.isExpanded && !barePages.contains(_location.path);
    if (!full && !NativeWindow.hasFrame) return child;

    if (NativeWindow.hasFrame) {
      if (_dark != context.isDark) NativeWindow.setDark(_dark = context.isDark);
      WidgetsBinding.instance.addPostFrameCallback((_) => _reportAreas());
    }
    final media = MediaQuery.of(context);
    final taken = WindowBar.height + media.padding.top;
    return Overlay.wrap(
      child: Column(children: [
        _bar(context, full),
        Expanded(
          // The pages get the window below the bar, and measure that.
          child: MediaQuery(
            data: media.removePadding(removeTop: true).copyWith(size: Size(media.size.width, media.size.height - taken)),
            // Its own part of the window to a screen reader: an open page hides
            // whatever was drawn before it, which would be this bar.
            child: Semantics(container: true, child: child),
          ),
        ),
      ]),
    );
  }

  Widget _bar(BuildContext context, bool full) {
    final palette = context.palette;
    return Material(
      color: palette.card,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: WindowBar.height,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: palette.hairline))),
          // One line of fixed height: the text in it grows only a little.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            // In the middle of the window, whatever stands on either side; with
            // little room it moves over and gets smaller.
            child: NavigationToolbar(
              middleSpacing: 28,
              leading: Row(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(width: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: Image.asset('assets/branding/logo.png', width: 26, height: 26, excludeFromSemantics: true),
                ),
                const SizedBox(width: 10),
                if (full)
                  KeyedSubtree(key: _left, child: _shop(context))
                else
                  Text(
                    context.l10n.appTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
              ]),
              middle: full
                  ? ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400), child: KeyedSubtree(key: _middle, child: _Search(onTap: () => _open('/search'))))
                  : null,
              trailing: KeyedSubtree(
                key: _right,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (full) _tools(context),
                  if (NativeWindow.hasFrame) ...[
                    if (full) Container(width: 1, height: 20, color: palette.hairline),
                    _WindowButtons(maximizeKey: _maximize),
                  ] else
                    const SizedBox(width: Insets.sm),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _open(String route) {
    if (_current().path != route) unawaited(widget.router.push(route));
  }

  Widget _shop(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final name = session.activeStore?.name ?? context.l10n.appTitle;
    final canSwitch = session.stores.length > 1;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        button: true,
        child: InkWell(
          onTap: () => _open('/stores/switch'),
          borderRadius: BorderRadius.circular(Radii.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: Insets.sm),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 170),
                child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              ),
              if (canSwitch) ...[const SizedBox(width: 6), Icon(AppIcons.caretUpDown, size: 14, color: context.palette.muted)],
            ]),
          ),
        ),
      ),
      const SizedBox(width: 6),
      // Back as Esc does: a page with unsaved changes still asks.
      _BarButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        icon: AppIcons.arrowBack,
        onTap: _canPop ? () => widget.router.routerDelegate.popRoute() : null,
      ),
      _BarButton(tooltip: '${context.l10n.refresh} (F5)', icon: AppIcons.refresh, onTap: () => refreshShop(ref)),
    ]);
  }

  Widget _tools(BuildContext context) {
    final l10n = context.l10n;
    final user = ref.watch(sessionProvider).user;
    final online = (ref.watch(onlineProvider).value ?? true) && ref.watch(offlineDataProvider) == null;
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final settings = appMenu(context, ref).where((group) => group.settings).expand((group) => group.entries).toList();
    final status = online ? l10n.onlineNow : l10n.offlineNow;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Tooltip(
        message: status,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: online ? context.status.success : context.status.warning)),
          // The word only where there is room for it; the dot's tooltip says it too.
          if (MediaQuery.sizeOf(context).width >= 1200 || !online) ...[
            const SizedBox(width: 6),
            Text(status, style: context.text.labelMedium?.copyWith(color: context.palette.muted)),
          ],
        ]),
      ),
      const SizedBox(width: 10),
      _BarButton(
        tooltip: context.isDark ? l10n.toLightTheme : l10n.toDarkTheme,
        icon: context.isDark ? AppIcons.sun : AppIcons.moon,
        onTap: () => unawaited(ref.read(themeModeProvider.notifier).set(context.isDark ? ThemeMode.light : ThemeMode.dark)),
      ),
      _BarButton(
        tooltip: '${l10n.keyboardShortcuts} (F1)',
        icon: AppIcons.help,
        onTap: () {
          final page = widget.router.routerDelegate.navigatorKey.currentContext;
          if (page != null) showKeyboardShortcuts(page, canSell: ref.read(storeProvider)?.can('sales', 'create') ?? false);
        },
      ),
      _BarButton(tooltip: l10n.notifications, icon: AppIcons.bell, badge: unread, onTap: () => widget.router.go('/notifications')),
      MenuAnchor(
        alignmentOffset: const Offset(0, 4),
        menuChildren: [
          for (final entry in settings)
            MenuItemButton(
              leadingIcon: Icon(entry.icon, size: 18, color: context.palette.muted),
              onPressed: () => widget.router.go(entry.route),
              child: Padding(padding: const EdgeInsets.only(right: Insets.lg), child: Text(entry.label)),
            ),
        ],
        builder: (context, menu, _) => _BarButton(
          tooltip: l10n.groupSettings,
          icon: AppIcons.settings,
          onTap: () => menu.isOpen ? menu.close() : menu.open(),
        ),
      ),
      const SizedBox(width: Insets.xs),
      Tooltip(
        message: user?.name ?? l10n.account,
        child: Semantics(
          button: true,
          label: user?.name ?? l10n.account,
          excludeSemantics: true,
          child: InkWell(
            onTap: () => widget.router.go('/more'),
            customBorder: const CircleBorder(),
            child: AppAvatar(imageUrl: user?.image, label: user?.name ?? '?', size: 30),
          ),
        ),
      ),
      const SizedBox(width: Insets.sm),
    ]);
  }
}

class _Search extends StatelessWidget {
  const _Search({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      label: context.l10n.search,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: Ink(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(color: palette.canvas, borderRadius: BorderRadius.circular(Radii.sm), border: Border.all(color: palette.hairline)),
          child: Row(children: [
            Icon(AppIcons.search, size: 16, color: palette.muted),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: Text(
                context.l10n.windowSearchHint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodySmall?.copyWith(color: palette.muted, fontSize: 13),
              ),
            ),
            const SizedBox(width: Insets.xs),
            const KeyCap('Ctrl K'),
          ]),
        ),
      ),
    );
  }
}

/// A small button of the bar; nothing to press shows it faded, not gone, so
/// the others stay where they are.
class _BarButton extends StatelessWidget {
  const _BarButton({required this.tooltip, required this.icon, required this.onTap, this.badge = 0});
  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.muted;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: badge > 0 ? '$tooltip, ${formatNumber(badge)}' : tooltip,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Radii.sm),
          child: SizedBox(
            width: 38,
            height: 36,
            child: Stack(alignment: Alignment.center, children: [
              Icon(icon, size: 19, color: onTap == null ? muted.withValues(alpha: 0.4) : muted),
              if (badge > 0)
                Positioned(
                  top: 2,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(color: context.status.danger, borderRadius: BorderRadius.circular(99)),
                    child: Text(
                      badge > 99 ? '${formatNumber(99)}+' : formatNumber(badge),
                      style: context.text.labelSmall?.copyWith(color: context.isDark ? Colors.black : Colors.white, fontSize: 10, height: 1.2, letterSpacing: 0),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Minimize, maximize and close, in Windows' own order, size and shapes.
class _WindowButtons extends StatelessWidget {
  const _WindowButtons({required this.maximizeKey});
  final GlobalKey maximizeKey;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _WindowButton(label: l10n.windowMinimize, glyph: _Glyph.minimize, onTap: NativeWindow.minimize),
      // Windows watches this one itself, for its snap menu, and tells us when
      // the mouse is on it.
      ListenableBuilder(
        listenable: Listenable.merge([NativeWindow.maximized, NativeWindow.maximizeHover]),
        builder: (context, _) => _WindowButton(
          key: maximizeKey,
          label: NativeWindow.maximized.value ? l10n.windowRestore : l10n.windowMaximize,
          glyph: NativeWindow.maximized.value ? _Glyph.restore : _Glyph.maximize,
          hovered: NativeWindow.maximizeHover.value,
          onTap: NativeWindow.toggleMaximize,
        ),
      ),
      _WindowButton(label: l10n.close, glyph: _Glyph.close, onTap: NativeWindow.close),
    ]);
  }
}

enum _Glyph { minimize, maximize, restore, close }

class _WindowButton extends StatefulWidget {
  const _WindowButton({super.key, required this.label, required this.glyph, required this.onTap, this.hovered = false});
  final String label;
  final _Glyph glyph;
  final VoidCallback onTap;
  final bool hovered;

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    final over = _over || widget.hovered;
    final closing = widget.glyph == _Glyph.close && over;
    final ink = context.colors.onSurface;
    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        onEnter: (_) => setState(() => _over = true),
        onExit: (_) => setState(() => _over = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: ColoredBox(
            color: closing ? const Color(0xFFC42B1C) : (over ? ink.withValues(alpha: 0.08) : Colors.transparent),
            child: SizedBox(
              width: 46,
              height: WindowBar.height,
              child: Center(child: CustomPaint(size: const Size.square(10), painter: _GlyphPainter(widget.glyph, closing ? Colors.white : ink))),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);
  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final w = size.width;
    switch (glyph) {
      case _Glyph.minimize:
        canvas.drawLine(Offset(0, w / 2 + 0.5), Offset(w, w / 2 + 0.5), pen);
      case _Glyph.maximize:
        canvas.drawRRect(RRect.fromLTRBR(0.5, 0.5, w - 0.5, w - 0.5, const Radius.circular(1)), pen);
      case _Glyph.restore:
        canvas
          ..drawRRect(RRect.fromLTRBR(0.5, 2.5, w - 2.5, w - 0.5, const Radius.circular(1)), pen)
          ..drawPath(
            Path()
              ..moveTo(2.5, 2.5)
              ..lineTo(2.5, 0.5)
              ..lineTo(w - 0.5, 0.5)
              ..lineTo(w - 0.5, w - 2.5)
              ..lineTo(w - 2.5, w - 2.5),
            pen,
          );
      case _Glyph.close:
        pen.isAntiAlias = true;
        canvas
          ..drawLine(Offset.zero, Offset(w, w), pen)
          ..drawLine(Offset(w, 0), Offset(0, w), pen);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color;
}
