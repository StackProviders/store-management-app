import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Which of the two columns a [BalancedCell] would rather be in.
enum ColumnSide { left, right }

/// Two columns that end at about the same height whatever is in them, so
/// neither leaves an empty side (the owner, 2026-12-18: "যেরকমই ডাটা থাক").
///
/// Each [BalancedCell] is measured as it is now and placed in the way that
/// leaves the smallest difference, keeping the sides they would rather have
/// when that is nearly as good. Cells that can grow then show more to fill
/// what is left. When the shop has too little for two columns, [BalancedCell
/// .spans] goes under both, or everything takes the full width in one column.
///
/// The cells are in the order of a phone's single column; a column keeps it.
/// A cell of no height takes no part.
class BalancedColumns extends MultiChildRenderObjectWidget {
  const BalancedColumns({super.key, required List<BalancedCell> super.children, required this.gap, this.leftShare = 0.6, this.settled = true});

  final double gap;

  /// The left column's part of the width.
  final double leftShare;

  /// False while some cells still load: the two columns stay then, rather
  /// than everything moving twice.
  final bool settled;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBalancedColumns(gap, leftShare, settled);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) {
    (renderObject as _RenderBalancedColumns)
      ..gap = gap
      ..leftShare = leftShare
      ..settled = settled;
  }
}

/// One card, or one list with its heading, in [BalancedColumns].
class BalancedCell extends ParentDataWidget<_CellData> {
  const BalancedCell({super.key, required this.side, this.fixed = false, this.grows = false, this.spans = false, required super.child});

  final ColumnSide side;

  /// Never in the other column.
  final bool fixed;

  /// Given a height to fill, it shows more ([GrowingRows], [GrowingSpace]).
  final bool grows;

  /// May go under both columns, over the full width.
  final bool spans;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _CellData;
    if (data.side == side && data.fixed == fixed && data.grows == grows && data.spans == spans) return;
    data
      ..side = side
      ..fixed = fixed
      ..grows = grows
      ..spans = spans;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => BalancedColumns;
}

class _CellData extends ContainerBoxParentData<RenderBox> {
  ColumnSide side = ColumnSide.left;
  bool fixed = false;
  bool grows = false;
  bool spans = false;

  /// As tall as it wants to be, and as tall as it can usefully get.
  double natural = 0;
  double most = 0;
}

class _RenderBalancedColumns extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _CellData>, RenderBoxContainerDefaultsMixin<RenderBox, _CellData> {
  _RenderBalancedColumns(this._gap, this._leftShare, this._settled);

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _leftShare;
  set leftShare(double value) {
    if (value == _leftShare) return;
    _leftShare = value;
    markNeedsLayout();
  }

  bool _settled;
  set settled(bool value) {
    if (value == _settled) return;
    _settled = value;
    markNeedsLayout();
  }

  /// What a worse look costs, in points of uneven columns: a cell away from
  /// its side, the spanning cell under both, and no columns at all.
  static const _moved = 40.0, _spanned = 40.0, _stacked = 150.0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CellData) child.parentData = _CellData();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final left = ((width - _gap) * _leftShare).floorToDouble();
    final right = width - _gap - left;
    double widthOf(ColumnSide side) => side == ColumnSide.left ? left : right;

    final cells = <RenderBox>[];
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _CellData;
      final column = BoxConstraints.tightFor(width: widthOf(data.side));
      child.layout(column, parentUsesSize: true);
      data
        ..offset = Offset.zero
        ..natural = child.size.height
        ..most = child.size.height;
      if (data.grows) {
        child.layout(column.copyWith(maxHeight: 10000), parentUsesSize: true);
        data.most = math.max(data.natural, child.size.height);
      }
      if (data.most > 0) cells.add(child);
    }
    _CellData of(RenderBox cell) => cell.parentData! as _CellData;

    // Every way to place the ones that may move, with and without the
    // spanning cell under both columns.
    final free = [for (final cell in cells) if (!of(cell).fixed && !of(cell).spans) cell].take(12).toList();
    final spanning = [for (final cell in cells) if (of(cell).spans) cell];
    var best = double.infinity, bestMask = 0, bestSpans = false;
    for (final spans in [false, if (_settled && spanning.isNotEmpty) true]) {
      for (var mask = 0; mask < 1 << free.length; mask++) {
        var heights = (0.0, 0.0), room = (0.0, 0.0);
        var moves = 0;
        for (final cell in cells) {
          final data = of(cell);
          if (spans && data.spans) continue;
          final i = free.indexOf(cell);
          final moved = i >= 0 && mask & (1 << i) != 0;
          if (moved) moves++;
          final toLeft = (data.side == ColumnSide.left) != moved;
          final extra = data.most - data.natural;
          heights = toLeft ? (heights.$1 + data.natural, heights.$2) : (heights.$1, heights.$2 + data.natural);
          room = toLeft ? (room.$1 + extra, room.$2) : (room.$1, room.$2 + extra);
        }
        final uneven = (heights.$1 - heights.$2).abs();
        final grown = math.min(uneven, heights.$1 < heights.$2 ? room.$1 : room.$2);
        // Growing is a good answer, but the cells' own sizes are a better one.
        final cost = uneven - grown + grown * 0.1 + moves * _moved + (spans ? _spanned : 0);
        if (cost < best) (best, bestMask, bestSpans) = (cost, mask, spans);
      }
    }

    if (_settled && best > _stacked) {
      var y = 0.0;
      for (final cell in cells) {
        cell.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
        of(cell).offset = Offset(0, y);
        y += cell.size.height;
      }
      size = constraints.constrain(Size(width, y));
      return;
    }

    final columns = (<RenderBox>[], <RenderBox>[]);
    for (final cell in cells) {
      if (bestSpans && of(cell).spans) continue;
      final i = free.indexOf(cell);
      final moved = i >= 0 && bestMask & (1 << i) != 0;
      final side = (of(cell).side == ColumnSide.left) != moved ? ColumnSide.left : ColumnSide.right;
      cell.layout(BoxConstraints.tightFor(width: widthOf(side)), parentUsesSize: true);
      (side == ColumnSide.left ? columns.$1 : columns.$2).add(cell);
    }
    double height(List<RenderBox> column) => column.fold(0, (sum, cell) => sum + cell.size.height);

    // The shorter column's own lists show more, the last one first.
    final (leftHeight, rightHeight) = (height(columns.$1), height(columns.$2));
    final shorter = leftHeight < rightHeight ? columns.$1 : columns.$2;
    final shorterWidth = leftHeight < rightHeight ? left : right;
    var rest = (leftHeight - rightHeight).abs();
    for (final cell in shorter.reversed) {
      if (rest <= 0) break;
      if (!of(cell).grows) continue;
      final before = cell.size.height;
      cell.layout(BoxConstraints.tightFor(width: shorterWidth).copyWith(maxHeight: before + rest), parentUsesSize: true);
      rest -= cell.size.height - before;
    }

    for (final (column, x) in [(columns.$1, 0.0), (columns.$2, left + _gap)]) {
      var y = 0.0;
      for (final cell in column) {
        of(cell).offset = Offset(x, y);
        y += cell.size.height;
      }
    }
    var bottom = math.max(height(columns.$1), height(columns.$2));
    if (bestSpans) {
      for (final cell in spanning) {
        cell.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
        of(cell).offset = Offset(0, bottom);
        bottom += cell.size.height;
      }
    }
    size = constraints.constrain(Size(width, bottom));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);
}

/// Rows of a list: the first [min] of them, or as many as fit when a
/// [BalancedColumns] offers a height to fill. A row that does not fit is not
/// drawn, read out, or reached with the keyboard.
class GrowingRows extends StatefulWidget {
  const GrowingRows({super.key, this.min = 5, required this.children});

  final int min;
  final List<Widget> children;

  @override
  State<GrowingRows> createState() => _GrowingRowsState();
}

class _GrowingRowsState extends State<GrowingRows> {
  late final _shown = ValueNotifier(widget.min);

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _GrowingRows(
        min: widget.min,
        shown: _shown,
        children: [
          for (final (i, row) in widget.children.indexed)
            ValueListenableBuilder(
              valueListenable: _shown,
              builder: (context, shown, child) => ExcludeFocus(excluding: i >= shown, child: child!),
              child: row,
            ),
        ],
      );
}

class _GrowingRows extends MultiChildRenderObjectWidget {
  const _GrowingRows({required this.min, required this.shown, required super.children});

  final int min;
  final ValueNotifier<int> shown;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGrowingRows(min, shown);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) => (renderObject as _RenderGrowingRows).min = min;

  @override
  MultiChildRenderObjectElement createElement() => _GrowingRowsElement(this);
}

/// Rows that are not shown are offstage for the finders of a test too.
class _GrowingRowsElement extends MultiChildRenderObjectElement {
  _GrowingRowsElement(super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) =>
      children.take((renderObject as _RenderGrowingRows).shownRows).forEach(visitor);
}

class _RowData extends ContainerBoxParentData<RenderBox> {}

class _RenderGrowingRows extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _RowData>, RenderBoxContainerDefaultsMixin<RenderBox, _RowData> {
  _RenderGrowingRows(this._min, this._notifier);

  final ValueNotifier<int> _notifier;

  int _min;
  set min(int value) {
    if (value == _min) return;
    _min = value;
    markNeedsLayout();
  }

  int shownRows = 0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowData) child.parentData = _RowData();
  }

  @override
  void performLayout() {
    final row = BoxConstraints.tightFor(width: constraints.maxWidth);
    var y = 0.0, count = 0, full = false;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(row, parentUsesSize: true);
      full = full || (count >= _min && y + child.size.height > (constraints.hasBoundedHeight ? constraints.maxHeight : 0));
      if (full) continue;
      (child.parentData! as _RowData).offset = Offset(0, y);
      y += child.size.height;
      count++;
    }
    shownRows = count;
    size = constraints.constrain(Size(constraints.maxWidth, y));
    if (_notifier.value != count) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (attached) _notifier.value = shownRows;
      });
    }
  }

  Iterable<RenderBox> get _visible => getChildrenAsList().take(shownRows);

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _visible) {
      context.paintChild(child, (child.parentData! as _RowData).offset + offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _visible) {
      final offset = (child.parentData! as _RowData).offset;
      if (result.addWithPaintOffset(offset: offset, position: position, hitTest: (result, at) => child.hitTest(result, position: at))) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) => _visible.forEach(visitor);
}

/// A card with little to say (nothing sold yet): its own size, or stretched
/// up to [most] to fill the height a [BalancedColumns] offers.
class GrowingSpace extends StatelessWidget {
  const GrowingSpace({super.key, this.most = 320, required this.builder});

  final double most;

  /// Told whether it has room to spare.
  final Widget Function(BuildContext context, bool tall) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) return builder(context, false);
        final height = math.min(constraints.maxHeight, most);
        return SizedBox(height: height, child: builder(context, height >= 150));
      });
}
