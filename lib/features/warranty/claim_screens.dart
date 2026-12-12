import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/pdf/documents_pdf.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/scanner.dart';
import '../../l10n/l10n.dart';
import '../parties/party_screens.dart' show callPhone;

/// Warranty service: claims, the stock queue and handovers.
///
/// The server owns every rule — coverage, whether a swap is possible, the queue
/// order, the warranty the replacement carries. These screens read what it
/// decided and never recompute it (`docs/RETURNS_WARRANTY_PLAN.md`).
const _claimsPath = '/warranty/claims';

/// Status groups behind the list tabs.
enum ClaimTab {
  open('open,in_repair'),
  ready('ready_for_handover'),
  awaiting('awaiting_stock'),
  // The supplier side is its own axis: a claim settled from stock keeps its
  // own status while its broken unit is away, so filtering by status would
  // miss exactly the units the shop is chasing.
  supplier(null, supplierState: 'with_supplier'),
  closed('resolved,rejected,cancelled');

  const ClaimTab(this.statuses, {this.supplierState});
  final String? statuses;
  final String? supplierState;

  String get label => switch (this) {
        ClaimTab.open => currentL10n.filterOpen,
        ClaimTab.ready => currentL10n.filterReady,
        ClaimTab.awaiting => currentL10n.filterAwaitingStock,
        ClaimTab.supplier => currentL10n.filterWithSupplier,
        ClaimTab.closed => currentL10n.filterClosed,
      };
}

/// What the claim's defective unit is doing, said in one short chip. Empty
/// when there is nothing to recover from a supplier.
String? supplierStateLabel(BuildContext context, String state) => switch (state) {
      'to_send' => context.l10n.filterPending,
      'with_supplier' => context.l10n.filterAtSupplier,
      'received' => context.l10n.replacementReceived,
      _ => null,
    };

Tone supplierStateTone(String state) => switch (state) {
      'to_send' => Tone.info,
      'with_supplier' => Tone.warning,
      _ => Tone.success,
    };

/// Statuses where the shop still owes the customer something (server:
/// `CLAIM_ACTIVE_STATUSES`), as the comma list `GET /warranty/claims` takes.
const activeClaimStatuses = 'open,in_repair,awaiting_stock,with_supplier,ready_for_handover';

/// Whether the shop can still act on this claim.
bool _isActive(String status) => activeClaimStatuses.split(',').contains(status);

// ── List ───────────────────────────────────────────────────────────────────

class ClaimsListScreen extends ConsumerStatefulWidget {
  const ClaimsListScreen({super.key});

  @override
  ConsumerState<ClaimsListScreen> createState() => _ClaimsListScreenState();
}

class _ClaimsListScreenState extends ConsumerState<ClaimsListScreen> {
  String _search = '';
  ClaimTab? _tab;

  @override
  Widget build(BuildContext context) {
    final api = ref.read(apiClientProvider);
    final store = ref.watch(storeProvider);
    final canCreate = store?.can('warranty', 'create') ?? false;
    final live = ref.changes(['warranty', 'items']);
    final reload = Object.hash(_search, _tab);

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.warrantyService)),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              heroTag: 'new-claim',
              onPressed: () => context.push('$_claimsPath/new'),
              icon: const Icon(AppIcons.warranty),
              label: Text(context.l10n.newClaim),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
            child: SearchField(hint: context.l10n.claimLookupHint, onChanged: (v) => setState(() => _search = v)),
          ),
          FilterBar(children: [
            FilterPill(label: context.l10n.all, active: _tab == null, onTap: () => setState(() => _tab = null)),
            for (final tab in ClaimTab.values)
              FilterPill(label: tab.label, active: _tab == tab, onTap: () => setState(() => _tab = tab)),
          ]),
          Expanded(
            child: PagedListView<Json>(
              reloadKey: reload,
              liveKey: live,
              header: _ClaimsSummary(reloadKey: Object.hash(reload, live)),
              fetch: (offset, limit) => api.getPage(
                _claimsPath,
                (j) => j,
                query: {
                  'search': _search,
                  if (_tab?.statuses != null) 'status': _tab!.statuses,
                  if (_tab?.supplierState != null) 'supplierState': _tab!.supplierState,
                  'offset': offset,
                  'limit': limit,
                },
              ),
              empty: EmptyState(
                icon: AppIcons.warranty,
                title: context.l10n.noClaimsYet,
                message: context.l10n.claimsEmptyHint,
                action: canCreate
                    ? FilledButton.icon(
                        onPressed: () => context.push('$_claimsPath/new'),
                        icon: const Icon(AppIcons.scan),
                        label: Text(context.l10n.startClaim),
                      )
                    : null,
              ),
              itemBuilder: (context, row, _) => ClaimTile(claim: row),
            ),
          ),
        ],
      ),
    );
  }
}

/// One claim in a list: unit, claim number, customer, status and promise date.
/// Also shown on the item and customer screens.
class ClaimTile extends StatelessWidget {
  const ClaimTile({super.key, required this.claim, this.contentPadding});
  final Json claim;

  /// Zero inside a card; the list default otherwise.
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context) {
    final status = claim.str('status');
    final who = claim.strOrNull('customerName') ?? claim.strOrNull('customerPhone') ?? context.l10n.customer;
    final promised = claim.date('promisedDate');
    final overdue = promised != null && _isActive(status) && promised.isBefore(DateTime.now());
    final supplierState = claim.str('supplierState', 'none');
    // On an active claim the status already says what to do; the second chip
    // is for the supplier side a closed claim would otherwise hide.
    final supplierLabel =
        _isActive(status) && supplierState != 'with_supplier' ? null : supplierStateLabel(context, supplierState);

    return ListTile(
      contentPadding: contentPadding,
      leading: CircleAvatar(
        backgroundColor: toneColor(context, toneFor(status)).withValues(alpha: 0.14),
        child: Icon(status == 'ready_for_handover' ? AppIcons.checkCircle : AppIcons.warranty,
            color: toneColor(context, toneFor(status))),
      ),
      title: Text(claim.str('itemName'), style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        '${claim.str('claimNumber')} · $who · ${formatDate(claim.date('createdAt'))}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          StatusChip(status, dense: true),
          // A claim settled from stock reads "Resolved" for the customer while
          // its broken unit is still the shop's to recover. Say where it is,
          // or the work looks finished when it is not.
          if (supplierLabel != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: StatusChip(
                supplierState,
                label: supplierLabel,
                tone: supplierStateTone(supplierState),
                dense: true,
              ),
            )
          else if (overdue)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: StatusChip('overdue', label: context.l10n.overdueLabel, dense: true),
            )
          else if (promised != null && _isActive(status))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(formatDate(promised), style: context.text.bodySmall),
            ),
        ],
      ),
      onTap: () => context.push('$_claimsPath/${claim.str('id')}'),
    );
  }
}

final _claimsSummaryProvider = FutureProvider.autoDispose.family<Json, Object>((ref, _) {
  return ref.read(apiClientProvider).getJson('$_claimsPath/summary');
});

class _ClaimsSummary extends ConsumerWidget {
  const _ClaimsSummary({required this.reloadKey});
  final Object reloadKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(_claimsSummaryProvider(reloadKey));
    return summary.maybeWhen(
      orElse: () => const SizedBox(height: Insets.sm),
      data: (data) {
        final ready = data.integer('readyForHandover');
        final waiting = data.integer('awaitingStock') + data.integer('withSupplier');
        final overdue = data.integer('overdue');
        if (ready == 0 && waiting == 0 && overdue == 0) return const SizedBox(height: Insets.sm);
        return Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
          child: Row(children: [
            Expanded(
              child: KpiCard(
                label: context.l10n.readyToHandOver,
                value: Text('$ready', style: moneyStyle(context.text.headlineSmall)),
                icon: AppIcons.checkCircle,
                tone: ready > 0 ? Tone.success : Tone.neutral,
              ),
            ),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: KpiCard(
                label: context.l10n.filterAwaitingStock,
                value: Text('$waiting', style: moneyStyle(context.text.headlineSmall)),
                icon: AppIcons.timer,
                tone: waiting > 0 ? Tone.warning : Tone.neutral,
              ),
            ),
            if (overdue > 0) ...[
              const SizedBox(width: Insets.sm),
              Expanded(
                child: KpiCard(
                  label: context.l10n.overdueLabel,
                  value: Text('$overdue', style: moneyStyle(context.text.headlineSmall)),
                  icon: AppIcons.warning,
                  tone: Tone.danger,
                ),
              ),
            ],
          ]),
        );
      },
    );
  }
}

// ── New claim: find the unit, check coverage, open ─────────────────────────

class NewClaimScreen extends ConsumerStatefulWidget {
  const NewClaimScreen({super.key, this.initialQuery});
  final String? initialQuery;

  @override
  ConsumerState<NewClaimScreen> createState() => _NewClaimScreenState();
}

class _NewClaimScreenState extends ConsumerState<NewClaimScreen> {
  late final _query = TextEditingController(text: widget.initialQuery ?? '');
  final _issue = TextEditingController();
  final _accessories = TextEditingController();
  final _override = TextEditingController();
  final _key = IdempotencyKey();

  List<Json>? _lines;
  Json? _selected;

  /// Whether this user may accept a unit outside warranty (the server says).
  bool _canOverride = false;
  List<String> _photos = const [];
  String _priority = 'normal';
  bool _searching = false;
  String? _notFound;

  @override
  void dispose() {
    _query.dispose();
    _issue.dispose();
    _accessories.dispose();
    _override.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if ((widget.initialQuery ?? '').trim().length >= 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _lookup());
    }
  }

  Future<void> _lookup() async {
    final q = _query.text.trim();
    if (q.length < 2) return;
    setState(() {
      _searching = true;
      _notFound = null;
      _selected = null;
    });
    try {
      final result = await ref.read(apiClientProvider).getJson('$_claimsPath/eligibility', query: {'q': q});
      if (!mounted) return;
      final enabled = result.boolean('claimsEnabled', true);
      final lines = enabled ? result.objList('lines') : const <Json>[];
      setState(() {
        _canOverride = result.boolean('canOverride');
        _lines = lines;
        _notFound = !enabled
            ? context.l10n.claimsDisabled
            : lines.isEmpty
                ? context.l10n.unitNotFound
                : null;
        // One candidate this user can open a claim on: skip the picking step.
        if (lines.length == 1 && canOpenClaimOn(lines.first, canOverride: _canOverride)) _selected = lines.first;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _lines = null;
        _notFound = errorMessage(error);
      });
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  bool get _needsOverride => _selected != null && _selected!.str('coverage') != 'in_warranty';

  Future<void> _submit() async {
    final line = _selected;
    if (line == null) return;
    if (_needsOverride && _override.text.trim().isEmpty) {
      showInfo(context, context.l10n.overrideReasonNeeded);
      return;
    }

    final body = {
      'saleId': line.str('saleId'),
      'saleItemId': line.str('saleItemId'),
      if (line.strOrNull('serialNo') != null) 'serialNo': line.str('serialNo'),
      // Optional: a scanned unit with a serial often needs no words.
      if (_issue.text.trim().isNotEmpty) 'issue': _issue.text.trim(),
      if (_photos.isNotEmpty) 'images': _photos,
      if (_accessories.text.trim().isNotEmpty) 'accessories': _accessories.text.trim(),
      if (_priority != 'normal') 'priority': _priority,
      if (_needsOverride) 'coverageOverrideReason': _override.text.trim(),
    };

    Json? created;
    final ok = await runTask(
      context,
      () async {
        final result = await ref.read(apiClientProvider).create(_claimsPath, body, idempotencyKey: _key.forBody(body));
        created = result is Map ? Map<String, dynamic>.from(result) : null;
      },
    );
    if (!ok || !mounted) return;
    _key.reset();
    ref.notifyChanged(['warranty', 'items', 'sales']);

    final id = created?.strOrNull('id');
    final number = created?.str('claimNumber') ?? '';
    showSuccess(context, context.l10n.claimOpened(number));
    if (id == null) {
      context.pop();
      return;
    }

    // Straight on to the decision the shop came here to make.
    await _resolveNow(context, ref, claimId: id, replacement: line.objOrNull('replacement'));
    if (!mounted) return;
    // Leave this screen behind: Back from the claim goes to the list.
    context.pop();
    await context.push('$_claimsPath/$id');
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.newClaim)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 140),
        children: [
          TextField(
            controller: _query,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _lookup(),
            decoration: InputDecoration(
              labelText: context.l10n.claimLookupHint,
              prefixIcon: const Icon(AppIcons.search),
              suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: context.l10n.scan,
                  icon: const Icon(AppIcons.scan),
                  onPressed: () async {
                    final code = await scanOnce(context, title: context.l10n.scanSerialImei);
                    if (code != null) {
                      _query.text = code;
                      await _lookup();
                    }
                  },
                ),
                IconButton(tooltip: context.l10n.find, icon: const Icon(AppIcons.arrowForward), onPressed: _lookup),
              ]),
            ),
          ),
          if (_searching)
            const InlineSpinner(),
          if (_notFound != null)
            Padding(
              padding: const EdgeInsets.all(Insets.lg),
              child: Text(_notFound!, style: TextStyle(color: context.colors.error)),
            ),
          // Several units, or one this user cannot open a claim on (it still
          // shows, with the reason).
          if (_lines != null && _lines!.isNotEmpty && selected == null) ...[
            SectionLabel(context.l10n.selectTheUnit, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm)),
            for (final line in _lines!)
              _CandidateCard(
                line: line,
                canOpen: canOpenClaimOn(line, canOverride: _canOverride),
                onPick: () => setState(() => _selected = line),
              ),
          ],
          if (selected != null) ...[
            const SizedBox(height: Insets.md),
            _CoverageCard(
              line: selected,
              onChange: _lines != null && _lines!.length > 1 ? () => setState(() => _selected = null) : null,
            ),
            const SizedBox(height: Insets.lg),
            AppTextField(
              controller: _issue,
              label: context.l10n.problemReported,
              hint: context.l10n.problemHint,
              maxLines: 3,
            ),
            const SizedBox(height: Insets.md),
            AppTextField(
              controller: _accessories,
              label: context.l10n.accessories,
              hint: context.l10n.accessoriesHint,
            ),
            const SizedBox(height: Insets.md),
            PhotoPickerField(
              urls: _photos,
              onChanged: (urls) => setState(() => _photos = urls),
              purpose: 'warranty',
              maxPhotos: 4,
              label: context.l10n.photos,
            ),
            const SizedBox(height: Insets.md),
            ChoiceChips<String>(
              label: (v) => v == 'high' ? context.l10n.priorityHigh : context.l10n.priorityNormal,
              options: const ['normal', 'high'],
              selected: _priority,
              onSelected: (v) => setState(() => _priority = v),
            ),
            if (_needsOverride) ...[
              const SizedBox(height: Insets.lg),
              SectionCard(
                title: context.l10n.acceptOutsideWarranty,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.l10n.overrideManagerOnly, style: context.text.bodySmall),
                  const SizedBox(height: Insets.sm),
                  AppTextField(controller: _override, label: context.l10n.overrideReason, maxLines: 2),
                ]),
              ),
            ],
          ],
        ],
      ),
      bottomNavigationBar: selected == null
          ? null
          : BottomActionBar(
              child: Row(children: [
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(selected.str('itemName'), style: context.text.labelMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    StatusChip(selected.str('coverage'), dense: true),
                  ]),
                ),
                const SizedBox(width: Insets.sm),
                FilledButton(onPressed: _submit, child: Text(context.l10n.openClaimAction)),
              ]),
            ),
    );
  }
}

/// Whether a claim can be opened on an eligibility [line] by this user: a
/// covered unit always; one outside warranty only by someone the server lets
/// accept it with a reason. A unit with an open claim, or one already returned,
/// never.
bool canOpenClaimOn(Json line, {required bool canOverride}) {
  if (line.boolean('canClaim')) return true;
  if (line.objOrNull('openClaim') != null || line.integer('claimableQty') <= 0) return false;
  return line.str('coverage') != 'in_warranty' && canOverride;
}

class _CandidateCard extends StatelessWidget {
  const _CandidateCard({required this.line, required this.canOpen, required this.onPick});
  final Json line;
  final bool canOpen;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final openClaim = line.objOrNull('openClaim');
    return Card(
      margin: const EdgeInsets.only(bottom: Insets.sm),
      child: ListTile(
        enabled: canOpen || openClaim != null,
        title: Text(line.str('itemName'), style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          [
            line.str('invoiceNumber'),
            if (line.strOrNull('serialNo') != null) line.str('serialNo'),
            formatDate(line.date('invoiceDate')),
            if (line.strOrNull('blockedReason') != null) line.str('blockedReason'),
          ].join(' · '),
          maxLines: 3,
        ),
        trailing: openClaim != null
            ? StatusChip(openClaim.str('status'), dense: true)
            : StatusChip(line.str('coverage'), dense: true),
        // A unit already under a claim opens that claim instead.
        onTap: openClaim != null ? () => context.push('$_claimsPath/${openClaim.str('id')}') : onPick,
      ),
    );
  }
}

class _CoverageCard extends StatelessWidget {
  const _CoverageCard({required this.line, this.onChange});
  final Json line;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final coverage = line.str('coverage');
    final days = line.integer('daysRemaining');
    final tone = toneFor(coverage);
    final color = toneColor(context, tone);
    final replacement = line.objOrNull('replacement');

    return SectionCard(
      title: context.l10n.coverage,
      trailing: onChange == null
          ? null
          : TextButton(onPressed: onChange, child: Text(context.l10n.selectTheUnit)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(coverage == 'in_warranty' ? AppIcons.shieldStar : AppIcons.warning, color: color),
          const SizedBox(width: Insets.sm),
          Expanded(
            child: Text(
              switch (coverage) {
                'in_warranty' => context.l10n.coveredDaysLeft(days),
                'out_of_warranty' => context.l10n.warrantyEndedDaysAgo(days.abs()),
                _ => context.l10n.soldWithoutWarranty,
              },
              style: context.text.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ]),
        const Divider(height: Insets.lg),
        KeyValueRow(context.l10n.item, line.str('itemName')),
        if (line.strOrNull('serialNo') != null) CopyOnHold(text: line.str('serialNo'), child: KeyValueRow(context.l10n.serialNo(line.str('serialNo')), null)),
        KeyValueRow(context.l10n.invoice, line.str('invoiceNumber')),
        KeyValueRow(context.l10n.sold, formatDate(line.date('invoiceDate'))),
        if (line.integer('warrantyDays') > 0)
          KeyValueRow(
            context.l10n.warranty,
            line.str('warrantyLabel', context.l10n.daysCount(line.integer('warrantyDays'))),
          ),
        if (line.strOrNull('expiryDate') != null)
          KeyValueRow(context.l10n.expires, formatDate(line.date('expiryDate'))),
        KeyValueRow(
          context.l10n.customer,
          [line.strOrNull('customerName'), line.strOrNull('customerPhone')].whereType<String>().join(' · '),
        ),
        if (replacement != null) ...[
          const Divider(height: Insets.lg),
          _StockLine(replacement: replacement),
        ],
      ]),
    );
  }
}

class _StockLine extends StatelessWidget {
  const _StockLine({required this.replacement});
  final Json replacement;

  @override
  Widget build(BuildContext context) {
    final available = replacement.integer('available');
    final reserved = replacement.qty('reservedStock');
    final waiting = replacement.integer('waitingAhead');
    final tone = available > 0 ? Tone.success : Tone.warning;

    return Row(children: [
      Icon(available > 0 ? AppIcons.warehouse : AppIcons.timer, color: toneColor(context, tone), size: 20),
      const SizedBox(width: Insets.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            context.l10n.availableNow(available),
            style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: toneColor(context, tone)),
          ),
          if (reserved > 0 || waiting > 0)
            Text(
              [
                if (reserved > 0) context.l10n.reservedForClaims(formatQuantity(reserved)),
                if (waiting > 0) context.l10n.waitingAhead(waiting),
              ].join(' · '),
              style: context.text.bodySmall,
            ),
        ]),
      ),
    ]);
  }
}

// ── Resolving a claim ──────────────────────────────────────────────────────

/// Right after a claim is opened: what the shop does with it now. Replace it
/// on the spot when there is free stock, otherwise wait for stock; send it for
/// repair; or leave it open and decide on the claim page.
Future<void> _resolveNow(
  BuildContext context,
  WidgetRef ref, {
  required String claimId,
  required Json? replacement,
}) async {
  final available = replacement?.integer('available') ?? 0;
  final l10n = context.l10n;
  final picked = await pickOption<String>(
    context,
    title: l10n.claimNextStep,
    options: [if (available > 0) 'replace' else 'queue', 'repair', 'later'],
    icon: (o) => switch (o) {
      'replace' => AppIcons.checkCircle,
      'queue' => AppIcons.timer,
      'repair' => AppIcons.build,
      _ => AppIcons.arrowForward,
    },
    label: (o) => switch (o) {
      'replace' => '${l10n.replaceNow} · ${l10n.availableNow(available)}',
      'queue' => l10n.queueForStock,
      'repair' => l10n.startRepair,
      _ => l10n.decideLater,
    },
  );
  if (!context.mounted) return;
  switch (picked) {
    case 'replace':
      final serial = await _pickReplacementSerial(context, replacement);
      if (serial.cancelled || !context.mounted) return;
      await _claimAction(
        context,
        ref,
        claimId: claimId,
        action: 'replace',
        body: {if (serial.serial != null) 'replacementSerialNo': serial.serial},
        success: context.l10n.replacementHandedOver,
      );
    case 'queue':
      await _queue(context, ref, claimId: claimId);
    case 'repair':
      await _repair(context, ref, claimId, done: false);
  }
}

/// A chosen serial, "any unit", or a dismissed sheet.
class _SerialChoice {
  const _SerialChoice(this.serial, {this.cancelled = false});
  final String? serial;
  final bool cancelled;
  static const _SerialChoice any = _SerialChoice(null);
  static const _SerialChoice dismissed = _SerialChoice(null, cancelled: true);
}

/// The "scan instead" row of the serial picker (no serial looks like this).
const _scanSerial = '<scan>';

/// Serial-tracked items need the exact unit: scan it, or pick it from the free
/// ones. Everything else goes out as "any unit". The server checks a scanned
/// serial belongs to the item and is free.
Future<_SerialChoice> _pickReplacementSerial(BuildContext context, Json? replacement) async {
  final serials = replacement?.strList('serials') ?? const <String>[];
  if (serials.isEmpty) return _SerialChoice.any;
  final picked = await pickOption<String>(
    context,
    title: context.l10n.pickSerial,
    options: [_scanSerial, ...serials],
    label: (s) => s == _scanSerial ? context.l10n.scanSerialImei : s,
    icon: (s) => s == _scanSerial ? AppIcons.scan : AppIcons.barcode,
  );
  if (picked == null || !context.mounted) return _SerialChoice.dismissed;
  if (picked != _scanSerial) return _SerialChoice(picked);
  final code = (await scanOnce(context, title: context.l10n.scanSerialImei))?.trim();
  if (code == null || code.isEmpty) return _SerialChoice.dismissed;
  return _SerialChoice(code);
}

/// One POST to `/warranty/claims/:id/<action>`, with its own idempotency key.
Future<bool> _claimAction(
  BuildContext context,
  WidgetRef ref, {
  required String claimId,
  required String action,
  required Map<String, dynamic> body,
  String? success,
}) async {
  final ok = await runTask(
    context,
    () => ref.read(apiClientProvider).create('$_claimsPath/$claimId/$action', body),
    success: success,
  );
  if (ok) ref.notifyChanged(['warranty', 'items', 'sales', 'purchases', 'returns', 'parties', 'notifications']);
  return ok;
}

// ── Detail ────────────────────────────────────────────────────────────────

final _claimProvider = FutureProvider.autoDispose.family<Json, String>((ref, id) {
  ref.watch(changesProvider.select((c) => c['warranty'] ?? 0));
  return ref.read(apiClientProvider).getJson('$_claimsPath/$id');
});

class ClaimDetailScreen extends ConsumerWidget {
  const ClaimDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claim = ref.watch(_claimProvider(id));
    return Scaffold(
      appBar: AppBar(
        title: Text(claim.value?.str('claimNumber') ?? context.l10n.warrantyClaims),
        actions: [
          if (claim.hasValue)
            IconButton(
              tooltip: context.l10n.claimSlip,
              icon: const Icon(AppIcons.share),
              onPressed: () => _shareSlip(context, ref, claim.value!),
            ),
          IconButton(
            tooltip: context.l10n.refresh,
            icon: const Icon(AppIcons.refresh),
            onPressed: () => ref.invalidate(_claimProvider(id)),
          ),
        ],
      ),
      body: AsyncValueView<Json>(
        value: claim,
        onRetry: () => ref.invalidate(_claimProvider(id)),
        data: (data) => _ClaimDetail(claim: data),
      ),
      bottomNavigationBar: claim.value == null ? null : _ClaimActionBar(claim: claim.value!),
    );
  }
}

class _ClaimDetail extends ConsumerWidget {
  const _ClaimDetail({required this.claim});
  final Json claim;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = claim.str('status');
    final replacement = claim.objOrNull('replacement');
    final events = claim.objList('events');
    final promised = claim.date('promisedDate');

    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 140),
      children: [
        if (status == 'ready_for_handover')
          _Banner(
            icon: AppIcons.checkCircle,
            tone: Tone.success,
            text: context.l10n.stockArrivedHandOver,
          ),
        if (status == 'awaiting_stock' && promised != null)
          _Banner(
            icon: AppIcons.timer,
            tone: promised.isBefore(DateTime.now()) ? Tone.danger : Tone.warning,
            text: context.l10n.promisedOn(formatDate(promised)),
          ),
        SectionCard(
          title: context.l10n.theUnit,
          trailing: StatusChip(status),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(claim.str('itemName'), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (claim.strOrNull('serialNo') != null) CopyOnHold(text: claim.str('serialNo'), child: Text(context.l10n.serialNo(claim.str('serialNo')))),
            const SizedBox(height: Insets.sm),
            Text(claim.str('issue')),
            if (claim.strOrNull('accessories') != null) ...[
              const SizedBox(height: Insets.xs),
              Text('${context.l10n.accessories}: ${claim.str('accessories')}', style: context.text.bodySmall),
            ],
            const Divider(height: Insets.lg),
            KeyValueRow(context.l10n.coverage, null, valueWidget: StatusChip(claim.str('coverage'), dense: true)),
            if (claim.integer('warrantyDays') > 0)
              KeyValueRow(
                context.l10n.warranty,
                claim.str('warrantyLabel', context.l10n.daysCount(claim.integer('warrantyDays'))),
              ),
            KeyValueRow(context.l10n.sold, formatDate(claim.date('soldAt'))),
            if (claim.integer('warrantyDays') > 0)
              KeyValueRow(context.l10n.expires, formatDate(claim.date('expiryDate'))),
            if (claim.strOrNull('coverageOverrideReason') != null)
              KeyValueRow(context.l10n.acceptOutsideWarranty, claim.str('coverageOverrideReason')),
            KeyValueRow(
              context.l10n.invoice,
              claim.str('invoiceNumber'),
              valueWidget: TextButton(
                onPressed: () => context.push('/sales/${claim.str('saleId')}'),
                child: Text(claim.str('invoiceNumber')),
              ),
            ),
          ]),
        ),
        const SizedBox(height: Insets.md),
        SectionCard(
          title: context.l10n.customer,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(claim.str('customerName', context.l10n.customer), style: const TextStyle(fontWeight: FontWeight.w600)),
            if (claim.strOrNull('customerPhone') != null)
              Padding(
                padding: const EdgeInsets.only(top: Insets.xs),
                child: Row(children: [
                  Expanded(child: Text(claim.str('customerPhone'))),
                  IconButton(
                    tooltip: context.l10n.call,
                    icon: const Icon(AppIcons.call),
                    onPressed: () => callPhone(claim.str('customerPhone')),
                  ),
                ]),
              ),
            if (claim.strOrNull('partyId') != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => context.push('/parties/${claim.str('partyId')}'),
                  child: Text(context.l10n.details),
                ),
              ),
          ]),
        ),
        if (replacement != null) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: context.l10n.replacement,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(replacement.str('itemName'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: Insets.sm),
              _StockLine(replacement: replacement),
              if (claim.strOrNull('replacementSerialNo') != null) ...[
                const Divider(height: Insets.lg),
                KeyValueRow(context.l10n.handedOver, formatDate(claim.date('handedOverAt'))),
                CopyOnHold(text: claim.str('replacementSerialNo'), child: KeyValueRow(context.l10n.serialNo(claim.str('replacementSerialNo')), null)),
                if (claim.intOrNull('replacementWarrantyDays') != null)
                  KeyValueRow(
                    context.l10n.warranty,
                    context.l10n.replacementWarrantyLeft(claim.integer('replacementWarrantyDays')),
                  ),
              ],
            ]),
          ),
        ],
        // After a swap from stock the customer is gone but their broken unit is
        // not: say so here, where the shop lands, instead of leaving them to
        // find the register on their own.
        if (claim.boolean('canSendToSupplier') && claim.date('handedOverAt') != null) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: context.l10n.warrantyStock,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.l10n.unitLeftBehindHint, style: context.text.bodyMedium),
              const SizedBox(height: Insets.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.push('/warranty/stock?status=pending'),
                  icon: const Icon(AppIcons.returnIn, size: 18),
                  label: Text(context.l10n.openWarrantyStock),
                ),
              ),
            ]),
          ),
        ],
        if (claim.strOrNull('supplierPartyId') != null) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: context.l10n.supplier,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (claim.date('sentToSupplierAt') != null)
                KeyValueRow(context.l10n.sentToSupplierOn(formatDate(claim.date('sentToSupplierAt'))), null),
              if (claim.strOrNull('supplierClaimRef') != null)
                KeyValueRow(context.l10n.supplierClaimRef, claim.str('supplierClaimRef')),
              if (claim.strOrNull('purchaseReturnId') != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => context.push('/purchase-returns/${claim.str('purchaseReturnId')}'),
                    child: Text(context.l10n.purchaseReturns),
                  ),
                ),
            ]),
          ),
        ],
        if (claim.money('repairCost') > 0) ...[
          const SizedBox(height: Insets.md),
          SectionCard(
            title: context.l10n.repairCost,
            child: MoneyText(claim.money('repairCost'), style: context.text.titleMedium),
          ),
        ],
        const SizedBox(height: Insets.md),
        SectionCard(
          title: context.l10n.claimTimeline,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final event in events.reversed) _TimelineRow(event: event)],
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.tone, required this.text});
  final IconData icon;
  final Tone tone;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = toneColor(context, tone);
    return Container(
      margin: const EdgeInsets.only(bottom: Insets.md),
      padding: const EdgeInsets.all(Insets.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.18 : 0.1),
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Row(children: [
        Icon(icon, color: color),
        const SizedBox(width: Insets.sm),
        Expanded(child: Text(text, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: color))),
      ]),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.event});
  final Json event;

  @override
  Widget build(BuildContext context) {
    final to = event.strOrNull('toStatus');
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: context.colors.primary, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: Insets.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              to == null ? humanize(event.str('type')) : statusLabel(to),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (event.strOrNull('note') != null) Text(event.str('note'), style: context.text.bodySmall),
            Text(formatDateTime(event.date('createdAt')), style: context.text.bodySmall),
          ]),
        ),
      ]),
    );
  }
}

/// Everything a claim's action bar can offer.
enum ClaimAction { replace, fulfill, queue, repair, completeRepair, supplier, receive, refund, note, reject, cancel, delete, slip }

/// What the action bar offers for [claim]: the one action it is waiting for,
/// and the rest behind "more". Only moves the server lists in `nextStatuses`
/// (its status machine) and the role may make are offered, so nothing on
/// screen ends in a refusal.
({ClaimAction? primary, List<ClaimAction> more}) claimActionsFor(
  Json claim, {
  required bool canUpdate,
  required bool canManage,
  required bool canDelete,
  required bool canReceive,
}) {
  final status = claim.str('status');
  final next = claim.strList('nextStatuses').toSet();
  final available = claim.objOrNull('replacement')?.integer('available') ?? 0;
  final fromSupplier = canReceive && claim.strOrNull('purchaseReturnId') != null;
  // The supplier side outlives the claim: once the customer has been settled
  // from stock, the unit they handed back is still the shop's to exchange, and
  // the server says so rather than the app guessing from the status.
  final holdsUnit = claim.boolean('canSendToSupplier');

  var primary = !canUpdate
      ? null
      : switch (status) {
          'ready_for_handover' => ClaimAction.fulfill,
          'in_repair' => ClaimAction.completeRepair,
          'open' => available > 0 ? ClaimAction.replace : ClaimAction.queue,
          'awaiting_stock' => available > 0 ? ClaimAction.fulfill : ClaimAction.supplier,
          'with_supplier' => available > 0 ? ClaimAction.fulfill : (fromSupplier ? ClaimAction.receive : null),
          _ => null,
        };
  // Never a move the server would refuse.
  final target = switch (primary) {
    ClaimAction.replace || ClaimAction.fulfill || ClaimAction.completeRepair => 'resolved',
    ClaimAction.queue => 'awaiting_stock',
    ClaimAction.supplier => 'with_supplier',
    _ => null,
  };
  if (target != null && !next.contains(target)) primary = null;
  // A closed claim that handed a unit over: the customer's paper is what's
  // left — unless their broken unit is still here, which is the next job.
  if (status == 'resolved' && claim.date('handedOverAt') != null) {
    primary = canUpdate && holdsUnit ? ClaimAction.supplier : ClaimAction.slip;
  }

  final more = <ClaimAction>[
    if (canUpdate) ...[
      if (next.contains('awaiting_stock')) ClaimAction.queue,
      if (next.contains('in_repair')) ClaimAction.repair,
      if (holdsUnit) ClaimAction.supplier,
      if (canManage && next.contains('resolved')) ClaimAction.refund,
      if (next.isNotEmpty) ClaimAction.note,
      if (next.contains('rejected')) ClaimAction.reject,
      if (next.contains('cancelled')) ClaimAction.cancel,
    ],
    // Deleting undoes whatever the claim did (server: undoWarrantyClaim).
    // The slip stays reachable when sending the unit on took the primary spot.
    if (status == 'resolved' && claim.date('handedOverAt') != null) ClaimAction.slip,
    if (canDelete) ClaimAction.delete,
  ]..remove(primary);

  return (primary: primary, more: more);
}

class _ClaimActionBar extends ConsumerWidget {
  const _ClaimActionBar({required this.claim});
  final Json claim;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    final manage = store?.manageAllSales ?? false;
    final (:primary, :more) = claimActionsFor(
      claim,
      canUpdate: store?.can('warranty', 'update') ?? false,
      canManage: manage,
      canDelete: manage && (store?.can('warranty', 'delete') ?? false),
      canReceive: store?.can('purchase', 'create') ?? false,
    );
    if (primary == null && more.isEmpty) return const SizedBox.shrink();

    final status = claim.str('status');
    return BottomActionBar(
      child: Row(children: [
        if (more.isNotEmpty) ...[
          IconButton.outlined(
            tooltip: context.l10n.claimActions,
            icon: const Icon(AppIcons.more),
            onPressed: () => _moreActions(context, ref, more),
          ),
          const SizedBox(width: Insets.sm),
        ],
        Expanded(
          child: primary != null
              ? FilledButton.icon(
                  onPressed: () => _runClaimAction(context, ref, claim, primary),
                  icon: Icon(_actionIcon(primary)),
                  label: Text(_actionLabel(context, primary)),
                )
              : Text(
                  status == 'with_supplier' ? context.l10n.awaitingReplacement : statusLabel(status),
                  style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
        ),
      ]),
    );
  }

  Future<void> _moreActions(BuildContext context, WidgetRef ref, List<ClaimAction> options) async {
    final picked = await pickOption<ClaimAction>(
      context,
      title: context.l10n.claimActions,
      options: options,
      destructive: (a) => a == ClaimAction.reject || a == ClaimAction.cancel || a == ClaimAction.delete,
      icon: _actionIcon,
      label: (a) => _actionLabel(context, a),
    );
    if (picked == null || !context.mounted) return;
    await _runClaimAction(context, ref, claim, picked);
  }
}

String _actionLabel(BuildContext context, ClaimAction action) {
  final l10n = context.l10n;
  return switch (action) {
    ClaimAction.replace => l10n.replaceNow,
    ClaimAction.fulfill => l10n.handOverNow,
    ClaimAction.queue => l10n.queueForStock,
    ClaimAction.repair => l10n.startRepair,
    ClaimAction.completeRepair => l10n.completeRepair,
    ClaimAction.supplier => l10n.sendToSupplier,
    ClaimAction.receive => l10n.receiveReplacement,
    ClaimAction.refund => l10n.refundClaim,
    ClaimAction.note => l10n.addNote,
    ClaimAction.reject => l10n.rejectClaim,
    ClaimAction.cancel => l10n.cancelClaim,
    ClaimAction.delete => l10n.deleteClaim,
    ClaimAction.slip => l10n.claimSlip,
  };
}

IconData _actionIcon(ClaimAction action) => switch (action) {
      ClaimAction.replace || ClaimAction.fulfill => AppIcons.checkCircle,
      ClaimAction.queue => AppIcons.timer,
      ClaimAction.repair || ClaimAction.completeRepair => AppIcons.build,
      ClaimAction.supplier => AppIcons.purchase,
      ClaimAction.receive => AppIcons.returnIn,
      ClaimAction.refund => AppIcons.moneyOut,
      ClaimAction.note => AppIcons.note,
      ClaimAction.reject => AppIcons.xCircle,
      ClaimAction.cancel => AppIcons.close,
      ClaimAction.delete => AppIcons.delete,
      ClaimAction.slip => AppIcons.share,
    };

Future<void> _runClaimAction(BuildContext context, WidgetRef ref, Json claim, ClaimAction action) async {
  final id = claim.str('id');
  switch (action) {
    case ClaimAction.replace:
    case ClaimAction.fulfill:
      await _handOver(context, ref, claim, action: action == ClaimAction.replace ? 'replace' : 'fulfill');
    case ClaimAction.queue:
      await _queue(context, ref, claimId: id, promised: claim.date('promisedDate'));
    case ClaimAction.repair:
      await _repair(context, ref, id, done: false);
    case ClaimAction.completeRepair:
      await _repair(context, ref, id, done: true);
    case ClaimAction.supplier:
      await sendClaimToSupplierSheet(context, ref, id);
    case ClaimAction.receive:
      await context.push('/purchase-returns/${claim.str('purchaseReturnId')}');
    case ClaimAction.refund:
      await _refund(context, ref, claim);
    case ClaimAction.note:
      await _addNote(context, ref, id);
    case ClaimAction.reject:
      await _reject(context, ref, id);
    case ClaimAction.cancel:
      final ok = await confirmAction(
        context,
        title: context.l10n.cancelClaim,
        confirmLabel: context.l10n.cancelClaim,
        destructive: true,
      );
      if (ok && context.mounted) {
        await _claimAction(context, ref, claimId: id, action: 'cancel', body: const {}, success: context.l10n.claimCancelledMsg);
      }
    case ClaimAction.delete:
      await _delete(context, ref, id);
    case ClaimAction.slip:
      await _shareSlip(context, ref, claim);
  }
}

/// The claim slip (or, once a unit went out, the handover slip) as a PDF.
Future<void> _shareSlip(BuildContext context, WidgetRef ref, Json claim) async {
  final store = ref.read(storeProvider);
  final bytes = await runWithProgress(
    context,
    () => buildClaimSlipPdf(claim, storeName: store?.name ?? 'Store', storeLogo: store?.logo),
  );
  if (bytes != null) await sharePdfBytes(bytes, 'claim-${pdfFileSlug(claim.str('claimNumber'))}.pdf');
}

/// Hand a replacement unit over: `replace` for a claim decided on the spot,
/// `fulfill` for one that waited in the queue. Both end `resolved / replaced`.
Future<void> _handOver(BuildContext context, WidgetRef ref, Json claim, {required String action}) async {
  final serial = await _pickReplacementSerial(context, claim.objOrNull('replacement'));
  if (serial.cancelled || !context.mounted) return;
  await _claimAction(
    context,
    ref,
    claimId: claim.str('id'),
    action: action,
    body: {if (serial.serial != null) 'replacementSerialNo': serial.serial},
    success: context.l10n.replacementHandedOver,
  );
}

Future<void> _queue(BuildContext context, WidgetRef ref, {required String claimId, DateTime? promised}) async {
  final picked = await showAppSheet<bool>(
    context,
    title: context.l10n.queueForStock,
    builder: (sheetContext) => StatefulBuilder(
      builder: (innerContext, setState) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(innerContext.l10n.noStockQueueInstead, style: innerContext.text.bodyMedium),
          const SizedBox(height: Insets.lg),
          DateField(
            label: innerContext.l10n.promisedDate,
            value: promised,
            clearable: true,
            firstDate: DateTime.now().subtract(const Duration(days: 1)),
            onChanged: (value) => setState(() => promised = value),
          ),
          const SizedBox(height: Insets.lg),
          FilledButton(
            onPressed: () => Navigator.of(sheetContext).pop(true),
            child: Text(innerContext.l10n.queueForStock),
          ),
        ]),
      ),
    ),
  );
  if (picked != true || !context.mounted) return;
  await _claimAction(
    context,
    ref,
    claimId: claimId,
    action: 'queue',
    body: {if (promised != null) 'promisedDate': promised!.toUtc().toIso8601String()},
    success: context.l10n.claimQueued,
  );
}

Future<void> _repair(BuildContext context, WidgetRef ref, String id, {required bool done}) async {
  final cost = TextEditingController();
  final note = TextEditingController();
  final confirmed = await showAppSheet<bool>(
    context,
    title: done ? context.l10n.completeRepair : context.l10n.startRepair,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        MoneyField(controller: cost, label: sheetContext.l10n.repairCost),
        const SizedBox(height: Insets.md),
        AppTextField(controller: note, label: sheetContext.l10n.note, maxLines: 2),
        const SizedBox(height: Insets.lg),
        FilledButton(
          onPressed: () => Navigator.of(sheetContext).pop(true),
          child: Text(done ? sheetContext.l10n.completeRepair : sheetContext.l10n.startRepair),
        ),
      ]),
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await _claimAction(
    context,
    ref,
    claimId: id,
    action: 'repair',
    body: {
      'done': done,
      if (parseMoney(cost.text) > 0) 'cost': parseMoney(cost.text),
      if (note.text.trim().isNotEmpty) 'note': note.text.trim(),
    },
    success: done ? context.l10n.claimResolved : null,
  );
}

/// Send a claim's defective unit to a supplier to be exchanged.
///
/// Works both for a claim the customer is still waiting on and for one already
/// settled from stock — in that case the unit is simply the shop's to recover,
/// and the claim keeps its status. Also used by the warranty stock register
/// (`features/warranty/warranty_stock_screens.dart`).
Future<void> sendClaimToSupplierSheet(BuildContext context, WidgetRef ref, String id) async {
  final supplier = await pickParty(context, type: 'supplier', title: context.l10n.pickSupplier);
  if (supplier == null || !context.mounted) return;
  final reference = TextEditingController();
  DateTime? expected;
  final confirmed = await showAppSheet<bool>(
    context,
    title: context.l10n.sendToSupplier,
    builder: (sheetContext) => StatefulBuilder(
      builder: (innerContext, setState) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(supplier.name, style: innerContext.text.titleSmall),
          const SizedBox(height: Insets.md),
          AppTextField(controller: reference, label: innerContext.l10n.supplierClaimRef),
          const SizedBox(height: Insets.md),
          DateField(
            label: innerContext.l10n.expectedBack,
            value: expected,
            clearable: true,
            firstDate: DateTime.now().subtract(const Duration(days: 1)),
            onChanged: (value) => setState(() => expected = value),
          ),
          const SizedBox(height: Insets.lg),
          FilledButton(
            onPressed: () => Navigator.of(sheetContext).pop(true),
            child: Text(innerContext.l10n.sendToSupplier),
          ),
        ]),
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await _claimAction(
    context,
    ref,
    claimId: id,
    action: 'supplier-return',
    body: {
      'supplierPartyId': supplier.id,
      if (reference.text.trim().isNotEmpty) 'supplierClaimRef': reference.text.trim(),
      if (expected != null) 'expectedAt': expected!.toUtc().toIso8601String(),
    },
    success: context.l10n.claimSentToSupplier,
  );
}

Future<void> _refund(BuildContext context, WidgetRef ref, Json claim) async {
  final amount = TextEditingController();
  var mode = 'credit';
  final confirmed = await showAppSheet<bool>(
    context,
    title: context.l10n.refundClaim,
    builder: (sheetContext) => StatefulBuilder(
      builder: (innerContext, setState) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          MoneyField(
            controller: amount,
            label: innerContext.l10n.refundAmountLabel,
            helperText: innerContext.l10n.refundAmountHint,
          ),
          const SizedBox(height: Insets.md),
          ChoiceChips<String>(
            label: (v) => v == 'cash' ? innerContext.l10n.refundInCash : innerContext.l10n.refundAsCredit,
            options: const ['credit', 'cash'],
            selected: mode,
            onSelected: (v) => setState(() => mode = v),
          ),
          const SizedBox(height: Insets.lg),
          FilledButton(
            onPressed: () => Navigator.of(sheetContext).pop(true),
            child: Text(innerContext.l10n.refundClaim),
          ),
        ]),
      ),
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await _claimAction(
    context,
    ref,
    claimId: claim.str('id'),
    action: 'refund',
    body: {
      if (parseMoney(amount.text) > 0) 'refundAmount': parseMoney(amount.text),
      'refundMode': mode,
    },
    success: context.l10n.claimResolved,
  );
}

Future<void> _reject(BuildContext context, WidgetRef ref, String id) async {
  final reason = TextEditingController();
  final confirmed = await showAppSheet<bool>(
    context,
    title: context.l10n.rejectClaim,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppTextField(controller: reason, label: sheetContext.l10n.rejectReasonLabel, maxLines: 3),
        const SizedBox(height: Insets.lg),
        FilledButton(
          onPressed: () => Navigator.of(sheetContext).pop(true),
          child: Text(sheetContext.l10n.rejectClaim),
        ),
      ]),
    ),
  );
  if (confirmed != true || !context.mounted) return;
  if (reason.text.trim().length < 3) {
    showInfo(context, context.l10n.rejectReasonLabel);
    return;
  }
  await _claimAction(
    context,
    ref,
    claimId: id,
    action: 'reject',
    body: {'reason': reason.text.trim()},
    success: context.l10n.claimRejectedMsg,
  );
}

Future<void> _addNote(BuildContext context, WidgetRef ref, String id) async {
  final note = TextEditingController();
  final confirmed = await showAppSheet<bool>(
    context,
    title: context.l10n.addNote,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppTextField(controller: note, label: sheetContext.l10n.note, maxLines: 3),
        const SizedBox(height: Insets.lg),
        FilledButton(onPressed: () => Navigator.of(sheetContext).pop(true), child: Text(sheetContext.l10n.add)),
      ]),
    ),
  );
  if (confirmed != true || !context.mounted || note.text.trim().isEmpty) return;
  await _claimAction(
    context,
    ref,
    claimId: id,
    action: 'notes',
    body: {'note': note.text.trim()},
    success: context.l10n.noteAdded,
  );
}

Future<void> _delete(BuildContext context, WidgetRef ref, String id) async {
  final ok = await confirmAction(
    context,
    title: context.l10n.deleteClaimConfirm,
    message: context.l10n.deleteClaimWarning,
    confirmLabel: context.l10n.delete,
    destructive: true,
  );
  if (!ok || !context.mounted) return;
  final done = await runTask(
    context,
    () => ref.read(apiClientProvider).delete('$_claimsPath/$id'),
    success: context.l10n.claimDeleted,
  );
  if (!done || !context.mounted) return;
  ref.notifyChanged(['warranty', 'items']);
  context.pop();
}
