import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/pdf/documents_pdf.dart' show pdfFileSlug, sharePdfBytes;
import '../../core/pdf/pdf_kit.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import '../sms/sms_actions.dart' show sendSms;
import '../sms/sms_providers.dart' show SmsTarget;
import 'sale_detail_screen.dart' show saleDetailProvider;

/// Plan step 5: the shop-type modules, part two (answers ঠ৮–ঠ১২).

// ── Delivery challan and lorry fare (ঠ৮) ─────────────────────────────────

/// The delivery challan of [sale]: how it went out (vehicle, driver, address)
/// and, the first time, where the lorry fare goes. Then print or share it.
Future<void> deliveryChallan(BuildContext context, WidgetRef ref, Sale sale) async {
  final api = ref.read(apiClientProvider);
  final existing = await runWithProgress<Json>(context, () => api.getJson('/modules/sales/${sale.id}/delivery', cache: false));
  if (existing == null || !context.mounted) return;
  final saved = existing['delivery'] is Map ? Json.from(existing['delivery'] as Map) : null;
  await showAppSheet<void>(
    context,
    title: context.l10n.deliveryChallan,
    subtitle: sale.invoiceNumber,
    builder: (_) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: _DeliveryForm(sale: sale, saved: saved),
    ),
  );
}

class _DeliveryForm extends ConsumerStatefulWidget {
  const _DeliveryForm({required this.sale, required this.saved});
  final Sale sale;
  final Json? saved;

  @override
  ConsumerState<_DeliveryForm> createState() => _DeliveryFormState();
}

class _DeliveryFormState extends ConsumerState<_DeliveryForm> {
  late final _vehicle = TextEditingController(text: widget.saved?.strOrNull('vehicle'));
  late final _driver = TextEditingController(text: widget.saved?.strOrNull('driverName'));
  late final _phone = TextEditingController(text: widget.saved?.strOrNull('driverPhone'));
  late final _address = TextEditingController(text: widget.saved?.strOrNull('address') ?? widget.sale.billingAddress);
  final _fare = TextEditingController();
  final _key = IdempotencyKey();
  String _paidBy = 'customer';
  Json? _delivery;

  @override
  void initState() {
    super.initState();
    _delivery = widget.saved;
  }

  @override
  void dispose() {
    for (final c in [_vehicle, _driver, _phone, _address, _fare]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Saved once: a second save would charge the fare twice.
  Future<Json?> _save() async {
    if (_delivery != null) return _delivery;
    final l10n = context.l10n;
    final fare = parseMoney(_fare.text);
    final body = {
      'vehicle': _vehicle.text.trim(),
      'driverName': _driver.text.trim(),
      'driverPhone': _phone.text.trim(),
      'address': _address.text.trim(),
      'fare': jsonNumber(fare),
      'farePaidBy': fare > 0 ? _paidBy : 'none',
      'fareLabel': l10n.lorryFare,
    };
    final result = await runWithProgress<Json>(
      context,
      () async =>
          Json.from(await ref.read(apiClientProvider).post('/modules/sales/${widget.sale.id}/delivery', body: body, idempotencyKey: _key.forBody(body)) as Map),
    );
    if (result == null || !mounted) return null;
    ref.notifyChanged([
      if (fare > 0 && _paidBy == 'shop') 'expenses' else ...['sales', 'parties'],
    ]);
    ref.invalidate(saleDetailProvider(widget.sale.id));
    setState(() => _delivery = result.obj('delivery'));
    return _delivery;
  }

  Future<void> _out({required bool share}) async {
    final delivery = await _save();
    if (delivery == null || !mounted) return;
    final shop = ref.read(storeProvider)?.name ?? '';
    final file = 'challan-${pdfFileSlug(widget.sale.invoiceNumber)}.pdf';
    Future<Uint8List> build() => buildDeliveryChallanPdf(shop: shop, sale: widget.sale, delivery: delivery);
    if (share) {
      final bytes = await runWithProgress(context, build);
      if (bytes != null) await sharePdfBytes(bytes, file);
    } else {
      await Printing.layoutPdf(name: file, onLayout: (_) => build());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locked = _delivery != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: AppTextField(controller: _vehicle, label: l10n.vehicleNumber, enabled: !locked),
            ),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: AppTextField(controller: _driver, label: l10n.driverName, enabled: !locked),
            ),
          ],
        ),
        const SizedBox(height: Insets.md),
        AppTextField(controller: _phone, label: l10n.driverPhone, keyboardType: TextInputType.phone, enabled: !locked),
        const SizedBox(height: Insets.md),
        AppTextField(controller: _address, label: l10n.deliveryAddress, maxLines: 2, enabled: !locked),
        const SizedBox(height: Insets.md),
        if (locked)
          Text(
            (widget.saved?.money('fare') ?? _delivery!.money('fare')) > 0
                ? l10n.fareRecorded(
                    formatMoney(_delivery!.money('fare')),
                    _delivery!.str('farePaidBy') == 'shop' ? l10n.farePaidByShop : l10n.farePaidByCustomer,
                  )
                : l10n.challanSaved,
            style: context.text.bodySmall?.copyWith(color: context.palette.muted),
          )
        else ...[
          MoneyField(controller: _fare, label: l10n.lorryFare, onChanged: (_) => setState(() {})),
          if (parseMoney(_fare.text) > 0) ...[
            const SizedBox(height: Insets.sm),
            // Chosen each time (ঠ৮).
            ChoiceChips<String>(
              options: const ['customer', 'shop'],
              selected: _paidBy,
              label: (v) => v == 'shop' ? l10n.farePaidByShop : l10n.farePaidByCustomer,
              onSelected: (v) => setState(() => _paidBy = v),
            ),
          ],
        ],
        const SizedBox(height: Insets.lg),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(onPressed: () => _out(share: true), icon: const Icon(AppIcons.share), label: Text(l10n.share)),
            ),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: FilledButton.icon(onPressed: () => _out(share: false), icon: const Icon(AppIcons.print), label: Text(l10n.print)),
            ),
          ],
        ),
      ],
    );
  }
}

/// The lorry fare or installment charge this app added to a memo: not a product.
// shortcut: matched by name in the current language, so a memo made in the other language still offers Save to Items; mark charge lines on the server if shops trip on it.
bool isChargeLine(SaleLine line) => line.itemId == null && {currentL10n.lorryFare, currentL10n.serviceChargeLine}.contains(line.itemName);

/// The paper that travels with the goods: the shop, the memo, the customer,
/// the vehicle and driver, every product with its quantity, and no prices.
Future<Uint8List> buildDeliveryChallanPdf({required String shop, required Sale sale, required Json delivery}) async {
  final kit = await PdfKit.load();
  final l10n = currentL10n;
  final lines = sale.lines.where((line) => !isChargeLine(line)).toList();
  pw.Widget label(String text) => kit.text(text, size: 8, bold: true, color: PdfInk.muted);
  pw.Widget field(String heading, String? value) => value == null || value.isEmpty
      ? pw.SizedBox()
      : pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [label(heading), kit.text(value, size: 10.5)]),
        );
  pw.Widget signature(String text) => pw.Container(
    padding: const pw.EdgeInsets.only(top: 5),
    decoration: const pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: PdfInk.muted, width: 0.8)),
    ),
    child: kit.text(text, size: 9, color: PdfInk.muted, align: pw.TextAlign.center),
  );
  final driver = [delivery.strOrNull('driverName'), delivery.strOrNull('driverPhone')].whereType<String>().where((v) => v.isNotEmpty).join(' · ');
  return kit.render(
    title: '${l10n.deliveryChallan} ${sale.invoiceNumber}',
    author: shop,
    compose: (doc) => doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 26),
        build: (context) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    kit.text(shop, size: 16, bold: true),
                    pw.SizedBox(height: 3),
                    kit.text(l10n.deliveryChallan, size: 10, bold: true, color: PdfInk.brand),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  kit.text(sale.invoiceNumber, size: 14, bold: true),
                  kit.text(formatDate(sale.invoiceDate ?? sale.createdAt ?? DateTime.now()), size: 9.5, color: PdfInk.muted),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Container(height: 1.6, color: PdfInk.brand),
          pw.SizedBox(height: 14),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    field(l10n.customer, [sale.billingName ?? sale.partyName, sale.customerPhone].whereType<String>().where((v) => v.isNotEmpty).join(' · ')),
                    field(l10n.deliveryAddress, delivery.strOrNull('address')),
                  ],
                ),
              ),
              pw.SizedBox(width: 16),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [field(l10n.vehicleNumber, delivery.strOrNull('vehicle')), field(l10n.driverName, driver)],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: const pw.BoxDecoration(
              color: PdfInk.brand,
              borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(4)),
            ),
            child: pw.Row(
              children: [
                pw.SizedBox(width: 26, child: kit.text('#', size: 9, bold: true, color: PdfColors.white)),
                pw.Expanded(child: kit.text(l10n.product, size: 9, bold: true, color: PdfColors.white)),
                pw.SizedBox(
                  width: 90,
                  child: kit.text(l10n.quantity, size: 9, bold: true, color: PdfColors.white, align: pw.TextAlign.right),
                ),
              ],
            ),
          ),
          for (var i = 0; i < lines.length; i++)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: pw.BoxDecoration(
                color: i.isOdd ? PdfInk.stripe : null,
                border: const pw.Border(bottom: pw.BorderSide(color: PdfInk.line, width: 0.6)),
              ),
              child: pw.Row(
                children: [
                  pw.SizedBox(width: 26, child: kit.text(formatNumber(i + 1), size: 9.5)),
                  pw.Expanded(child: kit.text([lines[i].itemName, ?lines[i].variantLabel].join(' · '), size: 10, bold: true)),
                  pw.SizedBox(
                    width: 90,
                    child: kit.text(
                      lines[i].unit == null ? formatQuantity(lines[i].quantity) : '${formatQuantity(lines[i].quantity)} ${lines[i].unit}',
                      size: 10,
                      bold: true,
                      align: pw.TextAlign.right,
                    ),
                  ),
                ],
              ),
            ),
          pw.SizedBox(height: 56),
          pw.Row(
            children: [
              pw.Expanded(child: signature(l10n.challanSentBy)),
              pw.SizedBox(width: 40),
              pw.Expanded(child: signature(l10n.challanReceivedBy)),
            ],
          ),
        ],
      ),
    ),
  );
}

// ── Customer sites (ঠ৯) ───────────────────────────────────────────────────

bool sitesOn(StoreContext? store) => store?.isOn('siteDue') ?? false;

final partySitesProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, partyId) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => (c['parties'] ?? 0) + (c['sales'] ?? 0) + (c['payments'] ?? 0)));
  return (await ref.read(apiClientProvider).getJson('/modules/sites', query: {'partyId': partyId}, cache: false)).objList('sites');
});

/// A new site for [partyId]; its id, or null when cancelled.
Future<String?> addSite(BuildContext context, WidgetRef ref, String partyId) async {
  final name = TextEditingController();
  final address = TextEditingController();
  final l10n = context.l10n;
  final ok = await showAppSheet<bool>(
    context,
    title: l10n.newSite,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(controller: name, label: l10n.siteName, autofocus: true),
          const SizedBox(height: Insets.md),
          AppTextField(controller: address, label: l10n.address, maxLines: 2),
          const SizedBox(height: Insets.lg),
          FilledButton(onPressed: () => Navigator.pop(sheetContext, true), child: Text(l10n.save)),
        ],
      ),
    ),
  );
  if (ok != true || name.text.trim().isEmpty || !context.mounted) return null;
  final result = await runWithProgress<Json>(
    context,
    () async => Json.from(
      await ref.read(apiClientProvider).post('/modules/sites', body: {'partyId': partyId, 'name': name.text.trim(), 'address': address.text.trim()}) as Map,
    ),
  );
  ref.invalidate(partySitesProvider(partyId));
  return result?.obj('site').str('id');
}

/// Which site a memo or payment is for; none is fine.
class SitePicker extends ConsumerWidget {
  const SitePicker({super.key, required this.partyId, required this.selected, required this.onChanged});
  final String partyId;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sites = ref.watch(partySitesProvider(partyId)).value ?? const <Json>[];
    final l10n = context.l10n;
    final canAdd = ref.watch(storeProvider)?.can('parties', 'update') ?? false;
    return Padding(
      padding: const EdgeInsets.only(top: Insets.sm),
      child: Wrap(
        spacing: Insets.sm,
        runSpacing: Insets.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(l10n.site, style: context.text.labelLarge),
          for (final site in sites)
            ChoiceChip(label: Text(site.str('name')), selected: selected == site.str('id'), onSelected: (on) => onChanged(on ? site.str('id') : null)),
          if (canAdd)
            ActionChip(
              avatar: const Icon(AppIcons.add, size: 16),
              label: Text(l10n.newSite),
              onPressed: () async {
                final id = await addSite(context, ref, partyId);
                if (id != null) onChanged(id);
              },
            ),
        ],
      ),
    );
  }
}

/// A customer's sites and what each still owes, on the customer's page.
class PartySitesCard extends ConsumerWidget {
  const PartySitesCard({super.key, required this.partyId});
  final String partyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!sitesOn(ref.watch(storeProvider))) return const SizedBox.shrink();
    final sites = ref.watch(partySitesProvider(partyId)).value ?? const <Json>[];
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: SectionCard(
        title: l10n.sites,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (sites.isEmpty) Text(l10n.noSites, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            for (final site in sites)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                onTap: () => context.push('/sites/${site.str('id')}'),
                title: Text(site.str('name')),
                subtitle: Text(l10n.siteMemos(formatNumber(site.integer('memos')), formatMoney(site.money('billed')))),
                trailing: Text(
                  site.money('due') > 0 ? l10n.dueAmount(formatMoney(site.money('due'))) : l10n.statusPaid,
                  style: TextStyle(fontWeight: FontWeight.w700, color: site.money('due') > 0 ? context.status.danger : context.status.success),
                ),
              ),
            if (ref.watch(storeProvider)?.can('parties', 'update') ?? false)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(onPressed: () => addSite(context, ref, partyId), icon: const Icon(AppIcons.add), label: Text(l10n.newSite)),
              ),
          ],
        ),
      ),
    );
  }
}

final siteStatementProvider = FutureProvider.autoDispose.family<Json, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => (c['sales'] ?? 0) + (c['payments'] ?? 0)));
  return ref.read(apiClientProvider).getJson('/modules/sites/$id/statement', cache: false);
});

class SiteStatementScreen extends ConsumerWidget {
  const SiteStatementScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(siteStatementProvider(id));
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(value.value?.obj('site').str('name') ?? l10n.site)),
      body: AsyncValueView<Json>(
        value: value,
        onRetry: () => ref.invalidate(siteStatementProvider(id)),
        data: (data) {
          final rows = data.objList('rows');
          return ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
            children: [
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (data.obj('site').strOrNull('address') case final address?) Text(address, style: context.text.bodySmall),
                    const SizedBox(height: Insets.sm),
                    KeyValueRow(l10n.due, formatMoney(data.money('due')), emphasize: true),
                  ],
                ),
              ),
              const SizedBox(height: Insets.md),
              if (rows.isEmpty) EmptyState(icon: AppIcons.document, title: l10n.noSiteMemos),
              for (final row in rows)
                Card(
                  child: ListTile(
                    onTap: row.str('kind') == 'sale' ? () => context.push('/sales/${row.str('id')}') : null,
                    leading: Icon(row.str('kind') == 'sale' ? AppIcons.receipt : AppIcons.wallet),
                    title: Text(row.str('kind') == 'sale' ? row.str('label') : '${l10n.paymentReceived} · ${paymentMethodLabel(row.str('label'))}'),
                    subtitle: Text(formatDate(row.date('date'))),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(formatMoney(row.money('amount')), style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (row.str('kind') == 'sale' && row.money('amount') > row.money('received'))
                          Text(
                            l10n.dueAmount(formatMoney(row.money('amount') - row.money('received'))),
                            style: context.text.bodySmall?.copyWith(color: context.status.danger),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ── Installments (ঠ১০–ঠ১২) ───────────────────────────────────────────────

/// What the server will work out, shown while the shopkeeper types. A preview only.
({Money charge, Money financed, Money monthly}) previewPlan(Money due, int months, Money serviceCharge, bool percent) {
  final charge = roundMoney(percent ? due * serviceCharge / 100 : serviceCharge);
  final financed = roundMoney(due + (charge > 0 ? charge : 0));
  final monthly = months > 0 ? (financed / months).ceilToDouble() : financed;
  return (charge: charge > 0 ? charge : 0, financed: financed, monthly: monthly);
}

/// Puts the rest of [sale] on monthly installments.
Future<void> startInstallments(BuildContext context, WidgetRef ref, Sale sale) => showAppSheet<void>(
  context,
  title: context.l10n.onInstallments,
  subtitle: '${sale.invoiceNumber} · ${context.l10n.dueAmount(formatMoney(sale.due))}',
  builder: (_) => Padding(
    padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
    child: _InstallmentForm(sale: sale),
  ),
);

class _InstallmentForm extends ConsumerStatefulWidget {
  const _InstallmentForm({required this.sale});
  final Sale sale;

  @override
  ConsumerState<_InstallmentForm> createState() => _InstallmentFormState();
}

class _InstallmentFormState extends ConsumerState<_InstallmentForm> {
  final _months = TextEditingController(text: '6');
  final _charge = TextEditingController();
  final _guarantor = TextEditingController();
  final _guarantorPhone = TextEditingController();
  final _key = IdempotencyKey();
  bool _percent = true;
  late DateTime _start = DateTime.now().add(const Duration(days: 30));

  @override
  void dispose() {
    for (final c in [_months, _charge, _guarantor, _guarantorPhone]) {
      c.dispose();
    }
    super.dispose();
  }

  int get _monthCount => int.tryParse(_months.text.trim()) ?? 0;

  Future<void> _save() async {
    final l10n = context.l10n;
    final body = {
      'saleId': widget.sale.id,
      'months': _monthCount,
      'serviceCharge': jsonNumber(parseMoney(_charge.text)),
      'serviceChargeType': _percent ? 'percent' : 'amount',
      'startDate': _start.toUtc().toIso8601String(),
      if (_guarantor.text.trim().isNotEmpty) 'guarantorName': _guarantor.text.trim(),
      if (_guarantorPhone.text.trim().isNotEmpty) 'guarantorPhone': _guarantorPhone.text.trim(),
      'chargeLabel': l10n.serviceChargeLine,
    };
    final result = await runWithProgress<Json>(
      context,
      () async => Json.from(await ref.read(apiClientProvider).post('/modules/installments', body: body, idempotencyKey: _key.forBody(body)) as Map),
    );
    if (result == null || !mounted) return;
    ref.notifyChanged(['sales', 'parties']);
    ref.invalidate(saleDetailProvider(widget.sale.id));
    ref.invalidate(installmentsProvider);
    final warnings = result.strList('warnings');
    Navigator.pop(context);
    // A warning only, never a refusal (ঠ১২).
    if (warnings.isNotEmpty) {
      showInfo(context, [if (warnings.contains('no_nid')) l10n.warnNoNid, if (warnings.contains('no_guarantor')) l10n.warnNoGuarantor].join(' · '));
    } else {
      showSuccess(context, l10n.installmentsStarted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final plan = previewPlan(widget.sale.due, _monthCount, parseMoney(_charge.text), _percent);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyValueRow(l10n.downPayment, formatMoney(widget.sale.receivedAmount)),
        const SizedBox(height: Insets.md),
        Row(
          children: [
            Expanded(
              child: AppTextField(controller: _months, label: l10n.installmentMonths, keyboardType: TextInputType.number, onChanged: (_) => setState(() {})),
            ),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(context: context, initialDate: _start, firstDate: now, lastDate: DateTime(now.year + 2));
                  if (picked != null) setState(() => _start = picked);
                },
                icon: const Icon(AppIcons.calendar, size: 18),
                label: Text(l10n.firstInstallment(formatDate(_start))),
              ),
            ),
          ],
        ),
        const SizedBox(height: Insets.md),
        Row(
          children: [
            Expanded(
              child: MoneyField(controller: _charge, label: l10n.serviceChargeOptional, onChanged: (_) => setState(() {})),
            ),
            const SizedBox(width: Insets.sm),
            ChoiceChips<bool>(options: const [true, false], selected: _percent, label: (v) => v ? '%' : '৳', onSelected: (v) => setState(() => _percent = v)),
          ],
        ),
        const SizedBox(height: Insets.md),
        Row(
          children: [
            Expanded(
              child: AppTextField(controller: _guarantor, label: l10n.guarantorName),
            ),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: AppTextField(controller: _guarantorPhone, label: l10n.guarantorPhone, keyboardType: TextInputType.phone),
            ),
          ],
        ),
        const SizedBox(height: Insets.md),
        if (_monthCount > 0)
          Text(
            l10n.installmentPreview(formatNumber(_monthCount), formatMoney(plan.monthly), formatMoney(plan.financed)),
            style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        const SizedBox(height: Insets.lg),
        FilledButton(onPressed: _monthCount > 0 && _monthCount <= 60 ? _save : null, child: Text(l10n.startInstallments)),
      ],
    );
  }
}

final installmentsProvider = FutureProvider.autoDispose<Json>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => (c['sales'] ?? 0) + (c['payments'] ?? 0)));
  return ref.read(apiClientProvider).getJson('/modules/installments', cache: false);
});

/// Every plan, the late ones first and in red (ঠ১০, ঠ১১).
class InstallmentsScreen extends ConsumerWidget {
  const InstallmentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(installmentsProvider);
    final l10n = context.l10n;
    final canTake = ref.watch(storeProvider)?.can('payment', 'create') ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.installments)),
      body: AsyncValueView<Json>(
        value: value,
        onRetry: () => ref.invalidate(installmentsProvider),
        data: (data) {
          final plans = data.objList('plans');
          if (plans.isEmpty) return EmptyState(icon: AppIcons.calendar, title: l10n.noInstallments);
          return ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
            children: [
              for (final plan in plans)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(Insets.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          onTap: () => context.push('/sales/${plan.str('saleId')}'),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(plan.str('partyName'), style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text(
                                      '${plan.str('invoiceNumber')} · ${l10n.installmentProgress(formatNumber(plan.integer('paidCount')), formatNumber(plan.integer('months')), formatMoney(plan.money('monthly')))}',
                                      style: context.text.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              if (plan.boolean('isLate'))
                                StatusChip('late', label: l10n.lateAmount(formatMoney(plan.money('late'))), tone: Tone.danger)
                              else if (plan.date('next') case final next?)
                                Text(l10n.nextOn(formatDate(next)), style: context.text.bodySmall),
                            ],
                          ),
                        ),
                        const SizedBox(height: Insets.sm),
                        LinearProgressIndicator(value: plan.money('financed') > 0 ? (plan.money('paid') / plan.money('financed')).clamp(0, 1) : 0),
                        const SizedBox(height: Insets.sm),
                        Row(
                          children: [
                            Expanded(child: Text(l10n.installmentLeft(formatMoney(plan.money('left'))), style: context.text.bodySmall)),
                            // The customer's SMS is the shopkeeper's tap (ঠ১১).
                            if (plan.boolean('isLate'))
                              TextButton.icon(
                                onPressed: () => sendSms(context, ref, SmsTarget.dueReminder(partyId: plan.str('partyId'), partyName: plan.str('partyName'))),
                                icon: const Icon(AppIcons.sms, size: 18),
                                label: Text(l10n.smsReminder),
                              ),
                            if (canTake) FilledButton.tonal(onPressed: () => _pay(context, ref, plan), child: Text(l10n.takeInstallment)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _pay(BuildContext context, WidgetRef ref, Json plan) async {
    final amount = TextEditingController(text: moneyInputText(plan.money('late') > plan.money('monthly') ? plan.money('late') : plan.money('monthly')));
    var method = 'cash';
    final key = IdempotencyKey();
    final l10n = context.l10n;
    final ok = await showAppSheet<bool>(
      context,
      title: l10n.takeInstallment,
      subtitle: plan.str('partyName'),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MoneyField(controller: amount, label: l10n.amount, autofocus: true),
              const SizedBox(height: Insets.md),
              ChoiceChips<String>(options: paymentMethods, selected: method, label: paymentMethodLabel, onSelected: (v) => setSheet(() => method = v)),
              const SizedBox(height: Insets.lg),
              FilledButton(onPressed: () => Navigator.pop(sheetContext, true), child: Text(l10n.save)),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final body = {'amount': jsonNumber(parseMoney(amount.text)), 'paymentMethod': method};
    final result = await runWithProgress(
      context,
      () => ref.read(apiClientProvider).post('/modules/installments/${plan.str('id')}/pay', body: body, idempotencyKey: key.forBody(body)),
    );
    if (result == null || !context.mounted) return;
    showSuccess(context, l10n.installmentTaken);
    ref.notifyChanged(['payments', 'parties', 'sales']);
    ref.invalidate(installmentsProvider);
  }
}
