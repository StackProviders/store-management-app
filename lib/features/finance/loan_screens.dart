import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/digit_input.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../l10n/l10n.dart';

const _frequencies = ['daily', 'weekly', 'monthly', 'yearly'];

String _loanTypeLabel(String type) => switch (type) {
      'installment' => currentL10n.loanInstallment,
      'cot' => currentL10n.loanCot,
      'bank' => currentL10n.loanBank,
      _ => humanize(type),
    };

String _frequencyLabel(String frequency) => switch (frequency) {
      'daily' => currentL10n.freqDaily,
      'weekly' => currentL10n.freqWeekly,
      'monthly' => currentL10n.freqMonthly,
      'yearly' => currentL10n.freqYearly,
      _ => humanize(frequency),
    };

DateTime _addByFrequency(DateTime date, int amount, String frequency) => switch (frequency) {
      'daily' => DateTime(date.year, date.month, date.day + amount),
      'weekly' => DateTime(date.year, date.month, date.day + 7 * amount),
      'yearly' => DateTime(date.year + amount, date.month, date.day),
      _ => DateTime(date.year, date.month + amount, date.day),
    };

/// Port of web lib/loan-utils.ts buildSchedule (preview only — the server builds the real one).
///
/// A whole-taka total still splits in whole taka (৳1000 over 3 is 334, 333,
/// 333); one with paisa splits to the paisa, and the parts always add up to
/// the total exactly.
List<({int sequence, Money amount, DateTime due})> buildLoanSchedule({
  required String type,
  required Money totalAmount,
  required int count,
  required String frequency,
  required DateTime start,
  String? interestType,
  double interestValue = 0,
  Money perInstallment = 0,
}) {
  if (count <= 0) return const [];
  if (type == 'cot' || type == 'bank') {
    final per = interestType == null || interestValue <= 0
        ? 0.0
        : interestType == 'percent'
            ? roundMoney(totalAmount * interestValue / 100)
            : roundMoney(interestValue);
    return [for (var i = 0; i < count; i++) (sequence: i + 1, amount: per, due: _addByFrequency(start, i, frequency))];
  }
  if (perInstallment > 0) {
    final per = roundMoney(perInstallment);
    return [for (var i = 0; i < count; i++) (sequence: i + 1, amount: per, due: _addByFrequency(start, i, frequency))];
  }
  final total = roundMoney(math.max(0, totalAmount));
  final scale = total == total.truncateToDouble() ? 1 : 100;
  final units = (total * scale).round();
  final base = units ~/ count;
  final remainder = units - base * count;
  return [
    for (var i = 0; i < count; i++)
      (sequence: i + 1, amount: (base + (i < remainder ? 1 : 0)) / scale, due: _addByFrequency(start, i, frequency)),
  ];
}

final _loansProvider = FutureProvider.autoDispose<List<Loan>>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['loans'] ?? 0));
  final page = await ref.read(apiClientProvider).getPage('/loans', Loan.fromJson);
  return page.items;
});

class LoansScreen extends ConsumerWidget {
  const LoansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loans = ref.watch(_loansProvider);
    final canCreate = ref.watch(storeProvider)?.can('expenses', 'create') ?? false;
    final add = canCreate
        ? AddAction(label: context.l10n.newLoan, icon: AppIcons.add, onPressed: () => context.push('/loans/new'))
        : null;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.loans), actions: add?.inHeader(context)),
      floatingActionButton: add?.floating(context),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(_loansProvider.future),
        child: AsyncValueView<List<Loan>>(
          value: loans,
          onRetry: () => ref.invalidate(_loansProvider),
          data: (list) {
            if (list.isEmpty) {
              return ListView(children: [
                const SizedBox(height: 100),
                EmptyState(icon: AppIcons.bank, title: context.l10n.noLoans, message: context.l10n.noLoansMessage),
              ]);
            }
            final active = list.where((l) => !l.isCompleted).toList();
            final remaining = roundMoney(active.fold<double>(0, (s, l) => s + (l.isInterestOnly ? (l.principalPaid ? 0 : l.totalAmount) : l.remainingAmount)));
            final overdue = active.fold<int>(0, (s, l) => s + l.installments.where((i) => i.isOverdue).length);
            return ListView(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
              children: [
                Row(children: [
                  Expanded(child: KpiCard(label: context.l10n.outstanding, tone: Tone.warning, value: Text(formatMoneyCompact(remaining)))),
                  const SizedBox(width: Insets.sm),
                  Expanded(child: KpiCard(label: context.l10n.activeLoans, value: Text('${active.length}'))),
                  const SizedBox(width: Insets.sm),
                  Expanded(child: KpiCard(label: context.l10n.statusOverdue, tone: overdue > 0 ? Tone.danger : Tone.success, value: Text('$overdue'))),
                ]),
                const SizedBox(height: Insets.md),
                for (final loan in list) _LoanCard(loan: loan),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LoanCard extends StatelessWidget {
  const _LoanCard({required this.loan});
  final Loan loan;

  @override
  Widget build(BuildContext context) {
    final next = loan.nextDue;
    final progress = loan.installments.isEmpty ? 0.0 : loan.paidCount / loan.installments.length;
    return Card(
      margin: const EdgeInsets.only(bottom: Insets.sm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/loans/${loan.id}'),
        child: Padding(
          padding: const EdgeInsets.all(Insets.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(loan.title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
              StatusChip(loan.isCompleted ? 'completed' : 'active'),
            ]),
            Text('${_loanTypeLabel(loan.type)} · ${_frequencyLabel(loan.frequency)} · ${formatMoney(loan.totalAmount)}', style: context.text.bodySmall),
            const SizedBox(height: Insets.md),
            LinearProgressIndicator(value: progress, minHeight: 6, borderRadius: BorderRadius.circular(3)),
            const SizedBox(height: Insets.sm),
            Row(children: [
              Expanded(child: Text(context.l10n.paidOfTotal(loan.paidCount, loan.installments.length), style: context.text.bodySmall)),
              if (next != null)
                Text(
                  next.isOverdue ? context.l10n.overdueDue(formatMoney(next.amount), formatDateShort(next.dueDate)) : context.l10n.nextDue(formatMoney(next.amount), formatDateShort(next.dueDate)),
                  style: context.text.bodySmall?.copyWith(color: next.isOverdue ? context.status.danger : null, fontWeight: FontWeight.w600),
                ),
            ]),
          ]),
        ),
      ),
    );
  }
}

final _loanProvider = FutureProvider.autoDispose.family<Loan, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => c['loans'] ?? 0));
  return Loan.fromJson(await ref.read(apiClientProvider).getJson('/loans/$id'));
});

class LoanDetailScreen extends ConsumerWidget {
  const LoanDetailScreen({super.key, required this.id});
  final String id;

  Future<void> _markPaid(BuildContext context, WidgetRef ref, Installment installment) async {
    final method = await pickOption<String>(context, title: context.l10n.paidWith, options: paymentMethods, label: paymentMethodLabel, icon: paymentMethodIcon);
    if (method == null || !context.mounted) return;
    final ok = await runTask(
      context,
      () => ref.read(apiClientProvider).post('/loans/$id/installments/${installment.id}/pay', body: {'paymentMethod': method}),
      success: context.l10n.installmentPaid,
    );
    if (ok) ref.notifyChanged(['loans', 'expenses']);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loan = ref.watch(_loanProvider(id));
    final canUpdate = ref.watch(storeProvider)?.can('expenses', 'update') ?? false;
    final canDelete = ref.watch(storeProvider)?.can('expenses', 'delete') ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(loan.value?.title ?? 'Loan'),
        actions: [
          if (loan.hasValue && canDelete)
            IconButton(
              icon: const Icon(AppIcons.delete),
              onPressed: () async {
                final ok = await confirmAction(context, title: context.l10n.deleteLoanTitle, message: context.l10n.deleteLoanBody, confirmLabel: context.l10n.delete, destructive: true);
                if (!ok || !context.mounted) return;
                if (await runTask(context, () => ref.read(apiClientProvider).delete('/loans/$id'), success: context.l10n.loanDeleted)) {
                  ref.notifyChanged(['loans', 'expenses']);
                  if (context.mounted) context.pop();
                }
              },
            ),
        ],
      ),
      body: AsyncValueView<Loan>(
        value: loan,
        onRetry: () => ref.invalidate(_loanProvider(id)),
        data: (l) => ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
          children: [
            Row(children: [
              Expanded(child: KpiCard(label: l.isInterestOnly ? context.l10n.principal : context.l10n.total, value: Text(formatMoneyCompact(l.totalAmount)))),
              const SizedBox(width: Insets.sm),
              Expanded(child: KpiCard(label: l.isInterestOnly ? context.l10n.interestPaid : context.l10n.statusPaid, tone: Tone.success, value: Text(formatMoneyCompact(l.paidAmount)))),
              const SizedBox(width: Insets.sm),
              Expanded(
                child: KpiCard(
                  label: context.l10n.remaining,
                  tone: Tone.warning,
                  value: Text(formatMoneyCompact(l.isInterestOnly ? (l.principalPaid ? 0 : l.totalAmount) : l.remainingAmount)),
                ),
              ),
            ]),
            if (l.isInterestOnly) ...[
              const SizedBox(height: Insets.md),
              Card(
                child: ListTile(
                  leading: Icon(l.principalPaid ? AppIcons.checkCircleFilled : AppIcons.bank, color: l.principalPaid ? context.status.success : null),
                  title: Text(l.principalPaid ? context.l10n.principalRepaid : context.l10n.principalOutstanding),
                  subtitle: Text(l.principalPaid ? context.l10n.repaidOn(formatDate(l.principalPaidDate)) : context.l10n.repayingClosesLoan),
                  trailing: canUpdate
                      ? TextButton(
                          onPressed: () async {
                            final path = l.principalPaid ? '/loans/$id/principal/reopen' : '/loans/$id/principal/repay';
                            final ok = await confirmAction(
                              context,
                              title: l.principalPaid ? context.l10n.undoPrincipalTitle : context.l10n.repayPrincipalTitle(formatMoney(l.totalAmount)),
                              message: l.principalPaid ? null : context.l10n.repayPrincipalBody,
                            );
                            if (!ok || !context.mounted) return;
                            if (await runTask(context, () => ref.read(apiClientProvider).post(path))) {
                              ref.notifyChanged(['loans', 'expenses']);
                            }
                          },
                          child: Text(l.principalPaid ? context.l10n.undo : context.l10n.repay),
                        )
                      : null,
                ),
              ),
            ],
            SectionLabel(context.l10n.schedule, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
            Card(
              child: Column(children: [
                for (final installment in l.installments)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: (installment.isPaid
                              ? context.status.success
                              : installment.isOverdue
                                  ? context.status.danger
                                  : context.colors.outline)
                          .withValues(alpha: 0.12),
                      child: Text(formatNumber(installment.sequence), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    title: MoneyText(installment.amount, style: context.text.bodyLarge),
                    subtitle: Text(installment.isPaid ? context.l10n.paidOn(formatDate(installment.paidDate)) : context.l10n.dueOn(formatDate(installment.dueDate))),
                    trailing: !canUpdate
                        ? StatusChip(installment.isPaid ? 'paid' : (installment.isOverdue ? 'overdue' : 'pending'), dense: true)
                        : installment.isPaid
                            ? TextButton(
                                onPressed: () async {
                                  if (await runTask(context, () => ref.read(apiClientProvider).post('/loans/$id/installments/${installment.id}/unpay'))) {
                                    ref.notifyChanged(['loans', 'expenses']);
                                  }
                                },
                                child: Text(context.l10n.undo),
                              )
                            : FilledButton.tonal(onPressed: () => _markPaid(context, ref, installment), child: Text(context.l10n.pay)),
                  ),
              ]),
            ),
            if (l.installments.isNotEmpty) ...[
              SectionLabel(context.l10n.calendar, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
              InstallmentCalendar(installments: l.installments),
            ],
            if (l.notes != null) ...[const SizedBox(height: Insets.md), SectionCard(title: context.l10n.notes, child: Text(l.notes!))],
            if (l.attachments.isNotEmpty) ...[
              SectionLabel(context.l10n.documents, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
              SizedBox(
                height: 120,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final url in l.attachments)
                    Padding(
                      padding: const EdgeInsets.only(right: Insets.sm),
                      child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(url, width: 120, height: 120, fit: BoxFit.cover)),
                    ),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Month grid with each installment's due date marked: paid, overdue or upcoming.
/// Opens on the month of the next unpaid installment.
class InstallmentCalendar extends StatefulWidget {
  const InstallmentCalendar({super.key, required this.installments});
  final List<Installment> installments;

  @override
  State<InstallmentCalendar> createState() => _InstallmentCalendarState();
}

class _InstallmentCalendarState extends State<InstallmentCalendar> {
  late DateTime _month = _initialMonth();
  DateTime? _selected;

  DateTime _initialMonth() {
    final next = widget.installments.where((i) => !i.isPaid && i.dueDate != null).firstOrNull ?? widget.installments.firstOrNull;
    final date = next?.dueDate ?? DateTime.now();
    return DateTime(date.year, date.month);
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  List<Installment> _on(DateTime day) => widget.installments.where((i) => i.dueDate != null && _sameDay(i.dueDate!, day)).toList();

  Color _color(BuildContext context, Installment i) =>
      i.isPaid ? context.status.success : (i.isOverdue ? context.status.danger : context.colors.primary);

  @override
  Widget build(BuildContext context) {
    final firstWeekday = DateTime(_month.year, _month.month).weekday % 7; // Sunday first
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final today = DateTime.now();
    final selected = _selected == null ? const <Installment>[] : _on(_selected!);
    // Narrow weekday names (Sunday first) in the app language.
    final weekdays = MaterialLocalizations.of(context).narrowWeekdays;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Insets.md),
        child: Column(children: [
          Row(children: [
            IconButton(
              tooltip: context.l10n.previousMonth,
              icon: const Icon(AppIcons.chevronLeft),
              onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
            ),
            Expanded(
              child: Text(
                DateFormat('MMMM yyyy', Localizations.localeOf(context).languageCode == 'bn' ? 'bn' : null).format(_month),
                textAlign: TextAlign.center,
                style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: context.l10n.nextMonth,
              icon: const Icon(AppIcons.chevronRight),
              onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
            ),
          ]),
          Row(children: [
            for (final d in weekdays)
              Expanded(child: Center(child: Text(d, style: context.text.labelSmall?.copyWith(color: context.colors.onSurfaceVariant)))),
          ]),
          const SizedBox(height: Insets.xs),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.1,
            children: [
              for (var i = 0; i < firstWeekday; i++) const SizedBox.shrink(),
              for (var day = 1; day <= days; day++)
                Builder(builder: (context) {
                  final date = DateTime(_month.year, _month.month, day);
                  final due = _on(date);
                  final isSelected = _selected != null && _sameDay(_selected!, date);
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: due.isEmpty ? null : () => setState(() => _selected = date),
                    child: Container(
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: due.isEmpty ? null : _color(context, due.first).withValues(alpha: isSelected ? 0.28 : 0.12),
                        border: _sameDay(date, today) ? Border.all(color: context.colors.outline) : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$day',
                        style: context.text.bodySmall?.copyWith(
                          fontWeight: due.isEmpty ? null : FontWeight.w700,
                          color: due.isEmpty ? null : _color(context, due.first),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
          if (selected.isNotEmpty) ...[
            const Divider(),
            for (final installment in selected)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Text('#${formatNumber(installment.sequence)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                title: MoneyText(installment.amount, style: context.text.bodyLarge),
                trailing: StatusChip(installment.isPaid ? 'paid' : (installment.isOverdue ? 'overdue' : 'pending'), dense: true),
              ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: Insets.sm),
              child: Wrap(spacing: Insets.lg, children: [
                for (final (label, color) in [
                  (context.l10n.statusPaid, context.status.success),
                  (context.l10n.statusOverdue, context.status.danger),
                  (context.l10n.upcoming, context.colors.primary),
                ])
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 6),
                    Text(label, style: context.text.bodySmall),
                  ]),
              ]),
            ),
        ]),
      ),
    );
  }
}

class LoanFormScreen extends ConsumerStatefulWidget {
  const LoanFormScreen({super.key});

  @override
  ConsumerState<LoanFormScreen> createState() => _LoanFormScreenState();
}

class _LoanFormScreenState extends ConsumerState<LoanFormScreen> with UnsavedChangesGuard {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _count = TextEditingController(text: '12');
  final _per = TextEditingController();
  final _interest = TextEditingController();
  final _notes = TextEditingController();
  String _type = 'installment';
  String _frequency = 'monthly';
  String _interestType = 'percent';
  DateTime _start = DateTime.now();
  List<String> _attachments = [];
  final _key = IdempotencyKey();

  bool get _interestOnly => _type == 'cot' || _type == 'bank';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => rememberPristine());
  }

  @override
  Object? formFingerprint() => _body();

  Map<String, dynamic> _body() => {
        'title': _title.text.trim(),
        'type': _type,
        'totalAmount': jsonNumber(parseMoney(_amount.text)),
        'frequency': _frequency,
        'installmentCount': parseWholeNumber(_count.text) ?? 0,
        'startDate': _start.toUtc().toIso8601String(),
        if (!_interestOnly && parseMoney(_per.text) > 0) 'perInstallment': jsonNumber(parseMoney(_per.text)),
        if (_interestOnly) ...{'interestType': _interestType, 'interestValue': parseDecimal(_interest.text) ?? 0},
        if (_attachments.isNotEmpty) 'attachments': _attachments,
        if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
      };

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || parseMoney(_amount.text) <= 0 || (parseWholeNumber(_count.text) ?? 0) <= 0) {
      showInfo(context, context.l10n.loanFormMissing);
      return;
    }
    final body = _body();
    final ok = await runTask(context, () => ref.read(apiClientProvider).create('/loans', body, idempotencyKey: _key.forBody(body)), success: context.l10n.loanAdded);
    if (!ok || !mounted) return;
    markSaved();
    ref.notifyChanged(['loans']);
    context.pop();
  }

  @override
  Widget build(BuildContext context) => guardPop(child: _buildForm(context));

  Widget _buildForm(BuildContext context) {
    final schedule = buildLoanSchedule(
      type: _type,
      totalAmount: parseMoney(_amount.text),
      count: (parseWholeNumber(_count.text) ?? 0).clamp(0, 1000),
      frequency: _frequency,
      start: _start,
      interestType: _interestType,
      interestValue: parseDecimal(_interest.text) ?? 0,
      perInstallment: parseMoney(_per.text),
    );
    final scheduleTotal = roundMoney(schedule.fold<double>(0, (s, e) => s + e.amount));
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.newLoan)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
        children: [
          AppTextField(controller: _title, label: context.l10n.title, hint: context.l10n.loanTitleHint, autofocus: true),
          SectionLabel(context.l10n.type, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm)),
          ChoiceChips<String>(options: const ['installment', 'cot', 'bank'], selected: _type, label: _loanTypeLabel, onSelected: (v) => setState(() => _type = v)),
          Padding(
            padding: const EdgeInsets.only(top: Insets.xs),
            child: Text(
              _interestOnly ? context.l10n.interestOnlyHelp : context.l10n.scheduledHelp,
              style: context.text.bodySmall,
            ),
          ),
          const SizedBox(height: Insets.lg),
          MoneyField(controller: _amount, label: _interestOnly ? context.l10n.principal : context.l10n.loanAmount, onChanged: (_) => setState(() {})),
          const SizedBox(height: Insets.md),
          Row(children: [
            Expanded(child: IntField(controller: _count, label: context.l10n.numberOfPayments, onChanged: (_) => setState(() {}))),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: AppDropdownField<String>(
                label: context.l10n.every,
                value: _frequency,
                items: [for (final f in _frequencies) DropdownMenuItem(value: f, child: Text(_frequencyLabel(f)))],
                onChanged: (v) => setState(() => _frequency = v ?? _frequency),
              ),
            ),
          ]),
          const SizedBox(height: Insets.md),
          if (_interestOnly)
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _interest,
                  // A rate may be 2.5%, and a flat amount ৳2.50: the ledger
                  // keeps money to the paisa.
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    _interestType == 'percent' ? DigitsInputFormatter.decimalNumber : DigitsInputFormatter.money,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: context.l10n.interestPerPeriod, suffixText: _interestType == 'percent' ? '%' : '৳'),
                ),
              ),
              const SizedBox(width: Insets.sm),
              SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'percent', label: Text('%')), ButtonSegment(value: 'amount', label: Text('৳'))],
                selected: {_interestType},
                onSelectionChanged: (s) => setState(() {
                  _interestType = s.first;
                  // Switching from % to ৳ leaves whatever was typed in the box,
                  // and the formatter only guards new keystrokes — so a rate of
                  // 2.125 has to lose the places money cannot have.
                  if (_interestType != 'percent' && _interest.text.contains('.')) {
                    _interest.text = moneyInputText(parseMoney(_interest.text));
                  }
                }),
              ),
            ])
          else
            MoneyField(controller: _per, label: context.l10n.fixedPaymentOptional, helperText: context.l10n.splitEquallyHelp, onChanged: (_) => setState(() {})),
          const SizedBox(height: Insets.md),
          DateField(label: context.l10n.firstPaymentDate, value: _start, onChanged: (d) => setState(() => _start = d ?? _start)),
          const SizedBox(height: Insets.md),
          AppTextField(controller: _notes, label: context.l10n.notes, maxLines: 2),
          const SizedBox(height: Insets.md),
          PhotoPickerField(urls: _attachments, purpose: 'loans', maxPhotos: 6, label: context.l10n.documents, onChanged: (v) => setState(() => _attachments = v)),
          if (schedule.isNotEmpty) ...[
            SectionLabel(context.l10n.schedulePreview(formatMoney(scheduleTotal)), padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
            Card(
              child: Column(children: [
                for (final entry in schedule.take(6))
                  ListTile(dense: true, leading: Text('#${formatNumber(entry.sequence)}'), title: Text(formatDate(entry.due)), trailing: MoneyText(entry.amount, style: context.text.bodyMedium)),
                if (schedule.length > 6) ListTile(dense: true, title: Text(context.l10n.andMore(schedule.length - 6), style: context.text.bodySmall)),
              ]),
            ),
          ],
        ],
      ),
      bottomNavigationBar: BottomActionBar(child: FilledButton(onPressed: _save, child: Text(context.l10n.addLoan))),
    );
  }
}
