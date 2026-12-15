import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/installment_terms.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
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
import 'installment_settings_screen.dart';
import 'sale_detail_screen.dart' show saleDetailProvider;

// Sales on installments (plan step 5, ঠ১০–ঠ১২; NEXT_TASKS ১৮).

String installmentFrequencyLabel(AppLocalizations l10n, String frequency) => switch (installmentDays(frequency)) {
      1 => l10n.freqDaily,
      7 => l10n.freqWeekly,
      final days? => l10n.everyNDays(formatNumber(days)),
      null => l10n.freqMonthly,
    };

/// "6 months", "1 year".
String installmentMonthsLabel(AppLocalizations l10n, int months) => switch ((months ~/ 12, months % 12)) {
      (1, 0) => l10n.oneYear,
      (final years, 0) => l10n.yearsCount(formatNumber(years)),
      (0, 1) => l10n.oneMonth,
      _ => l10n.monthsCount(formatNumber(months)),
    };

// ── Agreeing on the terms ─────────────────────────────────────────────────

/// Over how long and how often (NEXT_TASKS ২৬), what that comes to for what
/// is [due], and the first day and the extra. The number of installments
/// follows, unless "Other" is picked and it is typed.
class InstallmentFields extends StatefulWidget {
  const InstallmentFields({super.key, required this.settings, required this.terms, required this.due, required this.onChanged});
  final InstallmentSettings settings;
  final InstallmentTerms terms;
  final Money due;
  final ValueChanged<InstallmentTerms> onChanged;

  @override
  State<InstallmentFields> createState() => _InstallmentFieldsState();
}

class _InstallmentFieldsState extends State<InstallmentFields> {
  late final _count = TextEditingController(text: '${widget.terms.count}');
  late final _extra = TextEditingController(text: moneyFieldText(widget.terms.extra));

  @override
  void dispose() {
    _count.dispose();
    _extra.dispose();
    super.dispose();
  }

  /// The "Other" among the months: the count is typed.
  static const _other = 0;

  void _change(InstallmentTerms next) {
    if (next.count != widget.terms.count) _count.text = '${next.count}';
    widget.onChanged(next);
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: widget.terms.first, firstDate: now, lastDate: DateTime(now.year + 2));
    if (picked != null) widget.onChanged(widget.terms.copyWith(firstDay: picked));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final terms = widget.terms;
    final plan = previewPlan(widget.due, terms.count, terms.extra, terms.percent);
    // Whole takas rounded up, so the last one is often smaller: said, or the sum looks wrong.
    final last = roundMoney(plan.financed - plan.monthly * (plan.count - 1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(l10n.installmentOver),
        ChoiceChips<int>(
          // A daily plan of two years is more than a plan can hold.
          options: [for (final m in widget.settings.months) if (installmentsIn(m, terms.frequency) <= InstallmentTerms.maxCount) m, _other],
          selected: terms.over ?? _other,
          label: (m) => m == _other ? l10n.installmentOther : installmentMonthsLabel(l10n, m),
          onSelected: (m) => _change(m == _other ? terms.copyWith(count: terms.count) : terms.within(m)),
        ),
        if (terms.over == null) ...[
          const SizedBox(height: Insets.md),
          IntField(controller: _count, label: l10n.installmentMonths, onChanged: (v) => widget.onChanged(terms.copyWith(count: v))),
        ],
        const SizedBox(height: Insets.md),
        _label(l10n.installmentHowOften),
        ChoiceChips<String>(
          options: widget.settings.offered.isEmpty ? const ['monthly'] : widget.settings.offered,
          selected: terms.frequency,
          label: (f) => installmentFrequencyLabel(l10n, f),
          onSelected: (f) => _change(terms.every(f)),
        ),
        const SizedBox(height: Insets.md),
        if (terms.valid)
          Container(
            padding: const EdgeInsets.all(Insets.md),
            decoration: BoxDecoration(color: context.colors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(Radii.md)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.installmentSum(formatNumber(plan.count), formatMoney(plan.monthly)),
                  style: moneyStyle(context.text.titleLarge, weight: FontWeight.w800).copyWith(color: context.colors.primary),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    installmentFrequencyLabel(l10n, terms.frequency),
                    l10n.installmentLastDay(formatDateShort(terms.last(plan.count))),
                    if (last != plan.monthly) l10n.installmentLast(formatMoney(last)),
                  ].join(' · '),
                  style: context.text.bodyMedium,
                ),
                Text(
                  plan.charge > 0 ? l10n.installmentTotalMore(formatMoney(plan.financed), formatMoney(plan.charge)) : l10n.installmentTotal(formatMoney(plan.financed)),
                  style: context.text.bodyMedium,
                ),
              ],
            ),
          )
        else
          Text(
            l10n.installmentCountRange(formatNumber(InstallmentTerms.maxCount)),
            style: context.text.bodyMedium?.copyWith(color: context.colors.error),
          ),
        const SizedBox(height: Insets.md),
        OutlinedButton.icon(
          onPressed: _pickDay,
          icon: const Icon(AppIcons.calendar, size: 18),
          label: Text(l10n.firstInstallment(formatDateShort(terms.first)), textAlign: TextAlign.center),
        ),
        const SizedBox(height: Insets.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: terms.percent
                  ? QtyField(controller: _extra, label: l10n.serviceChargeOptional, suffixText: '%', onChanged: (v) => widget.onChanged(terms.copyWith(extra: v)))
                  : MoneyField(controller: _extra, label: l10n.serviceChargeOptional, onChanged: (v) => widget.onChanged(terms.copyWith(extra: v))),
            ),
            const SizedBox(width: Insets.sm),
            ChoiceChips<bool>(
              options: const [true, false],
              selected: terms.percent,
              label: (v) => v ? '%' : '৳',
              onSelected: (v) => widget.onChanged(terms.copyWith(percent: v)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: Insets.sm),
        child: Text(text, style: context.text.labelLarge?.copyWith(color: context.palette.muted)),
      );
}

/// "On installments" at the till, off and folded away until it is switched
/// on. While on, its dates take the place of one promised payment date.
class InstallmentSection extends StatelessWidget {
  const InstallmentSection({super.key, required this.on, required this.onToggle, required this.settings, required this.terms, required this.due, required this.onChanged});
  final InstallmentSettings settings;
  final bool on;
  final ValueChanged<bool> onToggle;
  final InstallmentTerms terms;
  final Money due;
  final ValueChanged<InstallmentTerms> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          secondary: IconTile(AppIcons.calendar, size: 36, color: context.colors.primary),
          title: Text(l10n.installmentSwitch, style: context.text.titleSmall),
          subtitle: Text(l10n.installmentSwitchHelp, style: context.text.bodySmall),
          value: on,
          onChanged: onToggle,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: on
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: Insets.sm),
                  child: InstallmentFields(settings: settings, terms: terms, due: due, onChanged: onChanged),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Puts the rest of [sale] on installments, from its menu.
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
  final _key = IdempotencyKey();
  late final _settings = ref.read(storeProvider)?.installmentSettings ?? InstallmentSettings.defaults;
  late var _terms = InstallmentTerms.starting(_settings);

  Future<void> _save() async {
    final l10n = context.l10n;
    final body = {'saleId': widget.sale.id, ..._terms.toJson(chargeLabel: l10n.serviceChargeLine)};
    final result = await runWithProgress<Json>(
      context,
      () async => Json.from(await ref.read(apiClientProvider).post('/modules/installments', body: body, idempotencyKey: _key.forBody(body)) as Map),
    );
    if (result == null || !mounted) return;
    ref.notifyChanged(['sales', 'parties']);
    ref.invalidate(saleDetailProvider(widget.sale.id));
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyValueRow(l10n.downPayment, formatMoney(widget.sale.receivedAmount)),
        const SizedBox(height: Insets.md),
        InstallmentFields(settings: _settings, terms: _terms, due: widget.sale.due, onChanged: (v) => setState(() => _terms = v)),
        const SizedBox(height: Insets.lg),
        FilledButton(onPressed: _terms.valid ? _save : null, child: Text(l10n.startInstallments)),
      ],
    );
  }
}

// ── Who pays when, and taking it ──────────────────────────────────────────

/// "৳1,834 a month".
String _eachTime(AppLocalizations l10n, Json plan) {
  final amount = formatMoney(plan.money('monthly'));
  return switch (installmentDays(plan.str('frequency'))) {
    1 => l10n.installmentEachDay(amount),
    7 => l10n.installmentEachWeek(amount),
    final days? => l10n.installmentEachN(formatNumber(days), amount),
    null => l10n.installmentEachMonth(amount),
  };
}

String _progress(AppLocalizations l10n, Json plan) =>
    l10n.installmentProgress(formatNumber(plan.integer('paidCount')), formatNumber(plan.integer('months')), _eachTime(l10n, plan));

Widget _progressBar(Json plan) =>
    LinearProgressIndicator(value: plan.money('financed') > 0 ? (plan.money('paid') / plan.money('financed')).clamp(0, 1).toDouble() : 0);

int _changes(Map<String, int> c) => (c['sales'] ?? 0) + (c['payments'] ?? 0) + (c['returns'] ?? 0);

/// The shop's running plans, the late ones first.
final installmentsProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select(_changes));
  return (await ref.read(apiClientProvider).getJson('/modules/installments', cache: false)).objList('plans');
});

/// One memo's or one customer's plans, finished ones too, with their cards.
final _cardsProvider = FutureProvider.autoDispose.family<List<Json>, ({String by, String id})>((ref, of) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select(_changes));
  final plans = (await ref.read(apiClientProvider).getJson('/modules/installments', query: {of.by: of.id})).objList('plans');
  // An older server answers with the whole list, and no cards.
  return plans.where((plan) => plan['rows'] is List).toList();
});

/// "Took ৳X": one tap takes the oldest unpaid installment in cash. Another
/// amount, or another way of paying, is behind the second button.
class TakeInstallment extends ConsumerStatefulWidget {
  const TakeInstallment({super.key, required this.plan});
  final Json plan;

  @override
  ConsumerState<TakeInstallment> createState() => _TakeInstallmentState();
}

class _TakeInstallmentState extends ConsumerState<TakeInstallment> {
  final _key = IdempotencyKey();

  Future<void> _take(Money amount, String method) async {
    final plan = widget.plan;
    final body = {'amount': jsonNumber(amount), 'paymentMethod': method};
    final result = await runWithProgress(
      context,
      () => ref.read(apiClientProvider).post(
            '/modules/installments/${plan.str('id')}/pay',
            body: body,
            // The same tap again after a lost answer takes nothing more; the
            // next installment, for the same amount, is a new one.
            idempotencyKey: _key.forBody([body, plan.money('paid')]),
          ),
    );
    if (result == null || !mounted) return;
    showSuccess(context, context.l10n.installmentTaken);
    ref.notifyChanged(['payments', 'parties', 'sales']);
  }

  Future<void> _takeOther() async {
    final l10n = context.l10n;
    final amount = TextEditingController(text: moneyInputText(widget.plan.money('nextAmount')));
    var method = 'cash';
    final ok = await showAppSheet<bool>(
      context,
      title: l10n.takeInstallment,
      subtitle: widget.plan.str('partyName'),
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
    final value = parseMoney(amount.text);
    if (ok == true && value > 0 && mounted) await _take(value, method);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final next = widget.plan.money('nextAmount');
    if (next <= 0 || !(ref.watch(storeProvider)?.can('payment', 'create') ?? false)) return const SizedBox.shrink();
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Insets.sm,
      children: [
        TextButton(onPressed: _takeOther, child: Text(l10n.takeOther)),
        FilledButton.tonal(onPressed: () => _take(next, 'cash'), child: Text(l10n.takeAmount(formatMoney(next)))),
      ],
    );
  }
}

/// Today's installments, the late ones, and every running plan.
class InstallmentsScreen extends ConsumerStatefulWidget {
  const InstallmentsScreen({super.key});

  @override
  ConsumerState<InstallmentsScreen> createState() => _InstallmentsScreenState();
}

class _InstallmentsScreenState extends ConsumerState<InstallmentsScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.installments),
        actions: [
          if (InstallmentSettingsScreen.availableIn(ref.watch(storeProvider)))
            IconButton(tooltip: l10n.installmentSettingsTitle, icon: const Icon(AppIcons.settings), onPressed: () => context.push('/installment-settings')),
        ],
      ),
      body: AsyncValueView<List<Json>>(
        value: ref.watch(installmentsProvider),
        onRetry: () => ref.invalidate(installmentsProvider),
        data: (plans) {
          final lists = [
            plans.where((plan) => plan.money('dueToday') > 0).toList(),
            plans.where((plan) => plan.boolean('isLate')).toList(),
            plans,
          ];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.sm),
                child: PillTabBar(
                  controller: _tabs,
                  labels: [l10n.today, l10n.installmentsLate, l10n.all],
                  // With large text the names need the room.
                  badges: context.textScale > 1.2 ? null : [for (final list in lists) formatNumber(list.length)],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _list(lists[0], l10n.noInstallmentsToday),
                    _list(lists[1], l10n.noInstallmentsLate),
                    _list(lists[2], l10n.noInstallments),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _list(List<Json> plans, String empty) => RefreshIndicator(
        onRefresh: () => ref.refresh(installmentsProvider.future),
        child: plans.isEmpty
            ? ListView(children: [Padding(padding: const EdgeInsets.only(top: Insets.xxl), child: EmptyState(icon: AppIcons.calendar, title: empty))])
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, Insets.xxl),
                itemCount: plans.length,
                separatorBuilder: (_, _) => const SizedBox(height: Insets.sm),
                itemBuilder: (_, i) => _PlanTile(key: ValueKey(plans[i].str('id')), plan: plans[i]),
              ),
      );
}

/// One plan in the list: who, how far along, when the next one is, and the
/// button that takes it. A tap opens the memo, where its card is.
class _PlanTile extends ConsumerWidget {
  const _PlanTile({super.key, required this.plan});
  final Json plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final late = plan.boolean('isLate');
    return AppCard(
      padding: const EdgeInsets.all(Insets.md),
      onTap: () => context.push('/sales/${plan.str('saleId')}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plan.str('partyName'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      [plan.str('invoiceNumber'), _progress(l10n, plan), l10n.installmentLeft(formatMoney(plan.money('left')))].join(' · '),
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Insets.sm),
              if (late)
                StatusChip('late', label: l10n.lateAmount(formatMoney(plan.money('late'))), tone: Tone.danger)
              else if (plan.money('dueToday') > 0)
                StatusChip('today', label: l10n.today, tone: Tone.warning)
              else if (plan.date('next') case final next?)
                Text(l10n.nextOn(formatDateShort(next)), style: context.text.bodySmall),
            ],
          ),
          const SizedBox(height: Insets.sm),
          _progressBar(plan),
          const SizedBox(height: Insets.xs),
          Row(
            children: [
              if (late)
                IconButton(
                  tooltip: l10n.smsReminder,
                  onPressed: () => sendSms(context, ref, SmsTarget.dueReminder(partyId: plan.str('partyId'), partyName: plan.str('partyName'))),
                  icon: const Icon(AppIcons.sms, size: 20),
                ),
              Expanded(child: TakeInstallment(plan: plan)),
            ],
          ),
        ],
      ),
    );
  }
}

// ── The card (কিস্তির কার্ড) ──────────────────────────────────────────────

/// Who paid what and when: the installment card of a memo, or of each of a
/// customer's memos. Nothing where there is none, or where the shop does not
/// sell on installments.
class InstallmentCards extends ConsumerWidget {
  const InstallmentCards.ofSale(this.id, {super.key}) : by = 'saleId';
  const InstallmentCards.ofParty(this.id, {super.key}) : by = 'partyId';
  final String id;
  final String by;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(storeProvider)?.isOn('emi') ?? false)) return const SizedBox.shrink();
    final all = ref.watch(_cardsProvider((by: by, id: id))).value ?? const <Json>[];
    bool runs(Json plan) => plan.str('status') == 'active';
    // The ones still being paid first; a closed one must not push them down.
    final plans = [...all.where(runs), ...all.where((plan) => !runs(plan))];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final plan in plans)
          Padding(
            padding: const EdgeInsets.only(top: Insets.md),
            child: _InstallmentCard(key: ValueKey(plan.str('id')), plan: plan, namesMemo: by == 'partyId'),
          ),
      ],
    );
  }
}

class _InstallmentCard extends StatefulWidget {
  const _InstallmentCard({super.key, required this.plan, required this.namesMemo});
  final Json plan;
  final bool namesMemo;

  @override
  State<_InstallmentCard> createState() => _InstallmentCardState();
}

class _InstallmentCardState extends State<_InstallmentCard> {
  /// Rows shown until the rest is asked for: a daily plan has dozens.
  static const _short = 6;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final plan = widget.plan;
    final rows = plan.objList('rows');
    final folded = !_all && rows.length > _short;
    // Folded, it opens on the last one paid and what comes after it.
    final from = folded ? (plan.integer('paidCount') - 1).clamp(0, rows.length - _short) : 0;
    final status = plan.str('status');
    return SectionCard(
      title: l10n.installmentCard,
      trailing: switch (status) {
        'done' => StatusChip('paid', label: l10n.installmentPaidOff),
        'cancelled' => StatusChip('cancelled', label: l10n.installmentClosed, tone: Tone.neutral),
        _ when plan.boolean('isLate') => StatusChip('late', label: l10n.lateAmount(formatMoney(plan.money('late'))), tone: Tone.danger),
        _ => null,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.namesMemo)
            InkWell(
              onTap: () => context.push('/sales/${plan.str('saleId')}'),
              child: Text(plan.str('invoiceNumber'), style: context.text.titleSmall?.copyWith(color: context.colors.primary)),
            ),
          Text(
            // Nothing is owed on a memo that was cancelled or came back.
            status == 'cancelled' ? _progress(l10n, plan) : '${_progress(l10n, plan)} · ${l10n.installmentLeft(formatMoney(plan.money('left')))}',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: Insets.sm),
          _progressBar(plan),
          const SizedBox(height: Insets.sm),
          for (final row in folded ? rows.sublist(from, from + _short) : rows) _CardRow(row: row, closed: status == 'cancelled'),
          if (folded) TextButton(onPressed: () => setState(() => _all = true), child: Text(l10n.seeAll)),
          if (status == 'active') TakeInstallment(plan: plan),
        ],
      ),
    );
  }
}

/// One installment on the card: its number and day, its amount, and whether
/// it was paid and when.
class _CardRow extends StatelessWidget {
  const _CardRow({required this.row, required this.closed});
  final Json row;

  /// The memo was cancelled or came back: nobody is late on it any more.
  final bool closed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = row.str('state');
    final (words, tone) = switch (state) {
      'paid' => (row.date('paidOn') == null ? l10n.statusPaid : l10n.installmentPaidOn(formatDateShort(row.date('paidOn'))), Tone.success),
      'late' when !closed => (l10n.installmentsLate, Tone.danger),
      'today' when !closed => (l10n.today, Tone.warning),
      _ => ('', Tone.neutral),
    };
    final part = state != 'paid' && row.money('paid') > 0 ? l10n.installmentPartPaid(formatMoney(row.money('paid'))) : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Insets.xs),
      child: Row(
        children: [
          SizedBox(width: 32, child: Text(formatNumber(row.integer('no')), style: context.text.bodySmall)),
          Expanded(child: Text(formatDate(row.date('date')), style: context.text.bodyMedium)),
          Expanded(
            child: Text(
              [words, part].where((w) => w.isNotEmpty).join(' · '),
              textAlign: TextAlign.end,
              style: context.text.bodySmall?.copyWith(color: toneColor(context, tone), fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: Insets.md),
          MoneyText(row.money('amount'), style: context.text.bodyMedium, weight: FontWeight.w700),
        ],
      ),
    );
  }
}
