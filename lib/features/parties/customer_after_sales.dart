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
import '../../l10n/l10n.dart';
import '../warranty/claim_screens.dart' show ClaimTile;

/// How many of each a customer's page shows; the rest are counted, not listed.
const _limit = 10;

final _customerReturnsProvider = FutureProvider.autoDispose.family<PageResult<Json>, String>((ref, partyId) {
  ref.watch(changesProvider.select((c) => c['returns'] ?? 0));
  return ref.read(apiClientProvider).getPage('/sales-returns', (json) => json, query: {'partyId': partyId, 'limit': _limit});
});

final _customerClaimsProvider = FutureProvider.autoDispose.family<PageResult<Json>, String>((ref, partyId) {
  ref.watch(changesProvider.select((c) => c['warranty'] ?? 0));
  return ref.read(apiClientProvider).getPage('/warranty/claims', (json) => json, query: {'partyId': partyId, 'limit': _limit});
});

/// A customer's after-sales history on their page (RETURNS_WARRANTY_PLAN.md
/// §3.4): warranty claims with their status and promise date, and what they
/// returned and took instead. Each half shows only to roles that may read it,
/// and the claims only while the store gives warranties.
class CustomerAfterSalesSection extends ConsumerWidget {
  const CustomerAfterSalesSection({super.key, required this.partyId});
  final String partyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    final canReadReturns = store?.can('sales', 'read') ?? false;
    final canReadClaims = ref.watch(warrantyProvider) && (store?.can('warranty', 'read') ?? false);
    if (!canReadReturns && !canReadClaims) return const SizedBox.shrink();

    final l10n = context.l10n;
    final returns = canReadReturns ? ref.watch(_customerReturnsProvider(partyId)) : null;
    final claims = canReadClaims ? ref.watch(_customerClaimsProvider(partyId)) : null;
    final parts = [?returns, ?claims];

    void retry() {
      if (canReadReturns) ref.invalidate(_customerReturnsProvider(partyId));
      if (canReadClaims) ref.invalidate(_customerClaimsProvider(partyId));
    }

    final Widget body;
    if (parts.any((part) => part.isLoading && !part.hasValue)) {
      body = const SkeletonBox(height: 96);
    } else if (parts.any((part) => part.hasError)) {
      body = ErrorView(error: parts.firstWhere((part) => part.hasError).error!, compact: true, onRetry: retry);
    } else {
      final claimPage = claims?.value;
      final returnPage = returns?.value;
      final hasClaims = claimPage != null && claimPage.items.isNotEmpty;
      final hasReturns = returnPage != null && returnPage.items.isNotEmpty;
      body = !hasClaims && !hasReturns
          ? Card(child: ListTile(title: Text(canReadClaims ? l10n.noReturnsOrClaims : l10n.noReturnsYet)))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (hasClaims)
                SectionCard(
                  title: '${l10n.warrantyClaims} · ${claimPage.total}',
                  child: Column(children: [
                    for (final claim in claimPage.items) ClaimTile(claim: claim, contentPadding: EdgeInsets.zero),
                    _MoreNote(page: claimPage),
                  ]),
                ),
              if (hasClaims && hasReturns) const SizedBox(height: Insets.md),
              if (hasReturns)
                SectionCard(
                  title: '${l10n.returnsLabel} · ${returnPage.total}',
                  child: Column(children: [
                    for (final row in returnPage.items) _ReturnTile(row: row),
                    _MoreNote(page: returnPage),
                  ]),
                ),
            ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionLabel(canReadClaims ? l10n.returnsAndClaims : l10n.returnsLabel, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
      body,
    ]);
  }
}

/// One return: what came back and, on an exchange, what went out instead.
class _ReturnTile extends StatelessWidget {
  const _ReturnTile({required this.row});
  final Json row;

  static String _lines(List<Json> lines, String Function(Json) name) =>
      lines.map((line) => '${name(line)} ×${formatQuantity(line.qty('quantity'))}').join(', ');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final type = row.str('type', 'refund');
    final exchange = row.objOrNull('exchangeSale');
    final returned = _lines(row.objList('items'), (line) => line.obj('item').str('name', line.str('itemName', l10n.item)));
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: IconTile(type == 'exchange' ? AppIcons.swap : AppIcons.returns, size: 38),
      title: Text(
        '${switch (type) {
          'exchange' => l10n.returnTypeExchange,
          'warranty' => l10n.returnTypeWarranty,
          _ => l10n.returnTypeRefund,
        }} · ${row.obj('sale').str('invoiceNumber', '—')}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text([
        if (returned.isNotEmpty) returned,
        if (exchange != null) l10n.tookInstead(_lines(exchange.objList('items'), (line) => line.str('itemName', l10n.item))),
        formatDate(row.date('returnDate')),
      ].join('\n')),
      isThreeLine: exchange != null,
      trailing: MoneyText(row.money('totalRefundAmount'), style: context.text.bodyLarge),
      onTap: () => context.push('/sales-returns/${row.str('id')}'),
    );
  }
}

class _MoreNote extends StatelessWidget {
  const _MoreNote({required this.page});
  final PageResult<Json> page;

  @override
  Widget build(BuildContext context) {
    final hidden = page.total - page.items.length;
    if (hidden <= 0) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: Insets.xs),
        child: Text(context.l10n.olderNotShown(hidden), style: context.text.bodySmall),
      ),
    );
  }
}
