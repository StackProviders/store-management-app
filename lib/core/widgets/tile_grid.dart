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
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.tiles, this.balance = true, this.animate = true});

  final List<Widget> tiles;
  final bool balance;
  final bool animate;

  static const gap = Insets.sm;

  static int columns(BuildContext context, double width, int count, {bool balance = true}) {
    final scale = context.textScale;
    if (width < 560) {
      if (scale > 1.6) return 2;
      if (scale > 1.3) return 3;
      return 4;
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
      final perRow = columns(context, constraints.maxWidth, tiles.length, balance: balance);
      final width = (constraints.maxWidth - gap * (perRow - 1)) / perRow;
      final rows = <Widget>[];
      for (var start = 0; start < tiles.length; start += perRow) {
        final row = tiles.sublist(start, math.min(start + perRow, tiles.length));
        rows.add(IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < perRow; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                Expanded(child: i < row.length ? TileWidth(width: width, child: row[i]) : const SizedBox.shrink()),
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

/// The width of the [TileGrid] cell a tile sits in. Rows share a height
/// through `IntrinsicHeight`, which a `LayoutBuilder` can't answer, so the
/// grid says the width instead of each tile measuring it.
class TileWidth extends InheritedWidget {
  const TileWidth({super.key, required this.width, required super.child});
  final double width;

  static double? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TileWidth>()?.width;

  @override
  bool updateShouldNotify(TileWidth oldWidget) => oldWidget.width != width;
}

/// One tile of a [TileGrid]: a card with a tinted icon and its whole name
/// under it, on up to two lines. A count (pending online orders) sits on the
/// icon's corner.
class MenuTile extends StatelessWidget {
  const MenuTile({super.key, required this.icon, required this.color, required this.label, required this.onTap, this.badge = 0});

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Pressable(
        onTap: onTap,
        haptic: true,
        scale: 0.96,
        child: AppCard(
          radius: Radii.lg,
          padding: const EdgeInsets.fromLTRB(4, Insets.md, 4, Insets.md),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconTile(icon, color: color, size: 44, radius: 14, iconSize: 22),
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
              WordFitText(
                label,
                // The card's side padding comes off the cell's width.
                width: TileWidth.of(context) == null ? null : TileWidth.of(context)! - 8,
                style: context.text.labelMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.2, color: context.colors.onSurface),
              ),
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
