import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';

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

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    final api = ref.read(apiClientProvider);
    final canCreate = ref.watch(storeProvider)?.can(kind.resource, 'create') ?? false;
    final reload = Object.hash(_search, _range.key);
    final live = ref.changes(['returns']);
    return Scaffold(
      appBar: AppBar(title: Text(kind.title)),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              heroTag: 'new-return',
              onPressed: () => context.push('${kind.path}/new'),
              icon: const Icon(AppIcons.returns),
              label: Text(context.l10n.newReturn),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
            child: SearchField(hint: kind.isSales ? context.l10n.invoiceOrCustomer : context.l10n.referenceOrSupplier, onChanged: (v) => setState(() => _search = v)),
          ),
          FilterBar(children: [DateRangeChip(value: _range, onChanged: (v) => setState(() => _range = v))]),
          Expanded(
            child: PagedListView<Json>(
              reloadKey: reload,
              liveKey: live,
              header: _ReturnsSummary(kind: kind, query: _range.toQuery(), reloadKey: Object.hash(reload, live)),
              fetch: (offset, limit) => api.getPage(kind.path, (j) => j, query: {'search': _search, ..._range.toQuery(), 'offset': offset, 'limit': limit}),
              empty: EmptyState(icon: AppIcons.returns, title: context.l10n.noReturnsYet),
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
                      MoneyText(row.integer('totalRefundAmount'), style: context.text.bodyLarge),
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
        amount: data.integer('totalRefund'),
        caption: '${context.l10n.returnsLabel}: ${data.integer('totalCount')}',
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
    // A seller's `sales:delete` is for the invoices they created. A return has
    // no author and this list is not per-member, so reversing one stays with
    // the roles that manage everyone's sales — as the server requires.
    final canDelete = (store?.can(kind.resource, 'delete') ?? false) && (!kind.isSales || (store?.manageAllSales ?? false));
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.returnTitle),
        actions: [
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
                  MoneyText(row.integer('totalRefundAmount'), style: context.text.headlineSmall, weight: FontWeight.w800),
                  Text(context.l10n.refundedLower),
                  if (row.strOrNull('reason') != null) ...[const SizedBox(height: Insets.sm), Text(context.l10n.reasonLine(row.str('reason')))],
                ]),
              ),
              const SizedBox(height: Insets.md),
              SectionCard(
                title: context.l10n.navItems,
                child: Column(children: [
                  for (final line in row.objList('items'))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(line.obj('item').str('name', line.str('itemName', context.l10n.item))),
                      subtitle: Text([
                        'Qty ${line.integer('quantity')}',
                        if (line.strOrNull('condition') != null) statusLabel(line.str('condition')),
                        if (line.strOrNull('serialNo') != null) 'S/N ${line.str('serialNo')}',
                      ].join(' · ')),
                      trailing: MoneyText(line.integer('refundAmount'), style: context.text.bodyLarge),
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

/// Find the sale/purchase (by invoice, reference or serial), pick lines and quantities.
class NewReturnScreen extends ConsumerStatefulWidget {
  const NewReturnScreen({super.key, required this.kind, this.initialQuery});
  final ReturnKind kind;
  final String? initialQuery;

  @override
  ConsumerState<NewReturnScreen> createState() => _NewReturnScreenState();
}

class _ReturnLine {
  _ReturnLine(this.source) : refund = source.integer('price');
  final Json source;
  int quantity = 0;
  int refund;
  String condition = 'resellable';
  final serials = <String>{};

  int get maxQty => source.integer('returnableQty');
  List<String> get availableSerials =>
      (source.str('serialNo')).split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
}

class _NewReturnScreenState extends ConsumerState<NewReturnScreen> {
  late final _query = TextEditingController(text: widget.initialQuery ?? '');
  final _reason = TextEditingController();
  Json? _parent;
  List<_ReturnLine> _lines = [];
  bool _searching = false;
  String? _notFound;
  final _key = IdempotencyKey();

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

  int get _totalRefund => _lines.fold(0, (sum, l) => sum + l.quantity * l.refund);

  Future<void> _submit() async {
    final chosen = _lines.where((l) => l.quantity > 0).toList();
    if (chosen.isEmpty) {
      showInfo(context, context.l10n.chooseItemToReturn);
      return;
    }
    final body = {
      if (widget.kind.isSales) 'saleId': _parent!.str('id') else 'purchaseId': _parent!.str('id'),
      if (_reason.text.trim().isNotEmpty) 'reason': _reason.text.trim(),
      'items': [
        for (final line in chosen)
          {
            'itemId': line.source.str('itemId'),
            if (widget.kind.isSales) 'itemName': line.source.str('itemName'),
            'quantity': line.quantity,
            'refundAmount': line.quantity * line.refund,
            if (widget.kind.isSales) 'condition': line.condition,
            if (line.serials.isNotEmpty) 'serialNo': line.serials.join(','),
          },
      ],
    };
    final ok = await runTask(context, () => ref.read(apiClientProvider).create(widget.kind.path, body, idempotencyKey: _key.forBody(body)), success: context.l10n.returnRecorded);
    if (!ok || !mounted) return;
    ref.notifyChanged(['returns', 'items', widget.kind.isSales ? 'sales' : 'purchases', 'parties']);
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
          if (_searching) const Padding(padding: EdgeInsets.all(Insets.xl), child: Center(child: CircularProgressIndicator())),
          if (_notFound != null) Padding(padding: const EdgeInsets.all(Insets.lg), child: Text(_notFound!, style: TextStyle(color: context.colors.error))),
          if (parent != null) ...[
            const SizedBox(height: Insets.md),
            Card(
              child: ListTile(
                title: Text(parent.str('partyName', parent.str('billingName', kind.partyLabel)), style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${_refOf(kind, parent)} · ${formatDate(parent.date(kind.isSales ? 'saleDate' : 'purchaseDate'))}'),
                trailing: MoneyText(parent.integer('total')),
              ),
            ),
            SectionLabel(context.l10n.itemsToReturn, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm)),
            for (final line in _lines) _ReturnLineCard(line: line, isSales: kind.isSales, onChanged: () => setState(() {})),
            const SizedBox(height: Insets.md),
            AppTextField(controller: _reason, label: context.l10n.reasonOptional, maxLines: 2),
          ],
        ],
      ),
      bottomNavigationBar: parent == null
          ? null
          : BottomActionBar(
              child: Row(children: [
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.l10n.refund, style: context.text.labelMedium),
                    MoneyText(_totalRefund, style: context.text.headlineSmall, weight: FontWeight.w800),
                  ]),
                ),
                FilledButton(onPressed: _totalRefund > 0 ? _submit : null, child: Text(context.l10n.recordReturn)),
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
              Text(formatMoney(source.integer('price'))),
            ]),
            Text(
              disabled
                  ? context.l10n.alreadyFullyReturned
                  : context.l10n.canReturnOf('${line.maxQty}${source.strOrNull('unit') == null ? '' : ' ${source.str('unit')}'}', source.integer(isSales ? 'soldQty' : 'purchasedQty')),
              style: context.text.bodySmall,
            ),
            if (!disabled) ...[
              const SizedBox(height: Insets.sm),
              if (serials.isNotEmpty)
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final serial in serials)
                    FilterChip(
                      label: Text(serial),
                      selected: line.serials.contains(serial),
                      onSelected: (selected) {
                        if (selected && line.serials.length >= line.maxQty) return;
                        selected ? line.serials.add(serial) : line.serials.remove(serial);
                        line.quantity = line.serials.length;
                        onChanged();
                      },
                    ),
                ])
              else
                Row(children: [
                  IconButton.outlined(
                    onPressed: line.quantity > 0
                        ? () {
                            line.quantity--;
                            onChanged();
                          }
                        : null,
                    icon: const Icon(AppIcons.remove),
                  ),
                  SizedBox(width: 44, child: Text('${line.quantity}', textAlign: TextAlign.center, style: moneyStyle(context.text.titleMedium))),
                  IconButton.outlined(
                    onPressed: line.quantity < line.maxQty
                        ? () {
                            line.quantity++;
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
