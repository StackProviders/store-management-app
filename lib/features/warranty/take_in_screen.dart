import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/qty_stepper.dart';
import '../../core/widgets/scanner.dart';
import '../../core/widgets/variant_picker.dart';
import '../../l10n/l10n.dart';
import 'claim_screens.dart';

/// A customer is at the counter with something they bought (NEXT_TASKS ৪৪).
///
/// One page, in the order it happens: find what was sold, see whether it is
/// still covered, and choose what to do. Choosing writes everything at once —
/// the claim, the stock, the serials, the money — so the person selling never
/// has to know what a "claim" is. The server decides coverage and stock; this
/// page only shows what it said.
class TakeInScreen extends ConsumerStatefulWidget {
  const TakeInScreen({super.key, this.initialQuery, this.saleId, this.saleItemId});

  /// Text or a scanned code to look up at once.
  final String? initialQuery;

  /// Opened from an invoice, or from one line of it.
  final String? saleId;
  final String? saleItemId;

  @override
  ConsumerState<TakeInScreen> createState() => _TakeInScreenState();
}

class _TakeInScreenState extends ConsumerState<TakeInScreen> {
  late final _query = TextEditingController(text: widget.initialQuery ?? '');
  List<Json>? _units;
  Json? _selected;
  bool _canOverride = false;
  bool _searching = false;
  String? _notice;

  /// What was just written, once it is.
  ({String claimId, TakeInMove move})? _done;

  /// Only the last search's answer counts: they can arrive out of order.
  int _asked = 0;

  /// The page was opened on this one unit, so Back leaves it. One found here
  /// goes back to the search.
  bool _openedOnIt = false;

  /// Asks the same again, after it could not be asked.
  VoidCallback? _again;

  bool get _fromInvoice => widget.saleId != null || widget.saleItemId != null;

  @override
  void initState() {
    super.initState();
    if (_fromInvoice) {
      _lookup({'saleId': ?widget.saleId, 'saleItemId': ?widget.saleItemId}, open: true, first: true);
    } else if (_query.text.trim().length >= 2) {
      _lookup({'q': _query.text.trim()}, open: true, first: true);
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// [open]: go straight to the unit when it is the only one found, for a code
  /// that was scanned or entered whole. Not while someone is still typing.
  void _search(String text, {bool open = false}) {
    final q = text.trim();
    if (q.length < 2) {
      _asked++;
      setState(() {
        _units = null;
        _notice = null;
        _again = null;
        _searching = false;
      });
      return;
    }
    _lookup({'q': q}, open: open);
  }

  Future<void> _lookup(Map<String, String> query, {bool open = false, bool first = false}) async {
    final asked = ++_asked;
    if (mounted) {
      setState(() {
        _searching = true;
        _notice = null;
        _again = null;
        _selected = null;
      });
    }
    try {
      final result = await ref.read(apiClientProvider).getJson('$claimsPath/eligibility', query: query);
      if (!mounted || asked != _asked) return;
      final enabled = result.boolean('claimsEnabled', true);
      final units = enabled ? result.objList('lines') : const <Json>[];
      setState(() {
        _canOverride = result.boolean('canOverride');
        _units = units;
        _notice = !enabled
            ? context.l10n.claimsDisabled
            : units.isEmpty
                ? context.l10n.unitNotFound
                : null;
        // One answer is the answer.
        if (open && units.length == 1) {
          _selected = units.first;
          _openedOnIt = first;
        }
      });
    } catch (error) {
      if (!mounted || asked != _asked) return;
      setState(() {
        _units = null;
        _notice = errorMessage(error);
        _again = () => _lookup(query, open: open, first: first);
      });
    } finally {
      if (mounted && asked == _asked) setState(() => _searching = false);
    }
  }

  Future<void> _scan() async {
    final code = await scanOnce(context, title: context.l10n.scanSerialImei);
    if (code == null || !mounted) return;
    _query.text = code;
    await _lookup({'q': code.trim()}, open: true);
  }

  @override
  Widget build(BuildContext context) {
    final units = _units;
    final selected = _selected;
    if (_done case final done?) return TakeInDoneScreen(claimId: done.claimId, move: done.move);
    if (selected != null) {
      return UnitAtCounter(
        unit: selected,
        canOverride: _canOverride,
        onDone: (claimId, move) => setState(() => _done = (claimId: claimId, move: move)),
        onBack: _openedOnIt ? null : () => setState(() => _selected = null),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.checkWarranty)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
        children: [
          if (!_fromInvoice) ...[
            SearchField(
              controller: _query,
              hint: context.l10n.claimLookupHint,
              autofocus: _query.text.isEmpty,
              onChanged: _search,
              onSubmitted: (text) => _search(text, open: true),
              trailing: IconButton(tooltip: context.l10n.scan, icon: const Icon(AppIcons.scan), onPressed: _scan),
            ),
            const SizedBox(height: Insets.md),
          ],
          if (_searching) const InlineSpinner(),
          if (_notice != null && !_searching)
            Padding(
              padding: const EdgeInsets.all(Insets.lg),
              child: Column(children: [
                Text(_notice!, textAlign: TextAlign.center, style: TextStyle(color: context.colors.error)),
                if (_again != null) TextButton(onPressed: _again, child: Text(context.l10n.retry)),
              ]),
            ),
          if (units != null && units.isNotEmpty) ...[
            SectionLabel(context.l10n.selectTheUnit, padding: const EdgeInsets.fromLTRB(0, Insets.xs, 0, Insets.sm)),
            // What can be claimed first, what was sold without a warranty last.
            for (final unit in [...units]..sortByKey(_rank)) _UnitCard(
                unit: unit,
                onTap: () => setState(() {
                  _selected = unit;
                  _openedOnIt = false;
                }),
              ),
          ],
        ],
      ),
    );
  }

  static int _rank(Json unit) => unit.str('coverage') == 'none' ? 1 : 0;
}

extension on List<Json> {
  /// Sorts in place and keeps the server's order between equals.
  void sortByKey(int Function(Json) key) {
    final order = {for (final (i, unit) in indexed) unit: i};
    sort((a, b) => key(a) != key(b) ? key(a) - key(b) : order[a]! - order[b]!);
  }
}

/// How a unit's warranty stands, in the words used all over this page.
({String title, String? detail, Tone tone, IconData icon}) coverageWords(BuildContext context, Json unit) {
  final l10n = context.l10n;
  final days = unit.integer('daysRemaining');
  return switch (unit.str('coverage')) {
    'in_warranty' => (
        title: l10n.underWarranty,
        detail: days <= 0 ? l10n.warrantyLastDay : l10n.warrantyDaysLeft(formatNumber(days)),
        tone: Tone.success,
        icon: AppIcons.warranty,
      ),
    'out_of_warranty' => (
        title: l10n.warrantyOver,
        detail: l10n.warrantyEndedAgo(formatNumber(math.max(1, days.abs()))),
        tone: Tone.danger,
        icon: AppIcons.warning,
      ),
    _ => (title: l10n.soldWithoutWarranty, detail: null, tone: Tone.neutral, icon: AppIcons.warning),
  };
}

/// One unit the search found.
class _UnitCard extends StatelessWidget {
  const _UnitCard({required this.unit, required this.onTap});
  final Json unit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final open = unit.objOrNull('openClaim');
    final words = coverageWords(context, unit);
    final quantity = unit.qty('quantity');
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.sm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(Insets.md),
        child: Row(children: [
          IconTile(words.icon, color: toneColor(context, words.tone)),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                quantity > 1 ? '${unit.str('itemName')} × ${formatQuantity(quantity)}' : unit.str('itemName'),
                style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                [
                  if (unit.strOrNull('serialNo') != null) unit.str('serialNo'),
                  unit.str('invoiceNumber'),
                  formatDate(unit.date('invoiceDate')),
                  if (unit.strOrNull('customerName') != null) unit.str('customerName'),
                ].join(' · '),
                style: context.text.bodySmall,
              ),
              const SizedBox(height: 2),
              Text(
                open != null ? context.l10n.alreadyTakenIn(open.str('claimNumber')) : words.detail ?? words.title,
                style: context.text.labelMedium?.copyWith(
                  color: toneColor(context, open != null ? Tone.info : words.tone),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ]),
          ),
          Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
        ]),
      ),
    );
  }
}

/// What the shop chose to do, as `action.type` on `POST /warranty/claims`
/// takes it; [keep] sends none and leaves the claim open.
enum TakeInMove { replace, otherModel, later, repair, refund, refuse, keep }

/// The unit that came back: is it covered, what is wrong, what will you do.
class UnitAtCounter extends ConsumerStatefulWidget {
  const UnitAtCounter({super.key, required this.unit, required this.canOverride, required this.onDone, this.onBack});
  final Json unit;

  /// Whether this user may take a unit outside warranty (the server says).
  final bool canOverride;

  /// It is written: the claim's id and what was done.
  final void Function(String claimId, TakeInMove move) onDone;

  /// Back to the other units the search found; null leaves the page.
  final VoidCallback? onBack;

  @override
  ConsumerState<UnitAtCounter> createState() => _UnitAtCounterState();
}

class _UnitAtCounterState extends ConsumerState<UnitAtCounter> {
  final _problems = <String>{};
  final _issue = TextEditingController();
  final _accessories = TextEditingController();
  final _override = TextEditingController();
  final _key = IdempotencyKey();
  List<String> _photos = const [];
  String _priority = 'normal';
  bool _details = false;
  int _quantity = 1;

  Json get _unit => widget.unit;
  Json? get _stock => _unit.objOrNull('replacement');
  int get _available => _stock?.integer('available') ?? 0;
  bool get _covered => _unit.str('coverage') == 'in_warranty';

  /// Why nothing can be done with it here, if so.
  bool get _returned => _unit.objOrNull('openClaim') == null && _unit.integer('claimableQty') <= 0;
  bool get _blocked =>
      _unit.objOrNull('openClaim') != null || _returned || _stock == null || (!_covered && !widget.canOverride);

  @override
  void dispose() {
    _issue.dispose();
    _accessories.dispose();
    _override.dispose();
    super.dispose();
  }

  Future<void> _do(TakeInMove move) async {
    final l10n = context.l10n;
    if (!_covered && _override.text.trim().isEmpty) {
      showInfo(context, l10n.overrideReasonNeeded);
      return;
    }
    final action = await _actionFor(move);
    if (action == null && move != TakeInMove.keep) return;
    if (!mounted) return;

    final issue = [..._problems, if (_issue.text.trim().isNotEmpty) _issue.text.trim()].join(', ');
    final body = {
      'saleId': _unit.str('saleId'),
      'saleItemId': _unit.str('saleItemId'),
      if (_unit.strOrNull('serialNo') != null) 'serialNo': _unit.str('serialNo'),
      if (_quantity > 1) 'quantity': _quantity,
      if (issue.isNotEmpty) 'issue': issue,
      if (_photos.isNotEmpty) 'images': _photos,
      if (_accessories.text.trim().isNotEmpty) 'accessories': _accessories.text.trim(),
      if (_priority != 'normal') 'priority': _priority,
      if (!_covered) 'coverageOverrideReason': _override.text.trim(),
      'action': ?action,
    };
    Json? claim;
    final ok = await runTask(context, () async {
      final api = ref.read(apiClientProvider);
      final result = await api.create(claimsPath, body, idempotencyKey: _key.forBody(body));
      claim = result is Map ? Map<String, dynamic>.from(result) : const {};
    });
    if (!ok || !mounted) return;
    _key.reset();
    ref.notifyChanged(claimChanges);
    unawaited(HapticFeedback.mediumImpact());

    final id = claim!.strOrNull('id');
    if (id == null) {
      context.pop();
      return;
    }
    // A server from before `action` only opened the claim: its own page has
    // the rest.
    final settled = claim!.strOrNull('status');
    if (action != null && (settled == null || settled == 'open')) {
      context.pushReplacement('$claimsPath/$id');
      return;
    }
    widget.onDone(id, move);
  }

  /// Asks what [move] still needs, and returns it as the server takes it. Null
  /// when the shop backed out (or for [TakeInMove.keep], which needs nothing).
  Future<Map<String, Object?>?> _actionFor(TakeInMove move) async {
    switch (move) {
      case TakeInMove.replace:
        return showReplaceSheet(
          context,
          give: GiveOut(
            name: _stock!.str('itemName', _unit.str('itemName')),
            available: _available,
            serials: _stock!.strList('serials'),
          ),
          quantity: _quantity,
        );
      case TakeInMove.otherModel:
        final give = await _pickOtherModel();
        if (give == null || !mounted) return null;
        return showReplaceSheet(
          context,
          give: give,
          quantity: _quantity,
          canCharge: ref.read(storeProvider)?.can('sales', 'create') ?? false,
        );
      case TakeInMove.later:
        final picked = await askPromisedDate(context);
        if (picked == null) return null;
        return {
          'type': 'queue',
          if (picked.date != null) 'promisedDate': picked.date!.toUtc().toIso8601String(),
        };
      case TakeInMove.repair:
        return {'type': 'repair'};
      case TakeInMove.refund:
        final refund = await askRefund(context);
        return refund == null ? null : {'type': 'refund', ...refund};
      case TakeInMove.refuse:
        final reason = await askRefusal(context);
        return reason == null ? null : {'type': 'reject', 'reason': reason};
      case TakeInMove.keep:
        return null;
    }
  }

  /// Another product from the list, with what is free of it right now.
  Future<GiveOut?> _pickOtherModel() async {
    final picked = await pickItem(context, type: 'product', title: context.l10n.giveOtherModel);
    if (picked == null || !mounted) return null;
    Item? item;
    await runTask(context, () async {
      item = Item.fromJson(await ref.read(apiClientProvider).getJson('/items/${picked.id}'));
    });
    final chosen = item;
    if (chosen == null || !mounted) return null;
    ItemVariant? variant;
    if (chosen.countsByOption) {
      variant = await pickVariant(
        context,
        chosen,
        storeFields: ref.read(storeProvider)?.itemSettings.customFields ?? const [],
      );
      if (variant == null || !mounted) return null;
    }
    final free = math.max(0, chosen.currentStock - chosen.reservedStock);
    final available = (variant == null ? free : math.min(free, variant.stock)).floor();
    if (available < _quantity) {
      showInfo(context, context.l10n.giveLaterHint);
      return null;
    }
    return GiveOut(
      itemId: chosen.id,
      variantId: variant?.id,
      name: variant == null ? chosen.name : '${chosen.name} · ${variant.label}',
      available: available,
      serials: chosen.serialNoTracking ? chosen.serialsOf(variant?.id).map((s) => s.serialNo).toList() : const [],
    );
  }

  Future<void> _more(List<TakeInMove> moves) async {
    final l10n = context.l10n;
    final picked = await pickOption<TakeInMove>(
      context,
      title: l10n.otherWays,
      options: moves,
      destructive: (m) => m == TakeInMove.refuse,
      icon: (m) => switch (m) {
        TakeInMove.otherModel => AppIcons.swap,
        TakeInMove.later => AppIcons.timer,
        TakeInMove.refund => AppIcons.moneyOut,
        TakeInMove.refuse => AppIcons.xCircle,
        _ => AppIcons.stockBox,
      },
      label: (m) => switch (m) {
        TakeInMove.otherModel => l10n.giveOtherModel,
        TakeInMove.later => l10n.giveLater,
        TakeInMove.refund => l10n.refundClaim,
        TakeInMove.refuse => l10n.refuseClaim,
        _ => l10n.keepForNow,
      },
    );
    if (picked != null && mounted) await _do(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final maySettle = store?.can('warranty', 'update') ?? false;
    final mayTakeIn = store?.can('warranty', 'create') ?? false;
    final mayRefund = store?.manageAllSales ?? false;
    final claimable = _unit.integer('claimableQty');
    final enough = _available >= _quantity;
    final open = _unit.objOrNull('openClaim');
    final words = coverageWords(context, _unit);

    return PopScope(
      canPop: widget.onBack == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack?.call();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_unit.str('itemName'), maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
          children: [
            _CoverageBanner(words: words),
            const SizedBox(height: Insets.md),
            _Facts(unit: _unit),
            if (open != null) ...[
              const SizedBox(height: Insets.md),
              _Notice(
                text: l10n.alreadyTakenIn(open.str('claimNumber')),
                tone: Tone.info,
                action: l10n.openClaim(open.str('claimNumber')),
                onTap: () => context.push('$claimsPath/${open.str('id')}'),
              ),
            ] else if (_returned) ...[
              const SizedBox(height: Insets.md),
              _Notice(text: l10n.alreadyReturnedUnit, tone: Tone.warning),
            ] else if (!_covered && !widget.canOverride) ...[
              const SizedBox(height: Insets.md),
              _Notice(text: l10n.overrideManagerOnly, tone: Tone.warning),
            ] else if (!_blocked && mayTakeIn) ...[
              if (!_covered) ...[
                const SizedBox(height: Insets.md),
                SectionCard(
                  title: l10n.acceptOutsideWarranty,
                  child: AppTextField(controller: _override, label: l10n.overrideReason, maxLines: 2),
                ),
              ],
              const SizedBox(height: Insets.lg),
              _problem(context),
              if (claimable > 1 && _unit.strOrNull('serialNo') == null) ...[
                const SizedBox(height: Insets.lg),
                Row(children: [
                  Expanded(child: Text(l10n.howManyCame, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                  QtyStepper(
                    value: _quantity.toDouble(),
                    onChanged: (v) => setState(() => _quantity = v.round().clamp(1, claimable)),
                  ),
                ]),
              ],
              const SizedBox(height: Insets.lg),
              Text(l10n.whatWillYouDo, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: Insets.sm),
              if (maySettle) ...[
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(
                      child: enough
                          ? _BigChoice(
                              icon: AppIcons.swap,
                              label: l10n.swapIt,
                              hint: l10n.stockHas(formatNumber(_available)),
                              // Past its warranty a free swap is a favour, not
                              // the usual answer: no button pulls the eye then.
                              primary: _covered,
                              onTap: () => _do(TakeInMove.replace),
                            )
                          : _BigChoice(
                              icon: AppIcons.timer,
                              label: l10n.giveLater,
                              hint: l10n.giveLaterHint,
                              primary: _covered,
                              onTap: () => _do(TakeInMove.later),
                            ),
                    ),
                    const SizedBox(width: Insets.md),
                    Expanded(
                      child: _BigChoice(
                        icon: AppIcons.build,
                        label: l10n.repairIt,
                        hint: l10n.repairItHint,
                        onTap: () => _do(TakeInMove.repair),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: Insets.sm),
                Center(
                  child: TextButton.icon(
                    onPressed: () => _more([
                      TakeInMove.otherModel,
                      if (enough) TakeInMove.later,
                      if (mayRefund) TakeInMove.refund,
                      TakeInMove.keep,
                      // Outside warranty there is nothing to refuse: not
                      // taking it is the rule.
                      if (_covered) TakeInMove.refuse,
                    ]),
                    icon: const Icon(AppIcons.expandMore, size: 16),
                    label: Text(l10n.otherWays),
                  ),
                ),
              ] else
                // May take units in, not settle them: someone else decides.
                FilledButton.icon(
                  onPressed: () => _do(TakeInMove.keep),
                  icon: const Icon(AppIcons.stockBox),
                  label: Text(l10n.takeItIn),
                ),
            ],
            if (_unit.objList('pastClaims') case final past when past.isNotEmpty) ...[
              const SizedBox(height: Insets.lg),
              SectionCard(
                title: l10n.cameBackBefore,
                child: Column(children: [
                  for (final claim in past)
                    InkWell(
                      onTap: () => context.push('$claimsPath/${claim.str('id')}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: Insets.sm),
                        child: Row(children: [
                          Expanded(child: Text(claim.str('claimNumber'))),
                          StatusChip(claim.str('resolution', claim.str('status')), dense: true),
                        ]),
                      ),
                    ),
                ]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// What is wrong, by tapping; writing, photos and the rest behind one chip.
  Widget _problem(BuildContext context) {
    final l10n = context.l10n;
    final common = [l10n.problemDead, l10n.problemWeak, l10n.problemHot, l10n.problemCharge, l10n.problemBroken];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text.rich(TextSpan(
        text: l10n.whatIsWrong,
        style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        children: [TextSpan(text: ' ${l10n.fineToSkip}', style: context.text.bodySmall)],
      )),
      const SizedBox(height: Insets.sm),
      Wrap(spacing: Insets.sm, runSpacing: Insets.xs, children: [
        for (final problem in common)
          FilterChip(
            label: Text(problem),
            selected: _problems.contains(problem),
            showCheckmark: false,
            onSelected: (on) => setState(() => on ? _problems.add(problem) : _problems.remove(problem)),
          ),
        ActionChip(
          avatar: Icon(_details ? AppIcons.close : AppIcons.camera, size: 16),
          label: Text(l10n.writeOrPhoto),
          onPressed: () => setState(() => _details = !_details),
        ),
      ]),
      if (_details) ...[
        const SizedBox(height: Insets.md),
        AppTextField(controller: _issue, label: l10n.problemReported, hint: l10n.problemHint, maxLines: 2),
        const SizedBox(height: Insets.md),
        AppTextField(controller: _accessories, label: l10n.accessories, hint: l10n.accessoriesHint),
        const SizedBox(height: Insets.md),
        PhotoPickerField(
          urls: _photos,
          onChanged: (urls) => setState(() => _photos = urls),
          purpose: 'warranty',
          maxPhotos: 4,
          label: l10n.photos,
        ),
        const SizedBox(height: Insets.md),
        ChoiceChips<String>(
          label: (v) => v == 'high' ? l10n.priorityHigh : l10n.priorityNormal,
          options: const ['normal', 'high'],
          selected: _priority,
          onSelected: (v) => setState(() => _priority = v),
        ),
      ],
    ]);
  }
}

class _CoverageBanner extends StatelessWidget {
  const _CoverageBanner({required this.words});
  final ({String title, String? detail, Tone tone, IconData icon}) words;

  @override
  Widget build(BuildContext context) {
    final color = toneColor(context, words.tone);
    return AppCard(
      flat: true,
      border: false,
      color: color.withValues(alpha: context.isDark ? 0.2 : 0.12),
      child: Row(children: [
        Icon(words.icon, size: 34, color: color),
        const SizedBox(width: Insets.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(words.title, style: context.text.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w800)),
            if (words.detail != null)
              Text(words.detail!, style: context.text.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }
}

/// Who bought it, when, and on which memo.
class _Facts extends StatelessWidget {
  const _Facts({required this.unit});
  final Json unit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final serial = unit.strOrNull('serialNo');
    final who = [unit.strOrNull('customerName'), unit.strOrNull('customerPhone')].nonNulls.join(' · ');
    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.sm),
      child: Column(children: [
        if (who.isNotEmpty) KeyValueRow(l10n.customer, who),
        KeyValueRow(l10n.boughtOn, formatDate(unit.date('invoiceDate'))),
        KeyValueRow(
          l10n.invoice,
          null,
          valueWidget: InkWell(
            onTap: () => context.push('/sales/${unit.str('saleId')}'),
            child: Text(
              unit.str('invoiceNumber'),
              style: context.text.bodyMedium?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        if (serial != null) CopyOnHold(text: serial, child: KeyValueRow(l10n.serialImei, serial)),
        if (unit.strOrNull('variantLabel') case final label? when label.isNotEmpty) KeyValueRow(l10n.item, label),
      ]),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.tone, this.action, this.onTap});
  final String text;
  final Tone tone;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CheckoutNote(icon: AppIcons.warning, color: toneColor(context, tone), text: text),
        if (action != null) ...[
          const SizedBox(height: Insets.sm),
          FilledButton(onPressed: onTap, child: Text(action!)),
        ],
      ]);
}

/// One of the two answers most customers get, big enough to hit while talking.
class _BigChoice extends StatelessWidget {
  const _BigChoice({required this.icon, required this.label, required this.hint, required this.onTap, this.primary = false});
  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final brand = context.colors.primary;
    final fg = primary ? context.colors.onPrimary : context.colors.onSurface;
    return Semantics(
      button: true,
      child: AppCard(
        onTap: onTap,
        color: primary ? brand : null,
        padding: const EdgeInsets.symmetric(horizontal: Insets.sm, vertical: Insets.lg),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 30, color: primary ? fg : brand),
          const SizedBox(height: Insets.sm),
          Text(label, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: fg, fontWeight: FontWeight.w800)),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(color: primary ? fg.withValues(alpha: 0.9) : context.palette.muted),
          ),
        ]),
      ),
    );
  }
}

// ── Handing a unit out ─────────────────────────────────────────────────────

/// What goes to the customer: the same product, or ([itemId] set) another one.
class GiveOut {
  const GiveOut({required this.name, required this.available, required this.serials, this.itemId, this.variantId});
  final String name;
  final int available;

  /// Free serials to choose from; empty when the item is not tracked by serial.
  final List<String> serials;
  final String? itemId;
  final String? variantId;
}

/// Which unit goes out, and what the customer adds for a dearer one. Asked
/// even when there is nothing to fill in, because stock moves on the answer.
/// Returns the `replace` action, or null when the shop backed out.
///
/// [promised]: the unit the customer has been waiting for, handed over now.
Future<Map<String, Object?>?> showReplaceSheet(
  BuildContext context, {
  required GiveOut give,
  int quantity = 1,
  bool canCharge = false,
  bool promised = false,
}) =>
    showAppSheet<Map<String, Object?>>(
      context,
      title: promised ? context.l10n.giveToCustomer : context.l10n.swapIt,
      subtitle: quantity > 1 ? '${give.name} × ${formatNumber(quantity)}' : give.name,
      builder: (_) => _ReplaceSheet(give: give, canCharge: canCharge, promised: promised),
    );

class _ReplaceSheet extends StatefulWidget {
  const _ReplaceSheet({required this.give, required this.canCharge, required this.promised});
  final GiveOut give;
  final bool canCharge;
  final bool promised;

  @override
  State<_ReplaceSheet> createState() => _ReplaceSheetState();
}

class _ReplaceSheetState extends State<_ReplaceSheet> {
  final _serial = TextEditingController();
  final _extra = TextEditingController();
  String _method = paymentMethods.first;
  String? _error;

  bool get _tracked => widget.give.serials.isNotEmpty;

  /// The server sends the first hundred or so of a product's serials. With
  /// that many here there may be more, and one not among them is the server's
  /// to judge.
  bool get _knowsAll => widget.give.serials.length < 100;

  @override
  void dispose() {
    _serial.dispose();
    _extra.dispose();
    super.dispose();
  }

  /// The serial in stock that the box names, whatever its letter case.
  String? get _chosen {
    final typed = _serial.text.trim().toLowerCase();
    return widget.give.serials.where((s) => s.toLowerCase() == typed).firstOrNull;
  }

  Future<void> _scan() async {
    final code = await scanOnce(context, title: context.l10n.scanSerialImei);
    if (code == null || !mounted) return;
    setState(() {
      _serial.text = code.trim();
      _error = _chosen == null && _knowsAll ? context.l10n.serialNotInStock(code.trim()) : null;
    });
  }

  void _confirm() {
    final l10n = context.l10n;
    final typed = _serial.text.trim();
    final serial = _chosen ?? (_knowsAll || typed.isEmpty ? null : typed);
    if (_tracked && serial == null) {
      setState(() => _error = typed.isEmpty ? l10n.newSerialNeeded : l10n.serialNotInStock(typed));
      return;
    }
    final charge = chargeBody(parseMoney(_extra.text), _method, l10n.extraMemoLine(widget.give.name));
    Navigator.of(context).pop(<String, Object?>{
      'type': 'replace',
      'replacementItemId': ?widget.give.itemId,
      'replacementVariantId': ?widget.give.variantId,
      'replacementSerialNo': ?serial,
      'charge': ?charge,
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typed = _serial.text.trim().toLowerCase();
    final offered = _chosen != null
        ? const <String>[]
        : widget.give.serials.where((s) => s.toLowerCase().contains(typed)).take(8).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_tracked) ...[
          AppTextField(
            controller: _serial,
            label: l10n.newUnitSerial,
            errorText: _error,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() => _error = null),
            suffix: IconButton(tooltip: l10n.scan, icon: const Icon(AppIcons.scan), onPressed: _scan),
          ),
          if (offered.isNotEmpty) ...[
            const SizedBox(height: Insets.sm),
            Wrap(spacing: Insets.sm, runSpacing: Insets.xs, children: [
              for (final serial in offered)
                ActionChip(
                  label: Text(serial),
                  onPressed: () => setState(() {
                    _serial.text = serial;
                    _error = null;
                  }),
                ),
            ]),
          ],
          const SizedBox(height: Insets.md),
        ],
        if (widget.canCharge) ...[
          MoneyField(
            controller: _extra,
            label: l10n.extraFromCustomer,
            helperText: l10n.leaveEmptyIfNone,
            onChanged: (_) => setState(() {}),
          ),
          if (parseMoney(_extra.text) > 0) ...[
            const SizedBox(height: Insets.md),
            PaidByChips(selected: _method, onSelected: (value) => setState(() => _method = value)),
          ],
          const SizedBox(height: Insets.md),
        ],
        Text(widget.promised ? l10n.handOverWillDo : l10n.swapWillDo, style: context.text.bodySmall),
        const SizedBox(height: Insets.lg),
        FilledButton.icon(
          onPressed: _confirm,
          icon: Icon(widget.promised ? AppIcons.checkCircle : AppIcons.swap),
          label: Text(widget.promised ? l10n.giveToCustomer : l10n.swapIt),
        ),
      ]),
    );
  }
}

// ── Done ───────────────────────────────────────────────────────────────────

/// It is written: what happened, what comes next, and the customer's slip.
class TakeInDoneScreen extends ConsumerStatefulWidget {
  const TakeInDoneScreen({super.key, required this.claimId, required this.move});
  final String claimId;
  final TakeInMove move;

  @override
  ConsumerState<TakeInDoneScreen> createState() => _TakeInDoneScreenState();
}

class _TakeInDoneScreenState extends ConsumerState<TakeInDoneScreen> {
  late final Future<Json> _claim = ref.read(apiClientProvider).getJson('$claimsPath/${widget.claimId}');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (title, hint) = switch (widget.move) {
      TakeInMove.replace || TakeInMove.otherModel => (l10n.doneSwapped, l10n.doneSwappedHint),
      TakeInMove.repair => (l10n.doneRepair, l10n.doneRepairHint),
      TakeInMove.later => (l10n.doneLater, l10n.doneLaterHint),
      TakeInMove.refund => (l10n.doneRefund, l10n.doneSwappedHint),
      TakeInMove.refuse => (l10n.doneRefused, null),
      TakeInMove.keep => (l10n.doneKept, l10n.doneKeptHint),
    };
    final went = widget.move != TakeInMove.refuse;
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<Json>(
          future: _claim,
          builder: (context, snapshot) {
            final claim = snapshot.data;
            final charge = claim?.objOrNull('charge');
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(Insets.xl),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Icon(
                      went ? AppIcons.checkCircleFilled : AppIcons.xCircle,
                      size: 72,
                      color: went ? context.status.success : context.palette.muted,
                    ),
                    const SizedBox(height: Insets.lg),
                    Text(title, textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    if (claim != null) ...[
                      const SizedBox(height: Insets.xs),
                      Text(
                        [claim.str('itemName'), claim.str('claimNumber')].join(' · '),
                        textAlign: TextAlign.center,
                        style: context.text.bodyMedium?.copyWith(color: context.palette.muted),
                      ),
                    ],
                    if (hint != null) ...[
                      const SizedBox(height: Insets.md),
                      Text(hint, textAlign: TextAlign.center, style: context.text.bodyMedium),
                    ],
                    if (charge != null) ...[
                      const SizedBox(height: Insets.md),
                      CheckoutNote(
                        icon: AppIcons.cash,
                        color: context.status.success,
                        text: l10n.moneyOnMemo(formatMoney(charge.money('amount')), charge.str('invoiceNumber')),
                      ),
                    ],
                    const SizedBox(height: Insets.xl),
                    if (went)
                      OutlinedButton.icon(
                        onPressed: claim == null ? null : () => shareClaimSlip(context, ref, claim),
                        icon: const Icon(AppIcons.share),
                        label: Text(l10n.slipForCustomer),
                      ),
                    const SizedBox(height: Insets.sm),
                    FilledButton(
                      // Opened cold (a link), there is no page under this one.
                      onPressed: () => context.canPop() ? context.pop() : context.go('/warranty'),
                      child: Text(l10n.ok),
                    ),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
