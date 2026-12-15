import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_gate.dart' show onlineProvider;
import '../catalog.dart';
import '../installment_terms.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../providers.dart';
import '../utils/json.dart';
import '../utils/money.dart';

/// What the phone holds for the shop that the server has not got yet (plan
/// step 4খ): memos made and due payments taken without the internet.
///
/// Each one is kept in this phone's preferences under the signed-in member
/// (`outbox.<userId>`), so closing the app, a dead battery or a session the
/// server ended loses nothing; signing out is refused until they are sent.
/// They go by themselves, oldest first, when the network is back.
///
/// Every entry carries the phone's own id for it (`clientRef`): the server
/// books it once however often it arrives (API_CONTRACT §7.4).
enum OutboxKind { sale, payment }

class OutboxEntry {
  const OutboxEntry({
    required this.id,
    required this.kind,
    required this.storeId,
    required this.body,
    required this.madeAt,
    required this.sendKey,
    this.cart,
    this.sendSms = false,
    this.problem,
    this.problemCode,
  });

  /// A memo made at the counter, as `POST /sales` takes it.
  factory OutboxEntry.sale({
    required String storeId,
    required Json body,
    Json? cart,
    bool sendSms = false,
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    final id = body.strOrNull('clientRef') ?? ApiClient.newIdempotencyKey();
    return OutboxEntry(
      id: id,
      kind: OutboxKind.sale,
      storeId: storeId,
      body: {...body, 'clientRef': id, 'soldOfflineAt': at.toUtc().toIso8601String()},
      madeAt: at,
      sendKey: ApiClient.newIdempotencyKey(),
      cart: cart,
      sendSms: sendSms,
    );
  }

  /// Money taken from a customer, as `POST /payments` takes it.
  factory OutboxEntry.payment({
    required String storeId,
    required Json body,
    required String partyName,
    bool sendSms = false,
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    final id = body.strOrNull('clientRef') ?? ApiClient.newIdempotencyKey();
    return OutboxEntry(
      id: id,
      kind: OutboxKind.payment,
      storeId: storeId,
      body: {...body, 'clientRef': id, 'partyName': partyName},
      madeAt: at,
      sendKey: ApiClient.newIdempotencyKey(),
      sendSms: sendSms,
    );
  }

  /// The phone's own id for it: `clientRef` on the server.
  final String id;
  final OutboxKind kind;

  /// The shop it was made in; it goes there even after the phone switches.
  final String storeId;

  /// The request, exactly as it will be sent.
  final Json body;
  final DateTime madeAt;

  /// The `Idempotency-Key` of the sends from here (each attempt the same).
  final String sendKey;

  /// The POS cart it was made from, to make it again when the server refuses
  /// it (a unit sold on another memo meanwhile).
  final Json? cart;

  /// The cashier ticked "Text the customer": the SMS goes once it is booked.
  final bool sendSms;

  /// Why the server refused it, in the shop's own words. Null while it waits.
  final String? problem;
  final String? problemCode;

  bool get isSale => kind == OutboxKind.sale;
  bool get stuck => problem != null;

  /// The memo number from the phone's own run (empty when it had none: the
  /// server gives one when it arrives).
  String get invoiceNumber => body.str('invoiceNumber');

  String get partyName {
    final name = body.strOrNull('partyName') ?? body.strOrNull('billingName');
    return name == null || name.trim().isEmpty ? '' : name.trim();
  }

  String? get customerPhone => body.strOrNull('customerPhone');

  static Money _sum(List<Json> lines) =>
      roundMoney(lines.fold<double>(0, (sum, line) => sum + roundMoney(line.qty('quantity') * line.money('unitPrice'))));

  /// The memo's lines as it will have them: what selling on installments
  /// adds is one of its own (NEXT_TASKS ১৮), put on by the server.
  List<Json> get lines {
    final items = body.objList('items');
    final extra = installmentExtra(body, roundMoney(math.max(0, _sum(items) - discount)));
    return [
      ...items,
      if (extra > 0) {'itemName': body.obj('installment').str('chargeLabel'), 'quantity': 1, 'unitPrice': extra},
    ];
  }

  /// What the memo comes to, worked out the way the server does.
  Money get subtotal => isSale ? _sum(lines) : body.money('amount');

  Money get discount => isSale ? math.min(body.money('discount'), _sum(body.objList('items'))) : 0;
  Money get total => isSale ? roundMoney(math.max(0, subtotal - discount)) : body.money('amount');
  Money get received => isSale ? math.min(body.money('receivedAmount'), total) : body.money('amount');
  Money get due => roundMoney(math.max(0, total - received));

  OutboxEntry refused(String message, String code) => OutboxEntry(
        id: id,
        kind: kind,
        storeId: storeId,
        body: body,
        madeAt: madeAt,
        sendKey: sendKey,
        cart: cart,
        sendSms: sendSms,
        problem: message,
        problemCode: code,
      );

  /// Ready to try again (after a refusal that may since have cleared).
  OutboxEntry retry() => OutboxEntry(
        id: id,
        kind: kind,
        storeId: storeId,
        body: body,
        madeAt: madeAt,
        sendKey: ApiClient.newIdempotencyKey(),
        cart: cart,
        sendSms: sendSms,
      );

  Json toJson() => {
        'id': id,
        'kind': kind.name,
        'storeId': storeId,
        'body': body,
        'madeAt': madeAt.toUtc().toIso8601String(),
        'sendKey': sendKey,
        'cart': ?cart,
        'sendSms': sendSms,
        'problem': ?problem,
        'problemCode': ?problemCode,
      };

  static OutboxEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final data = Json.from(json);
    final id = data.strOrNull('id');
    final storeId = data.strOrNull('storeId');
    if (id == null || storeId == null) return null;
    return OutboxEntry(
      id: id,
      kind: data.str('kind') == 'payment' ? OutboxKind.payment : OutboxKind.sale,
      storeId: storeId,
      body: data.obj('body'),
      madeAt: data.date('madeAt')?.toLocal() ?? DateTime.now(),
      sendKey: data.strOrNull('sendKey') ?? ApiClient.newIdempotencyKey(),
      cart: data.objOrNull('cart'),
      sendSms: data.boolean('sendSms'),
      problem: data.strOrNull('problem'),
      problemCode: data.strOrNull('problemCode'),
    );
  }
}

class OutboxState {
  const OutboxState({this.entries = const [], this.sending = false});

  /// Oldest first: the order they are sent in.
  final List<OutboxEntry> entries;
  final bool sending;

  List<OutboxEntry> forStore(String? storeId) => [for (final entry in entries) if (entry.storeId == storeId) entry];
  bool get isEmpty => entries.isEmpty;
  int get waiting => entries.where((entry) => !entry.stuck).length;
  int get stuck => entries.where((entry) => entry.stuck).length;

  OutboxEntry? byId(String id) {
    for (final entry in entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  OutboxState copyWith({List<OutboxEntry>? entries, bool? sending}) =>
      OutboxState(entries: entries ?? this.entries, sending: sending ?? this.sending);
}

/// What became of one send.
enum _Sent { booked, wait, refused }

class OutboxController extends Notifier<OutboxState> {
  static const _prefix = 'outbox.';

  /// How often a phone that is on a network but cannot reach the server
  /// tries again.
  static const retryEvery = Duration(seconds: 60);

  String? _userId;
  Timer? _timer;
  Future<void>? _flushing;

  String? get _key => _userId == null ? null : '$_prefix$_userId';

  @override
  OutboxState build() {
    _userId = ref.watch(sessionProvider.select((s) => s.user?.id));
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
    });
    // The network is back: send what is waiting.
    ref.listen(onlineProvider, (previous, next) {
      if (next.value == true && previous?.value != true) unawaited(flush());
    });
    final entries = _read();
    if (entries.any((entry) => !entry.stuck)) {
      Future<void>(flush);
    }
    _schedule(entries);
    return OutboxState(entries: entries);
  }

  List<OutboxEntry> _read() {
    final key = _key;
    if (key == null) return const [];
    try {
      final raw = ref.read(preferencesProvider).getString(key);
      if (raw == null) return const [];
      return [for (final item in jsonDecode(raw) as List) ?OutboxEntry.fromJson(item)];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _write(List<OutboxEntry> entries) async {
    state = state.copyWith(entries: entries);
    _schedule(entries);
    final key = _key;
    if (key == null) return;
    final prefs = ref.read(preferencesProvider);
    if (entries.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, jsonEncode([for (final entry in entries) entry.toJson()]));
    }
  }

  /// Tries again every minute while something waits; stops when nothing does.
  void _schedule(List<OutboxEntry> entries) {
    final waiting = entries.any((entry) => !entry.stuck);
    if (!waiting) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(retryEvery, (_) => unawaited(flush()));
    }
  }

  /// Keeps [entry] on the phone and tries to send it at once.
  Future<void> add(OutboxEntry entry) async {
    await _write([...state.entries.where((e) => e.id != entry.id), entry]);
    unawaited(flush());
  }

  /// Forgets it: the shop said it never happened, or it was made again.
  Future<void> remove(String id) => _write([for (final entry in state.entries) if (entry.id != id) entry]);

  /// Clears a refusal and sends it again.
  Future<void> retry(String id) async {
    await _write([for (final entry in state.entries) entry.id == id ? entry.retry() : entry]);
    await flush();
  }

  /// Sends what waits, oldest first. Stops at the first sign that the server
  /// cannot be reached; a refused one is marked and the rest go on.
  Future<void> flush() => _flushing ??= _flush().whenComplete(() => _flushing = null);

  Future<void> _flush() async {
    if (_userId == null || !state.entries.any((entry) => !entry.stuck)) return;
    state = state.copyWith(sending: true);
    var booked = false;
    // Each one tried once a pass, including one added while the pass runs
    // (the next memo made while the first is on its way).
    final tried = <String>{};
    try {
      while (true) {
        final next = state.entries.where((entry) => !entry.stuck && !tried.contains(entry.id)).firstOrNull;
        if (next == null) break;
        tried.add(next.id);
        final outcome = await _send(next);
        if (!ref.mounted) return;
        if (outcome == _Sent.wait) break;
        if (outcome == _Sent.booked) booked = true;
      }
    } finally {
      if (ref.mounted) state = state.copyWith(sending: false);
    }
    if (booked && ref.mounted) {
      ref.read(changesProvider.notifier).bump(['sales', 'items', 'parties', 'payments']);
      unawaited(ref.read(catalogProvider.notifier).sync());
    }
  }

  Future<_Sent> _send(OutboxEntry entry) async {
    final api = ref.read(apiClientProvider);
    try {
      final created = await api.create(
        entry.isSale ? '/sales' : '/payments',
        entry.body,
        idempotencyKey: entry.sendKey,
        storeId: entry.storeId,
      );
      await remove(entry.id);
      final id = created is Map ? created['id']?.toString() : null;
      if (entry.sendSms && id != null) unawaited(_textCustomer(api, entry, id));
      return _Sent.booked;
    } catch (error) {
      final problem = ApiException.from(error);
      if (_worthWaiting(problem)) return _Sent.wait;
      await _write([for (final e in state.entries) e.id == entry.id ? e.refused(problem.message, problem.code) : e]);
      return _Sent.refused;
    }
  }

  /// No network, a server that is down or busy, a session being renewed: the
  /// same send will work later. Anything else is the server saying no.
  static bool _worthWaiting(ApiException error) {
    final status = error.status;
    return error.isNetwork ||
        error.isBlocking ||
        error.code.startsWith('IDEMPOTENCY_') ||
        status == null ||
        status == 401 ||
        status == 408 ||
        status == 429 ||
        status >= 500;
  }

  /// The SMS the cashier asked for at the counter, now that the memo is booked.
  /// Best effort: the memo is in, and this is only a message about it.
  Future<void> _textCustomer(ApiClient api, OutboxEntry entry, String id) async {
    final path = entry.isSale ? '/sms/sales/$id/notify' : '/sms/payments/$id/notify';
    try {
      await api.create(path, const <String, dynamic>{}, storeId: entry.storeId);
    } catch (_) {}
  }
}

final outboxProvider = NotifierProvider<OutboxController, OutboxState>(OutboxController.new);

/// A send that failed because the shop's server could not be reached: the
/// sale has happened at the counter all the same, so it is kept on the phone
/// rather than lost (plan step 4খ). Anything else is the server saying no,
/// and the cashier hears why while the customer is still there.
bool keepOnPhone(Object error) {
  final problem = ApiException.from(error);
  final status = problem.status;
  return problem.isNetwork || problem.code == 'MAINTENANCE' || status == 502 || status == 503 || status == 504;
}

/// The stock a memo's lines take, per item, in the units the catalog counts
/// (as the POS `CartLine.baseQuantity` works it out). Lines typed onto the bill and
/// items counted by option are left out: the phone does not guess those.
Map<String, double> stockTaken(Json body) {
  final taken = <String, double>{};
  for (final line in body.objList('items')) {
    final itemId = line.strOrNull('itemId');
    if (itemId == null || itemId.isEmpty || line.strOrNull('variantId') != null) continue;
    final quantity = line.qty('quantity');
    final rate = line.qty('conversionRate');
    final base = !line.boolean('useSecondaryUnit') && rate > 0 ? quantity * rate : quantity;
    taken[itemId] = (taken[itemId] ?? 0) + base;
  }
  return taken;
}
