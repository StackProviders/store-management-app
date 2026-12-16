import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'in_front.dart';
import 'master_detail.dart';

/// One column of a desktop table: [flex] shares what is left, [width] is
/// fixed. Header and rows read the same list, so they line up.
class TableCol {
  const TableCol(this.label, {this.flex = 0, this.width = 0, this.end = false, this.onSort});
  final String label;
  final int flex;
  final double width;

  /// Figures line up on the right.
  final bool end;

  /// Opens the choice of order, where the mouse is: the title then carries a
  /// small arrow.
  final void Function(Offset at)? onSort;

  Widget _place(Widget cell) {
    final placed = Align(alignment: end ? Alignment.centerRight : Alignment.centerLeft, child: cell);
    return flex > 0 ? Expanded(flex: flex, child: placed) : SizedBox(width: width, child: placed);
  }
}

const _rowPadding = EdgeInsets.symmetric(horizontal: Insets.lg);

/// The column titles above a desktop list.
class TableHead extends StatelessWidget {
  const TableHead(this.columns, {super.key});
  final List<TableCol> columns;

  @override
  Widget build(BuildContext context) {
    final style = context.text.labelMedium?.copyWith(color: context.palette.muted, fontWeight: FontWeight.w700);
    return Padding(
      // The rows' own padding, and the width of their mark.
      padding: _rowPadding.add(const EdgeInsets.fromLTRB(3, Insets.sm, 0, Insets.sm)),
      child: Row(children: [
        for (final column in columns)
          column._place(switch (column.onSort) {
            null => Text(column.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
            final sort => Semantics(
                button: true,
                child: InkWell(
                  onTapUp: (details) => sort(details.globalPosition),
                  borderRadius: BorderRadius.circular(Radii.sm),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(child: Text(column.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
                    Icon(AppIcons.expandMore, size: 12, color: context.palette.muted),
                  ]),
                ),
              ),
          }),
      ]),
    );
  }
}

/// One record as a line of a desktop list (the owner's yes, 2026-12-17): the
/// same on Items, Sales, Parties, Purchases, Payments and Expenses.
///
/// - a click opens it, beside the list when there is room ([MasterDetail]);
/// - up and down go through the lines, Enter opens one, and while a record is
///   open beside the list it follows them; from a search box, down goes to
///   the first line ([focusFirst]);
/// - a right click opens what can be done with it ([onMenu]).
class TableLine extends StatefulWidget {
  const TableLine({
    super.key,
    required this.id,
    required this.columns,
    required this.cells,
    required this.onOpen,
    this.onMenu,
    this.tint,
    this.height = 52,
  });

  final String id;
  final List<TableCol> columns;
  final List<Widget> cells;
  final VoidCallback onOpen;

  /// Opens the line's menu where the mouse is.
  final void Function(Offset at)? onMenu;

  /// Laid over the row, e.g. a draft's.
  final Color? tint;
  final double height;

  /// To the first line on screen; false when there is none.
  static bool focusFirst() {
    double top(_TableLineState line) => (line.context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero).dy;
    final lines = _TableLineState._shown.where((line) => line.mounted && isInFront(line.context)).toList()
      ..sort((a, b) => top(a).compareTo(top(b)));
    final first = lines.where((line) => top(line) > 0).firstOrNull;
    if (first == null) return false;
    first._focus.requestFocus();
    return true;
  }

  @override
  State<TableLine> createState() => _TableLineState();
}

class _TableLineState extends State<TableLine> {
  static final _shown = <_TableLineState>{};
  final _focus = FocusNode();
  Timer? _follow;
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _shown.add(this);
  }

  @override
  void dispose() {
    _shown.remove(this);
    _follow?.cancel();
    _focus.dispose();
    super.dispose();
  }

  /// Reached with the arrow keys while a record is open beside the list: this
  /// one takes its place, once the keys rest on it.
  void _focused(bool focused) {
    _follow?.cancel();
    setState(() => _hasFocus = focused);
    if (!focused || FocusManager.instance.highlightMode != FocusHighlightMode.traditional) return;
    final open = MasterDetail.openIn(context);
    if (open == null || open == widget.id) return;
    _follow = Timer(const Duration(milliseconds: 180), () {
      if (mounted && _focus.hasPrimaryFocus) widget.onOpen();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final selected = MasterDetail.selectedOf(context) == widget.id;
    final plain = widget.tint == null ? palette.card : Color.alphaBlend(widget.tint!, palette.card);
    final keysHere = _hasFocus && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected
            ? context.colors.primaryContainer.withValues(alpha: context.isDark ? 0.35 : 0.55)
            : (keysHere ? Color.alphaBlend(Theme.of(context).focusColor, plain) : plain),
        child: InkWell(
          focusNode: _focus,
          // Drawn below, with the row: the open one keeps its own colour.
          focusColor: Colors.transparent,
          onFocusChange: _focused,
          onTap: () {
            _focus.requestFocus();
            widget.onOpen();
          },
          onSecondaryTapUp: widget.onMenu == null ? null : (details) => widget.onMenu!(details.globalPosition),
          child: Container(
            constraints: BoxConstraints(minHeight: context.scaled(widget.height)),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: selected ? context.colors.primary : Colors.transparent, width: 3),
                bottom: BorderSide(color: palette.hairline),
              ),
            ),
            padding: _rowPadding,
            // A button in a line is for the mouse; the keys go line by line.
            child: ExcludeFocus(
              child: Row(children: [for (final (i, column) in widget.columns.indexed) column._place(widget.cells[i])]),
            ),
          ),
        ),
      ),
    );
  }
}
