import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/party_labels.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/filters.dart';
import '../../l10n/l10n.dart';
import 'paddy_math.dart';

// A paddy shop's rates and day book (docs/SHOP_TYPES.md, NEXT_TASKS ১৭,
// API_CONTRACT 3.7). Every figure is the server's.

// ── The day book ──────────────────────────────────────────────────────────

final paddyReportProvider = FutureProvider.autoDispose.family<Json, String>((ref, query) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider);
  final range = Uri.splitQueryString(query);
  return ref.read(apiClientProvider).getJson('/paddy/report', query: range.isEmpty ? null : range);
});

/// "ধান-চালের হিসাব": maunds bought and sold each day with the average rate,
/// what is owed to farmers, what mills owe, and the dadon farmers hold.
class PaddyReportScreen extends ConsumerStatefulWidget {
  const PaddyReportScreen({super.key});

  @override
  ConsumerState<PaddyReportScreen> createState() => _PaddyReportScreenState();
}

class _PaddyReportScreenState extends ConsumerState<PaddyReportScreen> {
  DateRangeValue _range = DateRangeValue.lastDays(30, DateRangePreset.last30);

  /// "৫০ মণ · গড়ে মণ ৳১,৪২০", or a dash when nothing moved.
  String _line(AppLocalizations l10n, Json side, double maundKg) =>
      side.qty('kg') <= 0 ? '—' : '${formatMaunds(l10n, side.qty('kg'), maundKg)} · ${l10n.paddyAvgRate(formatMoney(side.money('rate')))}';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final words = partyWords(l10n, store);
    final query = Uri(queryParameters: _range.toQuery()).query;
    final report = ref.watch(paddyReportProvider(query));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.paddyDayBook)),
      body: AsyncValueView<Json>(
        value: report,
        onRetry: () => ref.invalidate(paddyReportProvider(query)),
        data: (data) {
          final maundKg = data.qty('maundKg', store?.maundKg ?? 40);
          final money = data.obj('money');
          final totals = data.obj('totals');
          final days = data.objList('days');
          return ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
            children: [
              SectionCard(
                title: l10n.paddyMoneyNow,
                child: Column(children: [
                  KeyValueRow(l10n.paddyOwedToFarmers, formatMoney(money.money('owedToFarmers')), emphasize: true),
                  KeyValueRow(l10n.paddyMillsOwe, formatMoney(money.money('millsOwe')), emphasize: true),
                  KeyValueRow(l10n.paddyDadonOut, formatMoney(money.money('farmersAdvance'))),
                  if (money.money('millsAdvance') > 0) KeyValueRow(l10n.paddyMillsAdvance, formatMoney(money.money('millsAdvance'))),
                  const SizedBox(height: Insets.xs),
                  Row(children: [
                    Expanded(child: OutlinedButton(onPressed: () => context.push('/parties'), child: Text(words.suppliers))),
                    const SizedBox(width: Insets.sm),
                    if (store?.can('sales', 'read') ?? false)
                      Expanded(child: OutlinedButton(key: const Key('paddy-report-trucks'), onPressed: () => context.push('/paddy/trucks'), child: Text(l10n.paddyProfitByTruck))),
                  ]),
                ]),
              ),
              const SizedBox(height: Insets.md),
              Align(alignment: AlignmentDirectional.centerStart, child: DateRangeChip(value: _range, onChanged: (v) => setState(() => _range = v))),
              const SizedBox(height: Insets.sm),
              SectionCard(
                title: _range.label,
                child: Column(children: [
                  KeyValueRow(l10n.paddyBought, _line(l10n, totals.obj('bought'), maundKg)),
                  KeyValueRow(l10n.paddyAmount, formatMoney(totals.obj('bought').money('amount'))),
                  const Divider(height: Insets.lg),
                  KeyValueRow(l10n.paddySold, _line(l10n, totals.obj('sold'), maundKg)),
                  KeyValueRow(l10n.paddyAmount, formatMoney(totals.obj('sold').money('amount'))),
                ]),
              ),
              const SizedBox(height: Insets.md),
              if (days.isEmpty)
                EmptyState(icon: AppIcons.chart, title: l10n.paddyNothingInRange)
              else
                SectionCard(
                  title: l10n.paddyByDay,
                  child: Column(children: [
                    for (final (index, day) in days.indexed) ...[
                      if (index > 0) const Divider(height: Insets.lg),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(formatDate(DateTime.tryParse(day.str('date'))), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      KeyValueRow(l10n.paddyBought, _line(l10n, day.obj('bought'), maundKg)),
                      KeyValueRow(l10n.paddySold, _line(l10n, day.obj('sold'), maundKg)),
                    ],
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}
