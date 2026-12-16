import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../l10n/l10n.dart';

/// A period's account as the server adds it up (API_CONTRACT §12.1): sales
/// down to what the shop earned and what is left. A figure the role may not
/// see is null.
class ProfitStatement {
  const ProfitStatement({
    required this.sales,
    required this.returns,
    required this.tax,
    required this.expenses,
    required this.loanRepaid,
    this.uncosted,
    this.goodsCost,
    this.grossProfit,
    this.netProfit,
    this.personal,
    this.left,
  });

  final Money sales;
  final Money returns;
  final Money tax;
  final Money expenses;
  final Money loanRepaid;
  final Money? uncosted;
  final Money? goodsCost;
  final Money? grossProfit;
  final Money? netProfit;
  final Money? personal;
  final Money? left;

  factory ProfitStatement.fromJson(Json json) => ProfitStatement(
        sales: json.money('sales'),
        returns: json.money('returns'),
        tax: json.money('tax'),
        expenses: json.money('expenses'),
        loanRepaid: json.money('loanRepaid'),
        uncosted: json.moneyOrNull('uncosted'),
        goodsCost: json.moneyOrNull('goodsCost'),
        grossProfit: json.moneyOrNull('grossProfit'),
        netProfit: json.moneyOrNull('netProfit'),
        personal: json.moneyOrNull('personal'),
        left: json.moneyOrNull('left'),
      );

  /// From an answer that carries one: null on a filtered report, for a role
  /// that does not see the whole shop, and from a server older than this.
  static ProfitStatement? of(Json json) => switch (json.objOrNull('statement')) {
        final Json statement => ProfitStatement.fromJson(statement),
        null => null,
      };
}

/// The month so far, for Home's card.
final monthStatementProvider = FutureProvider.autoDispose<ProfitStatement?>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select(
    (c) => ['sales', 'returns', 'expenses', 'loans', 'staff', 'items', 'purchases'].fold<int>(0, (sum, r) => sum + (c[r] ?? 0)),
  ));
  final json = await ref.read(apiClientProvider).getJson('/reports/profit', query: DateRangeValue.thisMonth().toQuery());
  return ProfitStatement.of(json);
});

/// Home's month in three figures, for whoever sees the whole shop: sales,
/// expenses, and what the shop earned. The account itself is on Reports.
class MonthHomeCard extends ConsumerWidget {
  const MonthHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(storeProvider)?.can('report', 'read') ?? false)) return const SizedBox.shrink();
    final month = ref.watch(monthStatementProvider).value;
    if (month == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final net = ref.watch(showCostProvider) ? month.netProfit : null;
    final range = Uri(queryParameters: DateRangeValue.thisMonth().toQuery()).query;
    return Padding(
      padding: const EdgeInsets.only(top: Insets.lg),
      child: AppCard(
        onTap: () => context.push('/reports?$range'),
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.md, Insets.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(l10n.monthAccount(formatMonthName(DateTime.now())), style: context.text.titleSmall)),
            Icon(AppIcons.chevronRight, size: 18, color: context.palette.subtle),
          ]),
          const SizedBox(height: Insets.sm),
          // From the bottom: a two-word name's line is a touch taller.
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: _HomeFigure(label: l10n.revenue, amount: month.sales - month.returns)),
            const SizedBox(width: Insets.sm),
            Expanded(child: _HomeFigure(label: l10n.expenses, amount: month.expenses)),
            if (net != null) ...[
              const SizedBox(width: Insets.sm),
              Expanded(
                child: _HomeFigure(
                  label: net < 0 ? l10n.realLoss : l10n.realProfit,
                  amount: net.abs(),
                  color: net < 0 ? context.status.danger : context.status.success,
                ),
              ),
            ],
          ]),
        ]),
      ),
    );
  }
}

class _HomeFigure extends StatelessWidget {
  const _HomeFigure({required this.label, required this.amount, this.color});
  final String label;
  final Money amount;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(formatWholeMoney(amount), maxLines: 1, style: moneyStyle(context.text.titleMedium, weight: FontWeight.w800).copyWith(color: color)),
      ),
    ]);
  }
}

/// The top of Reports: from what was sold to what the shop earned, one line
/// taken off at a time, so anyone can follow where the money went.
class ProfitStatementCard extends ConsumerWidget {
  const ProfitStatementCard({super.key, required this.statement, required this.orders, required this.range, this.onExpenses});

  final ProfitStatement statement;
  final int orders;
  final DateRangeValue range;

  /// Opens the same days' expenses; null for another shop's report.
  final VoidCallback? onExpenses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final s = statement;
    final seesProfit = ref.watch(showCostProvider);
    final gross = seesProfit ? s.grossProfit : null;
    final net = seesProfit ? s.netProfit : null;
    final left = seesProfit ? s.left : null;
    final personal = s.personal ?? 0;
    final loss = (net ?? 0) < 0;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, Insets.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.accountOf(range.label), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: Insets.xs),
        _Line(l10n.totalSales, s.sales, note: l10n.orderCount(orders)),
        if (s.returns > 0) _Line(l10n.returnsLabel, s.returns, minus: true),
        if (gross != null) ...[
          if (s.tax > 0) _Line(l10n.tax, s.tax, minus: true),
          if ((s.uncosted ?? 0) > 0)
            _Line(l10n.uncostedSales, s.uncosted!, minus: true, onHelp: () => _explain(context, l10n.uncostedSales, l10n.uncostedSalesHelp)),
          _Line(l10n.goodsCost, s.goodsCost ?? 0, minus: true),
          _Line(l10n.profitFromSales, gross, strong: true),
        ],
        _Line(l10n.shopExpense, s.expenses, minus: true, onTap: onExpenses),
        if (net != null)
          Container(
            margin: const EdgeInsets.only(top: Insets.sm),
            padding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.md),
            decoration: BoxDecoration(
              color: (loss ? context.status.danger : context.status.success).withValues(alpha: context.isDark ? 0.18 : 0.10),
              borderRadius: BorderRadius.circular(Radii.md),
            ),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(loss ? l10n.realLoss : l10n.realProfit, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  Text(l10n.afterExpenses, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                ]),
              ),
              const SizedBox(width: Insets.sm),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: MoneyText(
                    net.abs(),
                    style: context.text.headlineSmall?.copyWith(color: loss ? context.status.danger : context.status.success),
                    weight: FontWeight.w800,
                  ),
                ),
              ),
            ]),
          ),
        if (personal > 0 || s.loanRepaid > 0) ...[
          const SizedBox(height: Insets.xs),
          if (personal > 0) _Line(l10n.personalExpense, personal, minus: true),
          if (s.loanRepaid > 0) _Line(l10n.catInstallment, s.loanRepaid, minus: true),
          if (left != null) _Line(l10n.leftAfterAll, left, strong: true, onHelp: () => _explain(context, l10n.leftAfterAll, l10n.leftAfterAllHelp)),
        ],
      ]),
    );
  }
}

Future<void> _explain(BuildContext context, String title, String text) => showAppSheet<void>(
      context,
      title: title,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
        child: Text(text, style: context.text.bodyLarge),
      ),
    );

class _Line extends StatelessWidget {
  const _Line(this.label, this.amount, {this.minus = false, this.strong = false, this.note, this.onTap, this.onHelp});

  final String label;
  final Money amount;

  /// Taken off what is above it.
  final bool minus;
  final bool strong;
  final String? note;
  final VoidCallback? onTap;

  /// Says in words what the line is, where the name alone may not.
  final VoidCallback? onHelp;

  @override
  Widget build(BuildContext context) {
    final weight = strong ? FontWeight.w800 : FontWeight.w600;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(children: [
        Expanded(
          child: Row(children: [
            Flexible(child: Text(label, style: context.text.bodyMedium?.copyWith(fontWeight: strong ? FontWeight.w800 : FontWeight.w500))),
            if (note != null) ...[
              const SizedBox(width: Insets.sm),
              Flexible(child: Text(note!, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: context.palette.muted))),
            ],
            if (onTap != null) Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
            if (onHelp != null) ...[
              const SizedBox(width: Insets.xs),
              Icon(AppIcons.help, size: 16, color: context.palette.subtle),
            ],
          ]),
        ),
        const SizedBox(width: Insets.md),
        Text(
          '${minus ? '− ' : ''}${formatMoney(amount)}',
          style: moneyStyle(context.text.bodyMedium, weight: weight).copyWith(color: minus ? context.palette.muted : null),
        ),
      ]),
    );
    final tap = onTap ?? onHelp;
    return tap == null ? row : Semantics(button: true, child: InkWell(onTap: tap, child: row));
  }
}
