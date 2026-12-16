import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/qty_stepper.dart';
import '../../core/widgets/scanner.dart';
import '../../core/widgets/variant_picker.dart';
import '../../l10n/l10n.dart';
import '../returns/returns_screens.dart' show scanSerialsInto;
import 'claim_screens.dart' show claimChanges;
import 'supplier_side.dart';

/// A supplier came with goods: tick the units they answered for, say what they
/// did with each, and save the lot (NEXT_TASKS ৪৪, step 2).
///
/// The server does the rest in one write: new units into stock, the same unit
/// back to its customer or the shelf, money off the account.
///
/// With [onBill] it is a page of the purchase being written instead (step 3):
/// only replacements are ticked, and they go back to the form, which saves them
/// with the goods bought on the same memo ([pickArrivedUnits]).
class SettleUnitsScreen extends ConsumerStatefulWidget {
  const SettleUnitsScreen({super.key, this.supplierId, this.unitId, this.onBill});

  /// What the purchase already has; null when this is not for one.
  final List<ArrivedUnit>? onBill;

  /// Whose units; null for a unit whose supplier nobody knows.
  final String? supplierId;

  /// One unit to have ticked already ([unitKeyOf]).
  final String? unitId;

  @override
  ConsumerState<SettleUnitsScreen> createState() => _SettleUnitsScreenState();
}

/// A faulty unit whose replacement came on the memo being written, as the
/// purchase form shows it and sends it (`warrantyUnits`).
class ArrivedUnit {
  ArrivedUnit._(_Unit unit, _Answer answer)
      : key = unit.key,
        body = answer.arrivedJson(unit),
        title = [answer.item?.name ?? unit.first.str('itemName'), answer.variant?.label].nonNulls.join(' · '),
        quantity = unit.lines.fold<Qty>(0, (sum, line) => sum + answer.quantityOf(line)),
        serials = [for (final line in unit.lines) if (answer.needsSerial(line)) ..._Answer.serialsIn(answer.serialOf(line))],
        charge = unit.lines.fold<Money>(0, (sum, line) => roundMoney(sum + roundMoney(answer.quantityOf(line) * answer.chargeEach))),
        _item = answer.item,
        _variant = answer.variant,
        _quantity = answer.quantity,
        _chargeText = answer.charged ? answer.charge.text : null,
        _serialTexts = {for (final field in answer.serials.entries) field.key: field.value.text};

  /// [unitKeyOf] of the faulty unit.
  final String key;
  final Map<String, Object> body;

  /// What came.
  final String title;
  final Qty quantity;
  final List<String> serials;

  /// What the supplier charged for it in all, usually nothing. Part of the bill.
  final Money charge;

  // What was typed, for opening the page again.
  final Item? _item;
  final ItemVariant? _variant;
  final Qty? _quantity;
  final String? _chargeText;
  final Map<String, String> _serialTexts;
}

/// Tick the replacements [supplierId] sent with the memo being written.
/// [chosen] is what it has already. Null when the shop backed out.
Future<List<ArrivedUnit>?> pickArrivedUnits(
  BuildContext context, {
  required String supplierId,
  required List<ArrivedUnit> chosen,
}) =>
    Navigator.of(context, rootNavigator: true).push<List<ArrivedUnit>>(
      MaterialPageRoute(builder: (_) => SettleUnitsScreen(supplierId: supplierId, onBill: chosen)),
    );

/// What is settled in one piece: a claim's unit, or a return with all its lines.
class _Unit {
  _Unit(this.key) : lines = [];
  final String key;
  final List<Json> lines;

  bool get byClaim => lines.first.strOrNull('claimId') != null;
  Json get first => lines.first;
  bool get single => lines.length == 1;

  /// Someone is waiting because of it.
  String? waitingName(AppLocalizations l10n) =>
      first.boolean('customerWaiting') ? first.strOrNull('customerName') ?? l10n.customer : null;
}

/// What the shop wrote about one unit.
class _Answer {
  _Answer();

  /// As it was when the page gave [unit] to the bill.
  _Answer.of(ArrivedUnit unit)
      : on = true,
        item = unit._item,
        variant = unit._variant,
        quantity = unit._quantity,
        charged = unit._chargeText != null {
    charge.text = unit._chargeText ?? '';
    for (final MapEntry(:key, :value) in unit._serialTexts.entries) {
      serials[key] = TextEditingController(text: value);
    }
  }

  /// Its card, to scroll to when something on it is missing.
  final card = GlobalKey();
  bool on = false;
  SupplierOutcome outcome = SupplierOutcome.replaced;

  /// New serials, by the line they are for.
  final serials = <String, TextEditingController>{};
  final amount = TextEditingController();
  final charge = TextEditingController();
  bool charged = false;

  /// Another model than the one sent.
  Item? item;
  ItemVariant? variant;

  /// How many came, when fewer than were sent.
  Qty? quantity;

  /// Shown under the field it is about.
  String? error;

  TextEditingController serialOf(Json line) => serials.putIfAbsent(line.str('id'), TextEditingController.new);

  Qty quantityOf(Json line) => quantity ?? line.qty('quantity', 1);

  /// What the supplier charged for each one.
  Money get chargeEach => charged ? parseMoney(charge.text) : 0;

  bool needsSerial(Json line) => item?.serialNoTracking ?? line.boolean('serialTracked');

  static List<String> serialsIn(TextEditingController field) =>
      field.text.split(RegExp(r'[,\n]')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  /// What is missing before it can be saved, in words; null when nothing is.
  String? missing(_Unit unit, AppLocalizations l10n) => switch (outcome) {
        SupplierOutcome.replaced => unit.lines.any(
            (line) => needsSerial(line) && serialsIn(serialOf(line)).length != quantityOf(line),
          )
              ? l10n.newSerialsNeeded
              : null,
        SupplierOutcome.credited => parseMoney(amount.text) <= 0 ? l10n.enterAmount : null,
        _ => null,
      };

  /// One of `units` in `POST /warranty/stock/settle`.
  Map<String, Object> toJson(_Unit unit) => {
        unit.byClaim ? 'claimId' : 'purchaseReturnId': unit.key,
        'outcome': outcome.name,
        if (outcome == SupplierOutcome.credited) 'amount': jsonNumber(parseMoney(amount.text)),
        if (outcome == SupplierOutcome.replaced) 'items': _itemsJson(unit),
      };

  /// One of `warrantyUnits` in `POST /purchases`.
  Map<String, Object> arrivedJson(_Unit unit) => {
        unit.byClaim ? 'claimId' : 'purchaseReturnId': unit.key,
        'items': _itemsJson(unit),
      };

  List<Map<String, Object>> _itemsJson(_Unit unit) => [
        for (final line in unit.lines)
          {
            'itemId': item?.id ?? line.str('itemId'),
            'quantity': jsonQty(quantityOf(line)),
            if (needsSerial(line)) 'serialNo': serialsIn(serialOf(line)).join(', '),
            if (chargeEach > 0) 'costPrice': jsonNumber(chargeEach),
            'variantId': ?variant?.id,
          },
      ];

  void dispose() {
    for (final field in [...serials.values, amount, charge]) {
      field.dispose();
    }
  }
}

/// How many units the server writes down in one go.
const _mostAtOnce = 50;

class _SettleUnitsScreenState extends ConsumerState<SettleUnitsScreen> {
  final _answers = <String, _Answer>{};
  final _memo = TextEditingController();
  final _key = IdempotencyKey();

  @override
  void dispose() {
    for (final answer in _answers.values) {
      answer.dispose();
    }
    _memo.dispose();
    super.dispose();
  }

  bool get _forBill => widget.onBill != null;

  _Answer _answerOf(_Unit unit) => _answers.putIfAbsent(unit.key, () {
        final chosen = widget.onBill?.where((arrived) => arrived.key == unit.key).firstOrNull;
        if (chosen != null) return _Answer.of(chosen);
        // One unit at the supplier: that is the one this is about.
        return _Answer()
          ..on = widget.unitId != null &&
              (unit.key == widget.unitId || unit.lines.any((line) => line.strOrNull('purchaseReturnId') == widget.unitId));
      });

  /// The units the page is about: this supplier's, or those of whoever has the
  /// one it was opened on.
  List<_Unit> _unitsOf(List<Json> rows) {
    final unitId = widget.unitId;
    // By its claim or its return: a role that does not see claims has no claim
    // on its rows.
    final opened = unitId == null
        ? null
        : rows.where((row) => row.strOrNull('claimId') == unitId || row.strOrNull('purchaseReturnId') == unitId).firstOrNull;
    // Settled meanwhile, or not this role's to see: never somebody else's units.
    if (widget.supplierId == null && unitId != null && opened == null) return const [];
    final units = <String, _Unit>{};
    for (final row in rows) {
      if (!row.boolean('canSettle')) continue;
      if (widget.supplierId == null &&
          opened != null &&
          row.strOrNull('supplierPartyId') != opened.strOrNull('supplierPartyId')) {
        continue;
      }
      units.putIfAbsent(unitKeyOf(row), () => _Unit(unitKeyOf(row))).lines.add(row);
    }
    return units.values.toList();
  }

  Future<void> _pickModel(_Answer answer) async {
    final picked = await pickItem(context, type: 'product', title: context.l10n.gaveOtherModel);
    if (picked == null || !mounted) return;
    ItemVariant? variant;
    if (picked.countsByOption) {
      Item? full;
      await runTask(context, () async {
        full = Item.fromJson(await ref.read(apiClientProvider).getJson('/items/${picked.id}'));
      });
      if (full == null || !mounted) return;
      variant = await pickVariant(
        context,
        full!,
        storeFields: ref.read(storeProvider)?.itemSettings.customFields ?? const [],
      );
      if (variant == null || !mounted) return;
    }
    setState(() {
      answer.item = picked;
      answer.variant = variant;
      answer.error = null;
    });
  }

  Future<void> _save(List<_Unit> ticked) async {
    final l10n = context.l10n;
    if (ticked.length > _mostAtOnce) {
      showInfo(context, l10n.atMostAtOnce(formatNumber(_mostAtOnce)));
      return;
    }
    setState(() {
      for (final unit in ticked) {
        final answer = _answerOf(unit);
        answer.error = answer.missing(unit, l10n);
      }
    });
    final unfinished = ticked.where((unit) => _answerOf(unit).error != null).firstOrNull;
    if (unfinished != null) {
      final answer = _answerOf(unfinished);
      unawaited(HapticFeedback.mediumImpact());
      showInfo(context, answer.error!);
      // It may be well above or below what is on screen.
      if (answer.card.currentContext case final card?) {
        unawaited(Scrollable.ensureVisible(card, duration: const Duration(milliseconds: 300), alignment: 0.1));
      }
      return;
    }
    if (_forBill) {
      Navigator.of(context).pop([for (final unit in ticked) ArrivedUnit._(unit, _answerOf(unit))]);
      return;
    }
    final memo = _memo.text.trim();
    final body = {
      'units': [for (final unit in ticked) _answerOf(unit).toJson(unit)],
      if (memo.isNotEmpty) 'referenceNumber': memo,
    };
    var served = 0;
    final ok = await runTask(context, () async {
      final result = await ref
          .read(apiClientProvider)
          .create('/warranty/stock/settle', body, idempotencyKey: _key.forBody(body));
      served = result is Map ? Json.from(result).integer('promotedClaims') : 0;
    });
    if (!ok || !mounted) return;
    _key.reset();
    unawaited(HapticFeedback.mediumImpact());
    ref.notifyChanged(claimChanges);
    showInfo(context, served > 0 ? l10n.writtenDownServed(formatNumber(served)) : l10n.writtenDown);
    // Opened cold (a link), there is no page under this one.
    context.canPop() ? context.pop() : context.go('/warranty?pile=atSupplier');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scope = (status: 'sent', supplierId: widget.supplierId);
    final rows = ref.watch(supplierRowsProvider(scope));
    final units = _unitsOf(rows.value ?? const []);
    final ticked = [for (final unit in units) if (_answerOf(unit).on) unit];
    final name = units.firstOrNull?.first.strOrNull('supplierName');
    final goodsCame = !_forBill && ticked.any((unit) => _answerOf(unit).outcome == SupplierOutcome.replaced);

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_forBill ? l10n.warrantyGoods : l10n.whatCameBack),
          if (name != null) Text(name, style: context.text.bodySmall),
        ]),
      ),
      body: rows.hasValue
          ? units.isEmpty
              ? EmptyState(icon: AppIcons.purchase, title: l10n.nothingAtSuppliers)
              // Not a lazy list: every card must exist to be scrolled to.
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 140),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(_forBill ? l10n.tickOnThisMemo : l10n.tickWhatCame, style: context.text.bodyMedium),
                    for (final unit in units) ...[
                      const SizedBox(height: Insets.md),
                      _UnitCard(
                        key: _answerOf(unit).card,
                        unit: unit,
                        answer: _answerOf(unit),
                        forBill: _forBill,
                        onChanged: () => setState(() {}),
                        onPickModel: () => _pickModel(_answerOf(unit)),
                      ),
                    ],
                    if (_forBill) ...[
                      const SizedBox(height: Insets.lg),
                      Text(l10n.otherAnswersElsewhere, style: context.text.bodySmall),
                    ],
                    if (goodsCame) ...[
                      const SizedBox(height: Insets.lg),
                      AppTextField(
                        controller: _memo,
                        label: l10n.supplierMemoNo,
                        helperText: l10n.emptyIfNoNumber,
                        textInputAction: TextInputAction.done,
                      ),
                    ],
                  ]),
                )
          : AsyncValueView<List<Json>>(
              value: rows,
              onRetry: () => ref.invalidate(supplierRowsProvider(scope)),
              data: (_) => const SizedBox.shrink(),
            ),
      bottomNavigationBar: units.isEmpty
          ? null
          : BottomActionBar(
              child: FilledButton.icon(
                // Nothing ticked takes off the bill what was on it.
                onPressed: ticked.isEmpty && (widget.onBill ?? const []).isEmpty ? null : () => _save(ticked),
                icon: const Icon(AppIcons.check),
                label: Text(switch ((_forBill, ticked.length)) {
                  (true, 0) => l10n.addToMemo,
                  (true, final count) => l10n.addToMemoCount(formatNumber(count)),
                  (false, 0) => l10n.writeDown,
                  (false, final count) => l10n.writeDownCount(formatNumber(count)),
                }),
              ),
            ),
    );
  }
}

class _UnitCard extends StatelessWidget {
  const _UnitCard({
    super.key,
    required this.unit,
    required this.answer,
    required this.forBill,
    required this.onChanged,
    required this.onPickModel,
  });
  final _Unit unit;
  final _Answer answer;

  /// Only a replacement can be on a bill: nothing to choose.
  final bool forBill;

  /// Something on [answer] changed.
  final VoidCallback onChanged;
  final VoidCallback onPickModel;

  void _set(VoidCallback change) {
    change();
    answer.error = null;
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final late = unit.first.boolean('overdue');
    final waiting = unit.waitingName(l10n);
    final state = [
      if (late) l10n.daysLate(unit.first.integer('daysOverdue')),
      if (waiting != null) l10n.waitingFor(waiting),
    ].join(' · ');
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          checked: answer.on,
          child: InkWell(
            onTap: () => _set(() => answer.on = !answer.on),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Insets.xs, Insets.sm, Insets.lg, Insets.sm),
              child: Row(children: [
                ExcludeSemantics(child: Checkbox(value: answer.on, onChanged: (_) => _set(() => answer.on = !answer.on))),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final line in unit.lines)
                      UnitWords(row: line, late: late, state: line == unit.lines.last && state.isNotEmpty ? state : null),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        if (answer.on) ...[
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(Insets.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!forBill) ...[
                Text(l10n.whatSupplierDid, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: Insets.sm),
                ChoiceChips<SupplierOutcome>(
                  options: SupplierOutcome.values,
                  selected: answer.outcome,
                  label: (outcome) => outcome.label(l10n),
                  icon: (outcome) => outcome.icon,
                  onSelected: (outcome) => _set(() => answer.outcome = outcome),
                ),
                const SizedBox(height: Insets.md),
              ],
              ...switch (answer.outcome) {
                SupplierOutcome.replaced => _replaced(context),
                SupplierOutcome.credited => [
                    MoneyField(
                      controller: answer.amount,
                      label: l10n.amountTakenOff,
                      helperText: l10n.outcomeCreditedHint,
                      errorText: answer.error,
                      onChanged: (_) => _set(() {}),
                    ),
                  ],
                SupplierOutcome.repaired => [
                    Text(
                      waiting == null ? l10n.outcomeRepairedHint : l10n.outcomeRepairedWaitingHint(waiting),
                      style: context.text.bodySmall,
                    ),
                  ],
                SupplierOutcome.refused => [Text(l10n.outcomeRefusedHint, style: context.text.bodySmall)],
              },
              if (waiting != null &&
                  (answer.outcome == SupplierOutcome.credited || answer.outcome == SupplierOutcome.refused)) ...[
                const SizedBox(height: Insets.sm),
                CheckoutNote(icon: AppIcons.timer, color: context.status.warning, text: l10n.customerStillWaits(waiting)),
              ],
            ]),
          ),
        ],
      ]),
    );
  }

  List<Widget> _replaced(BuildContext context) {
    final l10n = context.l10n;
    final sent = unit.first.qty('quantity', 1);
    final came = answer.quantityOf(unit.first);
    final model = answer.item;
    return [
      if (model != null) ...[
        Row(children: [
          Expanded(
            child: Text(
              [model.name, answer.variant?.label].nonNulls.join(' · '),
              style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: l10n.remove,
            icon: const Icon(AppIcons.close, size: 18),
            onPressed: () => _set(() {
              answer.item = null;
              answer.variant = null;
            }),
          ),
        ]),
        const SizedBox(height: Insets.sm),
      ],
      if (unit.single && sent > 1) ...[
        Row(children: [
          Expanded(child: Text(l10n.howManyArrived, style: context.text.bodyMedium)),
          QtyStepper(
            value: came,
            onChanged: (value) => _set(() => answer.quantity = value.clamp(1, sent).toDouble()),
          ),
        ]),
        if (came < sent) Text(l10n.restNotGiven(formatQuantity(sent - came)), style: context.text.bodySmall),
        const SizedBox(height: Insets.md),
      ],
      for (final line in unit.lines)
        if (answer.needsSerial(line)) ...[
          AppTextField(
            controller: answer.serialOf(line),
            label: unit.single ? l10n.newUnitSerial : '${l10n.newUnitSerial} · ${line.str('itemName')}',
            errorText: answer.error,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => _set(() {}),
            suffix: IconButton(
              tooltip: l10n.scan,
              icon: const Icon(AppIcons.scan),
              onPressed: () async {
                final field = answer.serialOf(line);
                if (answer.quantityOf(line) > 1) {
                  await scanSerialsInto(context, field);
                } else {
                  final code = await scanOnce(context, title: l10n.scanSerialImei);
                  if (code != null) field.text = code.trim();
                }
                if (context.mounted) _set(() {});
              },
            ),
          ),
          const SizedBox(height: Insets.md),
        ],
      if (answer.charged) ...[
        MoneyField(
          controller: answer.charge,
          label: came > 1 || !unit.single ? l10n.chargedEach : l10n.supplierCharged,
          helperText: forBill ? l10n.chargeOnMemoHint : l10n.supplierChargedHint,
          onChanged: (_) => _set(() {}),
        ),
        const SizedBox(height: Insets.md),
      ],
      Text(l10n.outcomeReplacedHint, style: context.text.bodySmall),
      if ((unit.single && model == null) || !answer.charged) ...[
        const SizedBox(height: Insets.xs),
        Wrap(spacing: Insets.sm, children: [
          if (unit.single && model == null)
            ActionChip(
              avatar: const Icon(AppIcons.stockBox, size: 16),
              label: Text(l10n.gaveOtherModel),
              onPressed: onPickModel,
            ),
          if (!answer.charged)
            ActionChip(
              avatar: const Icon(AppIcons.cash, size: 16),
              label: Text(l10n.supplierCharged),
              onPressed: () => _set(() => answer.charged = true),
            ),
        ]),
      ],
    ];
  }
}
