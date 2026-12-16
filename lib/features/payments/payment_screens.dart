import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../app/theme.dart';
import '../../core/app_gate.dart' show onlineProvider;
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/pdf/documents_pdf.dart';
import '../../core/pdf/invoice_pdf.dart' show InvoiceFormat;
import '../../core/print/bluetooth_printer.dart';
import '../../core/providers.dart';
import '../../core/sync/outbox.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/sms_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/desktop_table.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../core/widgets/master_detail.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart';
import '../../l10n/l10n.dart';
import '../branches/all_shops.dart' show CustomerDueAcrossCard;
import '../printer/printer_screens.dart' show printOnBluetooth;
import '../sales/sale_modules.dart' show SitePicker, sitesOn;
import '../sms/sms_actions.dart';
import '../sms/sms_providers.dart';

// ── List ───────────────────────────────────────────────────────────────────

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key, this.initialType = 'IN'});
  final String initialType;

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> with SingleTickerProviderStateMixin {
  static const _types = ['IN', 'OUT'];

  late final TabController _tabs = TabController(
    length: _types.length,
    vsync: this,
    initialIndex: widget.initialType == 'OUT' ? 1 : 0,
  )..addListener(_onTab);

  /// The tab the add button is for. Read eagerly in [initState]: a lazy
  /// field would first be read by [_onTab] after the index had moved.
  int _shown = 0;

  // Shared by both tabs: a date range is a question about money in and out.
  DateRangeValue _range = DateRangeValue.all();
  String? _method;

  String get _type => _types[_tabs.index];

  void _onTab() {
    if (_tabs.index != _shown && mounted) setState(() => _shown = _tabs.index);
  }

  @override
  void initState() {
    super.initState();
    _shown = _tabs.index;
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = ref.watch(storeProvider)?.can('payment', 'create') ?? false;
    final l10n = context.l10n;
    final add = canCreate
        ? AddAction(label: _type == 'IN' ? l10n.qaPaymentIn : l10n.qaPaymentOut, icon: _type == 'IN' ? AppIcons.moneyIn : AppIcons.moneyOut, onPressed: () => context.push('/payments/new?type=$_type'))
        : null;
    return MasterDetail(
      detail: (id) => PaymentDetailScreen(id: id),
      master: Scaffold(
        appBar: AppBar(title: Text(l10n.payments), actions: add?.inHeader(context)),
        floatingActionButton: add?.floating(context),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
              child: PillTabBar(
                controller: _tabs,
                labels: [l10n.received, l10n.paidOut],
                icons: const [AppIcons.moneyIn, AppIcons.moneyOut],
              ),
            ),
            FilterBar(children: [
              DateRangeChip(value: _range, onChanged: (v) => setState(() => _range = v)),
              OptionFilterChip<String>(
                label: l10n.method,
                value: _method,
                options: paymentMethods,
                optionLabel: paymentMethodLabel,
                onChanged: (v) => setState(() => _method = v),
              ),
            ]),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [for (final type in _types) KeepAlivePage(child: Builder(builder: (context) => _list(context, type)))],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One tab's list, with its own total above it.
  Widget _list(BuildContext context, String type) {
    final api = ref.read(apiClientProvider);
    final l10n = context.l10n;
    final reload = Object.hash(type, _range.key, _method);
    final live = ref.changes(['payments']);
    final table = MasterDetail.isSplit(context);
    return PagedListView<Payment>(
      reloadKey: reload,
      liveKey: live,
      cards: !table,
      separator: !table,
      header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _PaymentSummary(type: type, query: _range.toQuery(), reloadKey: Object.hash(reload, live)),
        if (table) TableHead(_paymentColumns(context, type)),
      ]),
      fetch: (offset, limit) => api.getPage('/payments', Payment.fromJson, query: {
        'type': type,
        'paymentMethod': _method,
        ..._range.toQuery(),
        'offset': offset,
        'limit': limit,
      }),
      empty: EmptyState(icon: AppIcons.payments, title: l10n.noPaymentsYet),
      itemBuilder: (context, p, _) => table ? _PaymentTableLine(p) : AppListRow(
        crossAxisAlignment: CrossAxisAlignment.center,
        leading: IconTile(
          p.isIn ? AppIcons.moneyIn : AppIcons.moneyOut,
          color: p.isIn ? context.status.success : context.status.danger,
          size: 44,
        ),
        title: Text(p.partyName ?? l10n.party, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${paymentMethodLabel(p.paymentMethod)} · ${formatDate(p.paymentDate)}${p.receiptNo == null ? '' : ' · #${p.receiptNo}'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: MoneyText(
          p.amount,
          style: context.text.titleSmall?.copyWith(color: p.isIn ? context.status.success : context.status.danger),
          weight: FontWeight.w800,
        ),
        onTap: () => MasterDetail.open(context, id: p.id, route: '/payments/${p.id}'),
      ),
    );
  }
}

List<TableCol> _paymentColumns(BuildContext context, String type) {
  final l10n = context.l10n;
  return [
    // Money comes from a supplier too, and goes to a customer.
    TableCol(l10n.name, flex: 5),
    TableCol(l10n.method, flex: 2),
    TableCol(l10n.date, width: 124),
    if (MasterDetail.selectedOf(context) == null) TableCol(l10n.receiptNo, flex: 2),
    TableCol(l10n.amount, width: 140, end: true),
  ];
}

/// A payment as one line of the desktop table.
class _PaymentTableLine extends ConsumerWidget {
  const _PaymentTableLine(this.payment);
  final Payment payment;

  Future<void> _menu(BuildContext context, WidgetRef ref, Offset at) async {
    final store = ref.read(storeProvider);
    final l10n = context.l10n;
    final action = await pickOption<String>(
      context,
      title: payment.partyName ?? l10n.payment,
      at: at,
      options: [
        'view',
        if (payment.partyId.isNotEmpty && (store?.can('parties', 'read') ?? false)) 'party',
        if (store?.can('payment', 'update') ?? false) 'edit',
      ],
      label: (o) => switch (o) { 'party' => l10n.openParty, 'edit' => l10n.edit, _ => l10n.view },
      icon: (o) => switch (o) { 'party' => AppIcons.person, 'edit' => AppIcons.edit, _ => AppIcons.payments },
    );
    if (!context.mounted) return;
    switch (action) {
      case 'view':
        await MasterDetail.open(context, id: payment.id, route: '/payments/${payment.id}');
      case 'party':
        await context.push('/parties/${payment.partyId}');
      case 'edit':
        await context.push('/payments/${payment.id}/edit');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = payment;
    final muted = context.text.bodySmall?.copyWith(color: context.palette.muted);
    final tone = p.isIn ? context.status.success : context.status.danger;
    Widget text(String value) => Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted);
    return TableLine(
      id: p.id,
      columns: _paymentColumns(context, p.isIn ? 'IN' : 'OUT'),
      onOpen: () => MasterDetail.open(context, id: p.id, route: '/payments/${p.id}'),
      onMenu: (at) => _menu(context, ref, at),
      cells: [
        Row(children: [
          IconTile(p.isIn ? AppIcons.moneyIn : AppIcons.moneyOut, color: tone, size: 34),
          const SizedBox(width: Insets.md),
          Expanded(child: Text(p.partyName ?? context.l10n.party, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall)),
        ]),
        text(paymentMethodLabel(p.paymentMethod)),
        text(formatDate(p.paymentDate)),
        if (MasterDetail.selectedOf(context) == null) text(p.receiptNo == null ? '—' : '#${p.receiptNo}'),
        MoneyText(p.amount, style: context.text.titleSmall?.copyWith(color: tone), weight: FontWeight.w800),
      ],
    );
  }
}

final _paymentSummaryProvider = FutureProvider.autoDispose.family<Json, String>((ref, key) {
  return ref.read(apiClientProvider).getJson('/payments/summary', query: Uri.splitQueryString(key.split('|').first));
});

class _PaymentSummary extends ConsumerWidget {
  const _PaymentSummary({required this.type, required this.query, required this.reloadKey});
  final String type;
  final Map<String, String> query;
  final Object reloadKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = Uri(queryParameters: {...query, 'type': type}).query;
    final summary = ref.watch(_paymentSummaryProvider('$q|$reloadKey'));
    return summary.maybeWhen(
      orElse: () => const SizedBox(height: Insets.sm),
      data: (d) => SummaryStrip(
        icon: type == 'IN' ? AppIcons.moneyIn : AppIcons.moneyOut,
        label: type == 'IN' ? context.l10n.totalReceived : context.l10n.totalPaid,
        amount: d.money('totalAmount'),
        caption: context.l10n.paymentsCount(d.integer('count')),
      ),
    );
  }
}

// ── Detail ─────────────────────────────────────────────────────────────────

final _paymentProvider = FutureProvider.autoDispose.family<Payment, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => c['payments'] ?? 0));
  return Payment.fromJson(await ref.read(apiClientProvider).getJson('/payments/$id'));
});

class PaymentDetailScreen extends ConsumerWidget {
  const PaymentDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payment = ref.watch(_paymentProvider(id));
    final store = ref.watch(storeProvider);
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        leading: MasterDetail.closeButton(context),
        title: Text(l10n.payment),
        actions: [
          if (payment.hasValue)
            IconButton(
              tooltip: l10n.shareReceipt,
              icon: const Icon(AppIcons.share),
              onPressed: () async {
                final p = payment.value!;
                final bytes = await runWithProgress(
                  context,
                  () => buildPaymentReceiptPdf(p, storeName: store?.name ?? 'Store', storeLogo: store?.logo),
                );
                if (bytes != null) await sharePdfBytes(bytes, 'receipt-${pdfFileSlug(p.receiptNo ?? p.partyName ?? p.id)}.pdf');
              },
            ),
          // The money receipt on this phone's Bluetooth printer (plan answer 4ঘ).
          if (payment.hasValue && ref.watch(bluetoothPrintReadyProvider))
            IconButton(
              tooltip: l10n.printReceipt,
              icon: const Icon(AppIcons.print),
              onPressed: () {
                final p = payment.value!;
                Future<Uint8List> receipt(InvoiceFormat format) => buildPaymentReceiptPdf(p, storeName: store?.name ?? 'Store', storeLogo: store?.logo, format: format);
                printOnBluetooth(
                  context,
                  ref,
                  receipt,
                  otherWay: () => Printing.layoutPdf(name: 'receipt-${pdfFileSlug(p.receiptNo ?? p.partyName ?? p.id)}', onLayout: (_) => receipt(InvoiceFormat.a5)),
                );
              },
            ),
          if (payment.hasValue && (store?.can('payment', 'update') ?? false))
            IconButton(icon: const Icon(AppIcons.edit), onPressed: () => context.push('/payments/$id/edit')),
          if (payment.hasValue && (store?.can('payment', 'delete') ?? false))
            IconButton(
              icon: const Icon(AppIcons.delete),
              onPressed: () async {
                final ok = await confirmAction(context, title: l10n.deletePaymentTitle, message: l10n.deletePaymentBody, confirmLabel: l10n.delete, destructive: true);
                if (!ok || !context.mounted) return;
                if (await runTask(context, () => ref.read(apiClientProvider).delete('/payments/$id'), success: l10n.paymentDeleted)) {
                  ref.notifyChanged(['payments', 'parties', 'sales', 'purchases']);
                  if (context.mounted) MasterDetail.close(context);
                }
              },
            ),
        ],
      ),
      body: AsyncValueView<Payment>(
        value: payment,
        onRetry: () => ref.invalidate(_paymentProvider(id)),
        data: (p) => ListView(
          padding: const EdgeInsets.all(Insets.lg),
          children: [
            SectionCard(
              child: Column(children: [
                Icon(p.isIn ? AppIcons.moneyIn : AppIcons.moneyOut, size: 36, color: p.isIn ? context.status.success : context.status.danger),
                const SizedBox(height: Insets.sm),
                MoneyText(p.amount, style: context.text.headlineMedium, weight: FontWeight.w800),
                Text(p.isIn ? l10n.receivedFrom(p.partyName ?? l10n.party) : l10n.paidTo(p.partyName ?? l10n.party)),
              ]),
            ),
            const SizedBox(height: Insets.md),
            SectionCard(
              child: Column(children: [
                KeyValueRow(l10n.date, formatDate(p.paymentDate)),
                KeyValueRow(
                  l10n.method,
                  null,
                  valueWidget: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(paymentMethodIcon(p.paymentMethod ?? ''), size: 18, color: context.palette.muted),
                    const SizedBox(width: 6),
                    Text(paymentMethodLabel(p.paymentMethod), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                ),
                if (p.referenceNumber != null) KeyValueRow(paymentMethodNeedsReference(p.paymentMethod) ? l10n.transactionId : l10n.reference, p.referenceNumber),
                if (p.receiptNo != null) KeyValueRow(l10n.receiptNo, p.receiptNo),
                if (p.description != null) KeyValueRow(l10n.note, p.description),
              ]),
            ),
            if (p.allocations.isNotEmpty) ...[
              const SizedBox(height: Insets.md),
              SectionCard(
                title: l10n.appliedTo,
                padding: const EdgeInsets.fromLTRB(Insets.sm, Insets.lg, Insets.sm, Insets.sm),
                child: Column(children: [
                  for (final allocation in p.allocations)
                    ListTile(
                      dense: true,
                      leading: IconTile(p.isIn ? AppIcons.sales : AppIcons.purchase, size: 36),
                      title: Text(allocation.invoiceNumber ?? '—', style: const TextStyle(fontWeight: FontWeight.w700)),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        MoneyText(allocation.amount, style: context.text.titleSmall, weight: FontWeight.w800),
                        const SizedBox(width: 4),
                        Icon(AppIcons.chevronRight, size: 14, color: context.palette.muted),
                      ]),
                      onTap: () => context.push(p.isIn ? '/sales/${allocation.invoiceId}' : '/purchases/${allocation.invoiceId}'),
                    ),
                  if (p.unallocated > 0)
                    ListTile(
                      dense: true,
                      leading: const IconTile(AppIcons.wallet, size: 36),
                      title: Text(l10n.advanceNotApplied),
                      trailing: MoneyText(p.unallocated, style: context.text.titleSmall, weight: FontWeight.w800),
                    ),
                ]),
              ),
            ],
            if (p.imageUrl != null) ...[
              const SizedBox(height: Insets.md),
              ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(p.imageUrl!, height: 220, fit: BoxFit.cover)),
            ],
            const SizedBox(height: Insets.md),
            OutlinedButton.icon(onPressed: () => context.push('/parties/${p.partyId}'), icon: const Icon(AppIcons.person), label: Text(l10n.openParty)),
          ],
        ),
      ),
    );
  }
}

/// Payment history on a sale or purchase: what was paid when it was made,
/// then each later payment's share (rows open the payment).
class InvoicePaymentHistory extends StatelessWidget {
  const InvoicePaymentHistory({
    super.key,
    required this.initialLabel,
    required this.initialAmount,
    required this.payments,
    this.initialMethod,
    this.initialDate,
  });

  final String initialLabel;
  final Money initialAmount;
  final String? initialMethod;
  final DateTime? initialDate;
  final List<InvoicePayment> payments;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget row({required IconData icon, required String title, required String subtitle, required Money amount, VoidCallback? onTap}) {
      return ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: Insets.sm),
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: context.status.success.withValues(alpha: 0.12),
          child: Icon(icon, size: 18, color: context.status.success),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: MoneyText(amount, style: context.text.titleSmall, weight: FontWeight.w800),
        onTap: onTap,
      );
    }

    return SectionCard(
      title: l10n.paymentHistory,
      padding: const EdgeInsets.fromLTRB(Insets.sm, Insets.lg, Insets.sm, Insets.sm),
      child: Column(children: [
        if (initialAmount > 0)
          row(
            icon: paymentMethodIcon(initialMethod ?? 'cash'),
            title: initialLabel,
            subtitle: [if (initialMethod != null) paymentMethodLabel(initialMethod), formatDate(initialDate)].join(' · '),
            amount: initialAmount,
          ),
        for (final payment in payments)
          row(
            icon: paymentMethodIcon(payment.paymentMethod ?? ''),
            title: [paymentMethodLabel(payment.paymentMethod), if (payment.receiptNo != null) '#${payment.receiptNo}'].join(' · '),
            subtitle: [
              formatDate(payment.paymentDate),
              if (payment.referenceNumber != null) 'TrxID ${payment.referenceNumber}',
              if (payment.paymentAmount > payment.amount) l10n.ofPaymentAmount(formatMoney(payment.paymentAmount)),
            ].join(' · '),
            amount: payment.amount,
            onTap: () => context.push('/payments/${payment.id}'),
          ),
        if (initialAmount <= 0 && payments.isEmpty)
          Padding(
            padding: const EdgeInsets.all(Insets.sm),
            child: Align(alignment: Alignment.centerLeft, child: Text(l10n.noPaymentYet, style: context.text.bodyMedium?.copyWith(color: context.palette.muted))),
          ),
      ]),
    );
  }
}

// ── Form ───────────────────────────────────────────────────────────────────

class PaymentFormScreen extends ConsumerStatefulWidget {
  const PaymentFormScreen({super.key, this.type = 'IN', this.partyId, this.editId, this.focusSaleId, this.partOfSale = false});
  final String type;
  final String? partyId;
  final String? editId;

  /// A sale (IN) or purchase (OUT) to start with selected, paying its due.
  final String? focusSaleId;

  /// The customer paid only part of [focusSaleId]: it starts selected with
  /// the amount left to type, instead of its whole due (NEXT_TASKS ১০).
  final bool partOfSale;

  @override
  ConsumerState<PaymentFormScreen> createState() => _PaymentFormScreenState();
}

class _PaymentFormScreenState extends ConsumerState<PaymentFormScreen> with UnsavedChangesGuard {
  late String _type = widget.type;
  Party? _party;

  /// The customer's site this pays for (plan step 5, ঠ৯).
  String? _siteId;
  final _amount = TextEditingController();
  final _receipt = TextEditingController();
  final _reference = TextEditingController();
  final _note = TextEditingController();
  String _method = 'cash';
  DateTime _date = DateTime.now();
  List<String> _photo = [];

  /// The party's open invoices (plus, when editing, the ones this payment
  /// settled), oldest first. `due` already counts this payment's share.
  List<Json> _dueInvoices = [];
  bool _dueLoaded = false;
  bool _loadingDue = false;

  /// Invoice id → amount applied to it.
  final _allocations = <String, Money>{};

  /// The amount is the sum of the picked invoices until the user types one.
  bool _amountFollowsInvoices = true;
  bool _loading = false;
  final _key = IdempotencyKey();

  /// The phone's id for this payment: booked once however often it is sent
  /// (API_CONTRACT §7.4), now or from the phone later (plan step 4খ).
  final _clientRef = ApiClient.newIdempotencyKey();

  bool get _isEdit => widget.editId != null;
  Money get _allocated => roundMoney(_allocations.values.fold<double>(0, (sum, value) => sum + value));

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _loadPayment();
    } else if (widget.partyId != null) {
      _loadParty(widget.partyId!);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => rememberPristine());
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _receipt.dispose();
    _reference.dispose();
    _note.dispose();
    super.dispose();
  }

  /// What the user typed or picked (prefilled values count as unchanged).
  @override
  Object? formFingerprint() => [
        _type,
        _party?.id,
        _amount.text,
        _method,
        _date.toIso8601String(),
        _receipt.text,
        _reference.text,
        _note.text,
        _photo,
        _allocations.entries.map((e) => '${e.key}:${e.value}').join(','),
      ];

  /// Whose list opens first: the people sold to for money in, the people
  /// bought from for money out.
  String get _firstParty {
    final store = ref.read(storeProvider);
    return _type == 'IN' ? store?.saleParty ?? 'customer' : store?.purchaseParty ?? 'supplier';
  }

  /// What settles the party this way round: what they owe the shop for money
  /// in, what the shop owes them for money out. Nothing or less when none.
  Money get _fullBalance => _party == null ? 0 : (_type == 'IN' ? _party!.balance : -_party!.balance);

  Future<void> _loadPayment() async {
    setState(() => _loading = true);
    try {
      final p = Payment.fromJson(await ref.read(apiClientProvider).getJson('/payments/${widget.editId}'));
      _type = p.type;
      _amount.text = moneyInputText(p.amount);
      _amountFollowsInvoices = false;
      _receipt.text = p.receiptNo ?? '';
      _reference.text = p.referenceNumber ?? '';
      _note.text = p.description ?? '';
      _method = normalizePaymentMethod(p.paymentMethod ?? 'cash');
      _date = p.paymentDate ?? DateTime.now();
      _photo = p.imageUrl == null ? [] : [p.imageUrl!];
      _party = Party(id: p.partyId, type: p.isIn ? 'customer' : 'supplier', name: p.partyName ?? 'Party', phone: p.partyPhone);
      await _loadDue();
      rememberPristine();
    } catch (error) {
      if (mounted) showError(context, error);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadParty(String id) async {
    try {
      final party = Party.fromJson(await ref.read(apiClientProvider).getJson('/parties/$id'));
      setState(() => _party = party);
      await _loadDue();
    } catch (error) {
      if (mounted) showError(context, error);
    }
    if (mounted) rememberPristine();
  }

  Future<void> _loadDue() async {
    final party = _party;
    if (party == null) return;
    setState(() {
      _loadingDue = true;
      _dueLoaded = false;
    });
    try {
      final invoices = await ref.read(apiClientProvider).getList('/parties/${party.id}/due-invoices', query: {
        'type': _type,
        if (_isEdit) 'paymentId': widget.editId,
      });
      if (!mounted) return;
      setState(() {
        _dueInvoices = invoices;
        _dueLoaded = true;
        _allocations.clear();
        // Editing: start from how the payment is split now.
        for (final invoice in invoices) {
          if (invoice.money('allocated') > 0) _allocations[invoice.str('id')] = invoice.money('allocated');
        }
        final focus = invoices.where((i) => i.str('id') == widget.focusSaleId).firstOrNull;
        if (!_isEdit && focus != null && _amount.text.isEmpty) {
          // Part of it: the bill is picked and whatever is typed lands on it.
          _allocations[focus.str('id')] = widget.partOfSale ? 0 : focus.money('due');
          if (!widget.partOfSale) _amount.text = moneyInputText(focus.money('due'));
        }
      });
    } catch (_) {
      // Paying without picking invoices still works; the list stays hidden.
    } finally {
      if (mounted) setState(() => _loadingDue = false);
    }
  }

  void _toggleInvoice(Json invoice, bool on) {
    final id = invoice.str('id');
    final due = invoice.money('due');
    setState(() {
      if (!on) {
        _allocations.remove(id);
      } else if (_amountFollowsInvoices) {
        _allocations[id] = due;
      } else {
        _allocations[id] = roundMoney((parseMoney(_amount.text) - _allocated).clamp(0, due));
      }
      if (_amountFollowsInvoices) _amount.text = _allocated == 0 ? '' : moneyInputText(_allocated);
    });
  }

  /// A typed amount is kept as typed and spread over the picked invoices.
  void _onAmountChanged([Money? _]) {
    setState(() {
      _amountFollowsInvoices = _amount.text.trim().isEmpty;
      _refit(parseMoney(_amount.text));
    });
  }

  /// Spreads a typed amount over the picked invoices, oldest first; whatever
  /// is left stays an advance.
  void _refit(Money amount) {
    var left = amount;
    for (final invoice in _dueInvoices) {
      final id = invoice.str('id');
      if (!_allocations.containsKey(id)) continue;
      final pay = roundMoney(left.clamp(0, invoice.money('due')));
      _allocations[id] = pay;
      left = roundMoney(left - pay);
    }
  }

  /// Picks invoices oldest first until the typed amount is used up.
  void _autoAllocate() {
    var left = parseMoney(_amount.text);
    setState(() {
      _allocations.clear();
      for (final invoice in _dueInvoices) {
        if (left <= 0) break;
        final pay = roundMoney(left.clamp(0, invoice.money('due')));
        _allocations[invoice.str('id')] = pay;
        left = roundMoney(left - pay);
      }
    });
  }

  void _payAllDue() {
    setState(() {
      _allocations
        ..clear()
        ..addEntries(_dueInvoices.map((i) => MapEntry(i.str('id'), i.money('due'))));
      _amountFollowsInvoices = true;
      _amount.text = moneyInputText(_allocated);
    });
  }

  /// Telling the customer is opt-in, every time: an SMS costs money.
  bool _sendSms = false;

  Future<void> _save() async {
    final amount = parseMoney(_amount.text);
    if (_party == null) {
      showInfo(context, context.l10n.chooseParty);
      return;
    }
    if (amount <= 0) {
      showInfo(context, context.l10n.enterAmount);
      return;
    }
    if (_allocated > amount) {
      showInfo(context, context.l10n.allocatedTooMuch);
      return;
    }
    final allocations = [
      for (final invoice in _dueInvoices)
        if ((_allocations[invoice.str('id')] ?? 0) > 0) {'id': invoice.str('id'), 'amount': jsonNumber(_allocations[invoice.str('id')]!)},
    ];
    final body = {
      'type': _type,
      'partyId': _party!.id,
      'amount': jsonNumber(amount),
      'paymentMethod': _method,
      'paymentDate': _date.toUtc().toIso8601String(),
      'receiptNo': _receipt.text.trim().isEmpty ? null : _receipt.text.trim(),
      'referenceNumber': _reference.text.trim().isEmpty ? null : _reference.text.trim(),
      'description': _note.text.trim().isEmpty ? null : _note.text.trim(),
      'imageUrl': _photo.isEmpty ? null : _photo.first,
      // On edit the list replaces the payment's split; it's only sent when it
      // loaded, so a failed load never clears the split by accident.
      // A site's payment pays that site's memos, oldest first (the server splits it).
      if (_dueLoaded && (_isEdit || allocations.isNotEmpty) && _siteId == null) 'allocations': allocations,
      if (!_isEdit) 'clientRef': _clientRef,
      if (!_isEdit && _siteId != null) 'siteId': _siteId,
    };
    final api = ref.read(apiClientProvider);
    String? paymentId;
    // Money taken from a customer has been taken, internet or not: without
    // it, it is kept on the phone and goes later (plan step 4খ).
    final canKeep = !_isEdit && _type == 'IN';
    var keep = false;
    final ok = await runTask(context, () async {
      if (_isEdit) {
        await api.patch('/payments/${widget.editId}', body: body..remove('type'));
        return;
      }
      if (canKeep && ref.read(onlineProvider).value == false) {
        keep = true;
        return;
      }
      try {
        final created = await api.create('/payments', body, idempotencyKey: _key.forBody(body)) as Map;
        paymentId = created['id']?.toString();
      } catch (error) {
        if (!canKeep || !keepOnPhone(error)) rethrow;
        keep = true;
      }
    });
    if (!ok || !mounted) return;
    markSaved();
    if (keep) {
      final storeId = ref.read(activeStoreIdProvider);
      if (storeId != null) {
        await ref.read(outboxProvider.notifier).add(
              OutboxEntry.payment(storeId: storeId, body: body, partyName: _party!.name, sendSms: _sendSms),
            );
      }
      if (!mounted) return;
      showSuccess(context, context.l10n.paymentKeptOnPhone);
      context.pop();
      return;
    }
    showSuccess(context, _type == 'IN' ? context.l10n.paymentReceived : context.l10n.paymentRecorded);
    ref.notifyChanged(['payments', 'parties', 'sales', 'purchases']);

    // Money is in the ledger; telling the customer is a separate step on top
    // of it, so nothing here can undo the payment. It happens only if they
    // asked for it before saving.
    final party = _party;
    if (_sendSms && paymentId != null && party != null) {
      await sendSmsNow(
        context,
        ref,
        SmsTarget.payment(paymentId: paymentId!, partyId: party.id, partyName: party.name),
      );
    }
    if (!mounted) return;
    context.pop();
  }

  @override
  Widget build(BuildContext context) => guardPop(child: _buildForm(context));

  Widget _buildForm(BuildContext context) {
    if (_loading) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    final amount = parseMoney(_amount.text);
    final allocated = _allocated;
    final totalDue = roundMoney(_dueInvoices.fold<double>(0, (sum, i) => sum + i.money('due')));
    final needsReference = paymentMethodNeedsReference(_method);
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? l10n.editPayment : (_type == 'IN' ? l10n.qaPaymentIn : l10n.qaPaymentOut))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
        children: [
          if (!_isEdit)
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'IN', label: Text(l10n.received), icon: const Icon(AppIcons.moneyIn)),
                ButtonSegment(value: 'OUT', label: Text(l10n.paidOut), icon: const Icon(AppIcons.moneyOut)),
              ],
              selected: {_type},
              onSelectionChanged: (s) {
                setState(() {
                  _type = s.first;
                  _party = null;
                  _dueInvoices = [];
                  _dueLoaded = false;
                  _allocations.clear();
                  _amountFollowsInvoices = true;
                });
              },
            ),
          const SizedBox(height: Insets.md),
          Card(
            child: ListTile(
              leading: AppAvatar(label: _party?.name ?? l10n.party, icon: _party == null ? AppIcons.personSearch : null, size: 40),
              title: Text(
                _party?.name ?? (_firstParty == 'customer' ? l10n.chooseCustomer : l10n.chooseSupplier),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: _party == null ? null : Text(_party!.balance == 0 ? l10n.noBalance : l10n.balanceAmount(formatMoney(_party!.balance))),
              trailing: _isEdit ? null : const Icon(AppIcons.chevronRight),
              onTap: _isEdit
                  ? null
                  : () async {
                      final store = ref.read(storeProvider);
                      final party = await pickParty(
                        context,
                        type: _firstParty,
                        either: !(store?.isGodown ?? false),
                      );
                      if (party != null) {
                        setState(() {
                          _party = party;
                          _siteId = null;
                          _allocations.clear();
                          if (_amountFollowsInvoices) _amount.clear();
                        });
                        await _loadDue();
                      }
                    },
            ),
          ),
          const SizedBox(height: Insets.md),
          MoneyField(
            controller: _amount,
            label: l10n.amount,
            autofocus: widget.partyId != null && (widget.focusSaleId == null || widget.partOfSale),
            onChanged: _onAmountChanged,
          ),
          if (_fullBalance > 0 && !_isEdit)
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                label: Text(l10n.fullBalance(formatMoney(_fullBalance))),
                onPressed: () {
                  _amount.text = moneyInputText(_fullBalance);
                  _onAmountChanged();
                },
              ),
            ),
          // The same customer's dues in the other shops, and "সব শাখার বাকি নিন" (plan step 5ঘ, ট৫).
          if (_type == 'IN' && _party != null && !_isEdit) CustomerDueAcrossCard(partyId: _party!.id),
          if (_type == 'IN' && _party != null && !_isEdit && sitesOn(ref.watch(storeProvider)))
            SitePicker(partyId: _party!.id, selected: _siteId, onChanged: (v) => setState(() => _siteId = v)),
          const SizedBox(height: Insets.md),
          ChoiceChips<String>(options: paymentMethods, selected: _method, label: paymentMethodLabel, icon: paymentMethodIcon, logo: paymentMethodLogo, onSelected: (v) => setState(() => _method = v)),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: needsReference
                ? Padding(
                    padding: const EdgeInsets.only(top: Insets.md),
                    child: AppTextField(
                      controller: _reference,
                      label: l10n.transactionIdFor(paymentMethodLabel(_method)),
                      hint: l10n.transactionIdHint,
                      prefixIcon: AppIcons.receipt,
                      textCapitalization: TextCapitalization.characters,
                      onChanged: (_) => setState(() {}),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: Insets.md),
          DateField(label: l10n.date, value: _date, onChanged: (d) => setState(() => _date = d ?? _date), lastDate: DateTime.now()),
          if (_loadingDue)
            const InlineSpinner(padding: EdgeInsets.only(top: Insets.xl))
          else if (_dueInvoices.isNotEmpty) ...[
            SectionLabel(
              _type == 'IN' ? l10n.payForSales : l10n.payForPurchases,
              padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm),
              trailing: TextButton(onPressed: amount > 0 ? _autoAllocate : null, child: Text(l10n.auto)),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                avatar: const Icon(AppIcons.checkCircle, size: 18),
                label: Text(l10n.payAllDue(formatMoney(totalDue))),
                onPressed: _payAllDue,
              ),
            ),
            const SizedBox(height: Insets.sm),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                for (var i = 0; i < _dueInvoices.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: context.palette.hairline),
                  _DueInvoiceTile(
                    invoice: _dueInvoices[i],
                    selected: _allocations.containsKey(_dueInvoices[i].str('id')),
                    applying: _allocations[_dueInvoices[i].str('id')] ?? 0,
                    onChanged: (on) => _toggleInvoice(_dueInvoices[i], on),
                  ),
                ],
              ]),
            ),
            if (_allocations.isNotEmpty || amount > 0)
              Padding(
                padding: const EdgeInsets.only(top: Insets.sm),
                child: _AllocationSummary(
                  allocated: allocated,
                  count: _allocations.values.where((v) => v > 0).length,
                  advance: roundMoney(amount - allocated),
                  overAllocated: allocated > amount,
                ),
              ),
          ],
          SectionLabel(l10n.detailsSection, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
          Row(children: [
            Expanded(child: AppTextField(controller: _receipt, label: l10n.receiptNo)),
            if (!needsReference) ...[
              const SizedBox(width: Insets.sm),
              Expanded(child: AppTextField(controller: _reference, label: l10n.referenceTrxId)),
            ],
          ]),
          const SizedBox(height: Insets.md),
          AppTextField(controller: _note, label: l10n.note, maxLines: 2),
          const SizedBox(height: Insets.md),
          PhotoPickerField(urls: _photo, purpose: 'payments', maxPhotos: 1, label: l10n.receiptPhoto, onChanged: (v) => setState(() => _photo = v)),
          // Only for money coming in from a customer this store would text,
          // and only on a new payment: an edit has already been told about.
          if (!_isEdit &&
              _type == 'IN' &&
              smsRecipient(_party?.phone).ok &&
              (ref.watch(smsSettingsProvider).value?.canSend('payment_received') ?? false))
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: IconTile(AppIcons.sms, size: 36, color: context.colors.primary),
              title: Text(l10n.smsTellCustomer, style: context.text.titleSmall),
              subtitle: Text(l10n.smsPaymentHelp, style: context.text.bodySmall),
              value: _sendSms,
              onChanged: (v) => setState(() => _sendSms = v),
            ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(onPressed: _save, child: Text(_isEdit ? l10n.save : (amount > 0 ? l10n.saveAmount(formatMoney(amount)) : l10n.savePayment))),
      ),
    );
  }
}

/// One open sale / purchase in the payment form: tap to pay against it.
class _DueInvoiceTile extends StatelessWidget {
  const _DueInvoiceTile({required this.invoice, required this.selected, required this.applying, required this.onChanged});
  final Json invoice;
  final bool selected;
  final Money applying;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final due = invoice.money('due');
    final description = invoice.str('description');
    return InkWell(
      onTap: () => onChanged(!selected),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        color: selected ? context.colors.primaryContainer.withValues(alpha: 0.35) : Colors.transparent,
        padding: const EdgeInsets.fromLTRB(Insets.xs, Insets.sm, Insets.md, Insets.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(value: selected, onChanged: (v) => onChanged(v ?? false)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: Insets.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${invoice.str('invoiceNumber')} · ${formatDate(invoice.date('date'))}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      l10n.invoiceTotalPaid(formatMoney(invoice.money('total')), formatMoney(invoice.money('receivedAmount'))),
                      style: context.text.bodySmall,
                    ),
                    if (description.isNotEmpty)
                      Text(description, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: Insets.sm),
            Padding(
              padding: const EdgeInsets.only(top: Insets.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(formatMoney(due), style: moneyStyle(context.text.titleSmall).copyWith(color: context.status.danger, fontWeight: FontWeight.w800)),
                  Text(l10n.due, style: context.text.labelSmall?.copyWith(color: context.palette.muted)),
                  if (selected)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: applying > 0
                          ? Text(l10n.applying(formatMoney(applying)), style: context.text.labelMedium?.copyWith(color: context.status.success, fontWeight: FontWeight.w700))
                          : SizedBox(
                              width: 110,
                              child: Text(l10n.raiseAmountToApply, textAlign: TextAlign.end, style: context.text.labelSmall?.copyWith(color: context.status.warning)),
                            ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "৳X on N invoices · ৳Y stays as advance" under the invoice list.
class _AllocationSummary extends StatelessWidget {
  const _AllocationSummary({required this.allocated, required this.count, required this.advance, required this.overAllocated});
  final Money allocated;
  final int count;
  final Money advance;
  final bool overAllocated;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tone = overAllocated ? context.colors.error : context.status.success;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.sm),
      color: tone.withValues(alpha: 0.08),
      border: false,
      child: Row(children: [
        Icon(overAllocated ? AppIcons.warning : AppIcons.checkCircle, size: 18, color: tone),
        const SizedBox(width: Insets.sm),
        Expanded(
          child: Text(
            overAllocated
                ? l10n.allocatedTooMuch
                : [
                    if (count > 0) l10n.allocationSummary(formatMoney(allocated), count),
                    if (advance > 0) l10n.advanceRemainder(formatMoney(advance)),
                  ].join(' · '),
            style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }
}
