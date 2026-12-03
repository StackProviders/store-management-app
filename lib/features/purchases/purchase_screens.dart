import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/item_variants.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/scan_lookup.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/scanner.dart';
import '../../core/widgets/serial_sheet.dart';
import '../../core/widgets/variant_picker.dart';
import '../../l10n/l10n.dart';
import '../payments/payment_screens.dart' show InvoicePaymentHistory;
import '../sales/sale_detail_screen.dart' show shareOrPrintInvoice;
import 'purchase_payment_sheet.dart';

// ── List ───────────────────────────────────────────────────────────────────

class PurchasesListScreen extends ConsumerStatefulWidget {
  const PurchasesListScreen({super.key});

  @override
  ConsumerState<PurchasesListScreen> createState() => _PurchasesListScreenState();
}

class _PurchasesListScreenState extends ConsumerState<PurchasesListScreen> {
  final _searchController = TextEditingController();
  String _search = '';
  DateRangeValue _range = DateRangeValue.all();
  // paid / due / partial / unpaid; Paid and Payable on the summary set it.
  String? _paymentStatus;

  /// Tapping a summary figure filters to it; tapping it again clears it.
  void _togglePayment(String value) => setState(() => _paymentStatus = _paymentStatus == value ? null : value);

  /// Scan a product's barcode or a serial to find the purchases it appears in.
  Future<void> _scan() async {
    final code = await scanOnce(context, title: context.l10n.scanBarcode);
    if (code == null || !mounted) return;
    _searchController.text = code;
    setState(() => _search = code);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.read(apiClientProvider);
    final store = ref.watch(storeProvider);
    final reload = Object.hash(_search, _range.key, _paymentStatus);
    final live = ref.changes(['purchases', 'returns', 'payments']);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.purchases),
        actions: [IconButton(tooltip: context.l10n.purchaseReturns, icon: const Icon(AppIcons.returns), onPressed: () => context.push('/purchase-returns'))],
      ),
      floatingActionButton: (store?.can('purchase', 'create') ?? false)
          ? FloatingActionButton.extended(
              heroTag: 'new-purchase',
              onPressed: () => context.push('/purchases/new'),
              icon: const Icon(AppIcons.add),
              label: Text(context.l10n.qaNewPurchase),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
            child: SearchField(
              controller: _searchController,
              hint: context.l10n.searchPurchasesHint,
              onChanged: (v) => setState(() => _search = v),
              trailing: ref.watch(itemScanProvider) ? IconButton(tooltip: context.l10n.scan, icon: const Icon(AppIcons.scan), onPressed: _scan) : null,
            ),
          ),
          FilterBar(children: [
            DateRangeChip(value: _range, onChanged: (v) => setState(() => _range = v)),
            OptionFilterChip<String>(
              label: context.l10n.payment,
              value: _paymentStatus,
              options: paymentFilterOptions,
              // Same word as the figure above it.
              optionLabel: (v) => v == 'due' ? context.l10n.payable : statusLabel(v),
              onChanged: (v) => setState(() => _paymentStatus = v),
            ),
          ]),
          Expanded(
            child: PagedListView<Purchase>(
              reloadKey: reload,
              liveKey: live,
              // Only the range changes the figures: a filter tap keeps the card on screen.
              header: _PurchaseSummary(
                query: _range.toQuery(),
                reloadKey: Object.hash(_range.key, live),
                payment: _paymentStatus,
                onPayment: _togglePayment,
              ),
              fetch: (offset, limit) => api.getPage('/purchases', Purchase.fromJson, query: {
                'search': _search,
                ...paymentFilterQuery(_paymentStatus, settledStatus: 'received'),
                ..._range.toQuery(),
                'offset': offset,
                'limit': limit,
              }),
              empty: EmptyState(
                icon: AppIcons.purchase,
                title: _search.isNotEmpty || _paymentStatus != null || !_range.isAll ? context.l10n.noPurchasesMatch : context.l10n.noPurchasesYet,
              ),
              itemBuilder: (context, p, _) {
                final row = AppListRow(
                  leading: AppAvatar(label: p.partyName, size: 44, square: true),
                  title: Text(p.partyName, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    '${p.referenceNumber ?? '—'} · ${formatDate(p.date)} · ${context.l10n.itemCount(p.itemCount)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MoneyText(p.total, style: context.text.titleSmall, weight: FontWeight.w800),
                      const SizedBox(height: 4),
                      // Free goods from a supplier settling a warranty claim:
                      // a ৳0 "Paid" row would read like an ordinary purchase.
                      if (p.isWarrantyReplacement)
                        StatusChip('warranty', label: context.l10n.warrantyReplacement, tone: Tone.info, dense: true)
                      else if (p.isDraft)
                        const StatusChip('draft', dense: true)
                      else
                        StatusChip(p.paymentStatus, dense: true),
                    ],
                  ),
                  onTap: () => context.push('/purchases/${p.id}'),
                );
                if (!p.isDraft) return row;
                return ColoredBox(color: context.status.warning.withValues(alpha: 0.06), child: row);
              },
            ),
          ),
        ],
      ),
    );
  }
}

final _purchaseSummaryProvider = FutureProvider.autoDispose.family<Json, String>((ref, key) {
  return ref.read(apiClientProvider).getJson('/purchases/summary', query: Uri.splitQueryString(key.split('|').first));
});

class _PurchaseSummary extends ConsumerWidget {
  const _PurchaseSummary({required this.query, required this.reloadKey, required this.payment, required this.onPayment});
  final Map<String, String> query;
  final Object reloadKey;
  final String? payment;
  final ValueChanged<String> onPayment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(_purchaseSummaryProvider('${Uri(queryParameters: query).query}|$reloadKey'));
    return summary.maybeWhen(
      orElse: () => const SizedBox(height: Insets.sm),
      data: (d) => SummaryStrip(
        label: context.l10n.purchased,
        amount: d.money('totalAmount'),
        caption: context.l10n.billsCount(d.integer('totalCount')),
        stats: [
          SummaryStat(context.l10n.statusPaid, d.money('paidAmount'),
              color: context.status.success, selected: payment == 'paid', onTap: () => onPayment('paid')),
          SummaryStat(context.l10n.payable, d.money('balance'), color: context.status.warning, selected: payment == 'due', onTap: () => onPayment('due')),
        ],
      ),
    );
  }
}

// ── Detail ─────────────────────────────────────────────────────────────────

final purchaseDetailProvider = FutureProvider.autoDispose.family<Purchase, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => (c['purchases'] ?? 0) + (c['payments'] ?? 0)));
  return Purchase.fromJson(await ref.read(apiClientProvider).getJson('/purchases/$id'));
});

class PurchaseDetailScreen extends ConsumerWidget {
  const PurchaseDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchase = ref.watch(purchaseDetailProvider(id));
    final store = ref.watch(storeProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(purchase.value?.referenceNumber ?? context.l10n.purchase),
        actions: [
          if (purchase.hasValue)
            PopupMenuButton<String>(
              onSelected: (action) async {
                switch (action) {
                  case 'edit':
                    await context.push('/purchases/$id/edit');
                  case 'return':
                    await context.push('/purchase-returns/new?q=${Uri.encodeComponent(purchase.value!.referenceNumber ?? id)}');
                  case 'print':
                    await shareOrPrintInvoice(context, ref, '/purchases/$id/invoice', print: true);
                  case 'delete':
                    final ok = await confirmAction(
                      context,
                      title: context.l10n.deletePurchaseTitle,
                      message: context.l10n.deletePurchaseBody,
                      confirmLabel: context.l10n.delete,
                      destructive: true,
                    );
                    if (!ok || !context.mounted) return;
                    final done = await runTask(context, () => ref.read(apiClientProvider).delete('/purchases/$id'), success: context.l10n.purchaseDeleted);
                    if (done) {
                      ref.notifyChanged(['purchases', 'items', 'parties']);
                      if (context.mounted) context.pop();
                    }
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'print', child: ListTile(leading: const Icon(AppIcons.print), title: Text(context.l10n.print))),
                if (store?.can('purchase', 'update') ?? false) PopupMenuItem(value: 'edit', child: ListTile(leading: const Icon(AppIcons.edit), title: Text(context.l10n.edit))),
                if ((store?.can('purchase', 'create') ?? false) && !purchase.value!.isDraft)
                  PopupMenuItem(value: 'return', child: ListTile(leading: const Icon(AppIcons.returns), title: Text(context.l10n.returnItems))),
                if (store?.can('purchase', 'delete') ?? false) PopupMenuItem(value: 'delete', child: ListTile(leading: const Icon(AppIcons.delete), title: Text(context.l10n.delete))),
              ],
            ),
        ],
      ),
      body: AsyncValueView<Purchase>(
        value: purchase,
        onRetry: () => ref.invalidate(purchaseDetailProvider(id)),
        data: (p) => ListView(
          padding: const EdgeInsets.all(Insets.lg),
          children: [
            SectionCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(p.partyName, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                  if (p.isWarrantyReplacement)
                    StatusChip('warranty', label: context.l10n.warrantyReplacement, tone: Tone.info)
                  else if (p.isDraft)
                    const StatusChip('draft')
                  else
                    StatusChip(p.paymentStatus),
                ]),
                const SizedBox(height: Insets.md),
                MoneyText(p.total, style: context.text.headlineMedium, weight: FontWeight.w800),
                Text(formatDate(p.date), style: context.text.bodySmall),
              ]),
            ),
            const SizedBox(height: Insets.md),
            SectionCard(
              title: context.l10n.itemCount(p.lines.length),
              child: Column(children: [
                for (final line in p.lines)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AppAvatar(imageUrl: line.image, label: line.itemName, size: 40, square: true),
                    title: Row(children: [
                      Expanded(child: Text(line.itemName)),
                      if (line.variantLabel case final label? when label.isNotEmpty) ...[
                        const SizedBox(width: Insets.sm),
                        VariantBadge(label, dense: true),
                      ],
                    ]),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${formatQuantity(line.quantity)}${(line.useSecondaryUnit ? line.secondaryUnit?.shortName : line.unit?.shortName) == null ? '' : ' ${line.useSecondaryUnit ? line.secondaryUnit!.shortName : line.unit!.shortName}'} × ${formatMoney(line.costPrice)}',
                        ),
                        // Spelling every serial out here ran one line to a
                        // dozen rows on a boxful; the count opens the list.
                        if (line.serials.isNotEmpty)
                          InkWell(
                            onTap: () => showSerialSheet(
                              context,
                              title: line.itemName,
                              serials: line.serials,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(
                                  context.l10n.serialCount(line.serials.length),
                                  style: context.text.bodySmall?.copyWith(
                                    color: context.colors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Icon(AppIcons.chevronRight, size: 13, color: context.colors.primary),
                              ]),
                            ),
                          ),
                      ],
                    ),
                    trailing: MoneyText(line.total, style: context.text.bodyLarge),
                  ),
              ]),
            ),
            const SizedBox(height: Insets.md),
            SectionCard(
              title: context.l10n.payment,
              child: Column(children: [
                KeyValueRow(context.l10n.subtotal, formatMoney(p.subtotal)),
                if (p.discount > 0) KeyValueRow(context.l10n.discount, '- ${formatMoney(p.discount)}'),
                KeyValueRow(context.l10n.total, formatMoney(p.total), emphasize: true),
                KeyValueRow(context.l10n.statusPaid, formatMoney(p.paidAmount)),
                // Kept since the server started saving it; older bills have none.
                if (p.paymentMethod != null && p.paidAtPurchase > 0) KeyValueRow(context.l10n.method, paymentMethodLabel(p.paymentMethod)),
                if (p.due > 0) KeyValueRow(context.l10n.payable, formatMoney(p.due)),
              ]),
            ),
            if (!p.isDraft) ...[
              const SizedBox(height: Insets.md),
              InvoicePaymentHistory(
                initialLabel: context.l10n.paidAtPurchase,
                initialAmount: p.paidAtPurchase,
                initialMethod: p.paymentMethod,
                initialDate: p.date,
                payments: p.payments,
              ),
            ],
            if (p.notes != null) ...[const SizedBox(height: Insets.md), SectionCard(title: context.l10n.notes, child: Text(p.notes!))],
          ],
        ),
      ),
      bottomNavigationBar: purchase.hasValue
          ? BottomActionBar(
              child: Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => shareOrPrintInvoice(context, ref, '/purchases/$id/invoice', print: false),
                    icon: const Icon(AppIcons.share),
                    label: Text(context.l10n.share),
                  ),
                ),
                if (purchase.value!.due > 0 && purchase.value!.partyId != null && (store?.can('payment', 'create') ?? false)) ...[
                  const SizedBox(width: Insets.sm),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.push('/payments/new?type=OUT&partyId=${purchase.value!.partyId}&saleId=$id'),
                      icon: const Icon(AppIcons.moneyOut),
                      label: Text(context.l10n.payAmount(formatMoney(purchase.value!.due))),
                    ),
                  ),
                ],
              ]),
            )
          : null,
    );
  }
}

// ── Form ───────────────────────────────────────────────────────────────────

class _PurchaseLine {
  _PurchaseLine({required this.item, required this.costPrice, this.quantity = 1, this.useSecondaryUnit = false, List<String>? serials, this.variantId}) : serials = serials ?? [];
  final Item item;
  Money costPrice;

  /// May be a fraction of the unit: 12.5 kg (to a thousandth).
  Qty quantity;
  bool useSecondaryUnit;
  final List<String> serials;

  /// The combination being bought, for an item counted by option. The units
  /// arriving do not exist yet, so the line says what they are and each
  /// serial received is bound to it (docs/VARIANT_STOCK_PLAN.md).
  String? variantId;
  late final costController = TextEditingController(text: moneyInputText(costPrice));
  late final qtyController = TextEditingController(text: quantityInputText(quantity));

  bool get hasSecondary => item.hasSecondaryUnit;
  String? get unitName => useSecondaryUnit ? item.secondaryUnit?.shortName : item.unit?.shortName;
  /// Rounded per line, the way the server works the bill out.
  Money get total => roundMoney(quantity * costPrice);

  ItemVariant? get variant => item.variantById(variantId);

  /// True while this line still has to say which combination it buys.
  bool get needsVariant => item.countsByOption && variant == null;
}

class PurchaseFormScreen extends ConsumerStatefulWidget {
  const PurchaseFormScreen({super.key, this.editId});
  final String? editId;

  @override
  ConsumerState<PurchaseFormScreen> createState() => _PurchaseFormScreenState();
}

class _PurchaseFormScreenState extends ConsumerState<PurchaseFormScreen> with UnsavedChangesGuard {
  final _lines = <_PurchaseLine>[];
  Party? _supplier;
  final _reference = TextEditingController();
  final _notes = TextEditingController();
  // What an edited purchase had paid, and how. A new one is taken as paid in
  // full in the payment sheet; nothing is paid on a draft until it is received.
  Money? _editPaid;
  String? _editMethod;
  final _discountController = TextEditingController();
  Money _discount = 0;
  DateTime _date = DateTime.now();
  bool _loading = false;
  final _key = IdempotencyKey();

  bool get _isEdit => widget.editId != null;
  Money get _subtotal => roundMoney(_lines.fold<double>(0, (s, l) => s + l.total));
  Money get _total => roundMoney(math.max(0, _subtotal - _discount));

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _load();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => rememberPristine());
    }
  }

  @override
  Object? formFingerprint() => [
        _supplier?.id,
        _reference.text,
        _date.toIso8601String(),
        for (final l in _lines) [l.item.id, l.quantity, l.costPrice, l.useSecondaryUnit, l.serials, l.variantId],
        _discount,
        _notes.text,
      ];

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final p = Purchase.fromJson(await ref.read(apiClientProvider).getJson('/purchases/${widget.editId}'));
      final catalog = ref.read(catalogProvider);
      _lines
        ..clear()
        ..addAll(p.lines.map((l) => _PurchaseLine(
              item: catalog.byId(l.itemId) ?? Item(id: l.itemId, name: l.itemName, unit: l.unit, secondaryUnit: l.secondaryUnit, conversionRate: l.conversionRate),
              costPrice: l.costPrice,
              quantity: l.quantity,
              useSecondaryUnit: l.useSecondaryUnit,
              serials: l.serials,
              variantId: l.variantId,
            )));
      if (p.partyId != null) _supplier = Party(id: p.partyId!, type: 'supplier', name: p.partyName);
      _reference.text = p.referenceNumber ?? '';
      _notes.text = p.notes ?? '';
      _editPaid = p.paidAmount;
      _editMethod = p.paymentMethod;
      _discount = p.discount;
      _discountController.text = p.discount == 0 ? '' : moneyInputText(p.discount);
      _date = p.invoiceDate ?? p.createdAt ?? DateTime.now();
      rememberPristine();
    } catch (error) {
      if (mounted) showError(context, error);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _add(Item item) async {
    // An item counted by option is bought one combination per line: the
    // server has to know which units are arriving before any stock moves.
    String? variantId;
    if (item.countsByOption) {
      final options = item.sellableVariants;
      final picked = options.length == 1
          ? options.first
          : await pickVariant(
              context,
              item,
              subtitle: context.l10n.oneLinePerCombination(variantFieldList(item.variantFields)),
              storeFields: ref.read(storeProvider)?.itemSettings.customFields ?? const [],
            );
      if (picked == null || !mounted) return;
      variantId = picked.id;
    }
    final existing = _lines
        .where((l) => l.item.id == item.id && (!item.countsByOption || l.variantId == variantId))
        .firstOrNull;
    setState(() {
      if (existing != null) {
        if (!item.serialNoTracking) {
          existing.quantity = roundQty(existing.quantity + 1);
          existing.qtyController.text = quantityInputText(existing.quantity);
        }
      } else {
        _lines.add(_PurchaseLine(
          item: item,
          costPrice: item.purchasePrice ?? 0,
          quantity: item.serialNoTracking ? 0 : 1,
          variantId: variantId,
        ));
      }
    });
    final line = existing ?? _lines.last;
    if (item.serialNoTracking) await _receiveSerials(line);
  }

  /// Changes which combination a line buys. The units scanned in stay: they
  /// are new stock, and they are bound to whatever the line says.
  Future<void> _editVariant(_PurchaseLine line) async {
    final picked = await pickVariant(
      context,
      line.item,
      selectedId: line.variantId,
      storeFields: ref.read(storeProvider)?.itemSettings.customFields ?? const [],
    );
    if (picked == null || !mounted) return;
    setState(() => line.variantId = picked.id);
  }

  /// Continuous scan of new serial numbers (bulk receive).
  Future<void> _receiveSerials(_PurchaseLine line) async {
    final api = ref.read(apiClientProvider);
    await scanContinuous(context, title: context.l10n.receiveSerialsFor(line.item.name), hint: context.l10n.scanEachUnitSerial, onScan: (code) async {
      if (line.serials.any((s) => s.toLowerCase() == code.toLowerCase())) {
        return ScanOutcome.rejected(ScanReject.alreadyAdded, message: context.l10n.serialAlreadyAdded(code));
      }
      try {
        final check = await api.getJson('/serials/check', query: {'serialNo': code});
        if (check['available'] != true) {
          return ScanOutcome.rejected(
            ScanReject.alreadyExists,
            message: check['message']?.toString() ?? (mounted ? context.l10n.serialAlreadyExists(code) : null),
          );
        }
      } catch (_) {
        // Offline: taken on trust here and checked again when the purchase saves.
      }
      setState(() {
        line.serials.add(code);
        line.quantity = line.serials.length.toDouble();
      });
      return const ScanOutcome.accepted();
    });
  }

  Future<void> _typeSerial(_PurchaseLine line) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.addSerialNumber),
        content: TextField(controller: controller, autofocus: true, decoration: InputDecoration(labelText: dialogContext.l10n.serialImei)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: Text(dialogContext.l10n.add)),
        ],
      ),
    );
    if (value == null || value.isEmpty) return;
    setState(() {
      if (!line.serials.contains(value)) line.serials.add(value);
      line.quantity = line.serials.length.toDouble();
    });
  }

  /// The line's serials, with room to read, correct and remove them.
  ///
  /// The sheet works on the line's own list and calls back on every change,
  /// so the quantity it drives stays right while the sheet is open, and the
  /// Scan and Type buttons inside it are the same checked flows as the form's.
  Future<void> _manageSerials(_PurchaseLine line) async {
    await showSerialSheet(
      context,
      title: line.item.name,
      serials: line.serials,
      onChanged: () => setState(() => line.quantity = line.serials.length.toDouble()),
      onScan: () => _receiveSerials(line),
      onType: () => _typeSerial(line),
    );
    if (mounted) setState(() => line.quantity = line.serials.length.toDouble());
  }

  Future<void> _save({required bool draft}) async {
    if (_lines.isEmpty || _lines.any((l) => l.quantity <= 0)) {
      showInfo(context, context.l10n.addItemsWithQuantity);
      return;
    }
    if (_lines.where((l) => l.needsVariant).firstOrNull case final line?) {
      showInfo(context, context.l10n.chooseCombination(variantFieldList(line.item.variantFields)));
      return;
    }
    // Receiving the stock settles the bill the way a sale's checkout does:
    // paid in full unless the shop says otherwise. A draft pays nothing yet.
    var paid = _editPaid ?? 0;
    var method = _editMethod;
    if (!draft) {
      final payment = await showPurchasePayment(
        context,
        total: _total,
        initialPaid: _editPaid == null ? _total : math.min(_editPaid!, _total),
        initialMethod: _editMethod ?? 'cash',
        hasSupplier: _supplier != null,
        actionLabel: _isEdit ? context.l10n.save : context.l10n.receiveStock,
      );
      if (payment == null || !mounted) return;
      paid = payment.paid;
      method = payment.method;
    }
    final body = {
      if (_reference.text.trim().isNotEmpty) 'invoiceNumber': _reference.text.trim(),
      'invoiceDate': _date.toUtc().toIso8601String(),
      if (_supplier != null) ...{'partyId': _supplier!.id, 'partyName': _supplier!.name},
      'items': [
        for (final l in _lines)
          {
            'itemId': l.item.id,
            'quantity': jsonQty(l.quantity),
            'unitPrice': jsonNumber(l.costPrice),
            'variantId': ?l.variantId,
            if (l.serials.isNotEmpty) 'serialNo': l.serials.join(','),
            if (l.hasSecondary) 'conversionRate': l.item.conversionRate,
            'useSecondaryUnit': l.useSecondaryUnit,
          },
      ],
      'discount': jsonNumber(_discount),
      'paidAmount': jsonNumber(paid),
      'paymentMethod': ?method,
      if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
      'status': draft ? 'draft' : 'received',
    };
    final api = ref.read(apiClientProvider);
    final ok = await runTask(context, () async {
      if (_isEdit) {
        await api.patch('/purchases/${widget.editId}', body: body);
      } else {
        await api.create('/purchases', body, idempotencyKey: _key.forBody(body));
      }
    }, success: _isEdit ? context.l10n.purchaseUpdated : (draft ? context.l10n.draftSaved : context.l10n.purchaseSaved));
    if (!ok || !mounted) return;
    markSaved();
    ref.notifyChanged(['purchases', 'items', 'parties']);
    await ref.read(catalogProvider.notifier).sync();
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) => guardPop(child: _buildForm(context));

  Widget _buildForm(BuildContext context) {
    if (_loading) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? context.l10n.editPurchase : context.l10n.qaNewPurchase),
        actions: [if (!_isEdit) TextButton(onPressed: () => _save(draft: true), child: Text(context.l10n.saveDraft))],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
        children: [
          Card(
            child: ListTile(
              leading: AppAvatar(label: _supplier?.name ?? context.l10n.supplier, icon: _supplier == null ? AppIcons.purchase : null, size: 40),
              title: Text(_supplier?.name ?? context.l10n.chooseSupplier, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: _supplier?.phone == null ? null : Text(_supplier!.phone!),
              trailing: const Icon(AppIcons.chevronRight),
              onTap: () async {
                final party = await pickParty(context, type: 'supplier', title: context.l10n.supplier);
                if (party != null) setState(() => _supplier = party);
              },
            ),
          ),
          const SizedBox(height: Insets.md),
          Row(children: [
            Expanded(child: AppTextField(controller: _reference, label: context.l10n.billReferenceNo)),
            const SizedBox(width: Insets.sm),
            Expanded(child: DateField(label: context.l10n.date, value: _date, onChanged: (d) => setState(() => _date = d ?? _date))),
          ]),
          const SizedBox(height: Insets.md),
          OutlinedButton.icon(
            onPressed: () async {
              final item = await pickItem(context, type: 'product', activeOnly: false, allowCreate: true);
              if (item != null) await _add(item);
            },
            icon: const Icon(AppIcons.add),
            label: Text(context.l10n.addItem),
          ),
          const SizedBox(height: Insets.md),
          for (final line in _lines)
            Card(
              margin: const EdgeInsets.only(bottom: Insets.sm),
              child: Padding(
                padding: const EdgeInsets.all(Insets.md),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(line.item.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    IconButton(onPressed: () => setState(() => _lines.remove(line)), icon: const Icon(AppIcons.close)),
                  ]),
                  if (line.item.countsByOption)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Insets.sm),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: Icon(
                            line.needsVariant ? AppIcons.warning : AppIcons.swap,
                            size: 16,
                            color: line.needsVariant ? context.status.warning : null,
                          ),
                          label: Text(line.variant?.label ?? context.l10n.chooseCombination(variantFieldList(line.item.variantFields))),
                          onPressed: () => _editVariant(line),
                        ),
                      ),
                    ),
                  Row(children: [
                    Expanded(
                      child: MoneyField(
                        controller: line.costController,
                        label: context.l10n.costPer(line.unitName ?? context.l10n.unit),
                        onChanged: (v) => setState(() => line.costPrice = v),
                      ),
                    ),
                    const SizedBox(width: Insets.sm),
                    if (!line.item.serialNoTracking)
                      Expanded(
                        child: QtyField(
                          controller: line.qtyController,
                          label: context.l10n.quantity,
                          onChanged: (v) => setState(() => line.quantity = v),
                        ),
                      ),
                  ]),
                  if (line.hasSecondary)
                    Padding(
                      padding: const EdgeInsets.only(top: Insets.sm),
                      child: ActionChip(
                        avatar: const Icon(AppIcons.swap, size: 18),
                        label: Text(context.l10n.unitLabel(line.unitName ?? '')),
                        onPressed: () => setState(() => line.useSecondaryUnit = !line.useSecondaryUnit),
                      ),
                    ),
                  if (line.item.serialNoTracking) ...[
                    const SizedBox(height: Insets.sm),
                    // The count, not the serials themselves: a line can hold
                    // dozens, and a chip each used to push the rest of the
                    // form off the card.
                    SerialSummaryRow(count: line.serials.length, onTap: () => _manageSerials(line)),
                    const SizedBox(height: Insets.sm),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      ActionChip(avatar: const Icon(AppIcons.scan, size: 18), label: Text(context.l10n.scan), onPressed: () => _receiveSerials(line)),
                      ActionChip(avatar: const Icon(AppIcons.keyboard, size: 18), label: Text(context.l10n.typeIn), onPressed: () => _typeSerial(line)),
                    ]),
                  ],
                  Align(alignment: Alignment.centerRight, child: Text(context.l10n.lineTotal(formatMoney(line.total)), style: context.text.bodySmall)),
                ]),
              ),
            ),
          if (_lines.isNotEmpty) ...[
            SectionCard(
              child: Column(children: [
                KeyValueRow(context.l10n.subtotal, formatMoney(_subtotal)),
                DiscountField(
                  controller: _discountController,
                  max: _subtotal,
                  onChanged: (v) => setState(() => _discount = v),
                ),
              ]),
            ),
            const SizedBox(height: Insets.md),
            AppTextField(controller: _notes, label: context.l10n.notes, maxLines: 2),
          ],
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: Row(children: [
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.l10n.total, style: context.text.labelMedium),
              MoneyText(_total, style: context.text.headlineSmall, weight: FontWeight.w800),
            ]),
          ),
          FilledButton(onPressed: _lines.isEmpty ? null : () => _save(draft: false), child: Text(_isEdit ? context.l10n.save : context.l10n.receiveStock)),
        ]),
      ),
    );
  }
}
