import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/models/models.dart';
import '../../core/pdf/invoice_pdf.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/master_detail.dart';
import '../../core/widgets/variant_picker.dart';
import '../../l10n/l10n.dart';
import '../payments/payment_screens.dart' show InvoicePaymentHistory;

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

Future<void> shareOrPrintInvoice(BuildContext context, WidgetRef ref, String path, {required bool print}) async {
  final invoice = await runWithProgress(context, () => ref.read(apiClientProvider).getJson(path));
  if (invoice == null || !context.mounted) return;
  final store = ref.read(storeProvider);
  // How this store lays its invoices out; shared with the web
  // (docs/INVOICE_PLAN.md). Absent until the server sends it, so defaults.
  final settings = store?.invoiceSettings ?? InvoiceSettings.defaults;
  // App settings → Invoice format picks the paper on this device;
  // "store" follows the store's own setting and "ask" chooses every time.
  final preferred = switch (ref.read(appPrefsProvider).invoiceFormat) {
    'a4' => InvoiceFormat.a4,
    'a5' => InvoiceFormat.a5,
    'roll80' => InvoiceFormat.roll80,
    'roll58' => InvoiceFormat.roll58,
    'store' => InvoiceFormatX.of(settings.paper),
    _ => null,
  };
  final format = preferred ??
      await pickOption<InvoiceFormat>(
        context,
        title: print ? context.l10n.printAs : context.l10n.shareAs,
        options: InvoiceFormat.values,
        label: (f) => invoiceFormatLabel(context.l10n, f),
        icon: _formatIcon,
      );
  if (format == null) return;
  try {
    if (print) {
      await printInvoice(invoice, format: format, settings: settings);
    } else {
      await shareInvoice(invoice, format: format, settings: settings);
    }
  } catch (error) {
    if (context.mounted) showError(context, error);
  }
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
                if (store?.can('sales', 'update') ?? false)
                  PopupMenuItem(value: 'edit', child: MenuRow(icon: AppIcons.edit, label: l10n.edit)),
                if ((store?.can('sales', 'create') ?? false) && !sale.value!.isDraft)
                  PopupMenuItem(value: 'return', child: MenuRow(icon: AppIcons.returns, label: l10n.returnItems)),
                if (warranty && (store?.can('warranty', 'create') ?? false) && !sale.value!.isDraft)
                  PopupMenuItem(value: 'claim', child: MenuRow(icon: AppIcons.shieldStar, label: l10n.startClaimForLine)),
                if (sale.value!.customerPhone != null)
                  PopupMenuItem(value: 'call', child: MenuRow(icon: AppIcons.call, label: l10n.callCustomer)),
                // Deleting an invoice undoes its returns and warranty claims
                // too, which is for owners and managers (the server agrees).
                if ((store?.can('sales', 'delete') ?? false) &&
                    ((sale.value!.returns.isEmpty && sale.value!.claims.isEmpty) || (store?.manageAllSales ?? false)))
                  PopupMenuItem(value: 'delete', child: MenuRow(icon: AppIcons.delete, label: l10n.delete, color: context.status.danger)),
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
                  if (sale.value!.due > 0 && sale.value!.partyId != null && (store?.can('payment', 'create') ?? false)) ...[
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
      case 'edit':
        await context.push('/sales/$id/edit');
      case 'return':
        await context.push('/sales-returns/new?q=${Uri.encodeComponent(sale.invoiceNumber)}');
      case 'claim':
        await context.push('/warranty/claims/new?q=${Uri.encodeQueryComponent(sale.invoiceNumber)}');
      case 'call':
        await launchUrl(Uri(scheme: 'tel', path: sale.customerPhone));
      case 'delete':
        final ok = await confirmAction(
          context,
          title: context.l10n.deleteSaleTitle(sale.invoiceNumber),
          message: [
            context.l10n.deleteSaleBody,
            if (sale.claims.isNotEmpty) context.l10n.deleteSaleClaimsToo(sale.claims.length),
            // Units a claim has already sent on: those are the supplier's now,
            // so the server leaves them out of what comes back to the shelf.
            if (sale.claims.where((c) => c.unitLeftTheShop).isNotEmpty)
              context.l10n.deleteSaleSupplierUnits(sale.claims.where((c) => c.unitLeftTheShop).length),
            // A claim's refund is one of these returns; the claim line covers it.
            if (sale.returns.where((r) => r.claimId == null).isNotEmpty)
              context.l10n.deleteSaleReturnsToo(sale.returns.where((r) => r.claimId == null).length),
          ].join('\n\n'),
          confirmLabel: context.l10n.deleteSale,
          destructive: true,
        );
        if (!ok || !context.mounted) return;
        final done = await runTask(context, () => ref.read(apiClientProvider).delete('/sales/$id'), success: context.l10n.saleDeleted);
        if (done) {
          ref.notifyChanged(['sales', 'items', 'parties', 'returns', 'payments', 'warranty']);
          // Shown beside the sales list on desktop, so close it there.
          if (context.mounted) MasterDetail.close(context);
        }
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
          Text(
            onCost == null ? formatMoney(profit) : '${formatMoney(profit)} · ${l10n.profitOnCost('$onCost%')}',
            style: moneyStyle(context.text.titleMedium).copyWith(color: tone),
            textAlign: TextAlign.right,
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
    final showProfit = ref.watch(storeProvider)?.viewPurchasePrice ?? false;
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
                    decoration: sale.fullyReturned ? TextDecoration.lineThrough : null,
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
                    if (sale.due > 0)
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
                            if (line.serials.isNotEmpty) Text('S/N: ${line.serials.join(', ')}', style: context.text.bodySmall),
                            if (warranty && line.warrantyLabel != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: StatusChip('active', label: l10n.warrantyWithLabel(line.warrantyLabel!), dense: true, tone: Tone.info),
                              ),
                            for (final field in line.customFields.entries)
                              if (field.value.isNotEmpty) Text('${field.key}: ${field.value}', style: context.text.bodySmall),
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
            if (sale.due > 0)
              KeyValueRow(l10n.due, null, valueWidget: Text(formatMoney(sale.due), style: moneyStyle(context.text.titleMedium).copyWith(color: context.status.danger))),
              // What the customer promised, in the shop's own timezone.
              if (sale.dueDate != null)
                KeyValueRow(
                  l10n.salePromisedToPay,
                  null,
                  valueWidget: Text(
                    formatStoreDateTime(sale.dueDate),
                    style: context.text.titleSmall?.copyWith(color: context.status.warning, fontWeight: FontWeight.w700),
                  ),
                ),
            KeyValueRow(l10n.method, paymentMethodLabel(sale.paymentMethod)),
            // The server sends `profit` only to owner and manager
            // (viewPurchasePrice), so the row is simply absent for everyone else.
            if (showProfit && sale.profit != null) _ProfitRow(sale: sale, profit: sale.profit!),
          ]),
        ),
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
                  ListTile(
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
        const SizedBox(height: 80),
      ],
    );
  }
}
