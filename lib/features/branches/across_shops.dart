import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart' show showCostProvider;
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import 'all_shops.dart' show GroupShop;
import 'branches_screen.dart' show branchGroupProvider;

/// Plan step 5ঘ: working across the shops of a group (answers ট১–ট৭).

// ── "অন্য শাখায়" under the search (ট১, ট২) ──────────────────────────────

final otherShopsSearchProvider = FutureProvider.autoDispose.family<Json, String>((ref, q) async {
  ref.watch(activeStoreIdProvider);
  return ref.read(apiClientProvider).getJson('/branches/search', query: {'q': q}, cache: false);
});

/// What the other shops have for [query], when this shop has nothing. Prices
/// and phones only come for an owner or manager.
class OtherShopsResults extends ConsumerWidget {
  const OtherShopsResults({super.key, required this.query});
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(storeProvider)?.inGroup ?? false) || query.trim().length < 2) return const SizedBox.shrink();
    final l10n = context.l10n;
    final value = ref.watch(otherShopsSearchProvider(query.trim()));
    final data = value.value;
    if (data == null) return value.isLoading ? const Padding(padding: EdgeInsets.all(Insets.lg), child: SkeletonBox(height: 60)) : const SizedBox.shrink();
    final items = data.objList('items');
    final serials = data.objList('serials');
    final memos = data.objList('memos');
    if (items.isEmpty && serials.isEmpty && memos.isEmpty) return const SizedBox.shrink();
    final muted = context.text.bodySmall?.copyWith(color: context.palette.muted);
    String shop(Json row) => GroupShop.fromJson(row.obj('shop')).label;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionLabel(l10n.inOtherShops),
      Card(
        margin: const EdgeInsets.symmetric(horizontal: Insets.lg),
        child: Column(children: [
          for (final row in serials)
            CopyOnHold(
              text: row.str('serial'),
              child: ListTile(
                leading: const Icon(AppIcons.qrCode),
                title: Text('${row.str('serial')} · ${row.str('itemName')}'),
                subtitle: Text([
                  shop(row),
                  if (row.objOrNull('memo') case final memo?)
                    [
                      memo.str('number'),
                      formatDate(memo.date('date')),
                      ?memo.strOrNull('customerName'),
                      ?memo.strOrNull('customerPhone'),
                      if (memo.moneyOrNull('price') case final price?) formatMoney(price),
                    ].join(' · ')
                  else
                    l10n.inStockHere,
                ].join('\n')),
                isThreeLine: row.objOrNull('memo') != null,
              ),
            ),
          for (final row in items)
            ListTile(
              leading: const Icon(AppIcons.items),
              title: Text(row.strOrNull('itemCode') == null ? row.str('name') : '${row.str('name')} (${row.str('itemCode')})'),
              subtitle: Text(shop(row), style: muted),
              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(l10n.inStockCount(formatQuantity(row.qty('stock'))), style: const TextStyle(fontWeight: FontWeight.w700)),
                if (row.moneyOrNull('salePrice') case final price?) Text(formatMoney(price), style: muted),
              ]),
            ),
          for (final row in memos)
            ListTile(
              leading: const Icon(AppIcons.receipt),
              title: Text('${row.str('number')} · ${shop(row)}'),
              subtitle: Text([
                [formatDate(row.date('date')), ?row.strOrNull('customerName'), ?row.strOrNull('customerPhone')].join(' · '),
                row.strList('products').join(', '),
              ].join('\n')),
              isThreeLine: true,
              trailing: row.moneyOrNull('total') == null ? null : MoneyText(row.money('total')),
            ),
        ]),
      ),
    ]);
  }
}

// ── The report's shop (ট৩) ───────────────────────────────────────────────

/// The main store's owner picks whose sales the report shows: this shop
/// (null), one branch, or `all`.
class ReportShopChip extends ConsumerWidget {
  const ReportShopChip({super.key, required this.value, required this.onChanged});
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    if (!(store?.seesAllShops ?? false)) return const SizedBox.shrink();
    final group = ref.watch(branchGroupProvider).value;
    if (group == null || group.branches.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    final others = [group.main, ...group.branches].where((shop) => shop.id != store!.id).toList();
    return OptionFilterChip<String>(
      label: l10n.thisShop,
      icon: AppIcons.store,
      value: value,
      options: [for (final shop in others) shop.id, 'all'],
      optionLabel: (id) => id == 'all' ? l10n.allShops : others.firstWhere((shop) => shop.id == id).name,
      onChanged: onChanged,
    );
  }
}

// ── "সব শাখার বাকি নিন" (ট৫) ─────────────────────────────────────────────

/// How [amount] pays the dues, this shop first (the server does the same).
List<(Json, Money)> splitDue(List<Json> shops, Money amount) {
  var left = roundMoney(amount);
  final out = <(Json, Money)>[];
  for (final shop in shops) {
    if (left <= 0) break;
    final take = roundMoney(left < shop.money('due') ? left : shop.money('due'));
    if (take <= 0) continue;
    out.add((shop, take));
    left = roundMoney(left - take);
  }
  return out;
}

/// Opens the sheet that takes one customer's dues in every shop at once.
Future<void> collectAllDues(BuildContext context, WidgetRef ref, {required String partyId, required Json across}) async {
  final done = await showAppSheet<bool>(
    context,
    title: context.l10n.collectAllDues,
    subtitle: context.l10n.collectAllDuesHelp,
    builder: (_) => _CollectDuesForm(partyId: partyId, across: across),
  );
  if (done == true) ref.notifyChanged(['payments', 'parties']);
}

class _CollectDuesForm extends ConsumerStatefulWidget {
  const _CollectDuesForm({required this.partyId, required this.across});
  final String partyId;
  final Json across;

  @override
  ConsumerState<_CollectDuesForm> createState() => _CollectDuesFormState();
}

class _CollectDuesFormState extends ConsumerState<_CollectDuesForm> {
  late final _amount = TextEditingController(text: moneyInputText(widget.across.money('total')));
  String _method = 'cash';
  final _key = IdempotencyKey();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final amount = parseMoney(_amount.text);
    final split = splitDue(widget.across.objList('shops'), amount);
    final over = roundMoney(amount - split.fold<Money>(0, (sum, row) => sum + row.$2));
    return Padding(
      // Lined up with the sheet's title, as the other sheet forms are.
      padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.sm, Insets.xl, Insets.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        MoneyField(controller: _amount, label: l10n.amount, autofocus: true, onChanged: (_) => setState(() {})),
        const SizedBox(height: Insets.sm),
        ChoiceChips<String>(options: paymentMethods, selected: _method, label: paymentMethodLabel, onSelected: (v) => setState(() => _method = v)),
        const SizedBox(height: Insets.md),
        for (final (shop, take) in split) KeyValueRow(GroupShop.fromJson(shop).label, formatMoney(take)),
        if (over > 0) Text(l10n.moreThanAllDues(formatMoney(over)), style: context.text.bodySmall?.copyWith(color: context.status.warning)),
        const SizedBox(height: Insets.sm),
        Text(l10n.collectAllDuesDrawer, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
        const SizedBox(height: Insets.md),
        FilledButton(onPressed: split.isEmpty ? null : _submit, child: Text(l10n.collectAmount(formatMoney(amount - over)))),
      ]),
    );
  }

  Future<void> _submit() async {
    final body = {'partyId': widget.partyId, 'amount': jsonNumber(parseMoney(_amount.text)), 'paymentMethod': _method};
    final result = await runWithProgress<Json>(
      context,
      () async => Json.from(await ref.read(apiClientProvider).create('/branches/collect-dues', body, idempotencyKey: _key.forBody(body)) as Map),
    );
    if (result == null || !mounted) return;
    showSuccess(context, context.l10n.collectedAcross(formatNumber(result.objList('payments').length)));
    Navigator.of(context).pop(true);
  }
}

// ── Closing a branch (ট৬, ট৭) ────────────────────────────────────────────

/// Shows what the branch still holds, advises sending its goods first, and
/// closes it on yes. Reopening needs no preview.
Future<bool> closeOrOpenBranch(BuildContext context, WidgetRef ref, BranchStore branch) async {
  final l10n = context.l10n;
  final api = ref.read(apiClientProvider);
  if (branch.isClosed) {
    final ok = await confirmAction(context, title: l10n.reopenBranchTitle(branch.name), confirmLabel: l10n.reopenBranch);
    if (!ok || !context.mounted) return false;
    return await runWithProgress<bool>(context, () async {
          await api.patch('/branches/${branch.id}', body: {'closed': false});
          return true;
        }) ??
        false;
  }
  final preview = await runWithProgress<Json>(context, () => api.getJson('/branches/${branch.id}/close-preview', cache: false));
  if (preview == null || !context.mounted) return false;
  final stock = preview.obj('stock');
  final dues = preview.obj('customerDues');
  final payables = preview.obj('supplierPayables');
  final lines = [
    l10n.closeStockLine(formatNumber(stock.integer('products')), formatQuantity(stock.qty('quantity'))) +
        (stock.moneyOrNull('value') == null || !ref.read(showCostProvider) ? '' : ' · ${formatMoney(stock.money('value'))}'),
    l10n.closeDuesLine(formatNumber(dues.integer('count')), formatMoney(dues.money('total'))),
    l10n.closePayablesLine(formatNumber(payables.integer('count')), formatMoney(payables.money('total'))),
    '',
    if (stock.integer('products') > 0) l10n.closeSendGoodsFirst,
    l10n.closeBranchEffect,
  ];
  final ok = await confirmAction(context, title: l10n.closeBranchTitle(branch.name), message: lines.join('\n'), confirmLabel: l10n.closeBranch, destructive: true);
  if (!ok || !context.mounted) return false;
  return await runWithProgress<bool>(context, () async {
        await api.patch('/branches/${branch.id}', body: {'closed': true});
        return true;
      }) ??
      false;
}
