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
class SettleUnitsScreen extends ConsumerStatefulWidget {
  const SettleUnitsScreen({super.key, this.supplierId, this.unitId});

  /// Whose units; null for a unit whose supplier nobody knows.
  final String? supplierId;

  /// One unit to have ticked already ([unitKeyOf]).
  final String? unitId;

  @override
  ConsumerState<SettleUnitsScreen> createState() => _SettleUnitsScreenState();
}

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

  Map<String, Object> toJson(_Unit unit) => {
        unit.byClaim ? 'claimId' : 'purchaseReturnId': unit.key,
        'outcome': outcome.name,
        if (outcome == SupplierOutcome.credited) 'amount': jsonNumber(parseMoney(amount.text)),
        if (outcome == SupplierOutcome.replaced)
          'items': [
            for (final line in unit.lines)
              {
                'itemId': item?.id ?? line.str('itemId'),
                'quantity': jsonQty(quantityOf(line)),
                if (needsSerial(line)) 'serialNo': serialsIn(serialOf(line)).join(', '),
                if (charged && parseMoney(charge.text) > 0) 'costPrice': jsonNumber(parseMoney(charge.text)),
                'variantId': ?variant?.id,
              },
          ],
      };

  void dispose() {
    for (final field in [...serials.values, amount, charge]) {
      field.dispose();
    }
  }
}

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

  _Answer _answerOf(_Unit unit) => _answers.putIfAbsent(
        unit.key,
        // One unit at the supplier: that is the one this is about.
        () => _Answer()..on = unit.key == widget.unitId,
      );

  /// The units the page is about: this supplier's, or those of whoever has the
  /// one it was opened on.
  List<_Unit> _unitsOf(List<Json> rows) {
    final opened = rows.where((row) => unitKeyOf(row) == widget.unitId).firstOrNull;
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
    final goodsCame = ticked.any((unit) => _answerOf(unit).outcome == SupplierOutcome.replaced);

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.whatCameBack),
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
                    Text(l10n.tickWhatCame, style: context.text.bodyMedium),
                    for (final unit in units) ...[
                      const SizedBox(height: Insets.md),
                      _UnitCard(
                        key: _answerOf(unit).card,
                        unit: unit,
                        answer: _answerOf(unit),
                        onChanged: () => setState(() {}),
                        onPickModel: () => _pickModel(_answerOf(unit)),
                      ),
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
                onPressed: ticked.isEmpty ? null : () => _save(ticked),
                icon: const Icon(AppIcons.check),
                label: Text(ticked.isEmpty ? l10n.writeDown : l10n.writeDownCount(formatNumber(ticked.length))),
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
    required this.onChanged,
    required this.onPickModel,
  });
  final _Unit unit;
  final _Answer answer;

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
          helperText: l10n.supplierChargedHint,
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
