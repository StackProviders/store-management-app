import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/pdf/documents_pdf.dart';
import '../../core/providers.dart';
import '../../core/scan_lookup.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/digit_input.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/stock.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import '../items/serial_picker.dart';
import '../warranty/supplier_side.dart' show settlePath;

/// Sales returns and purchase returns share the same flow.
enum ReturnKind {
  sales('/sales-returns', '/sales/returnable/lookup', 'sales', 'sale'),
  purchase('/purchase-returns', '/purchases/returnable/lookup', 'purchase', 'purchase');

  const ReturnKind(this.path, this.lookupPath, this.resource, this.parentKey);
  final String path;
  final String lookupPath;
  final String resource;
  final String parentKey;

  String get title => isSales ? currentL10n.salesReturns : currentL10n.purchaseReturns;
  String get partyLabel => isSales ? currentL10n.customer : currentL10n.supplier;

  bool get isSales => this == ReturnKind.sales;
}

String _refOf(ReturnKind kind, Json parent) =>
    kind.isSales ? parent.str('invoiceNumber') : parent.str('referenceNumber', currentL10n.purchase);

class ReturnsListScreen extends ConsumerStatefulWidget {
  const ReturnsListScreen({super.key, required this.kind});
  final ReturnKind kind;

  @override
  ConsumerState<ReturnsListScreen> createState() => _ReturnsListScreenState();
}

class _ReturnsListScreenState extends ConsumerState<ReturnsListScreen> {
  String _search = '';
  DateRangeValue _range = DateRangeValue.all();

  /// Supplier side only: the units still waiting at a supplier for a replacement.
  bool _awaitingReplacement = false;

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final api = ref.read(apiClientProvider);
    // Taking goods back changes the sale, so a sales return needs the right
    // to fix sales (plan answer ঘ৫); a purchase return is a new record.
    final canCreate = ref.watch(storeProvider)?.can(kind.resource, kind.isSales ? 'update' : 'create') ?? false;
    final awaiting = !kind.isSales && _awaitingReplacement;
    final reload = Object.hash(_search, _range.key, awaiting);
    final live = ref.changes(['returns']);
    final add = canCreate
        ? AddAction(label: context.l10n.newReturn, icon: AppIcons.returns, onPressed: () => context.push('${kind.path}/new'))
        : null;
    return Scaffold(
      appBar: AppBar(title: Text(kind.title), actions: add?.inHeader(context)),
      floatingActionButton: add?.floating(context),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
            child: SearchField(hint: kind.isSales ? context.l10n.invoiceOrCustomer : context.l10n.referenceOrSupplier, onChanged: (v) => setState(() => _search = v)),
          ),
          FilterBar(children: [
            DateRangeChip(value: _range, onChanged: (v) => setState(() => _range = v)),
            if (!kind.isSales)
              FilterPill(
                icon: awaiting ? AppIcons.check : AppIcons.timer,
                label: context.l10n.statusAwaitingReplacement,
                active: awaiting,
                chevron: false,
                onTap: () => setState(() => _awaitingReplacement = !_awaitingReplacement),
              ),
          ]),
          Expanded(
            child: PagedListView<Json>(
              reloadKey: reload,
              liveKey: live,
              header: _ReturnsSummary(kind: kind, query: _range.toQuery(), reloadKey: Object.hash(_search, _range.key, live)),
              fetch: (offset, limit) => api.getPage(kind.path, (j) => j, query: {
                'search': _search,
                if (awaiting) ...{'type': 'replacement', 'status': 'awaiting_replacement'},
                ..._range.toQuery(),
                'offset': offset,
                'limit': limit,
              }),
              empty: EmptyState(
                icon: AppIcons.returns,
                title: awaiting ? context.l10n.noReturnsAwaitingReplacement : context.l10n.noReturnsYet,
              ),
              itemBuilder: (context, row, _) {
                final parent = row.obj(kind.parentKey);
                return ListTile(
                  leading: const CircleAvatar(child: Icon(AppIcons.returns)),
                  title: Text(parent.str('partyName', kind.partyLabel), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${_refOf(kind, parent)} · ${formatDate(row.date('returnDate'))} · ${context.l10n.itemCount(row.objList('items').length)}'),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      MoneyText(row.money('totalRefundAmount'), style: context.text.bodyLarge),
                      StatusChip(row.str('status', 'completed'), dense: true),
                    ],
                  ),
                  onTap: () => context.push('${kind.path}/${row.str('id')}'),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

final _returnsSummaryProvider = FutureProvider.autoDispose.family<Json, String>((ref, key) {
  final parts = key.split('|');
  return ref.read(apiClientProvider).getJson('${parts[0]}/summary', query: Uri.splitQueryString(parts[1]));
});

class _ReturnsSummary extends ConsumerWidget {
  const _ReturnsSummary({required this.kind, required this.query, required this.reloadKey});
  final ReturnKind kind;
  final Map<String, String> query;
  final Object reloadKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(_returnsSummaryProvider('${kind.path}|${Uri(queryParameters: query).query}|$reloadKey'));
    return summary.maybeWhen(
      orElse: () => const SizedBox(height: Insets.sm),
      data: (data) => SummaryStrip(
        icon: AppIcons.returns,
        label: context.l10n.refunded,
        amount: data.money('totalRefund'),
        caption: '${context.l10n.returnsLabel}: ${formatNumber(data.integer('totalCount'))}',
      ),
    );
  }
}

final _returnDetailProvider = FutureProvider.autoDispose.family<Json, String>((ref, path) {
  ref.watch(changesProvider.select((c) => c['returns'] ?? 0));
  return ref.read(apiClientProvider).getJson(path);
});

class ReturnDetailScreen extends ConsumerWidget {
  const ReturnDetailScreen({super.key, required this.kind, required this.id});
  final ReturnKind kind;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(_returnDetailProvider('${kind.path}/$id'));
    final store = ref.watch(storeProvider);
    // The claim behind a return is warranty's: linked only while it is on.
    final warranty = ref.watch(warrantyProvider);
    // A seller's `sales:delete` is for the invoices they created. A return has
    // no author and this list is not per-member, so reversing one stays with
    // the roles that manage everyone's sales — as the server requires.
    final canDelete = (store?.can(kind.resource, 'delete') ?? false) && (!kind.isSales || (store?.manageAllSales ?? false));
    final isExchange = kind.isSales && detail.value?.objOrNull('exchangeSale') != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.returnTitle),
        actions: [
          if (isExchange)
            IconButton(
              tooltip: context.l10n.exchangeSlip,
              icon: const Icon(AppIcons.share),
              onPressed: () => _shareExchangeSlip(context, ref, detail.value!),
            ),
          if (canDelete && detail.hasValue)
            IconButton(
              tooltip: context.l10n.delete,
              icon: const Icon(AppIcons.delete),
              onPressed: () async {
                final ok = await confirmAction(
                  context,
                  title: context.l10n.deleteReturnTitle,
                  message: context.l10n.deleteReturnBody,
                  confirmLabel: context.l10n.delete,
                  destructive: true,
                );
                if (!ok || !context.mounted) return;
                final done = await runTask(context, () => ref.read(apiClientProvider).delete('${kind.path}/$id'), success: context.l10n.returnDeleted);
                if (done) {
                  ref.notifyChanged(['returns', 'items', kind.isSales ? 'sales' : 'purchases', 'parties']);
                  if (context.mounted) context.pop();
                }
              },
            ),
        ],
      ),
      body: AsyncValueView<Json>(
        value: detail,
        onRetry: () => ref.invalidate(_returnDetailProvider('${kind.path}/$id')),
        data: (row) {
          final parent = row.obj(kind.parentKey);
          return ListView(
            padding: const EdgeInsets.all(Insets.lg),
            children: [
              SectionCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(parent.str('partyName', kind.partyLabel), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  Text('${_refOf(kind, parent)} · ${formatDate(row.date('returnDate'))}', style: context.text.bodySmall),
                  const SizedBox(height: Insets.md),
                  MoneyText(row.money('totalRefundAmount'), style: context.text.headlineSmall, weight: FontWeight.w800),
                  Text(context.l10n.refundedLower),
                  if (row.strOrNull('reason') != null) ...[const SizedBox(height: Insets.sm), Text(context.l10n.reasonLine(row.str('reason')))],
                  if (row.str('type', 'refund') != 'refund') ...[
                    const SizedBox(height: Insets.sm),
                    Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: Insets.xs, children: [
                      StatusChip(
                        row.str('type'),
                        label: switch (row.str('type')) {
                          'exchange' => context.l10n.returnTypeExchange,
                          'warranty' => context.l10n.returnTypeWarranty,
                          'replacement' => context.l10n.replacementFromSupplier,
                          _ => context.l10n.returnTypeRefund,
                        },
                        tone: row.str('type') == 'warranty' ? Tone.info : Tone.primary,
                        dense: true,
                      ),
                      if (row.objOrNull('exchangeSale') != null)
                        TextButton(
                          onPressed: () => context.push('/sales/${row.obj('exchangeSale').str('id')}'),
                          child: Text('${context.l10n.exchangeInvoice}: ${row.obj('exchangeSale').str('invoiceNumber')}'),
                        ),
                      if (warranty && row.strOrNull('claimId') != null)
                        TextButton(
                          onPressed: () => context.push('/warranty/claims/${row.str('claimId')}'),
                          child: Text(context.l10n.warrantyClaims),
                        ),
                    ]),
                  ],
                ]),
              ),
              if (kind.isSales && row.objOrNull('exchangeSale') != null) ...[
                const SizedBox(height: Insets.md),
                _ExchangeTakenCard(row: row),
              ],
              if (!kind.isSales && row.str('type', 'refund') == 'replacement') ...[
                const SizedBox(height: Insets.md),
                SectionCard(
                  title: context.l10n.replacementFromSupplier,
                  trailing: StatusChip(row.str('status')),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (row.date('sentAt') != null)
                      KeyValueRow(context.l10n.sentToSupplier, formatDate(row.date('sentAt'))),
                    if (row.date('expectedAt') != null)
                      KeyValueRow(context.l10n.expectedBack, formatDate(row.date('expectedAt'))),
                    if (warranty && row.strOrNull('claimId') != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => context.push('/warranty/claims/${row.str('claimId')}'),
                          child: Text(context.l10n.warrantyClaims),
                        ),
                      ),
                    if (row.strOrNull('replacementPurchaseId') != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () => context.push('/purchases/${row.str('replacementPurchaseId')}'),
                          child: Text(context.l10n.replacementPurchase),
                        ),
                      )
                    else if (row.str('status') == 'awaiting_replacement' &&
                        (ref.watch(storeProvider)?.can('purchase', 'create') ?? false))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton.icon(
                          // Everything a supplier can do is on the warranty
                          // page; a store without warranty just receives.
                          onPressed: () => warranty
                              ? context.push(settlePath(unitId: row.strOrNull('claimId') ?? id))
                              : receiveReplacementSheet(context, ref, id, row),
                          icon: const Icon(AppIcons.returnIn),
                          label: Text(warranty ? context.l10n.writeWhatCame : context.l10n.receiveReplacement),
                        ),
                      ),
                  ]),
                ),
              ],
              const SizedBox(height: Insets.md),
              SectionCard(
                title: context.l10n.navItems,
                child: Column(children: [
                  for (final line in row.objList('items'))
                    CopyOnHold(
                      text: line.strOrNull('serialNo'),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(line.obj('item').str('name', line.str('itemName', context.l10n.item))),
                        subtitle: Text([
                          '${context.l10n.quantity} ${formatQuantity(line.qty('quantity'))}',
                          if (line.strOrNull('condition') != null) statusLabel(line.str('condition')),
                          if (line.strOrNull('serialNo') != null) context.l10n.serialNo(line.str('serialNo')),
                        ].join(' · ')),
                        trailing: MoneyText(line.money('refundAmount'), style: context.text.bodyLarge),
                      ),
                    ),
                ]),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// What went out on an exchange and how the difference fell, as the server
/// recorded it (`exchangeSale` and `exchangeDifference` on the return).
class _ExchangeTakenCard extends ConsumerWidget {
  const _ExchangeTakenCard({required this.row});
  final Json row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warranty = ref.watch(warrantyProvider);
    final l10n = context.l10n;
    final exchange = row.obj('exchangeSale');
    final difference = row.money('exchangeDifference');
    return SectionCard(
      title: l10n.itemsTakenInstead,
      child: Column(children: [
        for (final line in exchange.objList('items'))
          CopyOnHold(
            text: line.strOrNull('serialNo'),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(line.str('itemName', l10n.item)),
              subtitle: Text([
                '${l10n.quantity} ${formatQuantity(line.qty('quantity'))} × ${formatMoney(line.money('price'))}',
                if (line.strOrNull('serialNo') != null) context.l10n.serialNo(line.str('serialNo')),
                if (warranty && line.strOrNull('warrantyLabel') != null) line.str('warrantyLabel'),
              ].join(' · ')),
              trailing: MoneyText(line.money('total'), style: context.text.bodyLarge),
            ),
          ),
        const Divider(),
        KeyValueRow(l10n.creditForReturn, formatMoney(row.money('totalRefundAmount'))),
        KeyValueRow(l10n.newGoods, formatMoney(exchange.money('total'))),
        KeyValueRow(
          difference > 0
              ? l10n.customerPays
              : difference < 0
                  ? l10n.storeOwes
                  : l10n.exchangeDifferenceLabel,
          formatMoney(difference.abs()),
          emphasize: true,
        ),
        if (difference > 0) KeyValueRow(l10n.collectedNow, formatMoney(exchange.money('receivedAmount'))),
      ]),
    );
  }
}

Future<void> _shareExchangeSlip(BuildContext context, WidgetRef ref, Json row) async {
  final store = ref.read(storeProvider);
  final bytes = await runWithProgress(
    context,
    () => buildExchangeSlipPdf(row, storeName: store?.name ?? 'Store', storeLogo: store?.logo),
  );
  final reference = row.obj('exchangeSale').str('invoiceNumber', row.obj('sale').str('invoiceNumber'));
  if (bytes != null) await sharePdfBytes(bytes, 'exchange-${pdfFileSlug(reference)}.pdf');
}

/// Find the sale/purchase (by invoice, reference or serial), pick lines and quantities.
class NewReturnScreen extends ConsumerStatefulWidget {
  const NewReturnScreen({super.key, required this.kind, this.initialQuery, this.initialType});
  final ReturnKind kind;
  final String? initialQuery;

  /// Supplier side: `replacement` opens on the warranty-exchange type, for the
  /// "send to supplier" button on the warranty stock register.
  final String? initialType;

  @override
  ConsumerState<NewReturnScreen> createState() => _NewReturnScreenState();
}

class _ReturnLine {
  _ReturnLine(this.source) : refund = source.money('price');
  final Json source;

  /// May be a fraction of the unit sold by weight or length (0.5 kg).
  Qty quantity = 0;
  Money refund;
  String condition = 'resellable';
  final serials = <String>{};

  Qty get maxQty => source.qty('returnableQty');

  /// What this line refunds, rounded the way the server rounds it.
  Money get refundAmount => roundMoney(quantity * refund);

  /// The exact sale line, so two lines of the same item stay apart on the
  /// server (older invoices have none and fall back to item matching).
  String? get saleItemId => source.strOrNull('saleItemId');

  /// A line with an open warranty claim cannot be refunded until the claim is
  /// resolved — the server refuses it, so the UI says so up front.
  String? get openClaimId => source.strOrNull('openClaimId');

  List<String> get availableSerials =>
      (source.str('serialNo')).split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
}

/// One item the customer takes instead, on an exchange. A serial-tracked item
/// carries one serial per unit, picked or scanned from stock, as at the POS.
class _ExchangeLine {
  _ExchangeLine(this.item) : price = item.salePrice;
  final Item item;
  Qty quantity = 1;
  Money price;
  final serials = <String>{};

  bool get tracksSerials => item.serialNoTracking;

  /// Serials still to pick before the exchange can be recorded.
  bool get needsSerials => tracksSerials && serials.length != quantity;

  void setSerials(Iterable<String> picked) {
    serials
      ..clear()
      ..addAll(picked);
    quantity = serials.isEmpty ? 1 : serials.length.toDouble();
  }

  Money get total => roundMoney(quantity * price);
}

class _NewReturnScreenState extends ConsumerState<NewReturnScreen> {
  late final _query = TextEditingController(text: widget.initialQuery ?? '');
  final _reason = TextEditingController();
  Json? _parent;
  List<_ReturnLine> _lines = [];
  bool _searching = false;
  String? _notFound;
  final _key = IdempotencyKey();

  /// Refund the money, or hand over other goods instead (sales only).
  bool _exchange = false;

  /// How a pure refund is settled: left on the customer's balance, or paid out.
  String _refundMode = 'credit';

  /// Supplier side: take the money back, or wait for a replacement unit.
  late String _purchaseReturnType = widget.initialType == 'replacement' ? 'replacement' : 'refund';
  DateTime? _expectedBack;
  final List<_ExchangeLine> _exchangeLines = [];
  final _received = TextEditingController();

  @override
  void initState() {
    super.initState();
    if ((widget.initialQuery ?? '').isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _lookup());
  }

  Future<void> _lookup() async {
    final q = _query.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _searching = true;
      _notFound = null;
    });
    try {
      final parent = await ref.read(apiClientProvider).getJson(widget.kind.lookupPath, query: {'q': q});
      setState(() {
        _parent = parent;
        _lines = parent.objList('items').map(_ReturnLine.new).toList();
      });
    } catch (error) {
      setState(() {
        _parent = null;
        _lines = [];
        _notFound = errorMessage(error);
      });
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  /// Sent to the supplier for another unit: no money moves, so none is asked
  /// for, shown or sent.
  bool get _forAnother => !widget.kind.isSales && _purchaseReturnType == 'replacement';

  Money get _totalRefund => _forAnother ? 0 : roundMoney(_lines.fold<double>(0, (sum, l) => sum + l.refundAmount));

  /// What the customer takes instead; 0 on a plain refund.
  Money get _exchangeTotal => _exchange ? roundMoney(_exchangeLines.fold<double>(0, (sum, l) => sum + l.total)) : 0;

  /// Positive: the customer pays the difference. Negative: the store owes it.
  Money get _difference => roundMoney(_exchangeTotal - _totalRefund);

  bool get _canSubmit => _forAnother
      ? _lines.any((line) => line.quantity > 0)
      : _totalRefund > 0 && (!_exchange || _exchangeLines.isNotEmpty);

  /// The line for [item], added if it isn't on the exchange yet.
  _ExchangeLine _exchangeLineFor(Item item) {
    final existing = _exchangeLines.where((l) => l.item.id == item.id).firstOrNull;
    if (existing != null) return existing;
    final line = _ExchangeLine(item);
    setState(() => _exchangeLines.add(line));
    return line;
  }

  Future<void> _addExchangeItem() async {
    final item = await pickItem(context, title: context.l10n.addExchangeItem);
    if (item == null || !mounted) return;
    final existing = _exchangeLines.any((l) => l.item.id == item.id);
    final line = _exchangeLineFor(item);
    if (line.tracksSerials) {
      await _pickExchangeSerials(line);
    } else if (existing) {
      setState(() => line.quantity++);
    }
  }

  /// Every serial of this item in stock, to tick or scan.
  Future<void> _pickExchangeSerials(_ExchangeLine line) async {
    final picked = await pickSerials(context, line.item, selected: line.serials.toList());
    if (picked == null || !mounted) return;
    setState(() => line.setSerials(picked));
  }

  /// Scan items or serials straight onto the exchange, as at the POS: a serial
  /// lands on its item's line, an item code adds the item (and asks for its
  /// serials when it is tracked).
  Future<void> _scanExchangeItems() => scanContinuous(
        context,
        title: context.l10n.scanItems,
        hint: context.l10n.scanItemsHint,
        onScan: (code) async {
          final ScanMatch? match;
          try {
            match = await resolveScannedCode(ref, code);
          } on ApiException catch (error) {
            return ScanOutcome.rejected(ScanReject.failed, message: errorMessage(error));
          }
          if (!mounted) return const ScanOutcome.rejected(ScanReject.failed);
          if (match == null) {
            return ScanOutcome.rejected(ScanReject.notFound, message: context.l10n.noItemForCode(code));
          }
          final serial = match.serial;
          if (serial != null && match.sold) {
            return ScanOutcome.rejected(ScanReject.alreadySold, message: context.l10n.serialAlreadySold(serial));
          }
          final item = match.item;
          final existing = _exchangeLines.any((l) => l.item.id == item.id);
          final line = _exchangeLineFor(item);
          if (serial != null) {
            setState(() => line.setSerials({...line.serials, serial}));
          } else if (line.tracksSerials) {
            await _pickExchangeSerials(line);
          } else if (existing) {
            setState(() => line.quantity++);
          }
          return const ScanOutcome.accepted();
        },
      );

  Future<void> _submit() async {
    final chosen = _lines.where((l) => l.quantity > 0).toList();
    if (chosen.isEmpty) {
      showInfo(context, context.l10n.chooseItemToReturn);
      return;
    }
    if (_exchange && _exchangeLines.isEmpty) {
      showInfo(context, context.l10n.exchangeNeedsItems);
      return;
    }
    final unpicked = _exchange ? _exchangeLines.where((l) => l.needsSerials).firstOrNull : null;
    if (unpicked != null) {
      showInfo(context, context.l10n.pickSerialsFor(unpicked.quantity.round(), unpicked.item.name));
      await _pickExchangeSerials(unpicked);
      return;
    }
    final collected = parseMoney(_received.text);
    final body = {
      if (widget.kind.isSales) 'saleId': _parent!.str('id') else 'purchaseId': _parent!.str('id'),
      if (_reason.text.trim().isNotEmpty) 'reason': _reason.text.trim(),
      if (widget.kind.isSales) 'type': _exchange ? 'exchange' : 'refund',
      if (widget.kind.isSales && !_exchange) 'refundMode': _refundMode,
      if (!widget.kind.isSales) 'type': _purchaseReturnType,
      if (!widget.kind.isSales && _purchaseReturnType == 'replacement' && _expectedBack != null)
        'expectedAt': _expectedBack!.toUtc().toIso8601String(),
      'items': [
        for (final line in chosen)
          {
            'itemId': line.source.str('itemId'),
            if (line.saleItemId != null) 'saleItemId': line.saleItemId,
            if (widget.kind.isSales) 'itemName': line.source.str('itemName'),
            'quantity': jsonQty(line.quantity),
            'unitPrice': _forAnother ? 0 : jsonNumber(line.refund),
            'refundAmount': _forAnother ? 0 : jsonNumber(line.refundAmount),
            if (widget.kind.isSales) 'condition': line.condition,
            if (line.serials.isNotEmpty) 'serialNo': line.serials.join(','),
          },
      ],
      if (_exchange && _exchangeLines.isNotEmpty)
        'exchange': {
          'items': [
            for (final line in _exchangeLines)
              {
                'itemId': line.item.id,
                'itemName': line.item.name,
                'quantity': jsonQty(line.quantity),
                'unitPrice': jsonNumber(line.price),
                if (line.serials.isNotEmpty) 'serialNo': line.serials.join(','),
                // No warranty on what goes out while the store gives none.
                if (ref.read(warrantyProvider) && line.item.defaultWarranty != null) ...{
                  'warrantyLabel': line.item.defaultWarranty!.label,
                  'warrantyDays': line.item.defaultWarranty!.days,
                },
              },
          ],
          if (collected > 0) 'receivedAmount': jsonNumber(collected),
        },
    };
    final ok = await runTask(
      context,
      () => ref.read(apiClientProvider).create(widget.kind.path, body, idempotencyKey: _key.forBody(body)),
      success: _exchange ? context.l10n.exchangeRecorded : context.l10n.returnRecorded,
    );
    if (!ok || !mounted) return;
    _key.reset();
    ref.notifyChanged(['returns', 'items', 'sales', 'purchases', 'parties', 'payments', 'warranty']);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final parent = _parent;
    return Scaffold(
      appBar: AppBar(title: Text(kind.isSales ? context.l10n.newSalesReturn : context.l10n.newPurchaseReturn)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
        children: [
          TextField(
            controller: _query,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _lookup(),
            decoration: InputDecoration(
              labelText: kind.isSales ? context.l10n.invoiceNumberOrSerial : context.l10n.referenceNumberOrSerial,
              prefixIcon: const Icon(AppIcons.search),
              suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: context.l10n.scan,
                  icon: const Icon(AppIcons.scan),
                  onPressed: () async {
                    final code = await scanOnce(context, title: context.l10n.scanInvoiceOrSerial);
                    if (code != null) {
                      _query.text = code;
                      await _lookup();
                    }
                  },
                ),
                IconButton(tooltip: context.l10n.find, icon: const Icon(AppIcons.arrowForward), onPressed: _lookup),
              ]),
            ),
          ),
          if (_searching) const InlineSpinner(),
          if (_notFound != null) Padding(padding: const EdgeInsets.all(Insets.lg), child: Text(_notFound!, style: TextStyle(color: context.colors.error))),
          if (parent != null) ...[
            const SizedBox(height: Insets.md),
            Card(
              child: ListTile(
                title: Text(parent.str('partyName', parent.str('billingName', kind.partyLabel)), style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${_refOf(kind, parent)} · ${formatDate(parent.date(kind.isSales ? 'saleDate' : 'purchaseDate'))}'),
                trailing: MoneyText(parent.money('total')),
              ),
            ),
            if (kind.isSales) ...[
              const SizedBox(height: Insets.md),
              ChoiceChips<bool>(
                options: const [false, true],
                selected: _exchange,
                label: (v) => v ? context.l10n.exchangeInstead : context.l10n.refundOnly,
                onSelected: (v) => setState(() => _exchange = v),
              ),
            ] else ...[
              const SizedBox(height: Insets.md),
              ChoiceChips<String>(
                options: const ['refund', 'replacement'],
                selected: _purchaseReturnType,
                label: (v) =>
                    v == 'replacement' ? context.l10n.replacementFromSupplier : context.l10n.refundOnly,
                onSelected: (v) => setState(() => _purchaseReturnType = v),
              ),
              if (_purchaseReturnType == 'replacement') ...[
                const SizedBox(height: Insets.md),
                DateField(
                  label: context.l10n.expectedBack,
                  value: _expectedBack,
                  clearable: true,
                  firstDate: DateTime.now().subtract(const Duration(days: 1)),
                  onChanged: (value) => setState(() => _expectedBack = value),
                ),
              ],
            ],
            SectionLabel(context.l10n.itemsToReturn, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm)),
            for (final line in _lines) _ReturnLineCard(line: line, isSales: kind.isSales, onChanged: () => setState(() {})),
            if (kind.isSales && _exchange) ...[
              SectionLabel(
                context.l10n.itemsTakenInstead,
                padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (ref.watch(itemScanProvider))
                    IconButton(
                      tooltip: context.l10n.scan,
                      icon: const Icon(AppIcons.scan),
                      onPressed: _scanExchangeItems,
                    ),
                  TextButton.icon(
                    onPressed: _addExchangeItem,
                    icon: const Icon(AppIcons.add),
                    label: Text(context.l10n.addExchangeItem),
                  ),
                ]),
              ),
              for (final line in _exchangeLines)
                _ExchangeLineCard(
                  line: line,
                  onChanged: () => setState(() {}),
                  onPickSerials: () => _pickExchangeSerials(line),
                  onRemove: () => setState(() => _exchangeLines.remove(line)),
                ),
              if (_exchangeLines.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Insets.sm),
                  child: Text(context.l10n.exchangeNeedsItems, style: context.text.bodySmall),
                ),
              if (_difference > 0) ...[
                const SizedBox(height: Insets.md),
                MoneyField(
                  controller: _received,
                  label: context.l10n.collectedNow,
                  helperText: '${context.l10n.customerPays} ${formatMoney(_difference)}',
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ],
            if (kind.isSales && !_exchange) ...[
              const SizedBox(height: Insets.lg),
              SectionLabel(context.l10n.howIsRefundPaid, padding: const EdgeInsets.fromLTRB(0, 0, 0, Insets.sm)),
              ChoiceChips<String>(
                options: const ['credit', 'cash'],
                selected: _refundMode,
                label: (v) => v == 'cash' ? context.l10n.refundInCash : context.l10n.refundAsCredit,
                onSelected: (v) => setState(() => _refundMode = v),
              ),
            ],
            const SizedBox(height: Insets.md),
            AppTextField(controller: _reason, label: context.l10n.reasonOptional, maxLines: 2),
          ],
        ],
      ),
      bottomNavigationBar: parent == null
          ? null
          : BottomActionBar(
              top: !(kind.isSales && _exchange)
                  ? null
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
                      child: Row(children: [
                        Expanded(
                          child: _MiniTotal(label: context.l10n.creditForReturn, amount: _totalRefund),
                        ),
                        Expanded(
                          child: _MiniTotal(label: context.l10n.newGoods, amount: _exchangeTotal),
                        ),
                      ]),
                    ),
              child: Row(children: [
                if (_forAnother) ...[
                  Expanded(child: Text(context.l10n.forAnotherNoMoney, style: context.text.bodySmall)),
                  const SizedBox(width: Insets.md),
                ] else Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      !(kind.isSales && _exchange)
                          ? context.l10n.refund
                          : _difference >= 0
                              ? context.l10n.customerPays
                              : context.l10n.storeOwes,
                      style: context.text.labelMedium,
                    ),
                    MoneyText(
                      !(kind.isSales && _exchange) ? _totalRefund : _difference.abs(),
                      style: context.text.headlineSmall,
                      weight: FontWeight.w800,
                    ),
                  ]),
                ),
                FilledButton(
                  onPressed: _canSubmit ? _submit : null,
                  child: Text(kind.isSales && _exchange ? context.l10n.recordExchange : context.l10n.recordReturn),
                ),
              ]),
            ),
    );
  }
}

class _ReturnLineCard extends StatelessWidget {
  const _ReturnLineCard({required this.line, required this.isSales, required this.onChanged});
  final _ReturnLine line;
  final bool isSales;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final source = line.source;
    final serials = line.availableSerials;
    final disabled = line.maxQty <= 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Insets.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(source.str('itemName'), style: const TextStyle(fontWeight: FontWeight.w600))),
              Text(formatMoney(source.money('price'))),
            ]),
            Text(
              disabled
                  ? context.l10n.alreadyFullyReturned
                  : context.l10n.canReturnOf('${formatQuantity(line.maxQty)}${source.strOrNull('unit') == null ? '' : ' ${source.str('unit')}'}', source.qty(isSales ? 'soldQty' : 'purchasedQty')),
              style: context.text.bodySmall,
            ),
            if (!disabled) ...[
              const SizedBox(height: Insets.sm),
              if (serials.isNotEmpty)
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final serial in serials)
                    CopyOnHold(
                      text: serial,
                      child: FilterChip(
                        label: Text(serial),
                        selected: line.serials.contains(serial),
                        onSelected: (selected) {
                          if (selected && line.serials.length >= line.maxQty) return;
                          selected ? line.serials.add(serial) : line.serials.remove(serial);
                          line.quantity = line.serials.length.toDouble();
                          onChanged();
                        },
                      ),
                    ),
                ])
              else
                Row(children: [
                  IconButton.outlined(
                    onPressed: line.quantity > 0
                        ? () {
                            line.quantity = math.max(0, roundQty(line.quantity - 1));
                            onChanged();
                          }
                        : null,
                    icon: const Icon(AppIcons.remove),
                  ),
                  // Tap to type a part of a unit (0.5 kg); the buttons move
                  // one whole unit at a time.
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () async {
                      final typed = await _askReturnQuantity(context, line.quantity, line.maxQty);
                      if (typed == null) return;
                      line.quantity = typed;
                      onChanged();
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
                      child: Center(child: Text(formatQuantity(line.quantity), textAlign: TextAlign.center, style: moneyStyle(context.text.titleMedium))),
                    ),
                  ),
                  IconButton.outlined(
                    onPressed: line.quantity < line.maxQty
                        ? () {
                            line.quantity = math.min(line.maxQty, roundQty(line.quantity + 1));
                            onChanged();
                          }
                        : null,
                    icon: const Icon(AppIcons.add),
                  ),
                ]),
              if (line.quantity > 0 && isSales) ...[
                const SizedBox(height: Insets.sm),
                ChoiceChips<String>(
                  options: const ['resellable', 'damaged', 'defective'],
                  selected: line.condition,
                  label: statusLabel,
                  onSelected: (v) {
                    line.condition = v;
                    onChanged();
                  },
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// A quantity typed in for a return line, kept within what can still come
/// back. Null when the dialog is dismissed or nothing usable was typed.
Future<Qty?> _askReturnQuantity(BuildContext context, Qty current, Qty max) async {
  final controller = TextEditingController(text: current == 0 ? '' : quantityInputText(current));
  final typed = await showDialog<Qty>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(dialogContext.l10n.quantity),
      content: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [DigitsInputFormatter.quantity],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.cancel)),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, parseQuantity(controller.text)), child: Text(dialogContext.l10n.ok)),
      ],
    ),
  );
  controller.dispose();
  if (typed == null || typed < 0) return null;
  return math.min(max, typed);
}

/// One half of the exchange maths, above the action bar.
class _MiniTotal extends StatelessWidget {
  const _MiniTotal({required this.label, required this.amount});
  final String label;
  final Money amount;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
      MoneyText(amount, style: context.text.titleSmall),
    ]);
  }
}

/// An item the customer takes instead: quantity and price, or — for a
/// serial-tracked item — the serials going out, one unit each.
class _ExchangeLineCard extends StatelessWidget {
  const _ExchangeLineCard({required this.line, required this.onChanged, required this.onPickSerials, required this.onRemove});
  final _ExchangeLine line;
  final VoidCallback onChanged;
  final VoidCallback onPickSerials;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final item = line.item;
    final l10n = context.l10n;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Insets.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600))),
            IconButton(
              tooltip: l10n.remove,
              icon: const Icon(AppIcons.close),
              onPressed: onRemove,
            ),
          ]),
          if (item.tracksStock)
            Text(l10n.leftInStock(stockAmount(item, item.currentStock)), style: context.text.bodySmall),
          const SizedBox(height: Insets.sm),
          if (line.tracksSerials) ...[
            Row(children: [
              OutlinedButton.icon(
                onPressed: onPickSerials,
                icon: const Icon(AppIcons.qrCode, size: 18),
                label: Text(line.serials.isEmpty ? l10n.pickSerial : l10n.serialCount(line.serials.length)),
                style: line.serials.isEmpty
                    ? OutlinedButton.styleFrom(foregroundColor: context.status.warning, side: BorderSide(color: context.status.warning))
                    : null,
              ),
              const Spacer(),
              MoneyText(line.total, style: context.text.titleSmall),
            ]),
            if (line.serials.isNotEmpty) ...[
              const SizedBox(height: Insets.sm),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final serial in line.serials)
                  CopyOnHold(
                    text: serial,
                    child: InputChip(
                      label: Text(serial),
                      onDeleted: () {
                        line.setSerials(line.serials.where((s) => s != serial).toList());
                        onChanged();
                      },
                    ),
                  ),
              ]),
            ],
          ] else
            Row(children: [
              IconButton.outlined(
                onPressed: line.quantity > 1
                    ? () {
                        line.quantity--;
                        onChanged();
                      }
                    : null,
                icon: const Icon(AppIcons.remove),
              ),
              SizedBox(width: 44, child: Text(formatQuantity(line.quantity), textAlign: TextAlign.center, style: moneyStyle(context.text.titleMedium))),
              IconButton.outlined(
                onPressed: () {
                  line.quantity++;
                  onChanged();
                },
                icon: const Icon(AppIcons.add),
              ),
              const Spacer(),
              MoneyText(line.total, style: context.text.titleSmall),
            ]),
        ]),
      ),
    );
  }
}

/// Scan serials straight into a comma-separated text box, skipping any the box
/// already holds. Shared by the receive-replacement sheet and the register.
Future<void> scanSerialsInto(BuildContext context, TextEditingController field) async {
  await scanContinuous(context, title: context.l10n.scanSerials, onScan: (code) {
    final already = field.text
        .split(',')
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet();
    if (already.contains(code.trim().toLowerCase())) {
      return ScanOutcome.rejected(ScanReject.alreadyAdded, message: context.l10n.serialAlreadyAdded(code));
    }
    final current = field.text.trim();
    field.text = current.isEmpty ? code : '$current, $code';
    field.selection = TextSelection.collapsed(offset: field.text.length);
    return const ScanOutcome.accepted();
  });
}

/// Receive the units the supplier sent back for a replacement return. They
/// arrive as a zero-cost purchase, and that stock arrival is what releases any
/// warranty claim waiting for the item (server: receive-replacement).
///
/// The server marks the whole return received at once, so the sheet always
/// lists every line on it — not only the one the user tapped. Also used by the
/// warranty stock register (`features/warranty/warranty_stock_screens.dart`).
Future<void> receiveReplacementSheet(BuildContext context, WidgetRef ref, String returnId, Json row) async {
  final lines = row.objList('items');
  if (lines.isEmpty) return;
  final serials = <String, TextEditingController>{
    for (final line in lines) line.str('id'): TextEditingController(),
  };
  final cost = TextEditingController();

  final confirmed = await showAppSheet<bool>(
    context,
    title: context.l10n.receiveReplacement,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(sheetContext.l10n.receiveAddsToStock, style: sheetContext.text.bodyMedium),
        const SizedBox(height: Insets.xs),
        Text(sheetContext.l10n.freeReplacementHint, style: sheetContext.text.bodySmall),
        const SizedBox(height: Insets.md),
        for (final line in lines) ...[
          Text(
            '${line.obj('item').str('name', line.str('itemName', sheetContext.l10n.item))} · ${sheetContext.l10n.unitsReceived}: ${formatQuantity(line.qty('quantity'))}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: Insets.xs),
          AppTextField(
            // The supplier's unit is a different one, so it carries a new
            // serial: this is what goes into stock, not the broken unit's.
            controller: serials[line.str('id')]!,
            label: sheetContext.l10n.newSerialNumbers,
            hint: 'SN-1, SN-2',
            textCapitalization: TextCapitalization.characters,
            suffix: IconButton(
              tooltip: sheetContext.l10n.scanSerials,
              icon: const Icon(AppIcons.scan),
              // Scan straight into the box, one unit after another, instead of
              // typing a serial off the back of a carton.
              onPressed: () => scanSerialsInto(sheetContext, serials[line.str('id')]!),
            ),
          ),
          const SizedBox(height: Insets.md),
        ],
        // Free by default: a warranty replacement usually costs nothing.
        MoneyField(controller: cost, label: sheetContext.l10n.costOptional),
        const SizedBox(height: Insets.lg),
        FilledButton(
          onPressed: () => Navigator.of(sheetContext).pop(true),
          child: Text(sheetContext.l10n.receiveReplacement),
        ),
      ]),
    ),
  );
  if (confirmed != true || !context.mounted) return;

  final body = {
    'items': [
      for (final line in lines)
        {
          'itemId': line.str('itemId'),
          'quantity': jsonQty(line.qty('quantity')),
          if (parseMoney(cost.text) > 0) 'costPrice': jsonNumber(parseMoney(cost.text)),
          if (serials[line.str('id')]!.text.trim().isNotEmpty)
            'serialNo': serials[line.str('id')]!.text.trim(),
        },
    ],
  };

  final ok = await runTask(
    context,
    () => ref.read(apiClientProvider).create('/purchase-returns/$returnId/receive-replacement', body),
    success: context.l10n.replacementReceived,
  );
  if (!ok) return;
  ref.notifyChanged(['returns', 'purchases', 'items', 'warranty', 'notifications', 'parties']);
}
