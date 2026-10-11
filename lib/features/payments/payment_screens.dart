import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/pdf/documents_pdf.dart';
import '../../core/providers.dart';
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
import '../../l10n/l10n.dart';

// ── List ───────────────────────────────────────────────────────────────────

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key, this.initialType = 'IN'});
  final String initialType;

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  late String _type = widget.initialType;
  DateRangeValue _range = DateRangeValue.all();
  String? _method;

  @override
  Widget build(BuildContext context) {
    final api = ref.read(apiClientProvider);
    final canCreate = ref.watch(storeProvider)?.can('payment', 'create') ?? false;
    final reload = Object.hash(_type, _range.key, _method, ref.changes(['payments']));
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.payments)),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              heroTag: 'new-payment',
              onPressed: () => context.push('/payments/new?type=$_type'),
              icon: Icon(_type == 'IN' ? Icons.south_west_rounded : Icons.north_east_rounded),
              label: Text(_type == 'IN' ? l10n.qaPaymentIn : l10n.qaPaymentOut),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'IN', label: Text(l10n.received), icon: const Icon(Icons.south_west_rounded)),
                ButtonSegment(value: 'OUT', label: Text(l10n.paidOut), icon: const Icon(Icons.north_east_rounded)),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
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
            child: PagedListView<Payment>(
              reloadKey: reload,
              header: _PaymentSummary(type: _type, query: _range.toQuery(), reloadKey: reload),
              fetch: (offset, limit) => api.getPage('/payments', Payment.fromJson, query: {
                'type': _type,
                'paymentMethod': _method,
                ..._range.toQuery(),
                'offset': offset,
                'limit': limit,
              }),
              empty: EmptyState(icon: Icons.payments_outlined, title: l10n.noPaymentsYet),
              itemBuilder: (context, p, _) => ListTile(
                leading: CircleAvatar(
                  backgroundColor: (p.isIn ? context.status.success : context.status.danger).withValues(alpha: 0.12),
                  child: Icon(p.isIn ? Icons.south_west_rounded : Icons.north_east_rounded, color: p.isIn ? context.status.success : context.status.danger),
                ),
                title: Text(p.partyName ?? l10n.party, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${paymentMethodLabel(p.paymentMethod)} · ${formatDate(p.paymentDate)}${p.receiptNo == null ? '' : ' · #${p.receiptNo}'}'),
                trailing: MoneyText(p.amount, style: context.text.bodyLarge),
                onTap: () => context.push('/payments/${p.id}'),
              ),
            ),
          ),
        ],
      ),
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
      data: (d) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.sm),
        child: KpiCard(
          label: type == 'IN' ? context.l10n.totalReceived : context.l10n.totalPaid,
          tone: type == 'IN' ? Tone.success : Tone.danger,
          value: Text(formatMoney(d.integer('totalAmount'))),
          caption: context.l10n.paymentsCount(d.integer('count')),
        ),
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
        title: Text(l10n.payment),
        actions: [
          if (payment.hasValue)
            IconButton(
              tooltip: l10n.shareReceipt,
              icon: const Icon(Icons.share_outlined),
              onPressed: () async {
                final p = payment.value!;
                final bytes = await runWithProgress(
                  context,
                  () => buildPaymentReceiptPdf(p, storeName: store?.name ?? 'Store', storeLogo: store?.logo),
                );
                if (bytes != null) await sharePdfBytes(bytes, 'receipt-${pdfFileSlug(p.receiptNo ?? p.partyName ?? p.id)}.pdf');
              },
            ),
          if (payment.hasValue && (store?.can('payment', 'update') ?? false))
            IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => context.push('/payments/$id/edit')),
          if (payment.hasValue && (store?.can('payment', 'delete') ?? false))
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                final ok = await confirmAction(context, title: l10n.deletePaymentTitle, message: l10n.deletePaymentBody, confirmLabel: l10n.delete, destructive: true);
                if (!ok || !context.mounted) return;
                if (await runTask(context, () => ref.read(apiClientProvider).delete('/payments/$id'), success: l10n.paymentDeleted)) {
                  ref.notifyChanged(['payments', 'parties', 'sales', 'purchases']);
                  if (context.mounted) context.pop();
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
                Icon(p.isIn ? Icons.south_west_rounded : Icons.north_east_rounded, size: 36, color: p.isIn ? context.status.success : context.status.danger),
                const SizedBox(height: Insets.sm),
                MoneyText(p.amount, style: context.text.headlineMedium, weight: FontWeight.w800),
                Text(p.isIn ? l10n.receivedFrom(p.partyName ?? l10n.party) : l10n.paidTo(p.partyName ?? l10n.party)),
              ]),
            ),
            const SizedBox(height: Insets.md),
            SectionCard(
              child: Column(children: [
                KeyValueRow(l10n.date, formatDate(p.paymentDate)),
                KeyValueRow(l10n.method, paymentMethodLabel(p.paymentMethod)),
                if (p.receiptNo != null) KeyValueRow(l10n.receiptNo, p.receiptNo),
                if (p.referenceNumber != null) KeyValueRow(l10n.reference, p.referenceNumber),
                if (p.description != null) KeyValueRow(l10n.note, p.description),
              ]),
            ),
            if (p.imageUrl != null) ...[
              const SizedBox(height: Insets.md),
              ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(p.imageUrl!, height: 220, fit: BoxFit.cover)),
            ],
            const SizedBox(height: Insets.md),
            OutlinedButton.icon(onPressed: () => context.push('/parties/${p.partyId}'), icon: const Icon(Icons.person_outline_rounded), label: Text(l10n.openParty)),
          ],
        ),
      ),
    );
  }
}

// ── Form ───────────────────────────────────────────────────────────────────

class PaymentFormScreen extends ConsumerStatefulWidget {
  const PaymentFormScreen({super.key, this.type = 'IN', this.partyId, this.editId, this.focusSaleId});
  final String type;
  final String? partyId;
  final String? editId;
  final String? focusSaleId;

  @override
  ConsumerState<PaymentFormScreen> createState() => _PaymentFormScreenState();
}

class _PaymentFormScreenState extends ConsumerState<PaymentFormScreen> with UnsavedChangesGuard {
  late String _type = widget.type;
  Party? _party;
  final _amount = TextEditingController();
  final _receipt = TextEditingController();
  final _reference = TextEditingController();
  final _note = TextEditingController();
  String _method = 'cash';
  DateTime _date = DateTime.now();
  List<String> _photo = [];
  List<Json> _dueInvoices = [];
  final _allocations = <String, int>{};
  bool _loading = false;
  final _key = IdempotencyKey();

  bool get _isEdit => widget.editId != null;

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
      ];

  Future<void> _loadPayment() async {
    setState(() => _loading = true);
    try {
      final p = Payment.fromJson(await ref.read(apiClientProvider).getJson('/payments/${widget.editId}'));
      _type = p.type;
      _amount.text = '${p.amount}';
      _receipt.text = p.receiptNo ?? '';
      _reference.text = p.referenceNumber ?? '';
      _note.text = p.description ?? '';
      _method = p.paymentMethod ?? 'cash';
      _date = p.paymentDate ?? DateTime.now();
      _photo = p.imageUrl == null ? [] : [p.imageUrl!];
      _party = Party(id: p.partyId, type: p.isIn ? 'customer' : 'supplier', name: p.partyName ?? 'Party', phone: p.partyPhone);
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
    if (party == null || _isEdit) return;
    try {
      final invoices = await ref.read(apiClientProvider).getList('/parties/${party.id}/due-invoices', query: {'type': _type});
      setState(() {
        _dueInvoices = invoices;
        _allocations.clear();
      });
      if (widget.focusSaleId != null) {
        final focus = invoices.where((i) => i.str('id') == widget.focusSaleId).firstOrNull;
        if (focus != null && _amount.text.isEmpty) {
          _amount.text = '${focus.integer('due')}';
          _autoAllocate();
        }
      }
    } catch (_) {}
  }

  /// Oldest invoices first, like the web.
  void _autoAllocate() {
    var remaining = parseMoney(_amount.text);
    _allocations.clear();
    for (final invoice in _dueInvoices) {
      if (remaining <= 0) break;
      final pay = remaining < invoice.integer('due') ? remaining : invoice.integer('due');
      _allocations[invoice.str('id')] = pay;
      remaining -= pay;
    }
    setState(() {});
  }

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
    final body = {
      'type': _type,
      'partyId': _party!.id,
      'amount': amount,
      'paymentMethod': _method,
      'paymentDate': _date.toUtc().toIso8601String(),
      'receiptNo': _receipt.text.trim().isEmpty ? null : _receipt.text.trim(),
      'referenceNumber': _reference.text.trim().isEmpty ? null : _reference.text.trim(),
      'description': _note.text.trim().isEmpty ? null : _note.text.trim(),
      'imageUrl': _photo.isEmpty ? null : _photo.first,
      if (_allocations.isNotEmpty) 'allocations': [for (final e in _allocations.entries) if (e.value > 0) {'id': e.key, 'amount': e.value}],
    };
    final api = ref.read(apiClientProvider);
    final ok = await runTask(context, () async {
      if (_isEdit) {
        await api.patch('/payments/${widget.editId}', body: body..remove('type')..remove('allocations'));
      } else {
        await api.create('/payments', body, idempotencyKey: _key.forBody(body));
      }
    }, success: _type == 'IN' ? context.l10n.paymentReceived : context.l10n.paymentRecorded);
    if (!ok || !mounted) return;
    markSaved();
    ref.notifyChanged(['payments', 'parties', 'sales', 'purchases']);
    context.pop();
  }

  @override
  Widget build(BuildContext context) => guardPop(child: _buildForm(context));

  Widget _buildForm(BuildContext context) {
    if (_loading) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    final amount = parseMoney(_amount.text);
    final allocated = _allocations.values.fold(0, (s, v) => s + v);
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? l10n.editPayment : (_type == 'IN' ? l10n.qaPaymentIn : l10n.qaPaymentOut))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
        children: [
          if (!_isEdit)
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'IN', label: Text(l10n.received), icon: const Icon(Icons.south_west_rounded)),
                ButtonSegment(value: 'OUT', label: Text(l10n.paidOut), icon: const Icon(Icons.north_east_rounded)),
              ],
              selected: {_type},
              onSelectionChanged: (s) {
                setState(() {
                  _type = s.first;
                  _party = null;
                  _dueInvoices = [];
                  _allocations.clear();
                });
              },
            ),
          const SizedBox(height: Insets.md),
          Card(
            child: ListTile(
              leading: AppAvatar(label: _party?.name ?? l10n.party, icon: _party == null ? Icons.person_search_outlined : null, size: 40),
              title: Text(_party?.name ?? (_type == 'IN' ? l10n.chooseCustomer : l10n.chooseSupplier), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: _party == null ? null : Text(_party!.balance == 0 ? l10n.noBalance : l10n.balanceAmount(formatMoney(_party!.balance))),
              trailing: _isEdit ? null : const Icon(Icons.chevron_right_rounded),
              onTap: _isEdit
                  ? null
                  : () async {
                      final party = await pickParty(context, type: _type == 'IN' ? 'customer' : 'supplier');
                      if (party != null) {
                        setState(() => _party = party);
                        await _loadDue();
                      }
                    },
            ),
          ),
          const SizedBox(height: Insets.md),
          MoneyField(
            controller: _amount,
            label: l10n.amount,
            autofocus: widget.partyId != null,
            onChanged: (_) {
              if (_allocations.isNotEmpty) _autoAllocate();
              setState(() {});
            },
          ),
          if (_party != null && _party!.balance > 0 && !_isEdit)
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                label: Text(l10n.fullBalance(formatMoney(_party!.balance))),
                onPressed: () => setState(() => _amount.text = '${_party!.balance}'),
              ),
            ),
          const SizedBox(height: Insets.md),
          ChoiceChips<String>(options: paymentMethods, selected: _method, label: paymentMethodLabel, icon: paymentMethodIcon, onSelected: (v) => setState(() => _method = v)),
          const SizedBox(height: Insets.md),
          DateField(label: l10n.date, value: _date, onChanged: (d) => setState(() => _date = d ?? _date), lastDate: DateTime.now()),
          if (_dueInvoices.isNotEmpty) ...[
            SectionLabel(
              l10n.applyToInvoices,
              padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm),
              trailing: TextButton(onPressed: amount > 0 ? _autoAllocate : null, child: Text(l10n.auto)),
            ),
            Card(
              child: Column(children: [
                for (final invoice in _dueInvoices)
                  CheckboxListTile(
                    value: (_allocations[invoice.str('id')] ?? 0) > 0,
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        final left = (amount - allocated).clamp(0, invoice.integer('due'));
                        _allocations[invoice.str('id')] = left;
                      } else {
                        _allocations.remove(invoice.str('id'));
                      }
                    }),
                    title: Text(l10n.invoiceDue(invoice.str('invoiceNumber'), formatMoney(invoice.integer('due')))),
                    subtitle: Text('${formatDate(invoice.date('date'))}${(_allocations[invoice.str('id')] ?? 0) > 0 ? ' · ${l10n.applying(formatMoney(_allocations[invoice.str('id')]!))}' : ''}'),
                  ),
              ]),
            ),
            if (allocated > amount) Text(l10n.allocatedTooMuch, style: TextStyle(color: context.colors.error)),
          ],
          SectionLabel(l10n.detailsSection, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
          Row(children: [
            Expanded(child: AppTextField(controller: _receipt, label: l10n.receiptNo)),
            const SizedBox(width: Insets.sm),
            Expanded(child: AppTextField(controller: _reference, label: l10n.referenceTrxId)),
          ]),
          const SizedBox(height: Insets.md),
          AppTextField(controller: _note, label: l10n.note, maxLines: 2),
          const SizedBox(height: Insets.md),
          PhotoPickerField(urls: _photo, purpose: 'payments', maxPhotos: 1, label: l10n.receiptPhoto, onChanged: (v) => setState(() => _photo = v)),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(onPressed: _save, child: Text(_isEdit ? l10n.save : (amount > 0 ? l10n.saveAmount(formatMoney(amount)) : l10n.savePayment))),
      ),
    );
  }
}
