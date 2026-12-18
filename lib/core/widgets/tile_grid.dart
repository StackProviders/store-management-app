import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../utils/money.dart';
import 'common.dart';

/// Tiles in rows of equal width: Home's quick actions and the More page.
///
/// Four to a row on a phone, 320 wide included (three once the text is
/// large, two past 1.6×); on a wider screen as many as fit at about 96pt
/// each. With [balance], rows are evened out so no tile is left alone on the
/// last one; without it every row keeps the same tile width, so grids stacked
/// one above another line up. Tiles in a row share a height.
///
/// Every name is set at one size ([LabelFit]), on one line when the grid can
/// manage that at a size still easy to read; otherwise on up to two lines,
/// with room for two kept under every icon, so icons and names line up
/// across a row whichever names wrap.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.tiles, required this.labels, this.sizeWith, this.balance = true, this.animate = true, this.phoneColumns = 4, this.fillLastRow = false})
      : assert(tiles.length == labels.length);

  final List<Widget> tiles;

  /// What each tile says, in [tiles]' order, to set them all at one size.
  final List<String> labels;

  /// The names to size by when other grids share this one's size (More's
  /// two groups, one above the other); [labels] otherwise.
  final List<String>? sizeWith;
  final bool balance;
  final bool animate;

  /// Tiles to a row on a phone at normal text size: Home's six shop tiles
  /// are three to a row, so they stay big (StockDesk's approved Home).
  final int phoneColumns;

  /// A last row with fewer tiles as wide as the others, rather than ending in
  /// an empty place.
  final bool fillLastRow;

  static const gap = Insets.sm;

  static int columns(BuildContext context, double width, int count, {bool balance = true, int phoneColumns = 4}) {
    final scale = context.textScale;
    if (width < 560) {
      if (scale > 1.6) return 2;
      if (scale > 1.3) return math.min(3, phoneColumns);
      return phoneColumns;
    }
    final fit = math.max(2, ((width + gap) / (96 * scale + gap)).floor());
    if (!balance) return fit;
    final columns = fit.clamp(2, math.max(2, count));
    final rows = (count / columns).ceil();
    return (count / rows).ceil();
  }

  @override
  Widget build(BuildContext context) {
    if (tiles.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, constraints) {
      final perRow = columns(context, constraints.maxWidth, tiles.length, balance: balance, phoneColumns: phoneColumns);
      final width = (constraints.maxWidth - gap * (perRow - 1)) / perRow;
      final fit = LabelFit.of(context, sizeWith ?? labels, room: width - MenuTile.sidePadding * 2, style: MenuTile.labelStyle(context));
      final rows = <Widget>[];
      for (var start = 0; start < tiles.length; start += perRow) {
        final row = tiles.sublist(start, math.min(start + perRow, tiles.length));
        rows.add(IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < (fillLastRow ? row.length : perRow); i++) ...[
                if (i > 0) const SizedBox(width: gap),
                Expanded(child: i < row.length ? TileCell(width: width, label: fit, child: row[i]) : const SizedBox.shrink()),
              ],
            ],
          ),
        ));
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: gap),
            animate ? FadeSlideIn(index: i, child: rows[i]) : rows[i],
          ],
        ],
      );
    });
  }
}

/// The [TileGrid] cell a tile sits in: its width, and how the grid sets the
/// names. Rows share a height through `IntrinsicHeight`, which a
/// `LayoutBuilder` can't answer, so the grid says this instead of each tile
/// measuring it.
class TileCell extends InheritedWidget {
  const TileCell({super.key, required this.width, required this.label, required super.child});
  final double width;
  final LabelFit label;

  static TileCell? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TileCell>();

  @override
  bool updateShouldNotify(TileCell oldWidget) => oldWidget.width != width || oldWidget.label != label;
}

/// One size for a set of short names side by side (a grid's tiles, Home's
/// figures), so they read as a row of equals rather than each at a size of
/// its own.
///
/// One line when every name fits across [room] at no less than [minOneLine]
/// of [style]'s size: "Payment out" and "New purchase" side by side on a
/// 360-wide phone. Smaller than that is hard to read, so past it the names
/// are set at that smallest size, where most still fit on one line ("Purchase
/// returns" on a 411-wide phone), and the rest wrap between words onto two
/// (shrunk further only if a single word needs it, to [minWords] at most, so
/// no word is split). Every name then has a two-line area ([minHeight]) and
/// sits in its middle, so all tiles are one height and a one-line name sits
/// level with a two-line one beside it.
@immutable
class LabelFit {
  const LabelFit(this.style, {this.lines = 1, this.minHeight = 0});

  final TextStyle style;

  /// 1, or 2 when some name wraps.
  final int lines;

  /// Room kept for [lines] lines, the same in every tile.
  final double minHeight;

  static const minOneLine = 0.8;
  static const minWords = 0.72;

  static LabelFit of(BuildContext context, Iterable<String> labels, {required double room, required TextStyle style}) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    if (!room.isFinite || room <= 0) return LabelFit(base);
    var line = 1.0;
    var word = 1.0;
    for (final label in labels) {
      line = math.min(line, room / _width(label, base, scaler, direction));
      word = math.min(word, room / WordFitText.widestWord(label, base, scaler, direction));
    }
    if (line >= 1) return LabelFit(base);
    // A hair under the exact ratio, so rounding never pushes a name back
    // over by a pixel.
    if (line * 0.98 >= minOneLine) return LabelFit(_scaled(base, line * 0.98));
    final wrapped = _scaled(base, math.max(minWords, math.min(minOneLine, word * 0.98)));
    return LabelFit(wrapped, lines: 2, minHeight: _height(wrapped, scaler, direction, 2));
  }

  /// How high the highest of [labels] is, set like this across [room]: each
  /// as it is written, because a Bangla line is higher than an English one.
  double height(BuildContext context, Iterable<String> labels, double room) {
    var height = minHeight;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 2,
      )..layout(maxWidth: math.max(0, room));
      height = math.max(height, painter.height);
      painter.dispose();
    }
    return height.ceilToDouble();
  }

  static TextStyle _scaled(TextStyle style, double factor) => style.copyWith(fontSize: (style.fontSize ?? 14) * factor);

  static double _width(String text, TextStyle style, TextScaler scaler, TextDirection direction) {
    final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: direction, textScaler: scaler, maxLines: 1)..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  static double _height(TextStyle style, TextScaler scaler, TextDirection direction, int lines) {
    final painter = TextPainter(
      text: TextSpan(text: List.filled(lines, 'Ag').join('\n'), style: style),
      textDirection: direction,
      textScaler: scaler,
    )..layout();
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// The name, at this size, in the middle of the room kept for it.
  Widget text(String label, {TextAlign textAlign = TextAlign.center, AlignmentGeometry alignment = Alignment.center, Color? color}) =>
      ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Align(
          alignment: alignment,
          heightFactor: 1,
          child: Text(
            label,
            // Two lines even when one is planned: a name the sums got a hair
            // wrong wraps rather than losing its end to an ellipsis.
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: textAlign,
            style: color == null ? style : style.copyWith(color: color),
          ),
        ),
      );

  @override
  bool operator ==(Object other) => other is LabelFit && other.style == style && other.lines == lines && other.minHeight == minHeight;

  @override
  int get hashCode => Object.hash(style, lines, minHeight);
}

/// One tile of a [TileGrid]: a card with a tinted icon and its name under
/// it, set as the grid decides ([LabelFit]). Icon and name keep to the top,
/// so they line up across a row. A count (pending online orders) sits on the
/// icon's corner.
class MenuTile extends StatelessWidget {
  const MenuTile({super.key, required this.icon, required this.color, required this.label, required this.onTap, this.onLongPress, this.badge = 0});

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final int badge;

  /// The card's padding either side of the name.
  static const sidePadding = 3.0;

  /// How high tiles [width] wide are when [fit] sets their [labels], for a
  /// grid that places its tiles itself.
  static double height(BuildContext context, LabelFit fit, Iterable<String> labels, double width) =>
      Insets.md * 2 + 40 + Insets.sm + fit.height(context, labels, width - sidePadding * 2);

  /// The names' size before [LabelFit] fits them.
  static TextStyle labelStyle(BuildContext context) =>
      context.text.labelMedium!.copyWith(fontSize: 12, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: 0, color: context.colors.onSurface);

  @override
  Widget build(BuildContext context) {
    final cell = TileCell.of(context);
    return Semantics(
      button: true,
      child: Pressable(
        onTap: onTap,
        onLongPress: onLongPress,
        haptic: true,
        scale: 0.96,
        child: AppCard(
          radius: Radii.lg,
          padding: const EdgeInsets.fromLTRB(sidePadding, Insets.md, sidePadding, Insets.md),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconTile(icon, color: color, size: 40, radius: 13, iconSize: 20),
                  if (badge > 0)
                    PositionedDirectional(
                      top: -6,
                      end: -10,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 20),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: context.status.danger,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: context.palette.card, width: 2),
                        ),
                        child: Text(
                          badge > 99 ? '${formatNumber(99)}+' : formatNumber(badge),
                          textAlign: TextAlign.center,
                          style: context.text.labelSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: Insets.sm),
              // Outside a grid, on its own, it fits itself.
              if (cell == null) WordFitText(label, style: labelStyle(context)) else cell.label.text(label),
            ],
          ),
        ),
      ),
    );
  }
}

/// A short label that wraps only between words: when its longest word would
/// not fit across the space it has (a narrow tile, large text, a long Bangla
/// word), the text is set a little smaller rather than split mid-word.
/// Shrinks to [minScale] of its size at most; past that it would rather wrap.
class WordFitText extends StatelessWidget {
  const WordFitText(this.text, {super.key, this.style, this.maxLines = 2, this.textAlign = TextAlign.center, this.minScale = 0.72, this.width});

  final String text;

  /// The room the text has, when the caller knows it; otherwise it is
  /// measured (which can't be done inside an `IntrinsicHeight`).
  final double? width;
  final TextStyle? style;
  final int maxLines;
  final TextAlign textAlign;
  final double minScale;

  /// Width of the widest word of [text] in [style], as it would be drawn.
  static double widestWord(String text, TextStyle style, TextScaler scaler, TextDirection direction) {
    var widest = 0.0;
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final painter = TextPainter(text: TextSpan(text: word, style: style), textDirection: direction, textScaler: scaler, maxLines: 1)..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    return widest;
  }

  Widget _fit(BuildContext context, double room) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    var fitted = base;
    if (room.isFinite && room > 0) {
      final widest = widestWord(text, base, MediaQuery.textScalerOf(context), Directionality.of(context));
      if (widest > room) {
        // A hair under the exact ratio, so rounding never pushes the word
        // back over by a pixel.
        final factor = math.max(minScale, room / widest * 0.98);
        fitted = base.copyWith(fontSize: (base.fontSize ?? 14) * factor);
      }
    }
    return Text(text, style: fitted, maxLines: maxLines, overflow: TextOverflow.ellipsis, textAlign: textAlign);
  }

  @override
  Widget build(BuildContext context) {
    final known = width;
    if (known != null) return _fit(context, known);
    return LayoutBuilder(builder: (context, constraints) => _fit(context, constraints.maxWidth));
  }
}
