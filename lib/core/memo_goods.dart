import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import 'shop_types.dart' show ShopTypeId;

part 'memo_goods_data.dart';

/// One thing a shop sells, as the small line picture a memo prints under its
/// heading (NEXT_TASKS ৫৫). The website draws the same ones
/// (store-management `lib/memo-goods.ts`); both come from
/// `tool/make_memo_goods.py`.
@immutable
class MemoGood {
  const MemoGood(this.key, {required this.bn, required this.en, required this.types, required this.path, this.stroke = false});

  /// What the shop's settings keep (`invoiceSettings.goods[].icon`).
  final String key;
  final String bn;
  final String en;

  /// The kinds of shop it is offered to first; none for the general ones.
  final List<ShopTypeId> types;

  /// An SVG path on a 256 square, in absolute M, L, Q, C and Z: an outline to
  /// fill, or with [stroke] lines to draw 16 wide.
  final String path;
  final bool stroke;

  static const all = _goods;

  static final _byKey = {for (final good in _goods) good.key: good};

  /// Null for a picture from a newer app: its name still prints.
  static MemoGood? of(String key) => _byKey[key];

  String name(AppLocalizations l10n) => l10n.localeName.startsWith('bn') ? bn : en;

  /// The picture as a small SVG file in [color] (`#rrggbb`), for the PDF.
  String svg(String color) => '<svg viewBox="0 0 256 256" xmlns="http://www.w3.org/2000/svg"><path d="$path" '
      '${stroke ? 'fill="none" stroke="$color" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"' : 'fill="$color"'}/></svg>';
}

/// [good] on the screen, in the colour of the text around it unless given.
class MemoGoodPicture extends StatelessWidget {
  const MemoGoodPicture(this.good, {super.key, this.size = 28, this.color});

  final MemoGood good;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size.square(size),
          painter: _GoodPainter(good, color ?? DefaultTextStyle.of(context).style.color ?? const Color(0xFF000000)),
        ),
      );
}

class _GoodPainter extends CustomPainter {
  const _GoodPainter(this.good, this.color);

  final MemoGood good;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (good.stroke) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
    }
    canvas
      ..scale(size.width / 256)
      ..drawPath(memoGoodPath(good), paint);
  }

  @override
  bool shouldRepaint(_GoodPainter old) => old.good != good || old.color != color;
}

final _paths = <String, Path>{};

/// [MemoGood.path] for a canvas, read once.
Path memoGoodPath(MemoGood good) => _paths[good.key] ??= _parse(good.path);

Path _parse(String d) {
  final path = Path();
  for (final match in RegExp('([MLQCZ])([^MLQCZ]*)').allMatches(d)) {
    final n = [for (final number in match[2]!.trim().split(' ')) if (number.isNotEmpty) double.parse(number)];
    switch (match[1]) {
      case 'M':
        path.moveTo(n[0], n[1]);
      case 'L':
        path.lineTo(n[0], n[1]);
      case 'Q':
        path.quadraticBezierTo(n[0], n[1], n[2], n[3]);
      case 'C':
        path.cubicTo(n[0], n[1], n[2], n[3], n[4], n[5]);
      default:
        path.close();
    }
  }
  return path;
}
