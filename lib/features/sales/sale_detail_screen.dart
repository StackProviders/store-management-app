import 'package:store_management_app/core/widgets/master_detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/models/models.dart';
import '../../core/pdf/invoice_pdf.dart';
import '../../core/print/bluetooth_printer.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/variant_picker.dart';
import '../../l10n/l10n.dart';
import '../payments/payment_screens.dart' show InvoicePaymentHistory;
import '../printer/printer_screens.dart' show printOnBluetooth, printQuietly, sendPdfOnWhatsApp;
import 'cancel_sale.dart';
import 'installments.dart' show InstallmentCards, startInstallments;
import 'sale_modules.dart' show MemoSiteCard, deliveryChallan, isChargeLine;

final saleDetailProvider = FutureProvider.autoDispose.family<Sale, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => (c['sales'] ?? 0) + (c['payments'] ?? 0) + (c['returns'] ?? 0)));
  final json = await ref.read(apiClientProvider).getJson('/sales/$id');
  return Sale.fromJson(json);
});

/// The paper a format prints on, in the app's language.
String invoiceFormatLabel(AppLocalizations l10n, InvoiceFormat format) => switch (format) {
      InvoiceFormat.a4 => l10n.a4Invoice,
      InvoiceFormat.a5 => l10n.a5Invoice,
      InvoiceFormat.roll80 => l10n.receipt80mm,
      InvoiceFormat.roll58 => l10n.receipt58mm,
    };

IconData _formatIcon(InvoiceFormat format) => format.isRoll ? AppIcons.receipt : AppIcons.document;

Future<void> shareOrPrintInvoice(BuildContext context, WidgetRef ref, String path, {required bool print, bool anyPaper = false}) =>
    shareOrPrintInvoiceData(context, ref, () => ref.read(apiClientProvider).getJson(path), print: print, anyPaper: anyPaper);

/// [shareOrPrintInvoice] for invoice data from anywhere: the server's, or a
/// memo still on the phone (plan step 4খ), which needs no internet.
///
/// With a Bluetooth printer chosen on this phone, Print goes straight to it
/// (plan answer 4ঘ); [anyPaper] ("Print another way") skips it for the
/// phone's print menu and any paper.
Future<void> shareOrPrintInvoiceData(
  BuildContext context,
  WidgetRef ref,
  Future<Json> Function() load, {
  required bool print,
  bool anyPaper = false,
}) async {
  final invoice = await runWithProgress(context, load);
  if (invoice == null || !context.mounted) return;
  final store = ref.read(storeProvider);
  // How this store lays its invoices out; shared with the web
  // (docs/INVOICE_PLAN.md). Absent until the server sends it, so defaults.
  final settings = store?.invoiceSettings ?? InvoiceSettings.defaults;
  final template = store?.invoiceTemplate;
  if (print && !anyPaper && ref.read(bluetoothPrintReadyProvider)) {
    await printOnBluetooth(
      context,
      ref,
      (format) => buildInvoicePdf(invoice, format: format, settings: settings, template: template),
      otherWay: () => shareOrPrintInvoiceData(context, ref, () async => invoice, print: true, anyPaper: true),
    );
    return;
  }
  final format = _preferredFormat(ref, settings) ?? await _askFormatOnce(context, ref, print: print);
  if (format == null) return;
  try {
    if (print) {
      await printInvoice(invoice, format: format, settings: settings, template: template);
    } else {
      await shareInvoice(invoice, format: format, settings: settings, template: template);
    }
  } catch (error) {
    if (context.mounted) showError(context, error);
  }
}

/// The first time this phone prints or shares a memo it asks for the paper
/// once and keeps the answer (NEXT_TASKS §৬: never asked on every memo);
/// App settings → Invoice format changes it, or sets it to ask every time.
Future<InvoiceFormat?> _askFormatOnce(BuildContext context, WidgetRef ref, {required bool print}) async {
  final prefs = ref.read(appPrefsProvider);
  final format = await pickOption<InvoiceFormat>(
    context,
    title: print ? context.l10n.printAs : context.l10n.shareAs,
    options: InvoiceFormat.values,
    label: (f) => invoiceFormatLabel(context.l10n, f),
    icon: _formatIcon,
  );
  if (format == null || prefs.invoiceFormatChosen) return format;
  await ref.read(appPrefsProvider.notifier).setInvoiceFormat(switch (format) {
    InvoiceFormat.a4 => 'a4',
    InvoiceFormat.a5 => 'a5',
    InvoiceFormat.roll80 => 'roll80',
    InvoiceFormat.roll58 => 'roll58',
  });
  if (context.mounted) showInfo(context, context.l10n.invoiceFormatRemembered(invoiceFormatLabel(context.l10n, format)));
  return format;
}

/// App settings → Invoice format picks the paper on this device; "store"
/// follows the store's own setting, and "ask" (null here) chooses every time.
InvoiceFormat? _preferredFormat(WidgetRef ref, InvoiceSettings settings) => switch (ref.read(appPrefsProvider).invoiceFormat) {
      'a4' => InvoiceFormat.a4,
      'a5' => InvoiceFormat.a5,
      'roll80' => InvoiceFormat.roll80,
      'roll58' => InvoiceFormat.roll58,
      'store' => InvoiceFormatX.of(settings.paper),
      _ => null,
    };

/// The memo's PDF into the customer's WhatsApp chat (plan answer 4ঘ), on
/// this phone's paper, or the store's when the phone asks each time: the
/// seller only taps Send, so nothing is asked here.
Future<void> sendInvoiceOnWhatsApp(BuildContext context, WidgetRef ref, Future<Json> Function() load) async {
  final invoice = await runWithProgress(context, load);
  if (invoice == null || !context.mounted) return;
  final store = ref.read(storeProvider);
  final settings = store?.invoiceSettings ?? InvoiceSettings.defaults;
  final format = _preferredFormat(ref, settings) ?? InvoiceFormatX.of(settings.paper);
  final reference = invoice.str('referenceNumber', 'invoice').replaceAll(RegExp(r'[\\/:*?"<>|\s]'), '-');
  await sendPdfOnWhatsApp(
    context,
    ref,
    // A PDF to read on a phone: one page as tall as the memo.
    build: () => buildInvoicePdf(invoice, format: format, settings: settings, template: store?.invoiceTemplate, fit: true),
    filename: '$reference.pdf',
    phone: invoice.strOrNull('customerPhone'),
  );
}

/// The copy printed on its own after a sale, when this phone's Bluetooth
/// printer is set to (plan answer 4ঘ: off at first, one copy). Null when
/// nothing is to be printed; else the job, null on success or the reason's code.
Future<String?>? autoPrintCopy(WidgetRef ref, Future<Json> Function() load) {
  if (!ref.read(bluetoothPrintReadyProvider) || !ref.read(printerSettingsProvider).autoPrint) return null;
  final printer = ref.read(receiptPrinterProvider);
  final settings = ref.read(storeProvider)?.invoiceSettings ?? InvoiceSettings.defaults;
  final template = ref.read(storeProvider)?.invoiceTemplate;
  return () async {
    final Json invoice;
    try {
      invoice = await load();
    } catch (_) {
      return 'RENDER_FAILED';
    }
    return printQuietly(printer, (format) => buildInvoicePdf(invoice, format: format, settings: settings, template: template));
  }();
}

class SaleDetailScreen extends ConsumerWidget {
  const SaleDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sale = ref.watch(saleDetailProvider(id));
    final store = ref.watch(storeProvider);
    final warranty = ref.watch(warrantyProvider);
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        leading: MasterDetail.closeButton(context),
        title: Text(sale.value?.invoiceNumber ?? l10n.sale),
        actions: [
          if (sale.hasValue) ...[
            TonalIconButton(
              tooltip: l10n.print,
              icon: AppIcons.print,
              onPressed: () => shareOrPrintInvoice(context, ref, '/sales/$id/invoice', print: true),
            ),
            const SizedBox(width: Insets.sm),
            PopupMenuButton<String>(
              position: PopupMenuPosition.under,
              onSelected: (action) => _onMenu(context, ref, action, sale.value!),
              itemBuilder: (_) => [
                // A cancelled memo is only read: no fixing, returning or
                // claiming on it (the server refuses those too).
                if ((store?.can('sales', 'update') ?? false) && !sale.value!.isCancelled)
                  PopupMenuItem(value: 'edit', child: MenuRow(icon: AppIcons.edit, label: l10n.edit)),
                // Taking goods back changes the memo, so it needs the right to
                // fix memos (plan answer ঘ৫), not just to sell.
                if ((store?.can('sales', 'update') ?? false) && !sale.value!.isDraft && !sale.value!.isCancelled)
                  PopupMenuItem(value: 'return', child: MenuRow(icon: AppIcons.returns, label: l10n.returnItems)),
                if (warranty && (store?.can('warranty', 'create') ?? false) && !sale.value!.isDraft && !sale.value!.isCancelled)
                  PopupMenuItem(value: 'claim', child: MenuRow(icon: AppIcons.shieldStar, label: l10n.startClaimForLine)),
                // Print goes to the Bluetooth printer; any other paper is here.
                if (ref.read(bluetoothPrintReadyProvider))
                  PopupMenuItem(value: 'printOther', child: MenuRow(icon: AppIcons.document, label: l10n.printOtherWay)),
                if (sale.value!.customerPhone != null)
                  PopupMenuItem(value: 'call', child: MenuRow(icon: AppIcons.call, label: l10n.callCustomer)),
                // Plan step 5: the delivery challan (ঠ৮) and installments (ঠ১০).
                if ((store?.isOn('challan') ?? false) && (store?.can('sales', 'update') ?? false) && !sale.value!.isDraft && !sale.value!.isCancelled)
                  PopupMenuItem(value: 'delivery', child: MenuRow(icon: AppIcons.transport, label: l10n.deliveryChallan)),
                if ((store?.isOn('emi') ?? false) &&
                    (store?.can('sales', 'update') ?? false) &&
                    sale.value!.partyId != null &&
                    sale.value!.due > 0 &&
                    !sale.value!.isDraft &&
                    !sale.value!.isCancelled)
                  PopupMenuItem(value: 'installments', child: MenuRow(icon: AppIcons.calendar, label: l10n.onInstallments)),
                // Cancelling an invoice undoes its returns and warranty claims
                // too, which is for owners and managers (the server agrees).
                // Memos are cancelled, never deleted (plan answer ঘ৮).
                if ((store?.can('sales', 'delete') ?? false) &&
                    !sale.value!.isCancelled &&
                    ((sale.value!.returns.isEmpty && sale.value!.claims.isEmpty) || (store?.manageAllSales ?? false)))
                  PopupMenuItem(value: 'cancel', child: MenuRow(icon: AppIcons.xCircle, label: l10n.cancelSale, color: context.status.danger)),
              ],
              child: const IgnorePointer(child: TonalIconButton(icon: AppIcons.dotsVertical, onPressed: null)),
            ),
            const SizedBox(width: Insets.lg),
          ],
        ],
      ),
      body: AsyncValueView<Sale>(
        value: sale,
        onRetry: () => ref.invalidate(saleDetailProvider(id)),
        data: (sale) => _SaleBody(sale: sale),
      ),
      bottomNavigationBar: sale.hasValue
          ? BottomActionBar(
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => shareOrPrintInvoice(context, ref, '/sales/$id/invoice', print: false),
                      icon: const Icon(AppIcons.share),
                      label: Text(l10n.share),
                    ),
                  ),
                  if (sale.value!.due > 0 && !sale.value!.isCancelled && sale.value!.partyId != null && (store?.can('payment', 'create') ?? false)) ...[
                    const SizedBox(width: Insets.sm),
                    Expanded(
                      flex: 2,
                      child: GradientButton(
                        height: 50,
                        onPressed: () => context.push('/payments/new?type=IN&partyId=${sale.value!.partyId}&saleId=$id'),
                        icon: AppIcons.payments,
                        label: l10n.collectAmount(formatMoney(sale.value!.due)),
                      ),
                    ),
                  ],
                ],
              ),
            )
          : null,
    );
  }

  Future<void> _onMenu(BuildContext context, WidgetRef ref, String action, Sale sale) async {
    switch (action) {
      case 'print':
        await shareOrPrintInvoice(context, ref, '/sales/$id/invoice', print: true);
      case 'printOther':
        await shareOrPrintInvoice(context, ref, '/sales/$id/invoice', print: true, anyPaper: true);
      case 'delivery':
        await deliveryChallan(context, ref, sale);
      case 'installments':
        await startInstallments(context, ref, sale);
      case 'edit':
        await context.push('/sales/$id/edit');
      case 'return':
        await context.push('/sales-returns/new?q=${Uri.encodeComponent(sale.invoiceNumber)}');
      case 'claim':
        await context.push('/warranty/claims/new?saleId=${sale.id}');
      case 'call':
        await launchUrl(Uri(scheme: 'tel', path: sale.customerPhone));
      case 'cancel':
        // The memo stays where it is, now marked cancelled, so the pane
        // stays open on it.
        await confirmAndCancelSale(context, ref, sale, consequences: [
          if (sale.claims.isNotEmpty) context.l10n.deleteSaleClaimsToo(sale.claims.length),
          // Units a claim has already sent on: those are the supplier's now,
          // so the server leaves them out of what comes back to the shelf.
          if (sale.claims.where((c) => c.unitLeftTheShop).isNotEmpty)
            context.l10n.deleteSaleSupplierUnits(sale.claims.where((c) => c.unitLeftTheShop).length),
          // A claim's refund is one of these returns; the claim line covers it.
          if (sale.returns.where((r) => r.claimId == null).isNotEmpty)
            context.l10n.deleteSaleReturnsToo(sale.returns.where((r) => r.claimId == null).length),
        ]);
    }
  }
}

/// What the invoice earned, and what that is on the cost of its goods.
///
/// Owner and manager only (`viewPurchasePrice`): the server leaves `profit`
/// off the invoice for every other role. The margin is accrual — the goods
/// earned it when they left, whatever the customer has paid so far — so a
/// part-paid invoice shows the same profit as a settled one. What is still
/// owed is the Due row above.
class _ProfitRow extends StatelessWidget {
  const _ProfitRow({required this.sale, required this.profit});

  final Sale sale;
  final Money profit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loss = profit < 0;
    final tone = loss ? context.status.danger : context.status.success;
    // Tax is collected for the state, so the margin is measured without it;
    // what is left over the profit is what the goods cost.
    final cost = sale.total - sale.tax - profit;
    final onCost = cost > 0 ? formatNumber((profit / cost * 100).round()) : null;

    return KeyValueRow(
      l10n.profit,
      null,
      valueWidget: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loss) ...[
            Icon(AppIcons.warning, size: 14, color: tone),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              onCost == null ? formatMoney(profit) : '${formatMoney(profit)} · ${l10n.profitOnCost('$onCost%')}',
              style: moneyStyle(context.text.titleMedium).copyWith(color: tone),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

/// Returns on the green hero, in the same light amber as the due amount.
const _returnedColor = Color(0xFFFDE68A);

class _SaleBody extends ConsumerWidget {
  const _SaleBody({required this.sale});
  final Sale sale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final white70 = Colors.white.withValues(alpha: 0.75);
    final showProfit = ref.watch(showCostProvider);
    final canAddItems = ref.watch(storeProvider)?.can('items', 'create') ?? false;
    final warranty = ref.watch(warrantyProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, Insets.lg),
      children: [
        FadeSlideIn(
          child: HeroCard(
            padding: const EdgeInsets.all(Insets.xl - 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatDateTime(sale.date),
                        style: context.text.labelMedium?.copyWith(color: white70),
                      ),
                    ),
                    // Returned goods first: a refunded invoice must not read
                    // as an ordinary paid one.
                    if (sale.returnStatus != null) ...[
                      InfoPill(
                        icon: AppIcons.returns,
                        label: statusLabel(sale.returnStatus!),
                        color: _returnedColor,
                        background: Colors.white.withValues(alpha: 0.18),
                      ),
                      const SizedBox(width: Insets.xs),
                    ],
                    // A cancelled memo says so in red, ahead of anything else.
                    if (sale.isCancelled)
                      InfoPill(
                        icon: AppIcons.xCircle,
                        label: statusLabel('cancelled'),
                        color: Colors.white,
                        background: context.status.danger,
                      )
                    else
                      InfoPill(
                        label: sale.isDraft ? statusLabel('draft') : statusLabel(sale.paymentStatus),
                        color: Colors.white,
                        background: Colors.white.withValues(alpha: 0.18),
                      ),
                  ],
                ),
                const SizedBox(height: Insets.md),
                CountUpMoney(
                  sale.total,
                  style: context.text.displaySmall?.copyWith(
                    color: Colors.white,
                    decoration: sale.fullyReturned || sale.isCancelled ? TextDecoration.lineThrough : null,
                    decorationColor: Colors.white,
                  ),
                ),
                const SizedBox(height: Insets.lg),
                PaidProgress(paid: sale.receivedAmount, total: sale.total, onHero: true),
                const SizedBox(height: Insets.sm),
                // Wraps rather than clipping when the user's text is large
                // (docs/UI_REDESIGN.md D5).
                Wrap(
                  spacing: Insets.md,
                  runSpacing: 2,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text('${l10n.received} ${formatMoney(sale.receivedAmount)}', style: context.text.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                    if (sale.due > 0 && !sale.isCancelled)
                      Text('${l10n.due} ${formatMoney(sale.due)}', style: context.text.labelMedium?.copyWith(color: _returnedColor, fontWeight: FontWeight.w700)),
                  ],
                ),
                if (sale.returnedAmount > 0) ...[
                  const SizedBox(height: Insets.xs),
                  Text(
                    l10n.returnedAmount(formatMoney(sale.returnedAmount)),
                    style: context.text.labelMedium?.copyWith(color: _returnedColor, fontWeight: FontWeight.w700),
                  ),
                ],
                const SizedBox(height: Insets.lg),
                Container(
                  padding: const EdgeInsets.all(Insets.md),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(Radii.md)),
                  child: Row(
                    children: [
                      AppAvatar(label: sale.partyName, size: 40, glass: true),
                      const SizedBox(width: Insets.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(sale.partyName, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                            if (sale.customerPhone != null) Text(sale.customerPhone!, style: context.text.bodySmall?.copyWith(color: white70)),
                          ],
                        ),
                      ),
                      Text(paymentMethodLabel(sale.paymentMethod), style: context.text.labelMedium?.copyWith(color: white70)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        MemoSiteCard(sale: sale),
        const SizedBox(height: Insets.md),
        SectionCard(
          title: l10n.itemCount(sale.lines.length),
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, Insets.sm),
          child: Column(
            children: [
              for (final line in sale.lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppAvatar(imageUrl: line.image, label: line.itemName, size: 44, square: true),
                      const SizedBox(width: Insets.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(child: Text(line.itemName, style: const TextStyle(fontWeight: FontWeight.w700))),
                              // The combination sold, as its label read then.
                              if (line.variantLabel case final label? when label.isNotEmpty) ...[
                                const SizedBox(width: Insets.sm),
                                VariantBadge(label, dense: true),
                              ],
                            ]),
                            Text('${formatQuantity(line.quantity)}${line.unit == null ? '' : ' ${line.unit}'} × ${formatMoney(line.price)}', style: context.text.bodySmall),
                            // One piece per serial, so holding one copies just that unit.
                            if (line.serials.isNotEmpty)
                              Wrap(children: [
                                Text('S/N: ', style: context.text.bodySmall),
                                for (final (i, serial) in line.serials.indexed)
                                  CopyOnHold(text: serial, child: Text(i == line.serials.length - 1 ? serial : '$serial, ', style: context.text.bodySmall)),
                              ]),
                            if (warranty && line.warrantyLabel != null) _LineWarranty(sale: sale, line: line),
                            for (final field in line.customFields.entries)
                              if (field.value.isNotEmpty) Text('${field.key}: ${field.value}', style: context.text.bodySmall),
                            // A line sold off the list: one tap puts it on
                            // the product list for next time (plan answer ঘ৩).
                            if (line.itemId == null && canAddItems && !isChargeLine(line)) _SaveLineToItems(line: line),
                          ],
                        ),
                      ),
                      MoneyText(line.total, style: context.text.titleSmall, weight: FontWeight.w800),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Insets.md),
        SectionCard(
          title: l10n.payment,
          child: Column(children: [
            KeyValueRow(l10n.subtotal, formatMoney(sale.subtotal)),
            if (sale.discount > 0) KeyValueRow(l10n.discount, '- ${formatMoney(sale.discount)}'),
            KeyValueRow(l10n.total, formatMoney(sale.total), emphasize: true),
            KeyValueRow(l10n.received, formatMoney(sale.receivedAmount)),
            if (sale.due > 0 && !sale.isCancelled)
              KeyValueRow(l10n.due, null, valueWidget: Text(formatMoney(sale.due), style: moneyStyle(context.text.titleMedium).copyWith(color: context.status.danger))),
              // What the customer promised, in the shop's own timezone.
              if (sale.dueDate != null && !sale.isCancelled)
                KeyValueRow(
                  l10n.salePromisedToPay,
                  null,
                  valueWidget: Text(
                    formatStoreDateTime(sale.dueDate),
                    style: context.text.titleSmall?.copyWith(color: context.status.warning, fontWeight: FontWeight.w700),
                  ),
                ),
            KeyValueRow(l10n.method, paymentMethodLabel(sale.paymentMethod)),
            if (sale.paidFromAdvance > 0 && !sale.isCancelled) KeyValueRow(l10n.paidFromAdvanceLabel, formatMoney(sale.paidFromAdvance)),
            // What became of the money taken when it was cancelled (4গ).
            if (sale.isCancelled && (sale.cancelRefund ?? 0) > 0)
              KeyValueRow(l10n.cancelPaidBack, '${formatMoney(sale.cancelRefund!)} · ${paymentMethodLabel(sale.cancelRefundMethod)}'),
            if (sale.isCancelled && (sale.cancelAdvance ?? 0) > 0)
              KeyValueRow(l10n.cancelKeptAsAdvance, formatMoney(sale.cancelAdvance!)),
            // The server sends `profit` only to owner and manager
            // (viewPurchasePrice), so the row is simply absent for everyone else.
            // A cancelled memo earned nothing.
            if (showProfit && sale.profit != null && !sale.isCancelled) _ProfitRow(sale: sale, profit: sale.profit!),
          ]),
        ),
        if (sale.partyId != null && !sale.isDraft) InstallmentCards.ofSale(sale.id),
        if (!sale.isDraft) ...[
          const SizedBox(height: Insets.md),
          InvoicePaymentHistory(
            initialLabel: l10n.paidAtSale,
            initialAmount: sale.receivedAtSale,
            initialMethod: sale.paymentMethod,
            initialDate: sale.date,
            payments: sale.payments,
          ),
        ],
        // Claims are warranty's: listed only while the store gives warranties.
        if (sale.returns.isNotEmpty || (warranty && sale.claims.isNotEmpty)) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: l10n.afterSales,
            child: Column(children: [
              for (final ret in sale.returns)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const IconTile(AppIcons.returns, size: 38),
                  title: Text(switch (ret.type) {
                    'exchange' => l10n.returnTypeExchange,
                    'warranty' => l10n.returnTypeWarranty,
                    _ => l10n.returnTypeRefund,
                  }),
                  subtitle: Text([
                    formatDate(ret.date),
                    l10n.itemCount(ret.itemCount),
                    if (ret.exchangeInvoiceNumber != null) ret.exchangeInvoiceNumber!,
                  ].join(' · ')),
                  trailing: MoneyText(ret.refund, style: context.text.bodyLarge),
                  onTap: () => context.push('/sales-returns/${ret.id}'),
                ),
              if (warranty)
                for (final claim in sale.claims)
                  CopyOnHold(
                    text: claim.serialNo,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const IconTile(AppIcons.shieldStar, size: 38),
                      title: Text(claim.itemName),
                      subtitle: Text([
                        claim.claimNumber,
                        if (claim.serialNo != null) 'S/N ${claim.serialNo}',
                        formatDate(claim.createdAt),
                      ].join(' · ')),
                      trailing: StatusChip(claim.status, dense: true),
                      onTap: () => context.push('/warranty/claims/${claim.id}'),
                    ),
                  ),
            ]),
          ),
        ],
        if (sale.notes != null || sale.billingAddress != null) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: l10n.notes,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (sale.billingAddress != null) Text(l10n.addressLine(sale.billingAddress!)),
              if (sale.notes != null) Text(sale.notes!),
            ]),
          ),
        ],
        if (sale.imageUrl != null) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: l10n.attachment,
            child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(sale.imageUrl!, height: 200, fit: BoxFit.cover)),
          ),
        ],
        if (sale.history.isNotEmpty) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: l10n.memoHistory,
            child: Column(children: [for (final entry in sale.history) _HistoryEntry(entry)]),
          ),
        ],
        const SizedBox(height: 80),
      ],
    );
  }
}

/// "Save to Items" under a line sold off the list. Gone once saved here; the
/// server refuses a second item of the same name anyway.
class _SaveLineToItems extends StatefulWidget {
  const _SaveLineToItems({required this.line});
  final SaleLine line;

  @override
  State<_SaveLineToItems> createState() => _SaveLineToItemsState();
}

class _SaveLineToItemsState extends State<_SaveLineToItems> {
  bool _saved = false;

  Future<void> _save() async {
    final created = await context.push<Item>(Uri(path: '/items/new', queryParameters: {
      'pick': '1',
      'name': widget.line.itemName,
      'price': moneyInputText(widget.line.price),
    }).toString());
    if (created != null && mounted) setState(() => _saved = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_saved) return const SizedBox.shrink();
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
        onPressed: _save,
        icon: const Icon(AppIcons.add, size: 16),
        label: Text(context.l10n.saveToItems),
      ),
    );
  }
}

/// One line of a memo's history: who made, fixed or cancelled it and when,
/// with what a fix changed (plan answer ঘ৮).
class _HistoryEntry extends StatelessWidget {
  const _HistoryEntry(this.entry);
  final SaleHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = entry.userName ?? l10n.historySomeone;
    final (icon, title, tone) = switch (entry.action) {
      'cancelled' => (AppIcons.xCircle, l10n.historyCancelled(name), context.status.danger),
      'edited' => (AppIcons.edit, l10n.historyEdited(name), context.status.warning),
      _ => (AppIcons.sales, l10n.historyCreated(name), context.colors.primary),
    };
    final muted = context.text.bodySmall?.copyWith(color: context.palette.muted);
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon, size: 34, color: tone),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (entry.at != null) Text(formatDateTime(entry.at), style: muted),
                for (final change in entry.changes)
                  if (_describeChange(l10n, change) case final text?) Text(text, style: context.text.bodySmall),
                if (entry.reason != null) Text('${l10n.reason}: ${entry.reason}', style: context.text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A fix's change as one line: `Total: ৳500 → ৳450`.
String? _describeChange(AppLocalizations l10n, Map<String, dynamic> change) {
  String text(Object? value) => value == null || '$value'.isEmpty ? '—' : '$value';
  String money(Object? value) => value is num ? formatMoney(value.toDouble()) : '—';
  String day(Object? value) => value is String ? formatDate(DateTime.tryParse(value)) : '—';
  String method(Object? value) => value is String ? paymentMethodLabel(value) : '—';
  String line(Object? value) {
    if (value is! Map) return '—';
    final quantity = value['quantity'];
    final price = value['price'];
    return '${quantity is num ? formatQuantity(quantity.toDouble()) : '?'} × ${money(price)}';
  }

  final from = change['from'];
  final to = change['to'];
  return switch (change['field']) {
    'partyName' => '${l10n.customer}: ${text(from)} → ${text(to)}',
    'customerPhone' => '${l10n.phone}: ${text(from)} → ${text(to)}',
    'paymentMethod' => '${l10n.method}: ${method(from)} → ${method(to)}',
    'notes' => '${l10n.notes}: ${text(from)} → ${text(to)}',
    'total' => '${l10n.total}: ${money(from)} → ${money(to)}',
    'discount' => '${l10n.discount}: ${money(from)} → ${money(to)}',
    'receivedAmount' => '${l10n.received}: ${money(from)} → ${money(to)}',
    'invoiceDate' => '${l10n.date}: ${day(from)} → ${day(to)}',
    'dueDate' => '${l10n.promisedDate}: ${day(from)} → ${day(to)}',
    'item' when from == null => l10n.historyItemAdded('${change['name']} (${line(to)})'),
    'item' when to == null => l10n.historyItemRemoved('${change['name']}'),
    'item' => '${change['name']}: ${line(from)} → ${line(to)}',
    _ => null,
  };
}

/// A sold line's warranty: how long is left, and a tap to take the item in
/// when the customer has brought it back (NEXT_TASKS ৪৪).
class _LineWarranty extends ConsumerWidget {
  const _LineWarranty({required this.sale, required this.line});
  final Sale sale;
  final SaleLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final left = line.warrantyDaysLeft;
    final (label, tone) = switch (left) {
      null => (l10n.warrantyWithLabel(line.warrantyLabel!), Tone.info),
      < 0 => (l10n.warrantyChipOver, Tone.neutral),
      _ => (l10n.warrantyChipDays(formatNumber(left)), left <= 14 ? Tone.warning : Tone.success),
    };
    final store = ref.watch(storeProvider);
    final mayTakeIn = (store?.can('warranty', 'create') ?? false) && !sale.isDraft && !sale.isCancelled && line.itemId != null;
    if (!mayTakeIn) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: StatusChip('active', label: label, dense: true, tone: tone),
      );
    }
    final color = toneColor(context, tone);
    return Semantics(
      button: true,
      child: Pressable(
        onTap: () => context.push('/warranty/claims/new?line=${line.id}'),
        haptic: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: Container(
              padding: const EdgeInsets.fromLTRB(Insets.sm, 5, Insets.sm, 5),
              decoration: BoxDecoration(
                color: color.withValues(alpha: context.isDark ? 0.18 : 0.1),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(AppIcons.warranty, size: 15, color: color),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 3),
                Icon(AppIcons.chevronRight, size: 12, color: color),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
