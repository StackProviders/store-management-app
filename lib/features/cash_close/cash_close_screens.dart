import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_gate.dart' show onlineProvider;
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/sync/outbox.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/paged_list.dart';
import '../../l10n/l10n.dart';
import '../sales/unsent_screens.dart' show sendUnsentNow;

/// Cash close (plan step 4গ, API_CONTRACT §7.5).
///
/// Each member counts the cash in their own drawer, any time, for the period
/// since their previous close. A seller counts blind: whether it matches shows
/// once the count is saved. The owner and managers see what should be there
/// up front, everyone's drawer and the total.

// ── What the server sends ──────────────────────────────────────────────────

/// Notes and coins a drawer is counted in, largest first.
const cashNotes = [1000, 500, 200, 100, 50, 20, 10, 5, 2, 1];

/// The changes that move what should be in a drawer.
const cashCloseChanges = ['cashClose', 'sales', 'payments', 'expenses', 'purchases', 'returns'];

class CashOtherMethod {
  const CashOtherMethod({required this.method, required this.moneyIn, required this.moneyOut});
  final String method;
  final Money moneyIn;
  final Money moneyOut;

  factory CashOtherMethod.fromJson(Json json) =>
      CashOtherMethod(method: json.str('method'), moneyIn: json.money('in'), moneyOut: json.money('out'));
}

/// What should be in a drawer, and what made it so.
class CashFigures {
  const CashFigures({
    required this.opening,
    required this.sales,
    required this.received,
    required this.expenses,
    required this.refunds,
    required this.suppliers,
    required this.expected,
    this.otherMethods = const [],
  });

  final Money opening;
  final Money sales;
  final Money received;
  final Money expenses;
  final Money refunds;
  final Money suppliers;
  final Money expected;
  final List<CashOtherMethod> otherMethods;

  factory CashFigures.fromJson(Json json) => CashFigures(
        opening: json.money('opening'),
        sales: json.money('sales'),
        received: json.money('received'),
        expenses: json.money('expenses'),
        refunds: json.money('refunds'),
        suppliers: json.money('suppliers'),
        expected: json.money('expected'),
        otherMethods: json.objList('otherMethods').map(CashOtherMethod.fromJson).toList(),
      );
}

/// One saved count. Never changed afterwards.
class CashCloseRecord {
  const CashCloseRecord({
    required this.id,
    required this.userId,
    this.userName,
    this.periodStart,
    this.closedAt,
    required this.figures,
    required this.counted,
    required this.difference,
    required this.kept,
    required this.handedOver,
    this.notes = const {},
    this.note,
  });

  final String id;
  final String userId;
  final String? userName;
  final DateTime? periodStart;
  final DateTime? closedAt;
  final CashFigures figures;
  final Money counted;

  /// counted − expected: below 0 short, above 0 over.
  final Money difference;
  final Money kept;
  final Money handedOver;

  /// How many of each note were counted, when the helper was used.
  final Map<int, int> notes;
  final String? note;

  factory CashCloseRecord.fromJson(Json json) {
    final notes = json['notes'];
    return CashCloseRecord(
      id: json.str('id'),
      userId: json.str('userId'),
      userName: json.strOrNull('userName'),
      periodStart: json.date('periodStart'),
      closedAt: json.date('closedAt'),
      figures: CashFigures.fromJson(json),
      counted: json.money('counted'),
      difference: json.money('difference'),
      kept: json.money('kept'),
      handedOver: json.money('handedOver'),
      notes: {
        if (notes is Map)
          for (final entry in notes.entries)
            if (int.tryParse('${entry.key}') case final note? when (entry.value as num? ?? 0) > 0) note: (entry.value as num).toInt(),
      },
      note: json.strOrNull('note'),
    );
  }
}

/// The caller's running period.
class CashCurrent {
  const CashCurrent({required this.periodStart, required this.first, this.opening, required this.blind, this.figures, this.lastClose});

  final DateTime? periodStart;

  /// No close yet: the count asks what was in the drawer when the day started.
  final bool first;
  final Money? opening;

  /// A seller counts before seeing what should be there.
  final bool blind;

  /// Null when [blind].
  final CashFigures? figures;
  final CashCloseRecord? lastClose;

  factory CashCurrent.fromJson(Json json) {
    final blind = json.boolean('blind', true);
    final last = json.objOrNull('lastClose');
    return CashCurrent(
      periodStart: json.date('periodStart'),
      first: json.boolean('first'),
      opening: json.moneyOrNull('opening'),
      blind: blind,
      figures: blind ? null : CashFigures.fromJson(json),
      lastClose: last == null ? null : CashCloseRecord.fromJson(last),
    );
  }
}

/// A member on the owner's list.
class CashPerson {
  const CashPerson({
    required this.userId,
    this.name,
    required this.role,
    this.lastClose,
    this.periodStart,
    required this.first,
    required this.expected,
  });

  final String userId;
  final String? name;
  final String role;
  final CashCloseRecord? lastClose;
  final DateTime? periodStart;
  final bool first;
  final Money expected;

  factory CashPerson.fromJson(Json json) {
    final last = json.objOrNull('lastClose');
    return CashPerson(
      userId: json.str('userId'),
      name: json.strOrNull('name'),
      role: json.str('role'),
      lastClose: last == null ? null : CashCloseRecord.fromJson(last),
      periodStart: json.date('periodStart'),
      first: json.boolean('first'),
      expected: json.money('expected'),
    );
  }
}

final cashCurrentProvider = FutureProvider.autoDispose<CashCurrent>((ref) async {
  ref.watch(changesProvider.select((c) => cashCloseChanges.fold<int>(0, (sum, r) => sum + (c[r] ?? 0))));
  return CashCurrent.fromJson(await ref.read(apiClientProvider).getJson('/cash-close/current', cache: false));
});

final _cashPeopleProvider = FutureProvider.autoDispose<(List<CashPerson>, Money)>((ref) async {
  ref.watch(changesProvider.select((c) => cashCloseChanges.fold<int>(0, (sum, r) => sum + (c[r] ?? 0))));
  final json = await ref.read(apiClientProvider).getJson('/cash-close/people', cache: false);
  return (json.objList('people').map(CashPerson.fromJson).toList(), json.money('expectedNow'));
});

final _recentClosesProvider = FutureProvider.autoDispose<PageResult<CashCloseRecord>>((ref) {
  ref.watch(changesProvider.select((c) => c['cashClose'] ?? 0));
  return ref.read(apiClientProvider).getPage('/cash-close', CashCloseRecord.fromJson, query: {'limit': 5, 'offset': 0});
});

final _cashCloseProvider = FutureProvider.autoDispose.family<CashCloseRecord, String>((ref, id) async {
  return CashCloseRecord.fromJson(await ref.read(apiClientProvider).getJson('/cash-close/$id', cache: false));
});

// ── Shared pieces ──────────────────────────────────────────────────────────

/// Matched, short or over, as a chip.
class CashResultChip extends StatelessWidget {
  const CashResultChip({super.key, required this.difference, this.dense = true});
  final Money difference;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (difference == 0) return StatusChip('matched', label: l10n.cashMatched, tone: Tone.success, dense: dense);
    if (difference < 0) return StatusChip('short', label: l10n.cashShort(formatMoney(-difference)), tone: Tone.danger, dense: dense);
    return StatusChip('over', label: l10n.cashOver(formatMoney(difference)), tone: Tone.warning, dense: dense);
  }
}

/// opening + in − out = expected, one line each.
class _FiguresTable extends StatelessWidget {
  const _FiguresTable({required this.figures});
  final CashFigures figures;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String plus(Money value) => '+ ${formatMoney(value)}';
    String minus(Money value) => '− ${formatMoney(value)}';
    return Column(children: [
      KeyValueRow(l10n.cashOpening, formatMoney(figures.opening)),
      KeyValueRow(l10n.cashSales, plus(figures.sales)),
      KeyValueRow(l10n.cashReceived, plus(figures.received)),
      KeyValueRow(l10n.cashExpenses, minus(figures.expenses)),
      KeyValueRow(l10n.cashRefunds, minus(figures.refunds)),
      KeyValueRow(l10n.cashSuppliers, minus(figures.suppliers)),
      const Divider(height: Insets.lg),
      KeyValueRow(l10n.cashExpected, formatMoney(figures.expected), emphasize: true),
    ]);
  }
}

/// bKash, Nagad and the rest: the member's money that is not in the drawer.
class _OtherMethods extends StatelessWidget {
  const _OtherMethods({required this.methods});
  final List<CashOtherMethod> methods;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SectionCard(
      title: l10n.cashOtherMethods,
      child: Column(children: [
        for (final method in methods)
          KeyValueRow(
            paymentMethodLabel(method.method),
            [
              if (method.moneyIn > 0) l10n.cashMethodIn(formatMoney(method.moneyIn)),
              if (method.moneyOut > 0) l10n.cashMethodOut(formatMoney(method.moneyOut)),
            ].join(' · '),
          ),
      ]),
    );
  }
}

// ── Cash close: your drawer, everyone's, and past closes ───────────────────

class CashCloseScreen extends ConsumerWidget {
  const CashCloseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final current = ref.watch(cashCurrentProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.cashClose)),
      body: AsyncValueView<CashCurrent>(
        value: current,
        onRetry: () => ref.invalidate(cashCurrentProvider),
        data: (now) => RefreshIndicator(
          onRefresh: () {
            ref.invalidate(_cashPeopleProvider);
            ref.invalidate(_recentClosesProvider);
            return ref.refresh(cashCurrentProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
            children: [
              _OwnDrawer(now: now),
              if (now.figures?.otherMethods case final methods? when methods.isNotEmpty) ...[
                const SizedBox(height: Insets.md),
                _OtherMethods(methods: methods),
              ],
              if (!now.blind) const _Everyone(),
              _RecentCloses(everyone: !now.blind),
            ],
          ),
        ),
      ),
    );
  }
}

class _OwnDrawer extends StatelessWidget {
  const _OwnDrawer({required this.now});
  final CashCurrent now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final last = now.lastClose;
    return SectionCard(
      title: l10n.cashYourDrawer,
      trailing: Text(
        now.first ? l10n.cashSinceStartOfDay : l10n.cashSince(formatStoreDateTime(now.periodStart)),
        style: context.text.bodySmall?.copyWith(color: context.palette.muted),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (now.figures case final figures?)
          _FiguresTable(figures: now.first ? _withoutOpening(figures) : figures)
        else
          Text(l10n.cashBlindHint, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
        if (now.first && !now.blind) ...[
          const SizedBox(height: Insets.xs),
          Text(l10n.cashFirstOpeningHint, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
        ],
        const SizedBox(height: Insets.lg),
        FilledButton.icon(
          onPressed: () => context.push('/cash-close/count'),
          icon: const Icon(AppIcons.coins),
          label: Text(l10n.cashCountAction),
        ),
        if (last != null) ...[
          const SizedBox(height: Insets.sm),
          InkWell(
            borderRadius: BorderRadius.circular(Radii.sm),
            onTap: () => context.push('/cash-close/${last.id}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.xs),
              child: Row(children: [
                Expanded(child: Text(l10n.cashLastClosed(timeAgo(last.closedAt)), style: context.text.bodySmall)),
                CashResultChip(difference: last.difference),
                const Icon(AppIcons.chevronRight, size: 18),
              ]),
            ),
          ),
        ],
      ]),
    );
  }

  /// Before a first close the start is not known yet: it is asked at the count.
  static CashFigures _withoutOpening(CashFigures f) => CashFigures(
        opening: 0,
        sales: f.sales,
        received: f.received,
        expenses: f.expenses,
        refunds: f.refunds,
        suppliers: f.suppliers,
        expected: f.expected,
        otherMethods: f.otherMethods,
      );
}

/// The owner's and managers' list: everyone who takes money, what should be in
/// their drawer now, their last close, and the total.
class _Everyone extends ConsumerWidget {
  const _Everyone();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final people = ref.watch(_cashPeopleProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(l10n.cashEveryone),
      AsyncValueView<(List<CashPerson>, Money)>(
        value: people,
        onRetry: () => ref.invalidate(_cashPeopleProvider),
        loading: const SkeletonList(count: 2),
        data: (data) => AppCard(
          padding: const EdgeInsets.symmetric(vertical: Insets.xs),
          child: Column(children: [
            for (final (i, person) in data.$1.indexed) ...[
              if (i > 0) Divider(height: 1, indent: Insets.lg, endIndent: Insets.lg, color: context.palette.hairline),
              _PersonRow(person: person),
            ],
            Divider(height: 1, color: context.palette.hairline),
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, Insets.sm),
              child: Row(children: [
                Expanded(child: Text(l10n.cashEveryoneTotal, style: context.text.titleSmall)),
                Text(formatMoney(data.$2), style: moneyStyle(context.text.titleMedium)),
              ]),
            ),
          ]),
        ),
      ),
    ]);
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person});
  final CashPerson person;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final last = person.lastClose;
    final name = person.name ?? l10n.cashSomeone;
    return AppListRow(
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: AppAvatar(label: name, size: 40),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        last == null ? l10n.cashNotClosedYet : l10n.cashLastClosed(timeAgo(last.closedAt)),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(formatMoney(person.expected), style: moneyStyle(context.text.titleSmall)),
        if (last != null) CashResultChip(difference: last.difference),
      ]),
      onTap: () => context.push(Uri(path: '/cash-close/history', queryParameters: {'userId': person.userId, 'name': name}).toString()),
    );
  }
}

class _RecentCloses extends ConsumerWidget {
  const _RecentCloses({required this.everyone});
  final bool everyone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final recent = ref.watch(_recentClosesProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(
        l10n.cashPastCloses,
        actionLabel: (recent.value?.hasMore ?? false) ? l10n.seeAll : null,
        onAction: () => context.push('/cash-close/history'),
      ),
      AsyncValueView<PageResult<CashCloseRecord>>(
        value: recent,
        onRetry: () => ref.invalidate(_recentClosesProvider),
        loading: const SkeletonList(count: 2),
        data: (page) => page.items.isEmpty
            ? AppCard(
                child: Row(children: [
                  const IconTile(AppIcons.coins, size: 40),
                  const SizedBox(width: Insets.md),
                  Expanded(child: Text(l10n.cashNoCloses, style: context.text.bodyMedium)),
                ]),
              )
            : AppCard(
                padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                child: Column(children: [
                  for (final (i, close) in page.items.indexed) ...[
                    if (i > 0) Divider(height: 1, indent: Insets.lg, endIndent: Insets.lg, color: context.palette.hairline),
                    CashCloseRow(close: close, showName: everyone),
                  ],
                ]),
              ),
      ),
    ]);
  }
}

/// One past close in a list.
class CashCloseRow extends StatelessWidget {
  const CashCloseRow({super.key, required this.close, this.showName = false});
  final CashCloseRecord close;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final when = formatStoreDateTime(close.closedAt);
    return AppListRow(
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: const IconTile(AppIcons.coins, size: 40),
      title: Text(showName ? '${close.userName ?? l10n.cashSomeone} · $when' : when, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${l10n.cashCounted} ${formatMoney(close.counted)} · ${l10n.cashHandedOver} ${formatMoney(close.handedOver)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: CashResultChip(difference: close.difference),
      onTap: () => context.push('/cash-close/${close.id}'),
    );
  }
}

// ── Every close, or one member's ───────────────────────────────────────────

class CashHistoryScreen extends ConsumerWidget {
  const CashHistoryScreen({super.key, this.userId, this.name});
  final String? userId;
  final String? name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final api = ref.watch(apiClientProvider);
    final live = ref.changes(const ['cashClose']);
    return Scaffold(
      appBar: AppBar(title: Text(name == null ? l10n.cashPastCloses : l10n.cashClosesOf(name!))),
      body: PagedListView<CashCloseRecord>(
        reloadKey: userId,
        liveKey: live,
        fetch: (offset, limit) => api.getPage('/cash-close', CashCloseRecord.fromJson, query: {
          'userId': ?userId,
          'offset': offset,
          'limit': limit,
        }),
        empty: EmptyState(icon: AppIcons.coins, title: l10n.cashNoCloses),
        itemBuilder: (context, close, _) => CashCloseRow(close: close, showName: userId == null),
      ),
    );
  }
}

// ── Counting the drawer ────────────────────────────────────────────────────

class CashCountScreen extends ConsumerStatefulWidget {
  const CashCountScreen({super.key});

  @override
  ConsumerState<CashCountScreen> createState() => _CashCountScreenState();
}

class _CashCountScreenState extends ConsumerState<CashCountScreen> {
  final _opening = TextEditingController();
  final _total = TextEditingController();
  final _kept = TextEditingController();
  final _note = TextEditingController();
  final _counts = {for (final note in cashNotes) note: TextEditingController()};

  /// Counting note by note (the helper), or typing the total.
  bool _byNotes = true;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [_opening, _total, _kept, _note, ..._counts.values]) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<int, int> get _notes => {
        for (final entry in _counts.entries)
          if ((int.tryParse(toWesternDigits(entry.value.text.trim())) ?? 0) > 0) entry.key: int.parse(toWesternDigits(entry.value.text.trim())),
      };

  Money get _counted => _byNotes
      ? roundMoney(_notes.entries.fold<double>(0, (sum, e) => sum + e.key * e.value))
      : parseMoney(_total.text);

  Money get _keptAmount => parseMoney(_kept.text);

  /// The figures of a first count, from the start the member typed.
  static CashFigures _fromStart(CashFigures f, Money opening) => CashFigures(
        opening: opening,
        sales: f.sales,
        received: f.received,
        expenses: f.expenses,
        refunds: f.refunds,
        suppliers: f.suppliers,
        expected: roundMoney(f.expected - f.opening + opening),
        otherMethods: f.otherMethods,
      );

  Future<void> _save(CashCurrent now) async {
    final l10n = context.l10n;
    final counted = _counted;
    final kept = _keptAmount;
    if (kept > counted) {
      showError(context, l10n.cashKeptTooMuch);
      return;
    }
    setState(() => _saving = true);
    final notes = _byNotes ? _notes : const <int, int>{};
    final saved = await runWithProgress<CashCloseRecord>(context, () async {
      final json = await ref.read(apiClientProvider).create('/cash-close', {
        'counted': counted,
        'kept': kept,
        if (now.first) 'opening': parseMoney(_opening.text),
        if (notes.isNotEmpty) 'notes': {for (final e in notes.entries) '${e.key}': e.value},
        if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
      });
      return CashCloseRecord.fromJson(Map<String, dynamic>.from(json as Map));
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved == null) return;
    unawaited(HapticFeedback.mediumImpact());
    ref.notifyChanged(const ['cashClose']);
    context.pushReplacement('/cash-close/${saved.id}?fresh=1');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final online = ref.watch(onlineProvider).value ?? true;
    final storeId = ref.watch(storeProvider)?.id;
    final unsent = ref.watch(outboxProvider).forStore(storeId).length;
    final current = ref.watch(cashCurrentProvider);
    final store = ref.watch(storeProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.cashCountAction)),
      body: !online
          ? EmptyState(icon: AppIcons.wifiOff, title: l10n.cashNeedsInternet)
          : AsyncValueView<CashCurrent>(
              value: current,
              onRetry: () => ref.invalidate(cashCurrentProvider),
              data: (now) => _form(context, now, unsent: unsent, owner: store?.role == 'owner'),
            ),
      bottomNavigationBar: !online
          ? null
          : current.whenOrNull(
              data: (now) => BottomActionBar(
                top: Padding(
                  padding: const EdgeInsets.only(bottom: Insets.sm),
                  child: Text(l10n.cashSaveFinal, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                ),
                child: FilledButton(
                  onPressed: _saving || unsent > 0 || (now.first && _opening.text.trim().isEmpty) ? null : () => _save(now),
                  child: Text(l10n.cashSave),
                ),
              ),
            ),
    );
  }

  Widget _form(BuildContext context, CashCurrent now, {required int unsent, required bool owner}) {
    final l10n = context.l10n;
    final counted = _counted;
    final kept = _keptAmount;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
      children: [
        // Memos made offline belong in this count: they go first.
        if (unsent > 0) ...[
          AppCard(
            color: context.status.warning.withValues(alpha: 0.1),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l10n.cashSendUnsentFirst, style: context.text.bodyMedium),
              const SizedBox(height: Insets.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonal(onPressed: () => sendUnsentNow(context, ref), child: Text(l10n.sendNow)),
              ),
            ]),
          ),
          const SizedBox(height: Insets.md),
        ],
        if (now.first) ...[
          SectionCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              MoneyField(
                controller: _opening,
                label: l10n.cashFirstOpeningQuestion,
                isRequired: true,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: Insets.xs),
              Text(l10n.cashFirstOpeningHint, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            ]),
          ),
          const SizedBox(height: Insets.md),
        ],
        // The owner and managers see what should be there before counting;
        // on a first count, from the start typed below.
        if (now.figures case final figures?) ...[
          SectionCard(title: l10n.cashYourDrawer, child: _FiguresTable(figures: now.first ? _fromStart(figures, parseMoney(_opening.text)) : figures)),
          const SizedBox(height: Insets.md),
        ],
        SectionCard(
          title: l10n.cashCountTitle,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: true, label: Text(l10n.cashByNotes), icon: const Icon(AppIcons.coins, size: 18)),
                ButtonSegment(value: false, label: Text(l10n.cashByTotal)),
              ],
              selected: {_byNotes},
              showSelectedIcon: false,
              onSelectionChanged: (value) => setState(() => _byNotes = value.first),
            ),
            const SizedBox(height: Insets.md),
            if (_byNotes)
              for (final note in cashNotes) _NoteRow(note: note, controller: _counts[note]!, onChanged: () => setState(() {}))
            else
              MoneyField(controller: _total, label: l10n.cashTotalCounted, onChanged: (_) => setState(() {})),
            const Divider(height: Insets.xl),
            Row(children: [
              Expanded(child: Text(l10n.cashTotalCounted, style: context.text.titleSmall)),
              Text(formatMoney(counted), style: moneyStyle(context.text.titleLarge)),
            ]),
          ]),
        ),
        const SizedBox(height: Insets.md),
        SectionCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            MoneyField(
              controller: _kept,
              label: l10n.cashKeptQuestion,
              onChanged: (_) => setState(() {}),
              errorText: kept > counted ? l10n.cashKeptTooMuch : null,
            ),
            const SizedBox(height: Insets.sm),
            if (kept <= counted)
              Text(
                owner ? l10n.cashTakingOut(formatMoney(counted - kept)) : l10n.cashGivingOwner(formatMoney(counted - kept)),
                style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            const SizedBox(height: Insets.md),
            AppTextField(
              controller: _note,
              label: l10n.noteOptional,
              maxLines: 2,
              inputFormatters: [LengthLimitingTextInputFormatter(300)],
            ),
          ]),
        ),
      ],
    );
  }
}

/// "৳500 × [3] = ৳1,500"
class _NoteRow extends StatelessWidget {
  const _NoteRow({required this.note, required this.controller, required this.onChanged});
  final int note;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final count = int.tryParse(toWesternDigits(controller.text.trim())) ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        SizedBox(width: 72, child: Text(formatMoney(note), style: moneyStyle(context.text.titleSmall))),
        Text('×', style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
        const SizedBox(width: Insets.sm),
        SizedBox(
          width: 76,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9০-৯]')), LengthLimitingTextInputFormatter(5)],
            decoration: const InputDecoration(isDense: true, hintText: '0'),
            onChanged: (_) => onChanged(),
          ),
        ),
        const Spacer(),
        Text(count > 0 ? formatMoney(note * count) : '', style: moneyStyle(context.text.bodyMedium)),
      ]),
    );
  }
}

// ── One close ──────────────────────────────────────────────────────────────

class CashCloseDetailScreen extends ConsumerWidget {
  const CashCloseDetailScreen({super.key, required this.id, this.fresh = false});
  final String id;

  /// Just saved: the result comes first, as the answer to the count.
  final bool fresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final close = ref.watch(_cashCloseProvider(id));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.cashClose)),
      body: AsyncValueView<CashCloseRecord>(
        value: close,
        onRetry: () => ref.invalidate(_cashCloseProvider(id)),
        data: (close) => ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
          children: [
            _ResultCard(close: close, fresh: fresh),
            const SizedBox(height: Insets.md),
            SectionCard(
              title: l10n.cashHowItAddsUp,
              child: Column(children: [
                _FiguresTable(figures: close.figures),
                KeyValueRow(l10n.cashCounted, formatMoney(close.counted), emphasize: true),
              ]),
            ),
            const SizedBox(height: Insets.md),
            SectionCard(
              child: Column(children: [
                KeyValueRow(l10n.cashKept, formatMoney(close.kept)),
                KeyValueRow(l10n.cashHandedOver, formatMoney(close.handedOver)),
              ]),
            ),
            if (close.notes.isNotEmpty) ...[
              const SizedBox(height: Insets.md),
              SectionCard(
                title: l10n.cashNotesCounted,
                child: Column(children: [
                  for (final note in cashNotes)
                    if (close.notes[note] case final count?)
                      KeyValueRow('${formatMoney(note)} × ${formatNumber(count)}', formatMoney(note * count)),
                ]),
              ),
            ],
            if (close.figures.otherMethods.isNotEmpty) ...[
              const SizedBox(height: Insets.md),
              _OtherMethods(methods: close.figures.otherMethods),
            ],
            if (close.note != null) ...[
              const SizedBox(height: Insets.md),
              SectionCard(title: l10n.note, child: Text(close.note!, style: context.text.bodyMedium)),
            ],
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.close, required this.fresh});
  final CashCloseRecord close;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = close.difference;
    final (icon, color, title) = d == 0
        ? (AppIcons.checkCircleFilled, context.status.success, l10n.cashMatched)
        : d < 0
            ? (AppIcons.warning, context.status.danger, l10n.cashShort(formatMoney(-d)))
            : (AppIcons.info, context.status.warning, l10n.cashOver(formatMoney(d)));
    return AppCard(
      color: color.withValues(alpha: 0.08),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconTile(icon, color: color, size: 48),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.text.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w800)),
              Text(
                l10n.cashExpectedCounted(formatMoney(close.figures.expected), formatMoney(close.counted)),
                style: context.text.bodyMedium,
              ),
            ]),
          ),
        ]),
        const SizedBox(height: Insets.md),
        Text(
          [
            ?close.userName,
            '${formatStoreDateTime(close.periodStart)} – ${formatStoreDateTime(close.closedAt)}',
          ].join(' · '),
          style: context.text.bodySmall?.copyWith(color: context.palette.muted),
        ),
        if (fresh && d != 0) ...[
          const SizedBox(height: Insets.xs),
          Text(l10n.cashOwnerTold, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
        ],
      ]),
    );
  }
}

// ── Home ───────────────────────────────────────────────────────────────────

/// "Close your cash" on Home (plan answer 4গ): when the last close was, and
/// for the owner and managers what should be in their drawer now.
class CashCloseHomeCard extends ConsumerWidget {
  const CashCloseHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(storeProvider)?.can('sales', 'create') ?? false)) return const SizedBox.shrink();
    final l10n = context.l10n;
    final now = ref.watch(cashCurrentProvider).value;
    final last = now?.lastClose;
    final line = [
      if (now?.figures case final figures?) l10n.cashShouldHave(formatMoney(figures.expected)),
      if (now != null) last == null ? l10n.cashNotClosedYet : l10n.cashLastClosed(timeAgo(last.closedAt)),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(top: Insets.lg),
      child: AppCard(
        onTap: () => context.push('/cash-close'),
        child: Row(children: [
          IconTile(AppIcons.coins, color: context.status.success, size: 40),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.cashCloseHome, style: context.text.titleSmall),
              if (line.isNotEmpty) Text(line, style: context.text.bodySmall),
            ]),
          ),
          if (last != null) CashResultChip(difference: last.difference),
          const SizedBox(width: Insets.xs),
          const Icon(AppIcons.chevronRight, size: 18),
        ]),
      ),
    );
  }
}
