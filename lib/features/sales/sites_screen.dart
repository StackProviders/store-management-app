import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/pdf/site_invoice.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/search_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/paged_list.dart';
import '../../l10n/l10n.dart';
import 'sale_detail_screen.dart' show shareOrPrintInvoiceData;

/// Customer sites (NEXT_TASKS ৪৫): every place the shop sends goods to, and a
/// site's whole account: each memo with its goods, what each product comes to,
/// what was received and what is due, on one page and on one printed memo.

int _changes(Map<String, int> c) => const ['sales', 'payments', 'returns', 'parties'].fold(0, (sum, key) => sum + (c[key] ?? 0));

/// Every site of the store, the last one served first.
final sitesProvider = FutureProvider.autoDispose<List<Json>>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select(_changes));
  return (await ref.read(apiClientProvider).getJson('/modules/sites', cache: false)).objList('sites');
});

class SitesScreen extends ConsumerStatefulWidget {
  const SitesScreen({super.key});

  @override
  ConsumerState<SitesScreen> createState() => _SitesScreenState();
}

class _SitesScreenState extends ConsumerState<SitesScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Future<void> reload() => ref.refresh(sitesProvider.future);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.sites)),
      body: _Kept<List<Json>>(
        value: ref.watch(sitesProvider),
        onRetry: reload,
        data: (sites) {
          if (sites.isEmpty) {
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView(children: [EmptyState(icon: AppIcons.place, title: l10n.noSites, message: l10n.noSitesHint)]),
            );
          }
          final found = [
            for (final site in sites)
              if (matchesText(_search, [site.str('name'), site.strOrNull('partyName'), site.strOrNull('address'), site.strOrNull('partyPhone')].nonNulls.join(' '))) site,
          ];
          final due = sites.fold<Money>(0, (sum, site) => roundMoney(sum + site.money('due')));
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.sm),
              child: SearchField(hint: l10n.sitesSearchHint, voice: true, onChanged: (value) => setState(() => _search = value)),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: reload,
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: Insets.xxl),
                  itemCount: found.isEmpty ? 2 : found.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
                        child: AppCard(
                          child: Row(children: [
                            Expanded(child: Text(l10n.sitesDueInAll, style: context.text.bodyMedium?.copyWith(color: context.palette.muted))),
                            const SizedBox(width: Insets.md),
                            MoneyText(
                              due,
                              style: context.text.titleLarge?.copyWith(color: due > 0 ? context.status.danger : context.status.success),
                              weight: FontWeight.w800,
                            ),
                          ]),
                        ),
                      );
                    }
                    if (found.isEmpty) return EmptyState(icon: AppIcons.search, title: l10n.noSiteFound);
                    return _SiteRow(key: ValueKey(found[index - 1].str('id')), site: found[index - 1]);
                  },
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// [AsyncValueView] that keeps what is on screen while a change elsewhere
/// loads it again, with the search and the place the reader is at.
class _Kept<T extends Object> extends StatelessWidget {
  const _Kept({required this.value, required this.onRetry, required this.data});
  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) data;

  @override
  Widget build(BuildContext context) => switch (value.value) {
        final known? => data(known),
        null => AsyncValueView<T>(value: value, onRetry: onRetry, data: data),
      };
}

class _SiteRow extends StatelessWidget {
  const _SiteRow({super.key, required this.site});
  final Json site;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final memos = site.integer('memos');
    final due = site.money('due');
    return ListRowCard(
      child: ListTile(
        onTap: () => context.push('/sites/${site.str('id')}'),
        leading: IconTile(AppIcons.place, color: context.status.info),
        title: Text(site.str('name'), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text([
          ?site.strOrNull('partyName'),
          ?site.strOrNull('address'),
          if (memos == 0)
            l10n.siteNothingSent
          else
            [l10n.siteMemos(formatNumber(memos), formatMoney(site.money('billed'))), l10n.siteLastSale(formatDateShort(site.date('lastSaleAt')))].join(' · '),
        ].join('\n')),
        isThreeLine: true,
        trailing: memos == 0 ? null : _DueText(due: due),
      ),
    );
  }
}

class _DueText extends StatelessWidget {
  const _DueText({required this.due});
  final Money due;

  @override
  Widget build(BuildContext context) => Text(
        due > 0 ? context.l10n.dueAmount(formatMoney(due)) : context.l10n.statusPaid,
        textAlign: TextAlign.end,
        style: TextStyle(fontWeight: FontWeight.w700, color: due > 0 ? context.status.danger : context.status.success),
      );
}

// ── One site ───────────────────────────────────────────────────────────────

typedef _Scope = ({String id, String? from, String? to});

final siteStatementProvider = FutureProvider.autoDispose.family<Json, _Scope>((ref, scope) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select(_changes));
  return ref.read(apiClientProvider).getJson(
        '/modules/sites/${scope.id}/statement',
        query: {'from': ?scope.from, 'to': ?scope.to},
        cache: false,
      );
});

class SiteStatementScreen extends ConsumerStatefulWidget {
  const SiteStatementScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<SiteStatementScreen> createState() => _SiteStatementScreenState();
}

class _SiteStatementScreenState extends ConsumerState<SiteStatementScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this)..addListener(() => setState(() {}));
  DateRangeValue _range = DateRangeValue.all();

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  _Scope get _scope => (id: widget.id, from: _range.toQuery()['from'], to: _range.toQuery()['to']);

  Future<void> _output(Json account, {required bool print}) => shareOrPrintInvoiceData(
        context,
        ref,
        () async => siteInvoice(account, ref.read(storeProvider), range: _range),
        print: print,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = ref.watch(siteStatementProvider(_scope));
    final account = value.value;
    final ready = account != null && account.objList('sales').isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(account?.obj('site').str('name') ?? l10n.site),
        actions: [
          IconButton(
            tooltip: l10n.share,
            icon: const Icon(AppIcons.share),
            onPressed: ready ? () => _output(account, print: false) : null,
          ),
          IconButton(
            tooltip: l10n.print,
            icon: const Icon(AppIcons.print),
            onPressed: ready ? () => _output(account, print: true) : null,
          ),
          const SizedBox(width: Insets.sm),
        ],
      ),
      body: _Kept<Json>(
        value: value,
        onRetry: () => ref.invalidate(siteStatementProvider(_scope)),
        data: (data) {
          final sales = data.objList('sales').reversed.toList();
          final products = data.objList('products');
          final money = siteMoney(data).reversed.toList();
          final (rows, empty) = switch (_tabs.index) {
            0 => ([for (final sale in sales) _MemoCard(key: ValueKey(sale.str('id')), sale: sale)], l10n.noSiteMemos),
            1 => ([if (products.isNotEmpty) _ProductsCard(products: products)], l10n.noSiteMemos),
            _ => ([if (money.isNotEmpty) _MoneyCard(money: money)], l10n.noSitePayments),
          };
          return RefreshIndicator(
            onRefresh: () => ref.refresh(siteStatementProvider(_scope).future),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
              itemCount: 3 + (rows.isEmpty ? 1 : rows.length),
              separatorBuilder: (_, _) => const SizedBox(height: Insets.md),
              itemBuilder: (context, index) => switch (index) {
                0 => _Summary(account: data),
                1 => Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: DateRangeChip(value: _range, onChanged: (range) => setState(() => _range = range)),
                  ),
                2 => PillTabBar(
                    controller: _tabs,
                    labels: [l10n.sales, l10n.products, l10n.sitePaymentsTab],
                    badges: context.textScale > 1.2 ? null : [for (final count in [sales.length, products.length, money.length]) formatNumber(count)],
                  ),
                _ => rows.isEmpty ? EmptyState(icon: AppIcons.document, title: empty) : rows[index - 3],
              },
            ),
          );
        },
      ),
    );
  }
}

/// Whose site it is, and its money.
class _Summary extends ConsumerWidget {
  const _Summary({required this.account});
  final Json account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final totals = account.obj('totals');
    final party = account.objOrNull('party');
    final address = account.obj('site').strOrNull('address');
    final due = totals.money('due');
    final credit = totals.money('credit');
    final wholeDue = account['otherDue'] == null ? null : roundMoney(due - credit + account.money('otherDue'));
    return SectionCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (party != null)
          InkWell(
            onTap: () => context.push('/parties/${party.str('id')}'),
            child: Padding(
              padding: const EdgeInsets.only(bottom: Insets.sm),
              child: Row(children: [
                AppAvatar(label: party.str('name'), size: 40),
                const SizedBox(width: Insets.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(party.str('name'), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    if (party.strOrNull('phone') case final phone?) Text(phone, style: context.text.bodySmall),
                  ]),
                ),
                Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
              ]),
            ),
          ),
        if (address != null)
          Padding(
            padding: const EdgeInsets.only(bottom: Insets.sm),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(AppIcons.place, size: 16, color: context.palette.muted),
              const SizedBox(width: Insets.sm),
              Expanded(child: Text(address, style: context.text.bodySmall)),
            ]),
          ),
        Divider(height: Insets.md, color: context.palette.hairline),
        KeyValueRow(l10n.siteBilled, formatMoney(totals.money('billed'))),
        if (totals.money('returned') > 0) KeyValueRow(l10n.siteReturned, '- ${formatMoney(totals.money('returned'))}'),
        KeyValueRow(l10n.sitePaymentsTab, formatMoney(totals.money('received'))),
        KeyValueRow(
          l10n.due,
          null,
          valueWidget: MoneyText(
            due,
            style: context.text.titleMedium?.copyWith(color: due > 0 ? context.status.danger : context.status.success),
            weight: FontWeight.w800,
          ),
        ),
        if (credit > 0) _note(context, l10n.siteCredit(formatMoney(credit))),
        // For some days only: never let the page pass for the whole account.
        if (wholeDue != null && wholeDue > 0 && wholeDue != due) _note(context, l10n.siteWholeDue(formatMoney(wholeDue))),
      ]),
    );
  }

  Widget _note(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(top: Insets.xs),
        child: Text(text, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
      );
}

/// A name and its sum, with what there is to say about it underneath.
class _GoodsLine extends StatelessWidget {
  const _GoodsLine({required this.name, required this.amount, this.notes = const [], this.color});
  final String name;
  final String amount;
  final List<String> notes;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: context.text.bodyMedium?.copyWith(color: color)),
              for (final note in notes) Text(note, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            ]),
          ),
          const SizedBox(width: Insets.md),
          Text(amount, style: moneyStyle(context.text.bodyMedium, weight: FontWeight.w600).copyWith(color: color)),
        ]),
      );
}

String _count(Json line, [String key = 'quantity']) => [formatQuantity(line.qty(key)), ?line.strOrNull('unit')].join(' ');

/// One memo: its goods, what came back of them, and what it still owes. Opens
/// the memo.
class _MemoCard extends ConsumerWidget {
  const _MemoCard({super.key, required this.sale});
  final Json sale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final opens = ref.watch(storeProvider)?.can('sales', 'read') ?? false;
    // What came back is listed on it, so it is off what it owes here: the
    // memos then add up to the site's own due.
    final back = sale.objList('returns').fold<Money>(0, (sum, row) => roundMoney(sum + row.money('amount') - row.money('cashBack')));
    final left = roundMoney(sale.money('total') - sale.money('received') - back);
    return AppCard(
      onTap: opens ? () => context.push('/sales/${sale.str('id')}') : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sale.str('invoiceNumber'), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              Text(formatDate(sale.date('date')), style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            ]),
          ),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              MoneyText(sale.money('total'), style: context.text.titleSmall, weight: FontWeight.w800),
              if (left < 0)
                Text(
                  l10n.siteMemoOver(formatMoney(-left)),
                  textAlign: TextAlign.end,
                  style: TextStyle(fontWeight: FontWeight.w700, color: context.status.success),
                )
              else
                _DueText(due: left),
            ]),
          ),
        ]),
        Divider(height: Insets.lg, color: context.palette.hairline),
        for (final line in sale.objList('lines'))
          _GoodsLine(
            name: line.str('name'),
            amount: formatMoney(line.money('total')),
            notes: ['${_count(line)} × ${formatMoney(line.money('price'))}', ?line.strOrNull('serialNo')],
          ),
        if (sale.money('discount') > 0) _GoodsLine(name: l10n.discount, amount: '- ${formatMoney(sale.money('discount'))}'),
        if (sale.money('tax') > 0) _GoodsLine(name: l10n.tax, amount: formatMoney(sale.money('tax'))),
        for (final back in sale.objList('returns'))
          for (final line in back.objList('lines'))
            _GoodsLine(
              name: l10n.siteReturnOf(line.str('name')),
              amount: '- ${formatMoney(line.money('amount'))}',
              notes: ['${_count(line)} · ${formatDate(back.date('date'))}'],
              color: context.status.danger,
            ),
      ]),
    );
  }
}

/// What every product comes to on this site.
class _ProductsCard extends StatelessWidget {
  const _ProductsCard({required this.products});
  final List<Json> products;

  @override
  Widget build(BuildContext context) => SectionCard(
        child: Column(children: [
          for (final (i, row) in products.indexed) ...[
            if (i > 0) Divider(height: Insets.sm, color: context.palette.hairline),
            _GoodsLine(
              name: row.str('name'),
              amount: formatMoney(row.money('amount')),
              notes: [
                _count(row, 'left'),
                if (row.qty('returned') > 0) context.l10n.siteSentAndBack(formatQuantity(row.qty('quantity')), formatQuantity(row.qty('returned'))),
              ],
            ),
          ],
        ]),
      );
}

/// When the money came, the latest first.
class _MoneyCard extends StatelessWidget {
  const _MoneyCard({required this.money});
  final List<SiteMoney> money;

  @override
  Widget build(BuildContext context) => SectionCard(
        child: Column(children: [
          for (final (i, row) in money.indexed) ...[
            if (i > 0) Divider(height: Insets.sm, color: context.palette.hairline),
            _GoodsLine(
              name: row.label(context.l10n),
              amount: formatMoney(row.amount),
              notes: [formatDate(row.date)],
              color: row.amount < 0 ? context.status.danger : null,
            ),
          ],
        ]),
      );
}
