import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/item_variants.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/scan_lookup.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/desktop_table.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../core/widgets/master_detail.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/qty_stepper.dart';
import '../../core/widgets/scanner.dart';
import '../../core/widgets/serial_sheet.dart';
import '../../core/widgets/variant_picker.dart';
import '../../l10n/l10n.dart';
import '../items/shop_modules.dart' show LotFields;
import '../labels/add_labels.dart' show addLabels, addLabelsWith, labelsOn;
import '../labels/label_models.dart' show boughtLabel, labelCount, purchaseLabels;
import '../paddy/paddy_math.dart';
import '../paddy/paddy_purchase.dart';
import '../payments/payment_screens.dart' show InvoicePaymentHistory;
import '../sales/sale_detail_screen.dart' show shareOrPrintInvoice;
import '../suppliers/supplier_models.dart' show SupplierRequest;
import '../warranty/claim_screens.dart' show claimChanges, claimsPath;
import '../warranty/settle_units_screen.dart' show ArrivedUnit, pickArrivedUnits;
import '../warranty/supplier_side.dart' show supplierRowsProvider;
import 'purchase_payment_sheet.dart';

// ── List ───────────────────────────────────────────────────────────────────

class PurchasesListScreen extends ConsumerStatefulWidget {
  const PurchasesListScreen({super.key, this.tab = false});

  /// One of the shell's tabs, whose "+" adds a purchase, rather than a page
  /// with its own.
  final bool tab;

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
    final add = (store?.can('purchase', 'create') ?? false)
        ? AddAction(label: context.l10n.qaNewPurchase, icon: AppIcons.add, onPressed: () => context.push('/purchases/new'))
        : null;
    return MasterDetail(
      detail: (id) => PurchaseDetailScreen(id: id),
      master: Builder(builder: (context) => Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.purchases),
          actions: [...?add?.inHeader(context), IconButton(tooltip: context.l10n.purchaseReturns, icon: const Icon(AppIcons.returns), onPressed: () => context.push('/purchase-returns')), if (context.isExpanded) const SizedBox(width: Insets.sm)],
        ),
        // As a tab, the shell's "+" adds on a phone.
        floatingActionButton: widget.tab ? null : add?.floating(context),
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
                cards: !MasterDetail.isSplit(context),
                separator: !MasterDetail.isSplit(context),
                header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _PurchaseSummary(
                  query: _range.toQuery(),
                  reloadKey: Object.hash(_range.key, live),
                  payment: _paymentStatus,
                    onPayment: _togglePayment,
                  ),
                  if (MasterDetail.isSplit(context)) TableHead(_purchaseColumns(context)),
                ]),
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
                  if (MasterDetail.isSplit(context)) return _PurchaseTableLine(p);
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
                        _PurchaseChip(p),
                      ],
                    ),
                    onTap: () => MasterDetail.open(context, id: p.id, route: '/purchases/${p.id}'),
                  );
                  if (!p.isDraft) return row;
                  return ColoredBox(color: context.status.warning.withValues(alpha: 0.06), child: row);
                },
              ),
            ),
          ],
        ),
      )),
    );
  }
}

List<TableCol> _purchaseColumns(BuildContext context) {
  final l10n = context.l10n;
  final open = MasterDetail.selectedOf(context) != null;
  return [
    TableCol(l10n.supplier, flex: 5),
    TableCol(l10n.reference, flex: 3),
    TableCol(l10n.date, width: 124),
    if (!open) TableCol(l10n.products, width: 90, end: true),
    TableCol(l10n.total, width: 124, end: true),
    TableCol(l10n.status, width: 124, end: true),
  ];
}

/// A purchase as one line of the desktop table.
class _PurchaseTableLine extends ConsumerWidget {
  const _PurchaseTableLine(this.purchase);
  final Purchase purchase;

  Future<void> _menu(BuildContext context, WidgetRef ref, Offset at) async {
    final store = ref.read(storeProvider);
    final l10n = context.l10n;
    final p = purchase;
    final action = await pickOption<String>(
      context,
      title: p.partyName,
      at: at,
      options: [
        'view',
        'print',
        if (p.due > 0 && p.partyId != null && (store?.can('payment', 'create') ?? false)) 'pay',
        if (store?.can('purchase', 'update') ?? false) 'edit',
        if ((store?.can('purchase', 'create') ?? false) && !p.isDraft) 'return',
      ],
      label: (o) => switch (o) {
        'print' => l10n.print,
        'pay' => l10n.payAmount(formatMoney(p.due)),
        'edit' => l10n.edit,
        'return' => l10n.returnItems,
        _ => l10n.view,
      },
      icon: (o) => switch (o) {
        'print' => AppIcons.print,
        'pay' => AppIcons.moneyOut,
        'edit' => AppIcons.edit,
        'return' => AppIcons.returns,
        _ => AppIcons.purchase,
      },
    );
    if (!context.mounted) return;
    switch (action) {
      case 'view':
        await MasterDetail.open(context, id: p.id, route: '/purchases/${p.id}');
      case 'print':
        await shareOrPrintInvoice(context, ref, '/purchases/${p.id}/invoice', print: true);
      case 'pay':
        await context.push('/payments/new?type=OUT&partyId=${p.partyId}&saleId=${p.id}');
      case 'edit':
        await context.push('/purchases/${p.id}/edit');
      case 'return':
        await context.push('/purchase-returns/new?q=${Uri.encodeComponent(p.referenceNumber ?? p.id)}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = purchase;
    final muted = context.text.bodySmall?.copyWith(color: context.palette.muted);
    Widget text(String value) => Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted);
    return TableLine(
      id: p.id,
      columns: _purchaseColumns(context),
      tint: p.isDraft ? context.status.warning.withValues(alpha: 0.06) : null,
      onOpen: () => MasterDetail.open(context, id: p.id, route: '/purchases/${p.id}'),
      onMenu: (at) => _menu(context, ref, at),
      cells: [
        Row(children: [
          AppAvatar(label: p.partyName, size: 34, square: true),
          const SizedBox(width: Insets.md),
          Expanded(child: Text(p.partyName, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall)),
        ]),
        text(p.referenceNumber ?? '—'),
        text(formatDate(p.date)),
        if (MasterDetail.selectedOf(context) == null) text(formatNumber(p.itemCount)),
        MoneyText(p.total, style: context.text.titleSmall, weight: FontWeight.w800),
        _PurchaseChip(p),
      ],
    );
  }
}

/// Paid or not, a draft, or free goods from a supplier settling a warranty
/// claim: a ৳0 "Paid" row would read like an ordinary purchase.
class _PurchaseChip extends StatelessWidget {
  const _PurchaseChip(this.purchase);
  final Purchase purchase;

  @override
  Widget build(BuildContext context) {
    if (purchase.isWarrantyReplacement) return StatusChip('warranty', label: context.l10n.warrantyReplacement, tone: Tone.info, dense: true);
    return StatusChip(purchase.isDraft ? 'draft' : purchase.paymentStatus, dense: true);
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
        leading: MasterDetail.closeButton(context),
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
                  case 'labels':
                    await addLabels(context, ref, purchaseLabels(purchase.value!));
                  case 'delete':
                    final ok = await confirmAction(
                      context,
                      title: context.l10n.deletePurchaseTitle,
                      // What the advance paid on it is the shop's again.
                      message: [
                        context.l10n.deletePurchaseBody,
                        if ((purchase.value?.paidFromAdvance ?? 0) > 0) context.l10n.advanceGoesBack(formatMoney(purchase.value!.paidFromAdvance)),
                        if (purchase.value?.lines.any((line) => line.isWarranty) ?? false) context.l10n.warrantyOwedAfterDelete,
                      ].join('\n\n'),
                      confirmLabel: context.l10n.delete,
                      destructive: true,
                    );
                    if (!ok || !context.mounted) return;
                    final done = await runTask(context, () => ref.read(apiClientProvider).delete('/purchases/$id'), success: context.l10n.purchaseDeleted);
                    if (done) {
                      ref.notifyChanged(claimChanges);
                      if (context.mounted) MasterDetail.close(context);
                    }
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'print', child: ListTile(leading: const Icon(AppIcons.print), title: Text(context.l10n.print))),
                // Barcode labels, one for each piece bought (NEXT_TASKS ৫৮).
                if (labelsOn(store) && purchaseLabels(purchase.value!).isNotEmpty)
                  PopupMenuItem(
                    value: 'labels',
                    child: ListTile(
                      leading: const Icon(AppIcons.barcode),
                      title: Text(context.l10n.labelsAdd(formatNumber(labelCount(purchaseLabels(purchase.value!))))),
                    ),
                  ),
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
                        // A paddy shop's weighed line: gross, deducted, net and rate, one under the other.
                        if (line.paddy case final weighed?)
                          PaddyWeighSummary(
                            weighed: PaddyWeighed.fromJson(weighed),
                            ratePerMaund: weighed.money('ratePerMaund'),
                            maundKg: weighed.qty('maundKg', 40),
                            bags: weighed.integer('bags'),
                          )
                        else
                          Text(
                            '${formatQuantity(line.quantity)}${(line.useSecondaryUnit ? line.secondaryUnit?.shortName : line.unit?.shortName) == null ? '' : ' ${line.useSecondaryUnit ? line.secondaryUnit!.shortName : line.unit!.shortName}'} × ${formatMoney(line.costPrice)}',
                          ),
                        // Free because it is owed, not because the cost is
                        // missing. On a purchase of nothing else, the top says it.
                        if (line.isWarranty && !p.isWarrantyReplacement)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: StatusChip('warranty', label: context.l10n.warrantyReplacement, tone: Tone.info, dense: true),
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
                    trailing: line.paddy != null ? null : MoneyText(line.total, style: context.text.bodyLarge),
                    // What it came for is on the customer's claim.
                    onTap: line.warrantyClaimId != null && (store?.can('warranty', 'read') ?? false)
                        ? () => context.push('$claimsPath/${line.warrantyClaimId}')
                        : null,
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
                if (p.paidFromAdvance > 0) KeyValueRow(context.l10n.paidFromAdvanceLabel, formatMoney(p.paidFromAdvance)),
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
//
// Laid out like New sale (docs/UI_UX.md §5.2): who and which bill in one card
// at the top, then search and scan, then one compact card per item, with the
// optional discount and notes folded away and the total in the sticky bar.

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
  late final costController = TextEditingController(text: moneyFieldText(costPrice));

  /// A lot's batch and expiry (plan step 5, ঠ১).
  final batchController = TextEditingController();
  DateTime? expiry;

  bool get hasSecondary => item.hasSecondaryUnit;
  String? get unitName => useSecondaryUnit ? item.secondaryUnit?.shortName : item.unit?.shortName;

  /// The unit the line's switch goes to: what the button says (the owner's word).
  String? get otherUnitName => useSecondaryUnit ? item.unit?.shortName : item.secondaryUnit?.shortName;
  /// Rounded per line, the way the server works the bill out.
  Money get total => paddy == null ? roundMoney(quantity * costPrice) : paddy!.weighed(maundKg).amount;

  /// A paddy shop's weighing (docs/SHOP_TYPES.md): gross weight, cuts and
  /// the maund rate. Null in every other shop, where the line is a quantity
  /// at a cost.
  PaddyWeigh? paddy;
  double maundKg = 40;

  /// Weighs the line: it is then its net kilos, at the amount the maund rate
  /// gives. The server weighs it again from [paddy] and its figures stand.
  void setWeigh(PaddyWeigh weigh, double kgPerMaund) {
    paddy = weigh;
    maundKg = kgPerMaund;
    final weighed = weigh.weighed(kgPerMaund);
    quantity = weighed.netKg;
    useSecondaryUnit = item.hasSecondaryUnit;
    costPrice = weighed.netKg > 0 ? roundMoney(weighed.amount / weighed.netKg) : 0;
  }

  ItemVariant? get variant => item.variantById(variantId);

  /// True while this line still has to say which combination it buys.
  bool get needsVariant => item.countsByOption && variant == null;

  /// A serial-tracked line counts its units by their serials, so until one is
  /// scanned in it receives nothing and comes to ৳0.
  bool get needsSerials => item.serialNoTracking && serials.isEmpty;

  /// The cost per primary unit from before the line switched to the smaller
  /// unit, so switching back gives the exact figure again rather than one
  /// rounded twice (৳100 a box split three ways and multiplied back is ৳99.99).
  Money? _costBeforeSplit;

  /// Switches between the item's two units, converting the cost with them as
  /// the web form does: ৳2,400 a coil of 100 m is ৳24 a metre, not ৳2,400.
  /// The cost is per whichever unit the line uses (the server multiplies it
  /// by the quantity as it stands).
  void toggleUnit() {
    final rate = item.conversionRate ?? 0;
    if (rate > 0) {
      if (!useSecondaryUnit) {
        _costBeforeSplit = costPrice;
        costPrice = roundMoney(costPrice / rate);
      } else {
        final before = _costBeforeSplit;
        costPrice = before != null && roundMoney(before / rate) == costPrice ? before : roundMoney(costPrice * rate);
        _costBeforeSplit = null;
      }
      costController.text = moneyFieldText(costPrice);
    }
    useSecondaryUnit = !useSecondaryUnit;
  }
}

class PurchaseFormScreen extends ConsumerStatefulWidget {
  const PurchaseFormScreen({super.key, this.editId, this.itemIds = const [], this.requestId});
  final String? editId;

  /// Items a new bill opens with, from the low-stock list (NEXT_TASKS ৯).
  final List<String> itemIds;

  /// The goods of this supplier request are in (NEXT_TASKS ২০): the bill opens
  /// with the supplier and what they said they would send, and saving it
  /// closes the request.
  final String? requestId;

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

  /// The bill number and date, folded into one line until tapped: most bills
  /// are today's, and many have no number of their own.
  bool _billOpen = false;

  /// Discount and notes, folded until wanted. An edited purchase that has
  /// either opens with them showing.
  bool _extrasOpen = false;

  /// Replacements for faulty units that came on this memo (NEXT_TASKS ৪৪,
  /// step 3): saved with it, and not bought.
  List<ArrivedUnit> _arrived = const [];

  /// The same, on a purchase being edited: already taken in. One taken off is
  /// owed by the supplier again.
  final _warrantyLines = <PurchaseLine>[];

  bool get _hasWarranty => _arrived.isNotEmpty || _warrantyLines.isNotEmpty;
  bool get _isEmpty => _lines.isEmpty && !_hasWarranty;

  bool get _isEdit => widget.editId != null;
  Money get _subtotal => roundMoney(
        _lines.fold<double>(0, (s, l) => s + l.total) +
            // Free, unless the supplier charged something for it.
            _arrived.fold<double>(0, (s, unit) => s + unit.charge) +
            _warrantyLines.fold<double>(0, (s, l) => s + l.total),
      );
  Money get _total => roundMoney(math.max(0, _subtotal - _discount));

  /// What still stands between this bill and saving it. Shown above the
  /// button, so the shop sees why before tapping rather than after.
  String? get _blocker {
    final l10n = context.l10n;
    final noSerials = _lines.where((l) => l.needsSerials).length;
    if (noSerials > 0) return l10n.itemsNeedSerials(noSerials);
    final noQuantity = _lines.where((l) => l.quantity <= 0).length;
    if (noQuantity > 0) return l10n.itemsNeedQuantity(noQuantity);
    final noVariant = _lines.where((l) => l.needsVariant).firstOrNull;
    if (noVariant != null) return l10n.chooseCombination(variantFieldList(noVariant.item.variantFields));
    return null;
  }

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _load();
    } else {
      final catalog = ref.read(catalogProvider);
      for (final item in widget.itemIds.map(catalog.byId).nonNulls) {
        _lines.add(_PurchaseLine(
          item: item,
          costPrice: item.purchasePrice ?? 0,
          // How many to buy is the shop's call; the bill can't be saved until it says.
          quantity: 0,
          variantId: item.countsByOption && item.sellableVariants.length == 1 ? item.sellableVariants.first.id : null,
        ));
      }
      if (widget.requestId != null) {
        _loadRequest();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) => rememberPristine());
      }
    }
  }

  Future<void> _loadRequest() async {
    setState(() => _loading = true);
    try {
      final request = SupplierRequest.fromJson(await ref.read(apiClientProvider).getJson('/supplier-requests/${widget.requestId}', cache: false));
      if (!request.status.canAnswer) {
        // Taken in already, on another phone perhaps, or called off.
        if (!mounted) return;
        showInfo(context, context.l10n.requestNotOpen);
        context.pop();
        return;
      }
      final catalog = ref.read(catalogProvider);
      for (final asked in request.lines) {
        final quantity = asked.answer ?? asked.quantity;
        if (quantity <= 0) continue;
        // One this phone has not synced yet is on the bill all the same.
        final item = catalog.byId(asked.itemId ?? '') ?? Item(id: asked.itemId ?? '', name: asked.name);
        final line = _PurchaseLine(
          item: item,
          costPrice: item.purchasePrice ?? 0,
          // Serial-tracked units are counted by the serials scanned in.
          quantity: item.serialNoTracking ? 0 : quantity,
          variantId: asked.variantId,
        );
        // The cost turns with the unit, as the line's own switch does.
        if (asked.useSecondaryUnit) line.hasSecondary ? line.toggleUnit() : line.useSecondaryUnit = true;
        _lines.add(line);
      }
      _supplier = Party(id: request.otherId, type: 'supplier', name: request.otherName);
    } catch (error) {
      if (mounted) showError(context, error);
    }
    if (!mounted) return;
    setState(() => _loading = false);
    rememberPristine();
  }

  @override
  Object? formFingerprint() => [
        _supplier?.id,
        _reference.text,
        _date.toIso8601String(),
        for (final l in _lines) [l.item.id, l.quantity, l.costPrice, l.useSecondaryUnit, l.serials, l.variantId, l.paddy],
        for (final unit in _arrived) '${unit.body}',
        for (final l in _warrantyLines) l.id,
        _discount,
        _notes.text,
      ];

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final p = Purchase.fromJson(await ref.read(apiClientProvider).getJson('/purchases/${widget.editId}'));
      final catalog = ref.read(catalogProvider);
      _warrantyLines
        ..clear()
        ..addAll(p.lines.where((l) => l.isWarranty));
      _lines
        ..clear()
        ..addAll(p.lines.where((l) => !l.isWarranty).map((l) {
          final line = _PurchaseLine(
            item: catalog.byId(l.itemId) ?? Item(id: l.itemId, name: l.itemName, unit: l.unit, secondaryUnit: l.secondaryUnit, conversionRate: l.conversionRate),
            costPrice: l.costPrice,
            quantity: l.quantity,
            useSecondaryUnit: l.useSecondaryUnit,
            serials: l.serials,
            variantId: l.variantId,
          );
          // A weighed line opens with its weighing, to be sent again on save.
          final weigh = PaddyWeigh.fromJson(l.paddy);
          if (weigh != null) line.setWeigh(weigh, ref.read(storeProvider)?.maundKg ?? 40);
          return line;
        }));
      if (p.partyId != null) _supplier = Party(id: p.partyId!, type: 'supplier', name: p.partyName);
      _reference.text = p.referenceNumber ?? '';
      _notes.text = p.notes ?? '';
      _editPaid = p.paidAmount;
      _editMethod = p.paymentMethod;
      _discount = p.discount;
      _discountController.text = p.discount == 0 ? '' : moneyInputText(p.discount);
      _date = p.invoiceDate ?? p.createdAt ?? DateTime.now();
      _extrasOpen = p.discount != 0 || _notes.text.trim().isNotEmpty;
      rememberPristine();
    } catch (error) {
      if (mounted) showError(context, error);
    }
    if (mounted) setState(() => _loading = false);
  }

  /// Puts [item] on the bill, or one more of it on its line.
  ///
  /// A serial-tracked item goes straight on to scanning its units in, unless
  /// [scanSerials] is false: from the item scanner a second camera would open
  /// over the first, so its line says what is left to do instead. Returns
  /// false when the shop backed out of choosing a combination.
  Future<bool> _add(Item item, {bool scanSerials = true, String? variantId}) async {
    // An item counted by option is bought one combination per line: the
    // server has to know which units are arriving before any stock moves.
    if (item.countsByOption && variantId == null) {
      final options = item.sellableVariants;
      final picked = options.length == 1
          ? options.first
          : await pickVariant(
              context,
              item,
              subtitle: context.l10n.oneLinePerCombination(variantFieldList(item.variantFields)),
              storeFields: ref.read(storeProvider)?.itemSettings.customFields ?? const [],
            );
      if (picked == null || !mounted) return false;
      variantId = picked.id;
    }
    unawaited(HapticFeedback.selectionClick());
    final existing = _lines
        .where((l) => l.item.id == item.id && (!item.countsByOption || l.variantId == variantId))
        .firstOrNull;
    setState(() {
      if (existing != null) {
        if (!item.serialNoTracking) existing.quantity = roundQty(existing.quantity + 1);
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
    if (item.serialNoTracking && scanSerials) await _receiveSerials(line);
    return true;
  }

  Future<void> _pickItem() async {
    final item = await pickItem(context, type: 'product', activeOnly: false, allowCreate: true);
    if (item != null && mounted) await _add(item);
  }

  Future<void> _pickSupplier() async {
    if (_supplierHeld()) return;
    final store = ref.read(storeProvider);
    // A godown has no customers (plan step 5খ, ঝ১৩).
    final party = await pickParty(context, type: store?.purchaseParty ?? 'supplier', title: context.l10n.supplier, either: !(store?.isGodown ?? false));
    if (party != null && mounted) _setSupplier(party);
  }

  /// Warranty goods taken in already are this supplier's: the memo can't
  /// become another's under them.
  bool _supplierHeld() {
    if (_warrantyLines.isEmpty) return false;
    showInfo(context, context.l10n.takeWarrantyOffFirst);
    return true;
  }

  void _setSupplier(Party? party) {
    final others = _arrived.isNotEmpty && party?.id != _supplier?.id;
    setState(() {
      _supplier = party;
      if (others) _arrived = const [];
    });
    if (others) showInfo(context, context.l10n.warrantyGoodsTakenOff);
  }

  Future<void> _pickWarranty() async {
    final picked = await pickArrivedUnits(context, supplierId: _supplier!.id, chosen: _arrived);
    if (picked != null && mounted) setState(() => _arrived = picked);
  }

  /// Takes a warranty unit saved on this purchase off it, with Undo.
  void _removeWarrantyLine(PurchaseLine line) {
    final index = _warrantyLines.indexOf(line);
    setState(() => _warrantyLines.remove(line));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.l10n.owedAgain),
        action: SnackBarAction(
          label: context.l10n.undo,
          // The message outlives the form.
          onPressed: () {
            if (mounted) setState(() => _warrantyLines.insert(index.clamp(0, _warrantyLines.length), line));
          },
        ),
      ));
  }

  /// Item barcodes, one after another, each adding its item to the bill.
  Future<void> _scanItems() => scanContinuous(context, title: context.l10n.scanItems, hint: context.l10n.scanItemBarcodes, onScan: _handleScan);

  /// A scanned code: an item code adds its item. A serial number already on
  /// the books is a unit the shop holds, not one arriving now, so it is
  /// refused here; new units' serials are scanned on their own line.
  Future<ScanOutcome> _handleScan(String code) async {
    final ScanMatch? match;
    try {
      match = await resolveScannedCode(ref, code);
    } on ApiException catch (error) {
      return ScanOutcome.rejected(ScanReject.failed, message: errorMessage(error));
    }
    if (!mounted) return const ScanOutcome.rejected(ScanReject.failed);
    if (match == null) {
      _offerCreate(code);
      return ScanOutcome.rejected(ScanReject.notFound, message: context.l10n.noItemForCode(code));
    }
    if (match.serial != null) {
      return ScanOutcome.rejected(ScanReject.alreadyExists, message: context.l10n.serialAlreadyExists(match.serial!));
    }
    final item = match.item;
    final variant = item.variantById(match.variantId);
    if (!await _add(item, scanSerials: false, variantId: variant?.id)) return const ScanOutcome.rejected(ScanReject.failed);
    if (!mounted) return const ScanOutcome.accepted();
    return ScanOutcome.accepted(
      message: item.serialNoTracking ? context.l10n.scanSerialsOnBill(item.name) : (variant == null ? null : '${item.name} · ${variant.label}'),
    );
  }

  /// Unknown code: offer to create the item with it (docs/UI_UX.md §5.6).
  void _offerCreate(String code) {
    final canCreate = ref.read(storeProvider)?.can('items', 'create') ?? false;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.l10n.noItemForCode(code)),
        action: canCreate
            ? SnackBarAction(
                label: context.l10n.createItem,
                onPressed: () async {
                  await context.push('/items/new?code=${Uri.encodeComponent(code)}');
                  await ref.read(catalogProvider.notifier).sync();
                  final created = ref.read(catalogProvider).byCode(code);
                  if (created != null && mounted) await _add(created);
                },
              )
            : null,
      ));
  }

  /// Takes a line off the bill, with Undo: a line can hold dozens of scanned
  /// serials, and a swipe is easy to make by accident.
  void _removeLine(_PurchaseLine line) {
    final index = _lines.indexOf(line);
    setState(() => _lines.remove(line));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.l10n.removedItem(line.item.name)),
        action: SnackBarAction(
          label: context.l10n.undo,
          onPressed: () {
            if (mounted) setState(() => _lines.insert(index.clamp(0, _lines.length), line));
          },
        ),
      ));
  }

  /// A line weighed by the bag in version 3.3.0 ([PaddyWeigh]): its gross
  /// weight, cuts and rate, typed in a sheet.
  Future<void> _weighLine(_PurchaseLine line) async {
    final result = await showPaddyWeighSheet(
      context,
      title: line.item.name,
      initial: line.paddy!,
      maundKg: line.maundKg,
      percent: ref.read(storeProvider)?.isOn('paddyPercent') ?? false,
    );
    if (result == null || !mounted) return;
    if (result.remove) return _removeLine(line);
    setState(() => line.setWeigh(result.weigh!, line.maundKg));
  }

  /// The line's cost, typed in a sheet so the bill stays one compact card per
  /// item. The sheet also takes the line off.
  Future<void> _editLine(_PurchaseLine line) async {
    final remove = await showAppSheet<bool>(
      context,
      title: line.item.name,
      subtitle: line.variant?.label,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.sm, Insets.xl, Insets.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MoneyField(
              controller: line.costController,
              label: sheetContext.l10n.costPer(line.unitName ?? sheetContext.l10n.unit),
              autofocus: true,
              textInputAction: TextInputAction.done,
              onChanged: (v) => setState(() => line.costPrice = v),
            ),
            if ((ref.read(storeProvider)?.isOn('batch') ?? false) || (ref.read(storeProvider)?.isOn('expiry') ?? false)) ...[
              const SizedBox(height: Insets.md),
              StatefulBuilder(
                builder: (_, setLine) => LotFields(
                  batch: line.batchController,
                  expiry: line.expiry,
                  onExpiry: (value) => setLine(() => line.expiry = value ?? line.expiry),
                ),
              ),
            ],
            const SizedBox(height: Insets.lg),
            Row(children: [
              TextButton.icon(
                onPressed: () => Navigator.pop(sheetContext, true),
                style: TextButton.styleFrom(foregroundColor: sheetContext.status.danger),
                icon: const Icon(AppIcons.delete, size: 18),
                label: Text(sheetContext.l10n.remove),
              ),
              const Spacer(),
              FilledButton(onPressed: () => Navigator.pop(sheetContext), child: Text(sheetContext.l10n.done)),
            ]),
          ],
        ),
      ),
    );
    if (remove == true && mounted) _removeLine(line);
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
    if (_isEmpty) {
      showInfo(context, context.l10n.addItemsWithQuantity);
      return;
    }
    if (_blocker case final reason?) {
      showInfo(context, reason);
      return;
    }
    // Nothing has arrived on a draft, warranty goods included.
    if (draft && _arrived.isNotEmpty) {
      final l10n = context.l10n;
      final ok = await confirmAction(context, title: l10n.saveDraft, message: l10n.draftWithoutWarranty, confirmLabel: l10n.saveDraft);
      if (!ok || !mounted) return;
    }
    // Receiving the stock settles the bill the way a sale's checkout does:
    // paid in full unless the shop says otherwise. A draft pays nothing yet.
    var paid = _editPaid ?? 0;
    var method = _editMethod;
    Money fromAdvance = 0;
    // Only free warranty goods on it: no bill to pay.
    final nothingToPay = _lines.isEmpty && _total == 0;
    if (!draft && !nothingToPay) {
      // What the shop has already paid this supplier ahead can pay the bill
      // (NEXT_TASKS ২৩). A new purchase only, as at the till; nothing when
      // it cannot be read.
      final advance = !_isEdit && _supplier != null && !_supplier!.isCustomer ? await usableAdvance(ref, _supplier!.id) : 0.0;
      if (!mounted) return;
      final payment = await showPurchasePayment(
        context,
        total: _total,
        initialPaid: _editPaid == null ? _total : math.min(_editPaid!, _total),
        initialMethod: _editMethod ?? 'cash',
        hasSupplier: _supplier != null,
        actionLabel: _isEdit ? context.l10n.save : context.l10n.receiveStock,
        advance: advance,
        fromCustomer: _supplier?.isCustomer ?? false,
      );
      if (payment == null || !mounted) return;
      paid = payment.paid;
      method = payment.method;
      fromAdvance = payment.fromAdvance;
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
            // The server works the line out from the weighing (API_CONTRACT 3.7).
            if (l.paddy != null) 'paddy': l.paddy!.toJson(),
            if (l.batchController.text.trim().isNotEmpty) 'batchNo': l.batchController.text.trim(),
            if (l.expiry != null) 'expiryDate': l.expiry!.toIso8601String().substring(0, 10),
            // Said, not left out: without a word the server has to guess which
            // line a supplier's free unit became.
            if (_isEdit) ...{'warrantyReturnId': null, 'warrantyClaimId': null},
          },
        // Sent back as they came, so the server knows them again.
        for (final l in _warrantyLines)
          {
            'itemId': l.itemId,
            'quantity': jsonQty(l.quantity),
            'unitPrice': jsonNumber(l.costPrice),
            'variantId': ?l.variantId,
            'serialNo': ?l.serialNo,
            'warrantyReturnId': ?l.warrantyReturnId,
            'warrantyClaimId': ?l.warrantyClaimId,
          },
      ],
      if (_arrived.isNotEmpty && !draft) 'warrantyUnits': [for (final unit in _arrived) unit.body],
      'discount': jsonNumber(_discount),
      'paidAmount': jsonNumber(paid),
      if (fromAdvance > 0) 'useAdvance': jsonNumber(fromAdvance),
      'paymentMethod': ?method,
      if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
      'supplierRequestId': ?widget.requestId,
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
    ref.notifyChanged(_arrived.isEmpty && !_isEdit ? ['purchases', 'items', 'parties'] : claimChanges);
    await ref.read(catalogProvider.notifier).sync();
    if (!mounted) return;
    if (!draft && !_isEdit) _offerLabels();
    context.pop();
  }

  /// The goods are in: one tap puts their labels on the list (NEXT_TASKS ৫৮).
  /// The offer stays on the screen the purchase was opened from.
  void _offerLabels() {
    final labels = [
      for (final l in _lines)
        boughtLabel(
          itemId: l.item.id,
          variantId: l.variantId,
          quantity: l.quantity,
          inSmall: l.useSecondaryUnit,
          rate: l.hasSecondary ? l.item.conversionRate : null,
          small: l.item.secondaryUnit,
          day: _date,
        ),
    ];
    if (labels.isEmpty || !labelsOn(ref.read(storeProvider))) return;
    final l10n = context.l10n;
    // This page is gone by the time it is tapped; the app's own page is not.
    final page = Navigator.of(context, rootNavigator: true).context;
    final container = ProviderScope.containerOf(context, listen: false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        // One with a button stays until it is tapped unless told otherwise.
        persist: false,
        duration: const Duration(seconds: 12),
        content: Text(l10n.purchaseSaved),
        action: SnackBarAction(
          label: l10n.labelsAdd(formatNumber(labelCount(labels))),
          onPressed: () {
            if (page.mounted) unawaited(addLabelsWith(page, container, labels));
          },
        ),
      ));
  }

  @override
  Widget build(BuildContext context) => guardPop(child: _buildForm(context));

  Widget _buildForm(BuildContext context) {
    if (_loading) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    final l10n = context.l10n;
    final blocker = _blocker;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? l10n.editPurchase : l10n.qaNewPurchase),
        actions: [
          if (!_isEdit) TextButton(onPressed: _lines.isEmpty ? null : () => _save(draft: true), child: Text(l10n.saveDraft)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xl),
        children: [
          _billCard(context),
          const SizedBox(height: Insets.md),
          ?_warrantyCard(context),
          _searchRow(context),
          const SizedBox(height: Insets.md),
          if (_isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.lg),
              child: EmptyState(
                icon: AppIcons.purchase,
                title: l10n.purchaseEmpty,
                message: ref.watch(itemScanProvider) ? l10n.purchaseEmptyHelp : l10n.purchaseEmptyHelpNoScan,
                action: AddItemsButton(label: l10n.addPurchaseItem, icon: AppIcons.addItem, onPressed: _pickItem),
              ),
            )
          else ...[
            for (final line in _lines)
              Padding(
                padding: const EdgeInsets.only(bottom: Insets.sm),
                child: Dismissible(
                  key: ObjectKey(line),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: Insets.xl),
                    decoration: BoxDecoration(color: context.status.danger.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(Radii.lg)),
                    child: Icon(AppIcons.delete, color: context.status.danger),
                  ),
                  onDismissed: (_) => _removeLine(line),
                  child: line.paddy != null
                      ? PaddyPurchaseLineCard(name: line.item.name, weigh: line.paddy!, maundKg: line.maundKg, onTap: () => _weighLine(line))
                      : _PurchaseLineCard(
                          line: line,
                          onEdit: () => _editLine(line),
                          onQuantity: (v) => setState(() => line.quantity = v),
                          onUnitToggle: () => setState(line.toggleUnit),
                          onVariant: () => _editVariant(line),
                          onScanSerials: () => _receiveSerials(line),
                          onTypeSerial: () => _typeSerial(line),
                          onSerials: () => _manageSerials(line),
                        ),
                ),
              ),
            const SizedBox(height: Insets.xs),
            AddItemsButton(label: l10n.addMoreItems, icon: AppIcons.addItem, onPressed: _pickItem),
            const SizedBox(height: Insets.md),
            _extras(context),
          ],
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        top: blocker == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: Insets.sm),
                child: CheckoutNote(icon: AppIcons.warning, color: context.status.warning, text: blocker),
              ),
        child: Row(children: [
          Expanded(
            flex: 5,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                _isEmpty
                    ? l10n.total
                    : '${l10n.total} · ${l10n.itemCount(_lines.length + _arrived.length + _warrantyLines.length)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelMedium?.copyWith(color: context.palette.muted),
              ),
              CountUpMoney(_total, duration: const Duration(milliseconds: 350), style: context.text.headlineSmall),
            ]),
          ),
          const SizedBox(width: Insets.md),
          Expanded(
            flex: 6,
            child: GradientButton(
              onPressed: _isEmpty ? null : () => _save(draft: false),
              icon: _isEdit ? AppIcons.check : AppIcons.purchase,
              label: _isEdit ? l10n.save : l10n.receiveStock,
            ),
          ),
        ]),
      ),
    );
  }

  /// Who the stock is from and which bill it is, in one card. The bill's
  /// date and number fold into one line until tapped.
  Widget _billCard(BuildContext context) {
    final l10n = context.l10n;
    final supplier = _supplier;
    final reference = _reference.text.trim();
    final muted = context.palette.muted;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.xs),
      child: Column(children: [
        ListTile(
          leading: AppAvatar(label: supplier?.name ?? l10n.supplier, icon: supplier == null ? AppIcons.purchase : null, size: 44),
          title: Text(supplier?.name ?? (ref.watch(storeProvider)?.purchaseParty == 'customer' ? l10n.chooseCustomer : l10n.chooseSupplier), style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: supplier == null
              ? Text(l10n.purchaseSupplierHint)
              : supplier.phone == null
                  ? null
                  : Text(supplier.phone!),
          trailing: supplier == null
              ? Icon(AppIcons.chevronRight, color: context.palette.subtle)
              : IconButton(tooltip: l10n.remove, icon: const Icon(AppIcons.close), onPressed: () => _supplierHeld() ? null : _setSupplier(null)),
          onTap: _pickSupplier,
        ),
        Divider(height: 1, indent: Insets.lg, endIndent: Insets.lg, color: context.palette.hairline),
        Semantics(
          button: true,
          expanded: _billOpen,
          child: InkWell(
            onTap: () => setState(() => _billOpen = !_billOpen),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
              child: Row(children: [
                Icon(AppIcons.event, size: 18, color: muted),
                const SizedBox(width: Insets.sm),
                Flexible(child: Text(formatDate(_date), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium)),
                const SizedBox(width: Insets.lg),
                Icon(AppIcons.receipt, size: 18, color: muted),
                const SizedBox(width: Insets.sm),
                Expanded(
                  child: Text(
                    reference.isEmpty ? l10n.addBillNo : l10n.billNoValue(reference),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: reference.isEmpty
                        ? context.text.bodyMedium?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w600)
                        : context.text.bodyMedium,
                  ),
                ),
                AnimatedRotation(
                  turns: _billOpen ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(AppIcons.expandMore, size: 18, color: muted),
                ),
              ]),
            ),
          ),
        ),
        if (_billOpen)
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.md),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: AppTextField(controller: _reference, label: l10n.billReferenceNo, onChanged: (_) => setState(() {}))),
              const SizedBox(width: Insets.sm),
              Expanded(child: DateField(label: l10n.date, value: _date, onChanged: (d) => setState(() => _date = d ?? _date))),
            ]),
          ),
      ]),
    );
  }

  /// What this supplier still owes on warranty: one tap to tick what came
  /// with the memo, then what was ticked, at ৳0. Null when they owe nothing.
  Widget? _warrantyCard(BuildContext context) {
    final supplier = _supplier;
    if (!ref.watch(warrantyProvider)) return null;
    final l10n = context.l10n;
    // Not shown until it is known, nor when it cannot be read: the purchase
    // does not wait for it.
    final rows = supplier == null
        ? const <Json>[]
        : ref.watch(supplierRowsProvider((status: 'sent', supplierId: supplier.id))).value ?? const <Json>[];
    final owed = rows.where((row) => row.boolean('canSettle'));
    if (owed.isEmpty && !_hasWarranty) return null;

    if (!_hasWarranty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: Insets.md),
        child: AppCard(
          onTap: _pickWarranty,
          padding: const EdgeInsets.all(Insets.md),
          child: Row(children: [
            const IconTile(AppIcons.shieldStar),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  l10n.warrantyGoodsOwed(formatQuantity(owed.fold<Qty>(0, (sum, row) => sum + row.qty('quantity', 1)))),
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(l10n.warrantyGoodsOwedHint, style: context.text.bodySmall),
              ]),
            ),
            Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
          ]),
        ),
      );
    }

    Widget line({required String title, required List<String> serials, required Money total, required VoidCallback onRemove}) => Row(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.sm),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (serials.isNotEmpty) Text(serials.join(', '), style: context.text.bodySmall),
              ]),
            ),
          ),
          const SizedBox(width: Insets.sm),
          MoneyText(total, style: context.text.titleSmall),
          IconButton(tooltip: l10n.remove, icon: const Icon(AppIcons.close, size: 18), onPressed: onRemove),
        ]);
    String named(String name, Qty quantity) => quantity > 1 ? '$name × ${formatQuantity(quantity)}' : name;
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.xs, Insets.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ConstrainedBox(
            // As tall without the button, which comes once what is owed is known.
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              Icon(AppIcons.shieldStar, size: 20, color: context.colors.primary),
              const SizedBox(width: Insets.sm),
              Expanded(child: Text(l10n.warrantyGoods, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
              if (owed.isNotEmpty) TextButton(onPressed: _pickWarranty, child: Text(_arrived.isEmpty ? l10n.add : l10n.edit)),
            ]),
          ),
          for (final saved in _warrantyLines)
            line(
              title: named([saved.itemName, saved.variantLabel].nonNulls.where((s) => s.isNotEmpty).join(' · '), saved.quantity),
              serials: saved.serials,
              total: saved.total,
              onRemove: () => _removeWarrantyLine(saved),
            ),
          for (final unit in _arrived)
            line(
              title: named(unit.title, unit.quantity),
              serials: unit.serials,
              total: unit.charge,
              onRemove: () => setState(() => _arrived = [for (final other in _arrived) if (other != unit) other]),
            ),
        ]),
      ),
    );
  }

  /// Search and scan: how items reach the bill, as on New sale.
  Widget _searchRow(BuildContext context) {
    return Row(children: [
      Expanded(
        child: Semantics(
          button: true,
          label: context.l10n.searchOrAddItem,
          excludeSemantics: true,
          child: Pressable(
            onTap: _pickItem,
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
              decoration: BoxDecoration(
                color: context.palette.card,
                borderRadius: BorderRadius.circular(Radii.md + 2),
                border: Border.all(color: context.palette.hairline),
              ),
              child: Row(children: [
                Icon(AppIcons.search, size: 20, color: context.palette.muted),
                const SizedBox(width: Insets.md),
                Expanded(
                  child: Text(
                    context.l10n.searchOrAddItem,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodyMedium?.copyWith(color: context.palette.subtle),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
      // Only when a scan has something to find: serials, or item codes.
      if (ref.watch(itemScanProvider)) ...[
        const SizedBox(width: Insets.sm),
        Tooltip(
          message: context.l10n.scanItems,
          child: Semantics(
            button: true,
            label: context.l10n.scanItems,
            child: Pressable(onTap: _scanItems, haptic: true, child: const IconTile(AppIcons.scan, size: 52, radius: Radii.md + 2, solid: true)),
          ),
        ),
      ],
    ]);
  }

  /// The optional discount and notes, folded behind one row that previews
  /// what was entered, so nothing is hidden by surprise.
  Widget _extras(BuildContext context) {
    final l10n = context.l10n;
    final muted = context.palette.muted;
    final note = _notes.text.trim();
    final preview = [
      if (_discount > 0) '${l10n.discount} ${formatMoney(_discount)}',
      if (note.isNotEmpty) note,
    ].join(' · ');
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          expanded: _extrasOpen,
          child: InkWell(
            onTap: () => setState(() => _extrasOpen = !_extrasOpen),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
              child: Row(children: [
                Icon(AppIcons.note, size: 20, color: context.colors.primary),
                const SizedBox(width: Insets.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(l10n.discountAndNotes, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                    if (!_extrasOpen && preview.isNotEmpty)
                      Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: muted)),
                  ]),
                ),
                AnimatedRotation(
                  turns: _extrasOpen ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(AppIcons.expandMore, size: 18, color: muted),
                ),
              ]),
            ),
          ),
        ),
        if (_extrasOpen)
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              KeyValueRow(l10n.subtotal, formatMoney(_subtotal)),
              DiscountField(
                controller: _discountController,
                max: _subtotal,
                onChanged: (v) => setState(() => _discount = v),
              ),
              const SizedBox(height: Insets.sm),
              AppTextField(controller: _notes, label: l10n.notes, maxLines: 2, onChanged: (_) => setState(() {})),
            ]),
          ),
      ]),
    );
  }
}

/// One item on the bill as one compact card, the way New sale's lines read:
/// picture, name, cost, then the line total with the quantity under it.
/// Tapping the card edits the cost; a swipe takes the line off.
///
/// A serial-tracked line has no stepper — its quantity is its serial count —
/// and until a serial is in, its chip says so in the warning colour, because
/// that line comes to ৳0 and holds the bill back.
class _PurchaseLineCard extends StatelessWidget {
  const _PurchaseLineCard({
    required this.line,
    required this.onEdit,
    required this.onQuantity,
    required this.onUnitToggle,
    required this.onVariant,
    required this.onScanSerials,
    required this.onTypeSerial,
    required this.onSerials,
  });

  final _PurchaseLine line;
  final VoidCallback onEdit;
  final ValueChanged<Qty> onQuantity;
  final VoidCallback onUnitToggle;
  final VoidCallback onVariant;
  final VoidCallback onScanSerials;
  final VoidCallback onTypeSerial;
  final VoidCallback onSerials;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final item = line.item;
    final warning = context.status.warning;
    final noCost = line.costPrice <= 0;
    final chips = <Widget>[
      if (item.countsByOption)
        ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: Icon(line.needsVariant ? AppIcons.warning : AppIcons.swap, size: 16, color: line.needsVariant ? warning : null),
          label: Text(line.variant?.label ?? l10n.chooseCombination(variantFieldList(item.variantFields))),
          onPressed: onVariant,
        ),
      if (line.hasSecondary)
        ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: const Icon(AppIcons.swap, size: 16),
          label: Text(line.otherUnitName ?? ''),
          tooltip: l10n.switchToUnit(line.otherUnitName ?? ''),
          onPressed: onUnitToggle,
        ),
      if (line.needsSerials) ...[
        ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: Icon(AppIcons.scan, size: 16, color: warning),
          label: Text(l10n.scanSerials),
          labelStyle: TextStyle(color: warning, fontWeight: FontWeight.w700),
          backgroundColor: warning.withValues(alpha: 0.12),
          side: BorderSide(color: warning.withValues(alpha: 0.4)),
          onPressed: onScanSerials,
        ),
        ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: const Icon(AppIcons.keyboard, size: 16),
          label: Text(l10n.typeIn),
          onPressed: onTypeSerial,
        ),
      ] else if (item.serialNoTracking)
        ActionChip(
          visualDensity: VisualDensity.compact,
          avatar: Icon(AppIcons.barcode, size: 16, color: context.colors.primary),
          label: Text(l10n.serialCount(line.serials.length)),
          onPressed: onSerials,
        ),
    ];
    return AppCard(
      onTap: onEdit,
      padding: const EdgeInsets.all(Insets.md),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppAvatar(imageUrl: item.image, label: item.name, square: true, size: 46),
        const SizedBox(width: Insets.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Text(
                  noCost ? l10n.addCost : '${formatMoney(line.costPrice)} / ${line.unitName ?? l10n.unit}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(color: noCost ? warning : null, fontWeight: noCost ? FontWeight.w700 : null),
                ),
              ),
              const SizedBox(width: 4),
              Icon(AppIcons.edit, size: 14, color: noCost ? warning : context.palette.subtle),
            ]),
            if (chips.isNotEmpty) ...[
              const SizedBox(height: Insets.sm),
              Wrap(spacing: Insets.sm, runSpacing: Insets.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips),
            ],
          ]),
        ),
        const SizedBox(width: Insets.sm),
        Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
          MoneyText(
            line.total,
            style: context.text.titleMedium?.copyWith(color: line.total == 0 ? context.palette.muted : null),
            weight: FontWeight.w800,
          ),
          if (!item.serialNoTracking) ...[
            const SizedBox(height: Insets.sm),
            QtyStepper(value: line.quantity, onChanged: onQuantity),
          ],
        ]),
      ]),
    );
  }
}
