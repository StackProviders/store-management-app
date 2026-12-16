import '../../core/utils/json.dart';
import '../../core/utils/money.dart';

/// A supplier with their own login (NEXT_TASKS ২০): the products they see and
/// the requests between them and the shop (API_CONTRACT 8.1).

/// One of the supplier's products in the shop: how much there is, no price.
class SupplierItem {
  const SupplierItem({
    required this.id,
    required this.name,
    this.image,
    this.unit,
    this.stock = 0,
    this.state = 'ok',
    this.variants = const [],
    this.bought = true,
    this.shown = true,
  });

  final String id;
  final String name;
  final String? image;
  final String? unit;
  final Qty stock;

  /// `ok`, `low` or `out`, as the server counts it.
  final String state;

  /// For a product counted by option (colour × size); else empty.
  final List<({String id, String label, Qty stock})> variants;

  /// The shop's own view only: bought from them, and shown to them.
  final bool bought;
  final bool shown;

  bool get runningOut => state != 'ok';

  factory SupplierItem.fromJson(Json json) => SupplierItem(
        id: json.str('id'),
        name: json.str('name'),
        image: json.strOrNull('image'),
        unit: json.strOrNull('unit'),
        stock: json.qty('stock'),
        state: json.str('state', 'ok'),
        variants: [for (final v in json.objList('variants')) (id: v.str('id'), label: v.str('label'), stock: v.qty('stock'))],
        bought: json.boolean('bought', true),
        shown: json.boolean('shown', true),
      );
}

enum RequestStatus {
  sent,
  accepted,
  partial,
  declined,
  received,
  cancelled;

  static RequestStatus parse(String value) => values.firstWhere((s) => s.name == value, orElse: () => sent);

  /// The shop still waits, for an answer or for the goods.
  bool get isOpen => this == sent || this == accepted || this == partial;

  /// The supplier may answer, or answer again.
  bool get canAnswer => isOpen || this == declined;
}

class RequestLine {
  const RequestLine({this.itemId, this.variantId, required this.name, this.unit, this.useSecondaryUnit = false, required this.quantity, this.answer});

  /// Null for the supplier, who is told names and quantities only.
  final String? itemId;
  final String? variantId;
  final String name;
  final String? unit;
  final bool useSecondaryUnit;
  final Qty quantity;

  /// How many they will send; null until they say.
  final Qty? answer;

  String amount(Qty value) => [formatQuantity(value), ?unit].join(' ');

  factory RequestLine.fromJson(Json json) => RequestLine(
        itemId: json.strOrNull('itemId'),
        variantId: json.strOrNull('variantId'),
        name: json.str('name'),
        unit: json.strOrNull('unit'),
        useSecondaryUnit: json.boolean('useSecondaryUnit'),
        quantity: json.qty('quantity'),
        answer: json['answer'] == null ? null : json.qty('answer'),
      );
}

/// Goods a shop asked a supplier for. [otherName] is whoever is on the other
/// side: the supplier for the shop, the shop for the supplier.
class SupplierRequest {
  const SupplierRequest({
    required this.id,
    required this.status,
    required this.otherId,
    required this.otherName,
    this.otherImage,
    this.note,
    this.answerNote,
    this.createdAt,
    this.answeredAt,
    this.lines = const [],
  });

  final String id;
  final RequestStatus status;
  final String otherId;
  final String otherName;
  final String? otherImage;
  final String? note;
  final String? answerNote;
  final DateTime? createdAt;
  final DateTime? answeredAt;
  final List<RequestLine> lines;

  factory SupplierRequest.fromJson(Json json) {
    final party = json.objOrNull('party');
    final other = party ?? json.obj('shop');
    return SupplierRequest(
      id: json.str('id'),
      status: RequestStatus.parse(json.str('status')),
      otherId: other.str('id'),
      otherName: other.str('name'),
      otherImage: other.strOrNull(party == null ? 'logo' : 'image'),
      note: json.strOrNull('note'),
      answerNote: json.strOrNull('answerNote'),
      createdAt: json.date('createdAt'),
      answeredAt: json.date('answeredAt'),
      lines: json.objList('lines').map(RequestLine.fromJson).toList(),
    );
  }
}
