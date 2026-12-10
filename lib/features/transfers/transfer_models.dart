import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart' show Tone;
import '../../l10n/l10n.dart';

// Goods between the shops of a group (plan step 5খ, answers ঝ১–ঝ১৫;
// API_CONTRACT 3.2.1). The server decides everything: what may be sent, what
// arrived, what is still on the way. Online only: nothing is kept on the phone.

/// on_the_way · short (part received) · received · canceled.
enum TransferStatus {
  onTheWay('on_the_way'),
  short('short'),
  received('received'),
  canceled('canceled');

  const TransferStatus(this.wire);
  final String wire;

  static TransferStatus parse(String value) =>
      TransferStatus.values.firstWhere((status) => status.wire == value, orElse: () => TransferStatus.onTheWay);

  /// Goods still on the way (ঝ২ "পথে আছে").
  bool get pending => this == onTheWay || this == short;

  String label(AppLocalizations l10n) => switch (this) {
        onTheWay => l10n.transferOnTheWay,
        short => l10n.transferShort,
        received => l10n.transferReceived,
        canceled => l10n.transferCanceled,
      };

  Tone get tone => switch (this) {
        onTheWay => Tone.info,
        short => Tone.warning,
        received => Tone.success,
        canceled => Tone.danger,
      };
}

/// From this shop's side: sent from it, coming into it, or (the owner)
/// between two other shops.
enum TransferDirection { out, inbound, other }

TransferDirection _direction(String value) => switch (value) {
      'out' => TransferDirection.out,
      'in' => TransferDirection.inbound,
      _ => TransferDirection.other,
    };

class TransferShop {
  const TransferShop(this.id, this.name);
  final String id;
  final String name;

  factory TransferShop.fromJson(Json json) => TransferShop(json.str('id'), json.str('name'));
}

/// One transfer in a list: `TransferRow`.
class TransferRow {
  const TransferRow({
    required this.id,
    required this.number,
    required this.status,
    required this.from,
    required this.to,
    required this.direction,
    required this.products,
    required this.quantity,
    required this.pending,
    this.value,
    this.pendingValue,
    this.createdAt,
    this.receivedAt,
  });

  final String id;

  /// "চালান-১২", per sending shop (ঝ১১).
  final String number;
  final TransferStatus status;
  final TransferShop from;
  final TransferShop to;
  final TransferDirection direction;
  final int products;
  final Qty quantity;
  final Qty pending;

  /// At cost; null for someone who may not see cost.
  final Money? value;
  final Money? pendingValue;
  final DateTime? createdAt;
  final DateTime? receivedAt;

  factory TransferRow.fromJson(Json json) => TransferRow(
        id: json.str('id'),
        number: json.str('number'),
        status: TransferStatus.parse(json.str('status')),
        from: TransferShop.fromJson(json.obj('from')),
        to: TransferShop.fromJson(json.obj('to')),
        direction: _direction(json.str('direction')),
        products: json.integer('products'),
        quantity: json.qty('quantity'),
        pending: json.qty('pending'),
        value: json.moneyOrNull('value'),
        pendingValue: json.moneyOrNull('pendingValue'),
        createdAt: json.date('createdAt'),
        receivedAt: json.date('receivedAt'),
      );
}

/// One product on a transfer.
class TransferLine {
  const TransferLine({
    required this.index,
    required this.name,
    required this.fromItemId,
    required this.toItemId,
    this.unit,
    this.variantLabel,
    this.serialTracked = false,
    required this.quantity,
    required this.received,
    required this.returned,
    required this.lost,
    required this.pending,
    this.serials = const [],
    this.receivedSerials = const [],
    this.returnedSerials = const [],
    this.lostSerials = const [],
    this.pendingSerials = const [],
    this.unitCost,
    this.value,
    this.createdItem = false,
  });

  final int index;
  final String name;
  final String fromItemId;
  final String toItemId;
  final String? unit;
  final String? variantLabel;
  final bool serialTracked;
  final Qty quantity;
  final Qty received;
  final Qty returned;
  final Qty lost;
  final Qty pending;
  final List<String> serials;
  final List<String> receivedSerials;
  final List<String> returnedSerials;
  final List<String> lostSerials;
  final List<String> pendingSerials;
  final Money? unitCost;
  final Money? value;

  /// The receiving shop had no such product; it was made at sending (ঝ৯).
  final bool createdItem;

  /// "Shirt · M"
  String get title => variantLabel == null ? name : '$name · $variantLabel';

  factory TransferLine.fromJson(Json json) => TransferLine(
        index: json.integer('index'),
        name: json.str('name'),
        fromItemId: json.str('fromItemId'),
        toItemId: json.str('toItemId'),
        unit: json.strOrNull('unit'),
        variantLabel: json.strOrNull('variantLabel'),
        serialTracked: json.boolean('serialTracked'),
        quantity: json.qty('quantity'),
        received: json.qty('received'),
        returned: json.qty('returned'),
        lost: json.qty('lost'),
        pending: json.qty('pending'),
        serials: json.strList('serials'),
        receivedSerials: json.strList('receivedSerials'),
        returnedSerials: json.strList('returnedSerials'),
        lostSerials: json.strList('lostSerials'),
        pendingSerials: json.strList('pendingSerials'),
        unitCost: json.moneyOrNull('unitCost'),
        value: json.moneyOrNull('value'),
        createdItem: json.boolean('createdItem'),
      );
}

class TransferTotals {
  const TransferTotals({
    required this.quantity,
    required this.received,
    required this.pending,
    required this.returned,
    required this.lost,
    this.value,
    this.pendingValue,
    this.lostValue,
  });

  final Qty quantity;
  final Qty received;
  final Qty pending;
  final Qty returned;
  final Qty lost;
  final Money? value;
  final Money? pendingValue;
  final Money? lostValue;

  factory TransferTotals.fromJson(Json json) => TransferTotals(
        quantity: json.qty('quantity'),
        received: json.qty('received'),
        pending: json.qty('pending'),
        returned: json.qty('returned'),
        lost: json.qty('lost'),
        value: json.moneyOrNull('value'),
        pendingValue: json.moneyOrNull('pendingValue'),
        lostValue: json.moneyOrNull('lostValue'),
      );
}

/// `GET /transfers/:id`.
class Transfer {
  const Transfer({
    required this.id,
    required this.number,
    required this.status,
    required this.from,
    required this.to,
    required this.direction,
    required this.lines,
    required this.totals,
    this.note,
    this.createdByName,
    this.createdAt,
    this.receivedAt,
    this.receivedByName,
    this.settledAt,
    this.settledAs,
    this.canceledAt,
    this.canceledByName,
    this.canReceive = false,
    this.canCancel = false,
    this.canSettle = false,
  });

  final String id;
  final String number;
  final TransferStatus status;
  final TransferShop from;
  final TransferShop to;
  final TransferDirection direction;
  final List<TransferLine> lines;
  final TransferTotals totals;
  final String? note;
  final String? createdByName;
  final DateTime? createdAt;
  final DateTime? receivedAt;
  final String? receivedByName;
  final DateTime? settledAt;

  /// `return` (back to the sending shop) or `lost` (written off there).
  final String? settledAs;
  final DateTime? canceledAt;
  final String? canceledByName;

  /// What the server lets this person do now.
  final bool canReceive;
  final bool canCancel;
  final bool canSettle;

  factory Transfer.fromJson(Json json) {
    final can = json.objOrNull('can') ?? const <String, dynamic>{};
    return Transfer(
      id: json.str('id'),
      number: json.str('number'),
      status: TransferStatus.parse(json.str('status')),
      from: TransferShop.fromJson(json.obj('from')),
      to: TransferShop.fromJson(json.obj('to')),
      direction: _direction(json.str('direction')),
      lines: [for (final line in json.objList('lines')) TransferLine.fromJson(line)],
      totals: TransferTotals.fromJson(json.obj('totals')),
      note: json.strOrNull('note'),
      createdByName: json.objOrNull('createdBy')?.strOrNull('name'),
      createdAt: json.date('createdAt'),
      receivedAt: json.date('receivedAt'),
      receivedByName: json.objOrNull('receivedBy')?.strOrNull('name'),
      settledAt: json.date('settledAt'),
      settledAs: json.strOrNull('settledAs'),
      canceledAt: json.date('canceledAt'),
      canceledByName: json.objOrNull('canceledBy')?.strOrNull('name'),
      canReceive: can.boolean('receive'),
      canCancel: can.boolean('cancel'),
      canSettle: can.boolean('settle'),
    );
  }
}

/// `GET /transfers`: one page of the list.
class TransferPage {
  const TransferPage({
    required this.isOwner,
    required this.canSend,
    required this.onTheWayCount,
    this.onTheWayValue,
    required this.transfers,
    this.nextBefore,
  });

  final bool isOwner;
  final bool canSend;
  final int onTheWayCount;
  final Money? onTheWayValue;
  final List<TransferRow> transfers;
  final String? nextBefore;

  factory TransferPage.fromJson(Json json) {
    final onTheWay = json.objOrNull('onTheWay') ?? const <String, dynamic>{};
    return TransferPage(
      isOwner: json.boolean('isOwner'),
      canSend: json.boolean('canSend'),
      onTheWayCount: onTheWay.integer('count'),
      onTheWayValue: onTheWay.moneyOrNull('value'),
      transfers: [for (final row in json.objList('transfers')) TransferRow.fromJson(row)],
      nextBefore: json.strOrNull('nextBefore'),
    );
  }
}

/// `GET /transfers/summary`: this shop's Home.
class TransferSummary {
  const TransferSummary({required this.incoming, required this.incomingCount, required this.outgoingCount, this.sentToday = const [], this.receivedToday = const []});

  final List<TransferRow> incoming;
  final int incomingCount;
  final int outgoingCount;
  final List<TransferRow> sentToday;
  final List<TransferRow> receivedToday;

  factory TransferSummary.fromJson(Json json) {
    final incoming = json.obj('incoming');
    final today = json.objOrNull('today') ?? const <String, dynamic>{};
    return TransferSummary(
      incoming: [for (final row in incoming.objList('transfers')) TransferRow.fromJson(row)],
      incomingCount: incoming.integer('count'),
      outgoingCount: json.integer('outgoingCount'),
      sentToday: [for (final row in today.objList('sent')) TransferRow.fromJson(row)],
      receivedToday: [for (final row in today.objList('received')) TransferRow.fromJson(row)],
    );
  }
}

/// One shop's count of a product (`GET /branches/item-stock/:itemId`).
class ShopStock {
  const ShopStock({
    required this.id,
    required this.name,
    this.code,
    this.isMain = false,
    this.isGodown = false,
    this.isCurrent = false,
    this.itemId,
    this.stock,
    this.variants = const [],
  });

  final String id;
  final String name;
  final String? code;
  final bool isMain;
  final bool isGodown;
  final bool isCurrent;

  /// Null where the shop has no such product.
  final String? itemId;
  final Qty? stock;
  final List<(String, Qty)> variants;

  String get label => code == null ? name : '$name ($code)';

  factory ShopStock.fromJson(Json json) => ShopStock(
        id: json.str('id'),
        name: json.str('name'),
        code: json.strOrNull('code'),
        isMain: json.boolean('isMain'),
        isGodown: json.boolean('isGodown'),
        isCurrent: json.boolean('isCurrent'),
        itemId: json.strOrNull('itemId'),
        stock: json.qtyOrNull('stock'),
        variants: [for (final row in json.objList('variants')) (row.str('label'), row.qty('stock'))],
      );
}

class ItemShopStock {
  const ItemShopStock({required this.canSend, required this.shops});
  final bool canSend;
  final List<ShopStock> shops;

  factory ItemShopStock.fromJson(Json json) =>
      ItemShopStock(canSend: json.boolean('canSend'), shops: [for (final row in json.objList('shops')) ShopStock.fromJson(row)]);
}

// ── Providers ─────────────────────────────────────────────────────────────

/// Refetch when stock moves (a transfer records an `items` change for both
/// shops).
int _stockChanges(Ref ref) => ref.watch(changesProvider.select((c) => c['items'] ?? 0));

/// Which transfers a list shows.
typedef TransferQuery = ({String box, String status});

final transferListProvider = FutureProvider.autoDispose.family<TransferPage, TransferQuery>((ref, query) async {
  ref.watch(activeStoreIdProvider);
  _stockChanges(ref);
  final json = await ref.read(apiClientProvider).getJson('/transfers', query: {'box': query.box, 'status': query.status, 'limit': 100});
  return TransferPage.fromJson(json);
});

final transferProvider = FutureProvider.autoDispose.family<Transfer, String>((ref, id) async {
  ref.watch(activeStoreIdProvider);
  _stockChanges(ref);
  return Transfer.fromJson(await ref.read(apiClientProvider).getJson('/transfers/$id'));
});

/// This shop's goods coming and today's challans. Only in a group of shops.
final transferSummaryProvider = FutureProvider.autoDispose<TransferSummary?>((ref) async {
  ref.watch(activeStoreIdProvider);
  final inGroup = ref.watch(storeProvider.select((store) => store?.inGroup ?? false));
  if (!inGroup) return null;
  _stockChanges(ref);
  ref.watch(changesProvider.select((c) => c['notifications'] ?? 0));
  return TransferSummary.fromJson(await ref.read(apiClientProvider).getJson('/transfers/summary'));
});

final itemShopStockProvider = FutureProvider.autoDispose.family<ItemShopStock, String>((ref, itemId) async {
  ref.watch(activeStoreIdProvider);
  _stockChanges(ref);
  return ItemShopStock.fromJson(await ref.read(apiClientProvider).getJson('/branches/item-stock/$itemId'));
});

/// "আছে ৩", in the product's own unit when it has one.
String countLabel(Qty quantity, String? unit) => unit == null || unit.isEmpty ? formatQuantity(quantity) : '${formatQuantity(quantity)} $unit';
