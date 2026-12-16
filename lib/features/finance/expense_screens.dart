import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/desktop_table.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/master_detail.dart';
import '../../core/widgets/paged_list.dart';
import '../../l10n/l10n.dart';
import 'expense_categories.dart';

/// A period's expenses added up, keyed by its query: by kind, by category and
/// by day. The server adds them, so the figure is whole however many pages
/// the list below it has.
final expenseSummaryProvider = FutureProvider.autoDispose.family<Json, String>((ref, query) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => (c['expenses'] ?? 0) + (c['loans'] ?? 0) + (c['staff'] ?? 0)));
  return ref.read(apiClientProvider).getJson('/expenses/summary', query: Uri.splitQueryString(query));
});

/// Which rows the list shows: one category, or all of the owner's own.
typedef _Only = ({String? category, bool personal});

/// The month's expenses (NEXT_TASKS ৪৯): what the shop spent, on what, and
/// every expense under its day.
class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key, this.initialRange});

  /// The days to open on, from the report's expense line.
  final DateRangeValue? initialRange;

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  late DateRangeValue _range = widget.initialRange ?? DateRangeValue.thisMonth();
  _Only? _only;

  String get _query => Uri(queryParameters: _range.toQuery()).query;

  String _onlyLabel(_Only only) =>
      only.category == null ? context.l10n.personalExpense : expenseLabel(only.category!);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final api = ref.read(apiClientProvider);
    final store = ref.watch(storeProvider);
    final live = ref.changes(['expenses', 'loans', 'staff']);
    final only = _only;
    final summary = ref.watch(expenseSummaryProvider(_query));
    final byDay = {
      for (final day in summary.value?.objList('days') ?? const <Json>[])
        day.str('day'): roundMoney(day.money('shop') + day.money('personal') + day.money('loan')),
    };
    final add = (store?.can('expenses', 'create') ?? false)
        ? AddAction(label: l10n.qaAddExpense, icon: AppIcons.add, onPressed: () => context.push(only?.personal ?? false ? '/expenses/new?personal=1' : '/expenses/new'))
        : null;
    return MasterDetail(
      detail: (id) => ExpenseDetailScreen(id: id),
      master: Builder(builder: (context) {
        final table = MasterDetail.isSplit(context);
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.expenses),
            // Loans need more than writing expenses (plan answer ঘ৫).
            actions: [
              ...?add?.inHeader(context),
              if (store?.can('expenses', 'update') ?? false)
                IconButton(tooltip: l10n.loans, icon: const Icon(AppIcons.bank), onPressed: () => context.push('/loans')),
              if (context.isExpanded) const SizedBox(width: Insets.sm),
            ],
          ),
          floatingActionButton: add?.floating(context),
          body: PagedListView<Expense>(
            reloadKey: Object.hash(_range.key, only),
            liveKey: live,
            pageSize: 50,
            cards: !table,
            separator: !table,
            fetch: (offset, limit) => api.getPage('/expenses', Expense.fromJson, query: {
              if (only != null) ...{'category': only.category, 'personal': '${only.personal}'},
              ..._range.toQuery(),
              'offset': offset,
              'limit': limit,
            }),
            header: Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _SummaryCard(
                  range: _range,
                  summary: summary,
                  only: only,
                  onRange: (v) => setState(() {
                    _range = v;
                    _only = null;
                  }),
                  onOnly: (v) => setState(() => _only = v == only ? null : v),
                ),
                if (only != null)
                  Padding(
                    padding: const EdgeInsets.only(top: Insets.md),
                    child: Row(children: [
                      Flexible(
                        child: InputChip(
                          label: Text(l10n.onlyThis(_onlyLabel(only))),
                          onDeleted: () => setState(() => _only = null),
                          onPressed: () => setState(() => _only = null),
                        ),
                      ),
                    ]),
                  ),
              ]),
            ),
            empty: EmptyState(icon: AppIcons.expense, title: l10n.noExpensesInPeriod),
            sectionOf: (e) => e.expenseDate == null ? null : isoDay(e.expenseDate!),
            sectionHeader: (context, first) {
              // The whole day's, so only when the whole day is listed.
              final total = only == null && first.expenseDate != null ? byDay[isoDay(first.expenseDate!)] : null;
              return Padding(
                padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.lg, Insets.xl, Insets.xs),
                child: Row(children: [
                  Expanded(child: Text(first.expenseDate == null ? '—' : relativeDay(first.expenseDate!), style: context.text.titleSmall)),
                  // Everything that day, the owner's own and loans too: it says "total".
                  if (total != null) Text(l10n.dayTotal(formatMoney(total)), style: moneyStyle(context.text.bodyMedium).copyWith(color: context.palette.muted)),
                ]),
              );
            },
            itemBuilder: (context, e, _) => table ? _ExpenseTableLine(e) : _ExpenseRow(expense: e),
          ),
        );
      }),
    );
  }
}

/// An expense as one line of the desktop table; the day is above it.
class _ExpenseTableLine extends ConsumerWidget {
  const _ExpenseTableLine(this.expense);
  final Expense expense;

  Future<void> _menu(BuildContext context, WidgetRef ref, Offset at) async {
    final l10n = context.l10n;
    final action = await pickOption<String>(
      context,
      title: expense.description ?? expenseLabel(expense.category),
      at: at,
      options: ['view', if (!expense.linked && (ref.read(storeProvider)?.can('expenses', 'update') ?? false)) 'edit'],
      label: (o) => o == 'edit' ? l10n.edit : l10n.view,
      icon: (o) => o == 'edit' ? AppIcons.edit : AppIcons.expense,
    );
    if (!context.mounted) return;
    switch (action) {
      case 'view':
        await MasterDetail.open(context, id: expense.id, route: '/expenses/${expense.id}');
      case 'edit':
        await context.push('/expenses/${expense.id}/edit');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = expense;
    final muted = context.text.bodySmall?.copyWith(color: context.palette.muted);
    final what = expenseLabel(e.category);
    Widget text(String value) => Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted);
    return TableLine(
      id: e.id,
      // Read across without titles: what it was, its kind, how it was paid.
      columns: const [TableCol('', flex: 5), TableCol('', flex: 3), TableCol('', flex: 2), TableCol('', width: 140, end: true)],
      onOpen: () => MasterDetail.open(context, id: e.id, route: '/expenses/${e.id}'),
      onMenu: (at) => _menu(context, ref, at),
      cells: [
        Row(children: [
          IconTile(expenseIcon(e.category), color: e.personal ? context.status.violet : context.status.warning, size: 34),
          const SizedBox(width: Insets.md),
          Expanded(child: Text(e.description ?? what, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall)),
        ]),
        text([if (e.personal) context.l10n.personalExpense, if (e.description != null) what, ?e.vendorName].join(' · ')),
        text(paymentMethodLabel(normalizePaymentMethod(e.paymentMethod))),
        MoneyText(e.amount, style: context.text.titleSmall, weight: FontWeight.w800),
      ],
    );
  }
}

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({required this.expense});
  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final e = expense;
    final what = expenseLabel(e.category);
    final under = [
      if (e.personal) context.l10n.personalExpense,
      if (e.description != null) what,
      ?e.vendorName,
      if (normalizePaymentMethod(e.paymentMethod) case final method when method.isNotEmpty && method != 'cash') paymentMethodLabel(method),
    ].join(' · ');
    return AppListRow(
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: IconTile(expenseIcon(e.category), color: e.personal ? context.status.violet : context.status.warning, size: 42),
      title: Text(e.description ?? what, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: under.isEmpty ? null : Text(under, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: MoneyText(e.amount, style: context.text.titleSmall, weight: FontWeight.w800),
      onTap: () => MasterDetail.open(context, id: e.id, route: '/expenses/${e.id}'),
    );
  }
}

/// The month, what the shop spent in it, and on what. A line is also a
/// filter: a tap leaves only its expenses in the list.
class _SummaryCard extends StatefulWidget {
  const _SummaryCard({required this.range, required this.summary, required this.only, required this.onRange, required this.onOnly});

  final DateRangeValue range;
  final AsyncValue<Json> summary;
  final _Only? only;
  final ValueChanged<DateRangeValue> onRange;
  final ValueChanged<_Only> onOnly;

  @override
  State<_SummaryCard> createState() => _SummaryCardState();
}

class _SummaryCardState extends State<_SummaryCard> {
  static const _short = 5;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final summary = widget.summary.value;
    final kinds = [
      for (final row in summary?.objList('categories') ?? const <Json>[])
        if (row.str('kind') == 'shop') row,
    ];
    final shop = summary?.money('shop') ?? 0;
    final personal = summary?.money('personal') ?? 0;
    final loan = summary?.money('loan') ?? 0;
    final top = kinds.isEmpty ? 0.0 : kinds.first.money('amount');
    final shown = _all ? kinds : kinds.take(_short).toList();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(Insets.sm, Insets.sm, Insets.sm, Insets.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _MonthBar(range: widget.range, onChanged: widget.onRange),
        if (summary == null)
          // The list below says what went wrong; this only keeps its place.
          widget.summary.hasError ? const SizedBox.shrink() : const Padding(padding: EdgeInsets.all(Insets.md), child: SkeletonBox(height: 96))
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Insets.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l10n.shopExpense, textAlign: TextAlign.center, style: context.text.labelLarge?.copyWith(color: context.palette.muted)),
              Text(
                formatMoney(shop),
                textAlign: TextAlign.center,
                style: moneyStyle(context.text.headlineMedium, weight: FontWeight.w800),
              ),
              if (shown.isNotEmpty) const SizedBox(height: Insets.sm),
              for (final row in shown)
                _KindLine(
                  icon: expenseIcon(row.str('category')),
                  label: expenseLabel(row.str('category')),
                  amount: row.money('amount'),
                  share: top <= 0 ? 0 : row.money('amount') / top,
                  selected: widget.only == (category: row.str('category'), personal: false),
                  onTap: () => widget.onOnly((category: row.str('category'), personal: false)),
                ),
              if (kinds.length > _short)
                TextButton(
                  onPressed: () => setState(() => _all = !_all),
                  child: Text(_all ? l10n.showLess : l10n.allKinds(formatNumber(kinds.length))),
                ),
              if (personal > 0 || loan > 0) ...[
                const SizedBox(height: Insets.sm),
                Divider(height: 1, color: context.palette.hairline),
                const SizedBox(height: Insets.xs),
                Text(l10n.notInProfit, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                if (personal > 0)
                  _KindLine(
                    icon: AppIcons.wallet,
                    label: l10n.personalExpense,
                    amount: personal,
                    selected: widget.only == (category: null, personal: true),
                    onTap: () => widget.onOnly((category: null, personal: true)),
                  ),
                if (loan > 0)
                  _KindLine(
                    icon: expenseIcon(loanExpenseCategory),
                    label: expenseLabel(loanExpenseCategory),
                    amount: loan,
                    selected: widget.only == (category: loanExpenseCategory, personal: false),
                    onTap: () => widget.onOnly((category: loanExpenseCategory, personal: false)),
                  ),
              ],
            ]),
          ),
      ]),
    );
  }
}

class _KindLine extends StatelessWidget {
  const _KindLine({required this.icon, required this.label, required this.amount, required this.onTap, required this.selected, this.share});

  final IconData icon;
  final String label;
  final Money amount;

  /// Beside the biggest one, 0 to 1; null draws no bar.
  final double? share;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? context.colors.primaryContainer.withValues(alpha: 0.6) : Colors.transparent,
      borderRadius: BorderRadius.circular(Radii.sm),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Insets.sm, vertical: 7),
            child: Row(children: [
              Icon(icon, size: 20, color: context.palette.muted),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
                    const SizedBox(width: Insets.sm),
                    MoneyText(amount, style: context.text.bodyMedium, weight: FontWeight.w700),
                  ]),
                  if (share != null) ...[
                    const SizedBox(height: 5),
                    LinearProgressIndicator(
                      value: share!.clamp(0, 1).toDouble(),
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(3),
                      color: context.status.warning,
                      backgroundColor: context.palette.field,
                    ),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// ‹ December 2026 ›. The name opens every other range the app has.
class _MonthBar extends StatelessWidget {
  const _MonthBar({required this.range, required this.onChanged});
  final DateRangeValue range;
  final ValueChanged<DateRangeValue> onChanged;

  @override
  Widget build(BuildContext context) {
    final month = monthOf(range);
    final now = DateTime.now();
    final isNow = month != null && month.year == now.year && month.month == now.month;
    return Row(children: [
      IconButton(
        tooltip: context.l10n.previousMonth,
        icon: const Icon(AppIcons.chevronLeft),
        // From any other range, the month before the one it starts in.
        onPressed: () {
          final from = month ?? range.from ?? now;
          onChanged(monthRange(DateTime(from.year, from.month - 1)));
        },
      ),
      Expanded(
        child: Center(child: DateRangeChip(value: range, label: month == null ? null : formatMonthName(month), onChanged: onChanged)),
      ),
      IconButton(
        tooltip: context.l10n.nextMonth,
        icon: const Icon(AppIcons.chevronRight),
        onPressed: isNow || month == null ? null : () => onChanged(monthRange(DateTime(month.year, month.month + 1))),
      ),
    ]);
  }
}

/// The month [range] is exactly, or null: the current one runs to today.
DateTime? monthOf(DateRangeValue range) {
  final from = range.from, to = range.to;
  if (from == null || to == null || from.day != 1) return null;
  final month = DateTime(from.year, from.month);
  final same = monthRange(month);
  return same.to == DateTime(to.year, to.month, to.day) ? month : null;
}

/// [month] from its first day to its last, or to today while it runs.
DateRangeValue monthRange(DateTime month) {
  final now = DateTime.now();
  if (month.year == now.year && month.month == now.month) return DateRangeValue.thisMonth();
  return DateRangeValue.named(DateTime(month.year, month.month), DateTime(month.year, month.month + 1, 0));
}

final _expenseProvider = FutureProvider.autoDispose.family<Expense, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => c['expenses'] ?? 0));
  return Expense.fromJson(await ref.read(apiClientProvider).getJson('/expenses/$id'));
});

class ExpenseDetailScreen extends ConsumerWidget {
  const ExpenseDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expense = ref.watch(_expenseProvider(id));
    final store = ref.watch(storeProvider);
    return Scaffold(
      appBar: AppBar(
        leading: MasterDetail.closeButton(context),
        title: Text(context.l10n.expense),
        actions: [
          if (expense.hasValue && !expense.value!.linked && (store?.can('expenses', 'update') ?? false))
            IconButton(icon: const Icon(AppIcons.edit), onPressed: () => context.push('/expenses/$id/edit')),
          if (expense.hasValue && (store?.can('expenses', 'delete') ?? false))
            IconButton(
              icon: const Icon(AppIcons.delete),
              onPressed: () async {
                final ok = await confirmAction(context, title: context.l10n.deleteExpenseTitle, confirmLabel: context.l10n.delete, destructive: true);
                if (!ok || !context.mounted) return;
                if (await runTask(context, () => ref.read(apiClientProvider).delete('/expenses/$id'), success: context.l10n.expenseDeleted)) {
                  ref.notifyChanged(['expenses', 'loans', 'staff']);
                  if (context.mounted) MasterDetail.close(context);
                }
              },
            ),
        ],
      ),
      body: AsyncValueView<Expense>(
        value: expense,
        onRetry: () => ref.invalidate(_expenseProvider(id)),
        data: (e) => ListView(
          padding: const EdgeInsets.all(Insets.lg),
          children: [
            SectionCard(
              child: Column(children: [
                Icon(expenseIcon(e.category), size: 36, color: e.personal ? context.status.violet : context.status.warning),
                const SizedBox(height: Insets.sm),
                MoneyText(e.amount, style: context.text.headlineMedium, weight: FontWeight.w800),
                Text([expenseLabel(e.category), if (e.personal) context.l10n.personalExpense].join(' · ')),
              ]),
            ),
            const SizedBox(height: Insets.md),
            SectionCard(
              child: Column(children: [
                KeyValueRow(context.l10n.date, formatDate(e.expenseDate)),
                KeyValueRow(context.l10n.method, paymentMethodLabel(e.paymentMethod)),
                if (e.description != null) KeyValueRow(context.l10n.description, e.description),
                if (e.vendorName != null) KeyValueRow(context.l10n.paidToLabel, e.vendorName),
                if (e.partyName != null) KeyValueRow(context.l10n.party, e.partyName),
                if (e.referenceNumber != null) KeyValueRow(context.l10n.reference, e.referenceNumber),
                if (e.notes != null) KeyValueRow(context.l10n.notes, e.notes),
              ]),
            ),
            for (final url in e.attachments) ...[
              const SizedBox(height: Insets.md),
              ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(url, height: 240, fit: BoxFit.cover)),
            ],
          ],
        ),
      ),
    );
  }
}
