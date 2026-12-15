import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/party_labels.dart';
import '../../core/pdf/documents_pdf.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/pickers.dart';
import '../../l10n/l10n.dart';
import '../sales/sale_detail_screen.dart' show saleDetailProvider;
import '../sales/sale_modules.dart' show buildDeliveryChallanPdf;
import 'paddy_math.dart';

// Selling to a mill by the truck in a paddy shop (docs/SHOP_TYPES.md,
// NEXT_TASKS ১৭, API_CONTRACT 3.7): one memo per truck, the truck's costs,
// the mill's own weighing entered later, and each truck's profit. The server
// keeps every figure; what is worked out here is a preview.

/// One truck as the server sends it.
class PaddyTruck {
  PaddyTruck(this.json);
  final Json json;

  String get id => json.str('id');
  String get saleId => json.str('saleId');
  String get invoiceNumber => json.str('invoiceNumber');
  DateTime? get date => json.date('date');
  bool get cancelled => json.boolean('cancelled');
  String get partyName => json.str('partyName');
  String get itemName => json.str('itemName');
  String? get truckNo => json.strOrNull('truckNo');
  String? get driverName => json.strOrNull('driverName');
  String? get driverPhone => json.strOrNull('driverPhone');
  Qty get loadedKg => json.qty('loadedKg');
  int get bags => json.integer('bags');
  Money get rate => json.money('rate');
  bool get perTon => json.str('rateUnit') == 'ton';
  double get maundKg => json.qty('maundKg', 40);
  Money get fare => json.money('fare');
  bool get fareByShop => json.str('farePaidBy') == 'shop';
  Money get labour => json.money('labour');
  Money get commissionRate => json.money('commissionRate');
  Money get commission => json.money('commission');
  Qty? get millKg => json.qtyOrNull('millKg');
  Qty get millDeductKg => json.qty('millDeductKg');
  Qty? get finalKg => json.qtyOrNull('finalKg');
  Qty? get shortKg => json.qtyOrNull('shortKg');
  Money get amount => json.money('amount');
  Money get received => json.money('received');
  Money get due => json.money('due');

  /// Sent only to a role that may see what things cost.
  Money? get cost => json.moneyOrNull('cost');
  Money? get profit => json.moneyOrNull('profit');

  /// What the shop pays on this truck: the fare only when it is the shop's.
  Money get costs => truckCosts(fare: fare, fareByShop: fareByShop, labour: labour, commission: commission);

  String rateText(AppLocalizations l10n) => perTon ? l10n.paddyRateTonText(formatMoney(rate)) : l10n.paddyRateText(formatMoney(rate));
}

/// The words a truck writes into the shop's books (its expenses and the
/// mill's line on the memo), in the app's language.
Json truckLabels(AppLocalizations l10n) => {
      'fare': l10n.paddyFare,
      'labour': l10n.paddyLabour,
      'commission': l10n.paddyCommission,
      'millWeight': l10n.paddyMillWeightLine,
    };

final paddyTrucksProvider = FutureProvider.autoDispose.family<Json, String>((ref, query) async {
  ref.watch(changesProvider.select((c) => c['sales']));
  final range = Uri.splitQueryString(query);
  return ref.read(apiClientProvider).getJson('/paddy/trucks', query: range.isEmpty ? null : range);
});

final paddyTruckProvider = FutureProvider.autoDispose.family<PaddyTruck, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => c['sales']));
  final json = await ref.read(apiClientProvider).getJson('/paddy/trucks/$id');
  return PaddyTruck(json.obj('truck'));
});

/// The truck a memo went on, if it went on one. Asked only in a paddy shop.
final paddyTruckOfSaleProvider = FutureProvider.autoDispose.family<PaddyTruck?, String>((ref, saleId) async {
  ref.watch(changesProvider.select((c) => c['sales']));
  final json = await ref.read(apiClientProvider).getJson('/paddy/trucks', query: {'saleId': saleId});
  final trucks = json.objList('trucks');
  return trucks.isEmpty ? null : PaddyTruck(trucks.first);
});

// ── The list: every truck with its profit ─────────────────────────────────

class PaddyTrucksScreen extends ConsumerStatefulWidget {
  const PaddyTrucksScreen({super.key});

  @override
  ConsumerState<PaddyTrucksScreen> createState() => _PaddyTrucksScreenState();
}

class _PaddyTrucksScreenState extends ConsumerState<PaddyTrucksScreen> {
  DateRangeValue _range = DateRangeValue.all();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final showCost = ref.watch(showCostProvider);
    final query = Uri(queryParameters: _range.toQuery()).query;
    final trucks = ref.watch(paddyTrucksProvider(query));
    final canSell = (store?.can('sales', 'create') ?? false) && !(store?.isGodown ?? false);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.paddyTrucks)),
      floatingActionButton: canSell
          ? FloatingActionButton.extended(
              key: const Key('paddy-new-truck'),
              onPressed: () => context.push('/paddy/trucks/new'),
              icon: const Icon(AppIcons.transport),
              label: Text(l10n.paddyNewTruck),
            )
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, 0),
          child: Align(alignment: AlignmentDirectional.centerStart, child: DateRangeChip(value: _range, onChanged: (v) => setState(() => _range = v))),
        ),
        Expanded(
          child: AsyncValueView<Json>(
            value: trucks,
            onRetry: () => ref.invalidate(paddyTrucksProvider(query)),
            data: (data) {
              final rows = [for (final row in data.objList('trucks')) PaddyTruck(row)];
              if (rows.isEmpty) return ListView(children: [const SizedBox(height: 80), EmptyState(icon: AppIcons.transport, title: l10n.paddyNoTrucksYet)]);
              final totals = data.obj('totals');
              final maundKg = store?.maundKg ?? 40;
              final profit = showCost ? totals.moneyOrNull('profit') : null;
              return ListView(
                padding: const EdgeInsets.only(bottom: 120),
                children: [
                  SummaryStrip(
                    icon: AppIcons.transport,
                    label: profit != null ? l10n.profit : l10n.paddySaleAmount,
                    amount: profit ?? totals.money('amount'),
                    caption: '${l10n.paddyTrucksCount(formatNumber(totals.integer('count')))} · ${formatMaunds(l10n, totals.qty('loadedKg'), maundKg)}',
                  ),
                  for (final truck in rows)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
                      child: _TruckRow(truck: truck, showCost: showCost, onTap: () => context.push('/paddy/trucks/${truck.id}')),
                    ),
                ],
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _TruckRow extends StatelessWidget {
  const _TruckRow({required this.truck, required this.showCost, required this.onTap});

  final PaddyTruck truck;
  final bool showCost;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final profit = showCost ? truck.profit : null;
    final muted = context.text.bodySmall?.copyWith(color: context.palette.muted);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Insets.md),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(truck.partyName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text([truck.itemName, formatMaunds(l10n, truck.finalKg ?? truck.loadedKg, truck.maundKg), truck.rateText(l10n)].join(' · '), style: muted),
            Text([truck.invoiceNumber, formatDateShort(truck.date), ?truck.truckNo].join(' · '), style: muted),
            if (truck.cancelled) Padding(padding: const EdgeInsets.only(top: 4), child: StatusChip(l10n.paddyMemoCancelled, tone: Tone.danger)),
          ]),
        ),
        const SizedBox(width: Insets.sm),
        Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
          MoneyText(truck.amount, style: context.text.titleMedium, weight: FontWeight.w800),
          if (profit != null && !truck.cancelled)
            Text(
              '${l10n.profit} ${formatMoney(profit)}',
              style: context.text.bodySmall?.copyWith(color: profit < 0 ? context.status.danger : context.status.success, fontWeight: FontWeight.w700),
            ),
          if (truck.millKg == null && !truck.cancelled) Text(l10n.paddyEnterMillWeight, style: context.text.bodySmall?.copyWith(color: context.status.warning)),
        ]),
      ]),
    );
  }
}

// ── A new truck ───────────────────────────────────────────────────────────

class PaddyTruckFormScreen extends ConsumerStatefulWidget {
  const PaddyTruckFormScreen({super.key});

  @override
  ConsumerState<PaddyTruckFormScreen> createState() => _PaddyTruckFormScreenState();
}

class _PaddyTruckFormScreenState extends ConsumerState<PaddyTruckFormScreen> {
  Party? _mill;
  Item? _item;
  final _kg = TextEditingController();
  final _bags = TextEditingController();
  final _rate = TextEditingController();
  final _truckNo = TextEditingController();
  final _driver = TextEditingController();
  final _phone = TextEditingController();
  final _fare = TextEditingController();
  final _labour = TextEditingController();
  final _commission = TextEditingController();
  final _received = TextEditingController();
  bool _perTon = false;
  bool _fareByShop = true;
  String _method = 'cash';
  final _key = IdempotencyKey();

  @override
  void dispose() {
    for (final c in [_kg, _bags, _rate, _truckNo, _driver, _phone, _fare, _labour, _commission, _received]) {
      c.dispose();
    }
    super.dispose();
  }

  double get _maundKg => ref.read(storeProvider)?.maundKg ?? 40;
  Qty get _loaded => parseQuantity(_kg.text) ?? 0;
  Money get _amount => amountFor(_loaded, parseMoney(_rate.text), _maundKg, perTon: _perTon);

  Future<void> _pickMill() async {
    final party = await pickParty(context, type: 'customer', title: partyWords(context.l10n, ref.read(storeProvider)).customer);
    if (party != null && mounted) setState(() => _mill = party);
  }

  Future<void> _pickItem() async {
    final item = await pickItem(context, type: 'product', title: context.l10n.paddyChooseVariety);
    if (item == null || !mounted) return;
    setState(() {
      _item = item;
      // Today's selling rate, per maund.
      if (parseMoney(_rate.text) == 0 && item.salePrice > 0 && !_perTon) _rate.text = moneyInputText(item.salePrice);
    });
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (_mill == null || _item == null || _loaded <= 0 || parseMoney(_rate.text) <= 0) return showInfo(context, l10n.paddyChooseMillFirst);
    final commissionOn = ref.read(storeProvider)?.isOn('paddyCommission') ?? false;
    final body = {
      'partyId': _mill!.id,
      'itemId': _item!.id,
      'loadedKg': jsonQty(_loaded),
      if ((parseWholeNumber(_bags.text) ?? 0) > 0) 'bags': parseWholeNumber(_bags.text),
      'rate': jsonNumber(parseMoney(_rate.text)),
      'rateUnit': _perTon ? 'ton' : 'maund',
      if (_truckNo.text.trim().isNotEmpty) 'truckNo': _truckNo.text.trim(),
      if (_driver.text.trim().isNotEmpty) 'driverName': _driver.text.trim(),
      if (_phone.text.trim().isNotEmpty) 'driverPhone': _phone.text.trim(),
      'fare': jsonNumber(parseMoney(_fare.text)),
      'farePaidBy': _fareByShop ? 'shop' : 'mill',
      'labour': jsonNumber(parseMoney(_labour.text)),
      if (commissionOn) 'commissionRate': jsonNumber(parseMoney(_commission.text)),
      'receivedAmount': jsonNumber(math.min(parseMoney(_received.text), _amount)),
      'paymentMethod': _method,
      'labels': truckLabels(l10n),
    };
    String? truckId;
    final ok = await runTask(context, () async {
      final answer = Json.from(await ref.read(apiClientProvider).create('/paddy/trucks', body, idempotencyKey: _key.forBody(body)) as Map);
      truckId = answer.obj('truck').strOrNull('id');
    }, success: l10n.paddyTruckSaved);
    if (!ok || !mounted) return;
    ref.notifyChanged(['sales', 'items', 'parties', 'expenses']);
    await ref.read(catalogProvider.notifier).sync();
    if (!mounted) return;
    if (truckId == null) return context.pop();
    context.pushReplacement('/paddy/trucks/$truckId');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final words = partyWords(l10n, store);
    final maundKg = store?.maundKg ?? 40;
    final commissionOn = store?.isOn('paddyCommission') ?? false;
    final fare = parseMoney(_fare.text);
    void changed(Object _) => setState(() {});
    return Scaffold(
      appBar: AppBar(title: Text(l10n.paddyNewTruck)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 140),
        children: [
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Insets.xs),
            child: Column(children: [
              ListTile(
                key: const Key('paddy-truck-mill'),
                leading: AppAvatar(label: _mill?.name ?? words.customer, icon: _mill == null ? AppIcons.people : null, size: 44),
                title: Text(_mill?.name ?? words.chooseCustomer, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: _mill?.phone == null ? null : Text(_mill!.phone!),
                trailing: const Icon(AppIcons.chevronRight, size: 16),
                onTap: _pickMill,
              ),
              const Divider(height: 1),
              ListTile(
                key: const Key('paddy-truck-item'),
                leading: AppAvatar(label: _item?.name ?? l10n.paddyVariety, icon: _item == null ? AppIcons.grains : null, size: 44, square: true),
                title: Text(_item?.name ?? l10n.paddyChooseVariety, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: _item == null ? null : Text(l10n.paddyInStock(formatMaunds(l10n, _item!.currentStock, maundKg))),
                trailing: const Icon(AppIcons.chevronRight, size: 16),
                onTap: _pickItem,
              ),
            ]),
          ),
          const SizedBox(height: Insets.md),
          SectionCard(
            title: l10n.paddyLoadedWeight,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  flex: 3,
                  child: QtyField(
                    key: const Key('paddy-truck-kg'),
                    controller: _kg,
                    label: l10n.paddyLoadedWeight,
                    suffixText: l10n.paddyKg,
                    helperText: _loaded > 0 ? formatMaunds(l10n, _loaded, maundKg) : null,
                    onChanged: changed,
                    isRequired: true,
                  ),
                ),
                const SizedBox(width: Insets.md),
                Expanded(flex: 2, child: IntField(key: const Key('paddy-truck-bags'), controller: _bags, label: l10n.paddyBags)),
              ]),
              const SizedBox(height: Insets.md),
              ChoiceChips<bool>(
                options: const [false, true],
                selected: _perTon,
                label: (ton) => ton ? l10n.paddyPerTon : l10n.paddyPerMaund,
                onSelected: (ton) => setState(() => _perTon = ton),
              ),
              const SizedBox(height: Insets.md),
              MoneyField(key: const Key('paddy-truck-rate'), controller: _rate, label: l10n.paddyRate, onChanged: changed, isRequired: true),
              const SizedBox(height: Insets.sm),
              KeyValueRow(l10n.paddySaleAmount, formatMoney(_amount), emphasize: true),
            ]),
          ),
          const SizedBox(height: Insets.md),
          SectionCard(
            title: l10n.paddyTruckDetails,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppTextField(key: const Key('paddy-truck-no'), controller: _truckNo, label: l10n.paddyTruckNo, textCapitalization: TextCapitalization.characters),
              const SizedBox(height: Insets.md),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: AppTextField(controller: _driver, label: l10n.driverName)),
                const SizedBox(width: Insets.md),
                Expanded(child: AppTextField(controller: _phone, label: l10n.driverPhone, keyboardType: TextInputType.phone)),
              ]),
              const SizedBox(height: Insets.md),
              MoneyField(key: const Key('paddy-truck-fare'), controller: _fare, label: l10n.paddyFare, onChanged: changed),
              if (fare > 0) ...[
                const SizedBox(height: Insets.sm),
                // Chosen for each truck.
                ChoiceChips<bool>(
                  options: const [true, false],
                  selected: _fareByShop,
                  label: (shop) => shop ? l10n.paddyFareMine : l10n.paddyFareMill,
                  onSelected: (shop) => setState(() => _fareByShop = shop),
                ),
                const SizedBox(height: 4),
                Text(_fareByShop ? l10n.paddyFareOff : l10n.paddyFareNoted, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
              ],
              const SizedBox(height: Insets.md),
              MoneyField(key: const Key('paddy-truck-labour'), controller: _labour, label: l10n.paddyLabour, onChanged: changed),
              if (commissionOn) ...[
                const SizedBox(height: Insets.md),
                MoneyField(key: const Key('paddy-truck-commission'), controller: _commission, label: l10n.paddyCommissionRate, onChanged: changed),
              ],
            ]),
          ),
          const SizedBox(height: Insets.md),
          SectionCard(
            title: l10n.paddyReceivedNow,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              MoneyField(key: const Key('paddy-truck-received'), controller: _received, label: l10n.paddyReceivedNow, onChanged: changed, textInputAction: TextInputAction.done),
              if (parseMoney(_received.text) > 0) ...[
                const SizedBox(height: Insets.sm),
                ChoiceChips<String>(options: paymentMethods, selected: _method, label: paymentMethodLabel, onSelected: (v) => setState(() => _method = v)),
              ],
              const SizedBox(height: Insets.sm),
              KeyValueRow(l10n.due, formatMoney(math.max(0, roundMoney(_amount - parseMoney(_received.text))))),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton.icon(key: const Key('paddy-truck-save'), onPressed: _save, icon: const Icon(AppIcons.check), label: Text(l10n.save)),
      ),
    );
  }
}

// ── One truck: its memo, its costs, the mill's weight, its profit ─────────

class PaddyTruckScreen extends ConsumerWidget {
  const PaddyTruckScreen({super.key, required this.id});
  final String id;

  Future<void> _patch(BuildContext context, WidgetRef ref, Json body) async {
    final ok = await runTask(
      context,
      () => ref.read(apiClientProvider).patch('/paddy/trucks/$id', body: {...body, 'labels': truckLabels(context.l10n)}),
      success: context.l10n.paddyTruckUpdated,
    );
    if (!ok) return;
    ref.notifyChanged(['sales', 'parties', 'expenses']);
    ref.invalidate(paddyTruckProvider(id));
  }

  /// The mill's own weight and its cut, which fix what the mill pays for.
  Future<void> _millWeight(BuildContext context, WidgetRef ref, PaddyTruck truck) async {
    final l10n = context.l10n;
    final weight = TextEditingController(text: quantityFieldText(truck.millKg ?? 0));
    final cut = TextEditingController(text: quantityFieldText(truck.millDeductKg));
    final body = await showAppSheet<Json>(
      context,
      title: l10n.paddyMillWeightTitle,
      subtitle: l10n.paddyMillWeightHelp,
      builder: (_) => StatefulBuilder(
        builder: (sheetContext, setSheet) {
          final finalKg = math.max<double>(0, roundQty((parseQuantity(weight.text) ?? 0) - (parseQuantity(cut.text) ?? 0)));
          return Padding(
            padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.sm, Insets.xl, Insets.lg),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: QtyField(key: const Key('paddy-mill-kg'), controller: weight, label: l10n.paddyMillWeighed, suffixText: l10n.paddyKg, onChanged: (_) => setSheet(() {}), isRequired: true),
                ),
                const SizedBox(width: Insets.md),
                Expanded(child: QtyField(key: const Key('paddy-mill-cut'), controller: cut, label: l10n.paddyMillDeduct, suffixText: l10n.paddyKg, onChanged: (_) => setSheet(() {}))),
              ]),
              const SizedBox(height: Insets.md),
              KeyValueRow(l10n.paddyMillPaysFor, '${l10n.paddyKgOnly(formatQuantity(finalKg))} · ${formatMaunds(l10n, finalKg, truck.maundKg)}'),
              KeyValueRow(l10n.paddySaleAmount, formatMoney(amountFor(finalKg, truck.rate, truck.maundKg, perTon: truck.perTon)), emphasize: true),
              const SizedBox(height: Insets.lg),
              Row(children: [
                if (truck.millKg != null)
                  TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(<String, Object?>{'millKg': null}),
                    style: TextButton.styleFrom(foregroundColor: sheetContext.status.danger),
                    child: Text(l10n.paddyClearMillWeight),
                  ),
                const Spacer(),
                FilledButton(
                  key: const Key('paddy-mill-save'),
                  onPressed: () {
                    final kg = parseQuantity(weight.text) ?? 0;
                    if (kg <= 0) return showInfo(sheetContext, l10n.paddyAddWeight);
                    Navigator.of(sheetContext).pop(<String, Object?>{'millKg': jsonQty(kg), 'millDeductKg': jsonQty(parseQuantity(cut.text) ?? 0)});
                  },
                  child: Text(l10n.save),
                ),
              ]),
            ]),
          );
        },
      ),
    );
    if (body == null || !context.mounted) return;
    await _patch(context, ref, body);
  }

  /// The truck's number, driver and the shop's costs on it.
  Future<void> _details(BuildContext context, WidgetRef ref, PaddyTruck truck, {required bool commissionOn}) async {
    final l10n = context.l10n;
    final truckNo = TextEditingController(text: truck.truckNo);
    final driver = TextEditingController(text: truck.driverName);
    final phone = TextEditingController(text: truck.driverPhone);
    final fare = TextEditingController(text: moneyFieldText(truck.fare));
    final labour = TextEditingController(text: moneyFieldText(truck.labour));
    final commission = TextEditingController(text: moneyFieldText(truck.commissionRate));
    var byShop = truck.fareByShop;
    final body = await showAppSheet<Json>(
      context,
      title: l10n.paddyTruckDetails,
      builder: (_) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.sm, Insets.xl, Insets.lg),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppTextField(controller: truckNo, label: l10n.paddyTruckNo, textCapitalization: TextCapitalization.characters),
            const SizedBox(height: Insets.md),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: AppTextField(controller: driver, label: l10n.driverName)),
              const SizedBox(width: Insets.md),
              Expanded(child: AppTextField(controller: phone, label: l10n.driverPhone, keyboardType: TextInputType.phone)),
            ]),
            const SizedBox(height: Insets.md),
            MoneyField(key: const Key('paddy-edit-fare'), controller: fare, label: l10n.paddyFare),
            const SizedBox(height: Insets.sm),
            ChoiceChips<bool>(
              options: const [true, false],
              selected: byShop,
              label: (shop) => shop ? l10n.paddyFareMine : l10n.paddyFareMill,
              onSelected: (shop) => setSheet(() => byShop = shop),
            ),
            const SizedBox(height: Insets.md),
            MoneyField(key: const Key('paddy-edit-labour'), controller: labour, label: l10n.paddyLabour),
            if (commissionOn) ...[
              const SizedBox(height: Insets.md),
              MoneyField(controller: commission, label: l10n.paddyCommissionRate),
            ],
            const SizedBox(height: Insets.lg),
            FilledButton(
              key: const Key('paddy-edit-save'),
              onPressed: () => Navigator.of(sheetContext).pop(<String, Object?>{
                'truckNo': truckNo.text.trim(),
                'driverName': driver.text.trim(),
                'driverPhone': phone.text.trim(),
                'fare': jsonNumber(parseMoney(fare.text)),
                'farePaidBy': byShop ? 'shop' : 'mill',
                'labour': jsonNumber(parseMoney(labour.text)),
                if (commissionOn) 'commissionRate': jsonNumber(parseMoney(commission.text)),
              }),
              child: Text(l10n.save),
            ),
          ]),
        ),
      ),
    );
    if (body == null || !context.mounted) return;
    await _patch(context, ref, body);
  }

  /// The paper that travels with the truck: the memo's goods, the truck and its driver.
  Future<void> _challan(BuildContext context, WidgetRef ref, PaddyTruck truck, {required bool share}) async {
    final sale = await runWithProgress<Sale>(context, () => ref.read(saleDetailProvider(truck.saleId).future));
    if (sale == null || !context.mounted) return;
    final shop = ref.read(storeProvider)?.name ?? '';
    final file = 'challan-${pdfFileSlug(truck.invoiceNumber)}.pdf';
    Future<Uint8List> build() => buildDeliveryChallanPdf(
          shop: shop,
          sale: sale,
          delivery: {'vehicle': truck.truckNo, 'driverName': truck.driverName, 'driverPhone': truck.driverPhone},
        );
    if (share) {
      final bytes = await runWithProgress(context, build);
      if (bytes != null) await sharePdfBytes(bytes, file);
    } else {
      await Printing.layoutPdf(name: file, onLayout: (_) => build());
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final showCost = ref.watch(showCostProvider);
    final truck = ref.watch(paddyTruckProvider(id));
    final canChange = store?.can('sales', 'update') ?? false;
    final commissionOn = store?.isOn('paddyCommission') ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(truck.value?.truckNo ?? l10n.paddyTruck),
        actions: [
          if (truck.hasValue) ...[
            TonalIconButton(tooltip: l10n.share, icon: AppIcons.share, onPressed: () => _challan(context, ref, truck.value!, share: true)),
            const SizedBox(width: Insets.sm),
            TonalIconButton(tooltip: l10n.print, icon: AppIcons.print, onPressed: () => _challan(context, ref, truck.value!, share: false)),
            const SizedBox(width: Insets.lg),
          ],
        ],
      ),
      body: AsyncValueView<PaddyTruck>(
        value: truck,
        onRetry: () => ref.invalidate(paddyTruckProvider(id)),
        data: (t) {
          final open = canChange && !t.cancelled;
          final profit = showCost ? t.profit : null;
          return ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
            children: [
              if (t.cancelled) Padding(padding: const EdgeInsets.only(bottom: Insets.md), child: StatusChip(l10n.paddyMemoCancelled, tone: Tone.danger)),
              SectionCard(
                title: t.partyName,
                trailing: TextButton(onPressed: () => context.push('/sales/${t.saleId}'), child: Text(l10n.paddyOpenMemo)),
                child: Column(children: [
                  KeyValueRow(l10n.paddyVariety, t.itemName),
                  KeyValueRow(
                    l10n.paddyLoadedWeight,
                    [l10n.paddyKgOnly(formatQuantity(t.loadedKg)), formatMaunds(l10n, t.loadedKg, t.maundKg), if (t.bags > 0) l10n.paddyBagsCount(formatNumber(t.bags))].join(' · '),
                  ),
                  KeyValueRow(l10n.paddyRate, t.rateText(l10n)),
                  KeyValueRow(l10n.paddySaleAmount, formatMoney(t.amount), emphasize: true),
                  KeyValueRow(l10n.received, formatMoney(t.received)),
                  if (t.due > 0) KeyValueRow(l10n.due, formatMoney(t.due)),
                  KeyValueRow(l10n.date, '${t.invoiceNumber} · ${formatDate(t.date)}'),
                ]),
              ),
              const SizedBox(height: Insets.md),
              SectionCard(
                title: l10n.paddyMillWeightTitle,
                trailing: open
                    ? TextButton(key: const Key('paddy-mill-weight'), onPressed: () => _millWeight(context, ref, t), child: Text(t.millKg == null ? l10n.paddyEnterMillWeight : l10n.edit))
                    : null,
                child: t.millKg == null
                    ? Text(l10n.paddyMillNotYet, style: context.text.bodyMedium?.copyWith(color: context.palette.muted))
                    : Column(children: [
                        KeyValueRow(l10n.paddyMillWeighed, l10n.paddyKgOnly(formatQuantity(t.millKg!))),
                        if (t.millDeductKg > 0) KeyValueRow(l10n.paddyMillDeduct, '- ${l10n.paddyKgOnly(formatQuantity(t.millDeductKg))}'),
                        KeyValueRow(l10n.paddyMillPaysFor, '${l10n.paddyKgOnly(formatQuantity(t.finalKg ?? 0))} · ${formatMaunds(l10n, t.finalKg ?? 0, t.maundKg)}'),
                        if ((t.shortKg ?? 0) != 0) KeyValueRow(l10n.paddyShortWeight, l10n.paddyKgOnly(formatQuantity(t.shortKg!))),
                      ]),
              ),
              const SizedBox(height: Insets.md),
              SectionCard(
                title: l10n.paddyTruckDetails,
                trailing: open ? TextButton(key: const Key('paddy-truck-edit'), onPressed: () => _details(context, ref, t, commissionOn: commissionOn), child: Text(l10n.edit)) : null,
                child: Column(children: [
                  if (t.truckNo != null) KeyValueRow(l10n.paddyTruckNo, t.truckNo),
                  if (t.driverName != null || t.driverPhone != null) KeyValueRow(l10n.driverName, [?t.driverName, ?t.driverPhone].join(' · ')),
                  KeyValueRow(l10n.paddyFare, '${formatMoney(t.fare)} · ${t.fareByShop ? l10n.paddyFareMine : l10n.paddyFareMill}'),
                  KeyValueRow(l10n.paddyLabour, formatMoney(t.labour)),
                  if (t.commission > 0 || commissionOn) KeyValueRow(l10n.paddyCommission, formatMoney(t.commission)),
                ]),
              ),
              if (profit != null && !t.cancelled) ...[
                const SizedBox(height: Insets.md),
                SectionCard(
                  title: l10n.paddyTruckProfit,
                  child: Column(children: [
                    KeyValueRow(l10n.paddySaleAmount, formatMoney(t.amount)),
                    KeyValueRow(l10n.paddyPaddyCost, '- ${formatMoney(t.cost ?? 0)}'),
                    KeyValueRow(l10n.paddyTruckCosts, '- ${formatMoney(t.costs)}'),
                    KeyValueRow(l10n.profit, formatMoney(profit), emphasize: true),
                  ]),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
