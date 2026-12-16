import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/providers.dart';
import '../core/widgets/common.dart';
import '../l10n/l10n.dart';
import 'app_frame.dart';
import 'theme.dart';
import 'window_bar.dart';

/// Keys for a shop on a computer (the owner's pick, 2026-12-15): F2 or
/// Ctrl+N a new sale, Ctrl+K or / search, Ctrl+S the page's main button
/// (its save), Esc back from a page, F5 everything read again, F1 this list
/// ([showKeyboardShortcuts]).
///
/// It sits above the router, beside [AppFrame], so it hears a key from
/// whatever page has the focus; a key the page uses itself (Esc in a
/// dialog, a menu or a field's suggestions) never gets here.
///
/// A form that lets go of its field ("which kind?" after the amount) can leave
/// the focus above the whole app, where no widget hears a key: what nothing
/// in the app answered comes here as well.
class KeyboardShortcuts extends ConsumerStatefulWidget {
  const KeyboardShortcuts({super.key, required this.router, required this.child});
  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<KeyboardShortcuts> createState() => _KeyboardShortcutsState();
}

class _KeyboardShortcutsState extends ConsumerState<KeyboardShortcuts> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addLateKeyEventHandler(_onKey);
  }

  @override
  void dispose() {
    FocusManager.instance.removeLateKeyEventHandler(_onKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: (_, event) => _onKey(event),
        child: widget.child,
      );

  GoRouter get router => widget.router;
  String get _path => router.routerDelegate.currentConfiguration.uri.path;

  KeyEventResult _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    // Signing in, the lock, the store picker: none of these apply there.
    if (ref.read(sessionProvider).status != SessionStatus.ready || barePages.contains(_path)) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    final ctrl = keys.isControlPressed || keys.isMetaPressed;
    final key = event.logicalKey;
    final focus = FocusManager.instance.primaryFocus?.context;
    final typing = focus?.findAncestorStateOfType<EditableTextState>() != null;

    void open(String route) {
      if (_path != route) router.push(route);
    }

    if (key == LogicalKeyboardKey.f2 || (ctrl && key == LogicalKeyboardKey.keyN)) {
      if (!(ref.read(storeProvider)?.can('sales', 'create') ?? false)) return KeyEventResult.ignored;
      open('/pos');
      return KeyEventResult.handled;
    }
    if ((ctrl && key == LogicalKeyboardKey.keyK) || (!ctrl && !typing && key == LogicalKeyboardKey.slash)) {
      open('/search');
      return KeyEventResult.handled;
    }
    if (ctrl && key == LogicalKeyboardKey.keyS) {
      BottomActionBar.pressMain();
      // Handled either way: a browser would offer to save the page.
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f5) {
      refreshShop(ref);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f1) {
      final context = router.routerDelegate.navigatorKey.currentContext;
      if (context != null) showKeyboardShortcuts(context, canSell: ref.read(storeProvider)?.can('sales', 'create') ?? false);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      // A dialog, sheet or menu closes itself; a tab has nothing behind it
      // (its own back would offer to leave the app).
      if (focus != null && ModalRoute.of(focus) is PopupRoute) return KeyEventResult.ignored;
      if (!router.canPop()) return KeyEventResult.ignored;
      // As the phone's back: a page with unsaved changes still asks first.
      router.routerDelegate.popRoute();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }
}

/// The list of keys, from F1.
Future<void> showKeyboardShortcuts(BuildContext context, {required bool canSell}) {
  final l10n = context.l10n;
  final rows = [
    if (canSell) (['F2', 'Ctrl + N'], l10n.newSale),
    (['Ctrl + K', '/'], l10n.search),
    (['Ctrl + S'], l10n.shortcutSave),
    (['Esc'], l10n.shortcutBack),
    (['F5'], l10n.refresh),
    (['F1'], l10n.shortcutHelp),
  ];
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.keyboardShortcuts),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (keys, label) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.xs),
              child: Row(children: [
                Expanded(child: Text(label)),
                const SizedBox(width: Insets.md),
                Wrap(spacing: Insets.xs, children: [for (final key in keys) KeyCap(key)]),
              ]),
            ),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.close))],
    ),
  );
}

/// A key as printed on the keyboard ("Ctrl + K"), for hints beside controls.
class KeyCap extends StatelessWidget {
  const KeyCap(this.label, {super.key, this.onHero = false});
  final String label;

  /// On the brand gradient (the sidebar's New sale).
  final bool onHero;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: onHero ? Colors.white.withValues(alpha: 0.18) : context.palette.canvas,
            borderRadius: BorderRadius.circular(Radii.sm),
            border: Border.all(color: onHero ? Colors.white.withValues(alpha: 0.35) : context.palette.hairline),
          ),
          child: Text(label, style: context.text.labelSmall?.copyWith(color: onHero ? Colors.white : context.palette.muted, fontWeight: FontWeight.w600)),
        ),
      );
}
