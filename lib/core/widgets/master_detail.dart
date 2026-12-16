import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';

/// A list with its open record beside it once there is room for both
/// (docs/UI_UX.md §3: lists become master–detail on desktop).
///
/// Below [Layout.split] it is just [master], and rows open their record as a
/// page, exactly as on a phone. Rows don't need to know which: they call
/// [MasterDetail.open] with the record's id and its page route.
class MasterDetail extends StatefulWidget {
  const MasterDetail({super.key, required this.master, required this.detail, required this.placeholder, this.detailWidth = 460});

  final Widget master;

  /// The record's own screen, shown in the pane.
  final Widget Function(String id) detail;

  /// The pane before anything is picked.
  final Widget placeholder;
  final double detailWidth;

  /// Opens record [id]: in the pane beside the list when there is one,
  /// otherwise as the page at [route].
  static Future<void> open(BuildContext context, {required String id, required String route}) async {
    final scope = context.getInheritedWidgetOfExactType<_MasterDetailScope>();
    if (scope != null && scope.split) {
      scope.state._select(id);
      return;
    }
    await context.push(route);
  }

  /// The pane's close button, for the record's own app bar; null as a page.
  static Widget? closeButton(BuildContext context) {
    final pane = context.getInheritedWidgetOfExactType<_PaneScope>();
    return pane == null ? null : IconButton(onPressed: pane.onClose, icon: const Icon(Icons.close, size: 20));
  }

  /// The record open in the pane, so its row can show it is the one.
  static String? selectedOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_MasterDetailScope>()?.selected;

  /// Whether the list shares the screen with a pane: rows then take their
  /// table layout.
  static bool isSplit(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_MasterDetailScope>()?.split ?? false;

  /// Empties the pane if it shows record [id], e.g. one just deleted from
  /// its row in the list.
  static void forget(BuildContext context, String id) {
    final scope = context.getInheritedWidgetOfExactType<_MasterDetailScope>();
    if (scope != null && scope.selected == id) scope.state._select(null);
  }

  /// Closes the record [context] shows, e.g. once it is deleted: empties the
  /// pane, or pops the page.
  static void close(BuildContext context) {
    final pane = context.getInheritedWidgetOfExactType<_PaneScope>();
    if (pane != null) {
      pane.onClose();
      return;
    }
    context.pop();
  }

  @override
  State<MasterDetail> createState() => _MasterDetailState();
}

class _MasterDetailState extends State<MasterDetail> {
  // Keeps the list's state (scroll, loaded pages, filters) when the window
  // crosses the split width and the list moves into or out of the row.
  final _masterKey = GlobalKey();
  String? _selected;

  void _select(String? id) {
    if (id == _selected) return;
    setState(() => _selected = id);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final split = constraints.maxWidth >= Layout.split;
      final master = KeyedSubtree(key: _masterKey, child: widget.master);
      if (!split) return _MasterDetailScope(state: this, split: false, selected: null, child: master);
      final id = _selected;
      final reduce = context.reduceMotion;
      return _MasterDetailScope(
        state: this,
        split: true,
        selected: id,
        child: Row(
          children: [
            Expanded(child: master),
            if (id != null) VerticalDivider(width: 1, thickness: 1, color: context.palette.hairline),
            if (id != null) SizedBox(
              width: widget.detailWidth,
              child: ClipRect(
                // The record slides in a little from the list's side as it
                // fades up, so the eye follows the click across.
                child: AnimatedSwitcher(
                  duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(-0.04, 0), end: Offset.zero).animate(animation),
                      child: child,
                    ),
                  ),
                  child: id == null
                      ? KeyedSubtree(key: const ValueKey('<none>'), child: widget.placeholder)
                      : _PaneScope(key: ValueKey(id), onClose: () => _select(null), child: widget.detail(id)),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _MasterDetailScope extends InheritedWidget {
  const _MasterDetailScope({required this.state, required this.split, required this.selected, required super.child});
  final _MasterDetailState state;
  final bool split;
  final String? selected;

  @override
  bool updateShouldNotify(_MasterDetailScope old) => old.split != split || old.selected != selected;
}

/// Marks a record shown in the pane, for [MasterDetail.close].
class _PaneScope extends InheritedWidget {
  const _PaneScope({super.key, required this.onClose, required super.child});
  final VoidCallback onClose;

  @override
  bool updateShouldNotify(_PaneScope old) => false;
}
