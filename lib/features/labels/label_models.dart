import 'dart:math' as math;

import '../../core/models/models.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart' show Money;

/// Barcode labels (NEXT_TASKS ৫৮; server lib/labels.ts, API_CONTRACT 3.5).

/// What a label goes on. The keys are the server's; the measures (mm) are
/// only here.
enum LabelPaperKind {
  a4x24('a4_24'),
  a4x30('a4_30'),
  a4x40('a4_40'),
  a4x65('a4_65'),
  a4Custom('a4_custom'),
  roll50x25('roll_50x25'),
  roll38x25('roll_38x25');

  const LabelPaperKind(this.wire);
  final String wire;

  bool get isRoll => this == roll50x25 || this == roll38x25;

  static LabelPaperKind parse(String? wire) => values.firstWhere((kind) => kind.wire == wire, orElse: () => a4x30);
}

/// What a label shows and the paper, the same for the whole shop.
class LabelSettings {
  const LabelSettings({
    this.showShop = true,
    this.showName = true,
    this.showVariant = true,
    this.showPrice = true,
    this.showMrp = false,
    this.showNumber = true,
    this.showDate = true,
    this.paper = LabelPaperKind.a4x30,
    this.columns = 3,
    this.rows = 10,
    this.cutLines = true,
  });

  final bool showShop;
  final bool showName;

  /// Size, colour.
  final bool showVariant;
  final bool showPrice;
  final bool showMrp;

  /// The digits under the bars.
  final bool showNumber;

  /// The day the goods came in, small at the side.
  final bool showDate;
  final LabelPaperKind paper;

  /// For [LabelPaperKind.a4Custom].
  final int columns;
  final int rows;

  /// Lines to cut along; off on ready-cut stickers.
  final bool cutLines;

  static const maxColumns = 8;
  static const maxRows = 25;

  factory LabelSettings.fromJson(Json json) => LabelSettings(
        showShop: json.boolean('showShop', true),
        showName: json.boolean('showName', true),
        showVariant: json.boolean('showVariant', true),
        showPrice: json.boolean('showPrice', true),
        showMrp: json.boolean('showMrp', false),
        showNumber: json.boolean('showNumber', true),
        showDate: json.boolean('showDate', true),
        paper: LabelPaperKind.parse(json.strOrNull('paper')),
        columns: json.integer('columns', 3).clamp(1, maxColumns),
        rows: json.integer('rows', 10).clamp(1, maxRows),
        cutLines: json.boolean('cutLines', true),
      );

  Json toJson() => {
        'showShop': showShop,
        'showName': showName,
        'showVariant': showVariant,
        'showPrice': showPrice,
        'showMrp': showMrp,
        'showNumber': showNumber,
        'showDate': showDate,
        'paper': paper.wire,
        'columns': columns,
        'rows': rows,
        'cutLines': cutLines,
      };

  LabelSettings copyWith({
    bool? showShop,
    bool? showName,
    bool? showVariant,
    bool? showPrice,
    bool? showMrp,
    bool? showNumber,
    bool? showDate,
    LabelPaperKind? paper,
    int? columns,
    int? rows,
    bool? cutLines,
  }) =>
      LabelSettings(
        showShop: showShop ?? this.showShop,
        showName: showName ?? this.showName,
        showVariant: showVariant ?? this.showVariant,
        showPrice: showPrice ?? this.showPrice,
        showMrp: showMrp ?? this.showMrp,
        showNumber: showNumber ?? this.showNumber,
        showDate: showDate ?? this.showDate,
        paper: paper ?? this.paper,
        columns: columns ?? this.columns,
        rows: rows ?? this.rows,
        cutLines: cutLines ?? this.cutLines,
      );

  LabelSheet get sheet => LabelSheet.of(this);
}

/// A page divided into labels, in mm.
class LabelSheet {
  const LabelSheet({
    required this.pageWidth,
    required this.pageHeight,
    required this.columns,
    required this.rows,
    required this.width,
    required this.height,
    this.left = 0,
    this.top = 0,
    this.gapX = 0,
  });

  final double pageWidth;
  final double pageHeight;
  final int columns;
  final int rows;

  /// One label.
  final double width;
  final double height;
  final double left;
  final double top;

  /// Between two labels side by side, on ready-cut sheets.
  final double gapX;

  int get perPage => columns * rows;

  static const _margin = 8.0;

  factory LabelSheet.of(LabelSettings settings) {
    LabelSheet grid(int columns, int rows, {double sides = _margin, double ends = 10}) => LabelSheet(
          pageWidth: 210,
          pageHeight: 297,
          columns: columns,
          rows: rows,
          width: (210 - sides * 2) / columns,
          height: (297 - ends * 2) / rows,
          left: sides,
          top: ends,
        );
    LabelSheet roll(double width, double height) =>
        LabelSheet(pageWidth: width, pageHeight: height, columns: 1, rows: 1, width: width, height: height);
    return switch (settings.paper) {
      // 64 × 34 mm, as the ready-cut sheets of 24.
      LabelPaperKind.a4x24 => grid(3, 8, sides: 9, ends: 12.5),
      LabelPaperKind.a4x30 => grid(3, 10),
      LabelPaperKind.a4x40 => grid(4, 10),
      // The ready-cut sheets of 65: 38.1 × 21.2 mm, 2.5 mm apart.
      LabelPaperKind.a4x65 => const LabelSheet(
          pageWidth: 210, pageHeight: 297, columns: 5, rows: 13, width: 38.1, height: 21.2, left: 4.75, top: 10.7, gapX: 2.5),
      LabelPaperKind.a4Custom => grid(settings.columns, settings.rows, ends: _margin),
      LabelPaperKind.roll50x25 => roll(50, 25),
      LabelPaperKind.roll38x25 => roll(38, 25),
    };
  }

  /// Pages for [labels], the first of them starting at place [from] (1 is the
  /// first) on a sheet used before.
  int pages(int labels, {int from = 1}) => labels == 0 ? 0 : ((labels + from - 1) / perPage).ceil();

  /// Places left empty on the last page.
  int empty(int labels, {int from = 1}) => labels == 0 ? 0 : pages(labels, from: from) * perPage - labels - (from - 1);
}

/// One line of the shop's list: so many copies of one label.
class LabelLine {
  const LabelLine({
    this.id = '',
    this.itemId,
    this.variantId,
    required this.name,
    this.variantLabel,
    this.price,
    this.mrp,
    this.unit,
    this.small = false,
    this.code,
    this.copies = 1,
    this.day,
  });

  final String id;

  /// Null for something typed by hand.
  final String? itemId;
  final String? variantId;
  final String name;
  final String? variantLabel;
  final Money? price;
  final Money? mrp;

  /// What [price] is for, of a product kept in two units; [small] when that is
  /// the smaller one (a piece, not the box).
  final String? unit;
  final bool small;

  /// Null when the product has no barcode yet.
  final String? code;
  final int copies;

  /// yyyy-MM-dd the goods came in.
  final String? day;

  static const maxCopies = 9999;

  factory LabelLine.fromJson(Json json) => LabelLine(
        id: json.str('id', ''),
        itemId: json.strOrNull('itemId'),
        variantId: json.strOrNull('variantId'),
        name: json.str('name', ''),
        variantLabel: json.strOrNull('variantLabel'),
        price: json.moneyOrNull('price'),
        mrp: json.moneyOrNull('mrp'),
        unit: json.strOrNull('unit'),
        small: json.boolean('small'),
        code: json.strOrNull('code'),
        copies: json.integer('copies', 1),
        day: json.strOrNull('day'),
      );

  LabelLine copyWith({String? code, int? copies}) => LabelLine(
        id: id,
        itemId: itemId,
        variantId: variantId,
        name: name,
        variantLabel: variantLabel,
        price: price,
        mrp: mrp,
        unit: unit,
        small: small,
        code: code ?? this.code,
        copies: copies ?? this.copies,
        day: day,
      );
}

/// What is asked to be added: a product, one size of it, or something typed.
class NewLabel {
  const NewLabel({this.itemId, this.variantId, this.name, this.price, this.code, this.small = false, required this.copies, this.day});

  final String? itemId;
  final String? variantId;
  final String? name;
  final Money? price;
  final String? code;

  /// Of a product kept in two units: for a piece, not the box.
  final bool small;
  final int copies;
  final String? day;

  Json toJson() => {
        'itemId': ?itemId,
        'variantId': ?variantId,
        'name': ?name,
        'price': ?price,
        'code': ?code,
        if (small) 'small': true,
        'copies': copies.clamp(1, LabelLine.maxCopies),
        'day': ?day,
      };
}

/// `GET /labels`.
class LabelList {
  const LabelList({this.settings = const LabelSettings(), this.lines = const []});

  final LabelSettings settings;
  final List<LabelLine> lines;

  int get total => lines.fold(0, (sum, line) => sum + line.copies);

  factory LabelList.fromJson(Json json) => LabelList(
        settings: LabelSettings.fromJson(json.obj('settings')),
        lines: json.objList('lines').map(LabelLine.fromJson).toList(),
      );
}

String labelDay(DateTime date) {
  final local = date.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

/// Whether a product kept in two units gets its labels by the smaller one: a
/// box of pieces does, a kilo of grams does not.
bool labelsBySmallUnit({required Unit? small, required num? rate}) {
  if (small == null || rate == null || rate <= 0) return false;
  final names = {small.shortName, small.fullName}.map((name) => name.trim().toLowerCase().replaceAll('.', ''));
  return rate <= 200 && !names.any(_measured.contains);
}

/// Small units goods are weighed or measured in, never counted one by one.
const _measured = {
  'g', 'gm', 'gms', 'gram', 'grams', 'ml', 'millilitre', 'milliliter', 'cm', 'mm', 'inch', 'in', 'ft', 'feet', 'foot', 'm', 'mtr', 'meter', 'metre', //
  'kg', 'kilogram', 'l', 'ltr', 'litre', 'liter',
  'গ্রাম', 'গ্রা', 'মিলি', 'মিলিলিটার', 'সেমি', 'মিমি', 'ইঞ্চি', 'ফুট', 'মিটার', 'কেজি', 'লিটার',
};

/// Labels for [quantity] of a product as it was bought: one for each piece,
/// also when it came by the box. Goods weighed or measured get one for each
/// kilo (or metre).
NewLabel boughtLabel({
  required String itemId,
  String? variantId,
  required num quantity,
  required bool inSmall,
  num? rate,
  Unit? small,
  required DateTime day,
}) {
  final each = labelsBySmallUnit(small: small, rate: rate);
  final count = (rate ?? 0) <= 0 || each == inSmall ? quantity : (each ? quantity * rate! : quantity / rate!);
  return NewLabel(itemId: itemId, variantId: variantId, small: each, copies: math.max(1, count.ceil()), day: labelDay(day));
}

/// Labels for the goods of [purchase], dated the day they came in. What came
/// back from a supplier under warranty already carries its label.
List<NewLabel> purchaseLabels(Purchase purchase, {DateTime? now}) => [
      for (final line in purchase.lines)
        if (line.itemId.isNotEmpty && line.warrantyReturnId == null)
          boughtLabel(
            itemId: line.itemId,
            variantId: line.variantId,
            quantity: line.quantity,
            inSmall: line.useSecondaryUnit,
            rate: line.conversionRate,
            small: line.secondaryUnit,
            day: purchase.date ?? now ?? DateTime.now(),
          ),
    ];

int labelCount(Iterable<NewLabel> labels) => labels.fold(0, (sum, label) => sum + label.copies);

/// Copies added one by one, from the top, until the last page is full.
List<LabelLine> filledUp(List<LabelLine> lines, int empty) {
  if (lines.isEmpty || empty <= 0) return lines;
  return [
    for (final (i, line) in lines.indexed) line.copyWith(copies: line.copies + empty ~/ lines.length + (i < empty % lines.length ? 1 : 0)),
  ];
}
