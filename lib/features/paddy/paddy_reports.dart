import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/network/api_client.dart';
import '../../core/party_labels.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import 'paddy_math.dart';

// A paddy shop's rates and day book (docs/SHOP_TYPES.md, NEXT_TASKS ১৭,
// API_CONTRACT 3.7). Every figure is the server's.

// ── Today's rates: a buying and a selling rate per maund ──────────────────

final paddyRatesProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['items'] ?? 0));
  return (await ref.read(apiClientProvider).getJson('/paddy/rates', cache: false)).objList('items');
});

/// "আজকের দর": each variety's buying rate (what a new purchase starts at) and
/// selling rate (its sale price, what a new truck starts at), per maund.
class PaddyRatesScreen extends ConsumerStatefulWidget {
  const PaddyRatesScreen({super.key});

  @override
  ConsumerState<PaddyRatesScreen> createState() => _PaddyRatesScreenState();
}

class _PaddyRatesScreenState extends ConsumerState<PaddyRatesScreen> {
  final _buy = <String, TextEditingController>{};
  final _sell = <String, TextEditingController>{};
  final _key = IdempotencyKey();

  @override
  void dispose() {
    for (final controller in [..._buy.values, ..._sell.values]) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _buyOf(Json row) => _buy.putIfAbsent(row.str('id'), () => TextEditingController(text: moneyFieldText(row.money('buyRate'))));
  TextEditingController _sellOf(Json row) => _sell.putIfAbsent(row.str('id'), () => TextEditingController(text: moneyFieldText(row.money('salePrice'))));

  /// Only the rates that were changed, each with only what changed.
  List<Json> _changes(List<Json> rows) => [
        for (final row in rows)
          if ({
            'itemId': row.str('id'),
            if (_buy[row.str('id')] case final c? when parseMoney(c.text) != roundMoney(row.money('buyRate'))) 'buyRate': parseMoney(c.text) == 0 ? null : jsonNumber(parseMoney(c.text)),
            if (_sell[row.str('id')] case final c? when parseMoney(c.text) != roundMoney(row.money('salePrice'))) 'salePrice': jsonNumber(parseMoney(c.text)),
          } case final change when change.length > 1)
            change,
      ];

  Future<void> _save(List<Json> rows) async {
    final body = {'rates': _changes(rows)};
    final ok = await runTask(
      context,
      () => ref.read(apiClientProvider).create('/paddy/rates', body, idempotencyKey: _key.forBody(body)),
      success: context.l10n.paddyRatesSaved,
    );
    if (!ok || !mounted) return;
    ref.notifyChanged(['items']);
    await ref.read(catalogProvider.notifier).sync();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final showCost = ref.watch(showCostProvider);
    final value = ref.watch(paddyRatesProvider);
    final rows = value.value ?? const <Json>[];
    final canChange = store?.can('items', 'update') ?? false;
    final changes = _changes(rows);
    final maundKg = store?.maundKg ?? 40;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.paddyRates)),
      body: AsyncValueView<List<Json>>(
        value: value,
        onRetry: () => ref.invalidate(paddyRatesProvider),
        data: (rows) => ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
          children: [
            Text(l10n.paddyRatesHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            const SizedBox(height: Insets.sm),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: Insets.sm),
                child: AppCard(
                  padding: const EdgeInsets.all(Insets.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(row.str('name'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      [
                        l10n.paddyInStock(formatMaunds(l10n, row.qty('stockKg'), maundKg)),
                        if (showCost && row.moneyOrNull('averageCost') != null) l10n.paddyAvgCostShort(formatMoney(row.money('averageCost'))),
                      ].join(' · '),
                      style: context.text.bodySmall?.copyWith(color: context.palette.muted),
                    ),
                    const SizedBox(height: Insets.sm),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: MoneyField(key: Key('paddy-buy-${row.str('id')}'), controller: _buyOf(row), label: l10n.paddyBuyRate, enabled: canChange, onChanged: (_) => setState(() {})),
                      ),
                      const SizedBox(width: Insets.md),
                      Expanded(
                        child: MoneyField(key: Key('paddy-sell-${row.str('id')}'), controller: _sellOf(row), label: l10n.paddySellRate, enabled: canChange, onChanged: (_) => setState(() {})),
                      ),
                    ]),
                  ]),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: canChange
          ? BottomActionBar(
              child: FilledButton(key: const Key('paddy-rates-save'), onPressed: changes.isEmpty ? null : () => _save(rows), child: Text(l10n.save)),
            )
          : null,
    );
  }
}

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
