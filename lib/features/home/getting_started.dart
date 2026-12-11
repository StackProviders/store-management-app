import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/print/bluetooth_printer.dart' show printerSettingsProvider;
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/paged_list.dart' show SearchField;
import '../../l10n/l10n.dart';

/// Plan step 6: getting a new shop going (answers ড১, ড২, ড৪).

// ── Simple and full mode (ড৪) ─────────────────────────────────────────────

/// Per device. Simple shows only selling, dues, buying stock, expenses and
/// today's figures; everything else is hidden. A shop opened on this phone
/// starts simple; a phone that never chose stays full.
class SimpleModeController extends Notifier<bool> {
  static const _key = 'pref.simpleMode';

  @override
  bool build() => ref.read(preferencesProvider).getBool(_key) ?? false;

  Future<void> set(bool on) async {
    state = on;
    await ref.read(preferencesProvider).setBool(_key, on);
  }
}

final simpleModeProvider = NotifierProvider<SimpleModeController, bool>(SimpleModeController.new);

/// The Home tiles simple mode keeps; selling is the big button.
const simpleHomeTiles = ['khata', 'purchase', 'expense', 'report'];

/// The More pages simple mode keeps, besides the settings.
const simpleMenuRoutes = {'/purchases', '/payments', '/expenses', '/reports'};

/// The switch, in More.
class SimpleModeCard extends ConsumerWidget {
  const SimpleModeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final simple = ref.watch(simpleModeProvider);
    return Padding(
      padding: const EdgeInsets.only(top: Insets.xl),
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: Insets.xs),
        child: SwitchListTile(
          secondary: const Icon(AppIcons.toggle),
          title: Text(l10n.simpleMode, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(simple ? l10n.simpleModeOnHint : l10n.simpleModeOffHint),
          value: simple,
          onChanged: (on) => ref.read(simpleModeProvider.notifier).set(on),
        ),
      ),
    );
  }
}

// ── The Home checklist (ড২) ───────────────────────────────────────────────

final setupProgressProvider = FutureProvider.autoDispose<Json>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => (c['items'] ?? 0) + (c['sales'] ?? 0) + (c['members'] ?? 0)));
  return ref.read(apiClientProvider).getJson('/setup/progress', cache: false);
});

final _checklistHiddenProvider = NotifierProvider<_ChecklistHidden, Set<String>>(_ChecklistHidden.new);

class _ChecklistHidden extends Notifier<Set<String>> {
  static const _key = 'pref.checklistHidden';

  @override
  Set<String> build() => {...?ref.read(preferencesProvider).getStringList(_key)};

  Future<void> hide(String storeId) async {
    state = {...state, storeId};
    await ref.read(preferencesProvider).setStringList(_key, state.toList());
  }
}

/// Five steps, ticked as they get done; gone once all are, or when closed.
/// The owner's (who may change the store).
class SetupChecklistCard extends ConsumerWidget {
  const SetupChecklistCard({super.key, required this.store});
  final StoreContext store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!store.can('organization', 'update') || ref.watch(_checklistHiddenProvider).contains(store.id)) return const SizedBox.shrink();
    final progress = ref.watch(setupProgressProvider).value;
    if (progress == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final printer = ref.watch(printerSettingsProvider).address != null;
    final steps = [
      (done: progress.boolean('items'), label: l10n.setupStepItems, icon: AppIcons.addItem, route: '/items/presets'),
      (done: progress.boolean('sale'), label: l10n.setupStepSale, icon: AppIcons.pos, route: '/pos'),
      (done: progress.boolean('staff'), label: l10n.setupStepStaff, icon: AppIcons.badge, route: '/store/members'),
      (done: printer, label: l10n.setupStepPrinter, icon: AppIcons.print, route: '/settings/printer'),
      (done: progress.boolean('creditSale'), label: l10n.setupStepCredit, icon: AppIcons.due, route: '/pos'),
    ];
    final done = steps.where((step) => step.done).length;
    if (done == steps.length) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(l10n.setupChecklistTitle(formatNumber(done), formatNumber(steps.length)), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
            IconButton(
              tooltip: l10n.close,
              visualDensity: VisualDensity.compact,
              icon: const Icon(AppIcons.close, size: 18),
              onPressed: () => ref.read(_checklistHiddenProvider.notifier).hide(store.id),
            ),
          ]),
          LinearProgressIndicator(value: done / steps.length),
          const SizedBox(height: Insets.sm),
          for (final step in steps)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(step.done ? AppIcons.checkCircle : step.icon, color: step.done ? context.status.success : null),
              title: Text(
                step.label,
                style: TextStyle(fontWeight: FontWeight.w600, decoration: step.done ? TextDecoration.lineThrough : null, color: step.done ? context.palette.muted : null),
              ),
              trailing: step.done ? null : const Icon(AppIcons.chevronRight, size: 18),
              onTap: step.done ? null : () => context.push(step.route),
            ),
        ]),
      ),
    );
  }
}

// ── First-time tips (ড২) ──────────────────────────────────────────────────

/// One line the first time a page opens on this phone.
List<(String, String Function(AppLocalizations))> get _tips => [
      ('/items/presets', (l) => l.tipPresets),
      ('/items/new', (l) => l.tipItemForm),
      ('/purchases/new', (l) => l.tipPurchaseForm),
      ('/payments/new', (l) => l.tipPaymentForm),
      ('/expenses/new', (l) => l.tipExpenseForm),
      ('/pos', (l) => l.tipPos),
      ('/items', (l) => l.tipItems),
      ('/sales', (l) => l.tipSales),
      ('/parties', (l) => l.tipParties),
      ('/purchases', (l) => l.tipPurchases),
      ('/expenses', (l) => l.tipExpenses),
      ('/reports', (l) => l.tipReports),
      ('/payments', (l) => l.tipPayments),
      ('/cash-close', (l) => l.tipCashClose),
    ];

/// Watches where the app goes and shows a page's tip once, as a snack bar
/// with "ঠিক আছে". Seen tips are kept per phone.
class FirstTimeTips extends ConsumerStatefulWidget {
  const FirstTimeTips({super.key, required this.router, required this.child});
  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<FirstTimeTips> createState() => _FirstTimeTipsState();
}

class _FirstTimeTipsState extends ConsumerState<FirstTimeTips> {
  static const _key = 'pref.seenTips';
  String? _last;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_moved);
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_moved);
    super.dispose();
  }

  void _moved() {
    // The top page, pushed ones included (the URL shows only the tab).
    final String path;
    try {
      path = widget.router.state.matchedLocation;
    } catch (_) {
      return;
    }
    if (path == _last) return;
    _last = path;
    if (ref.read(sessionProvider).user == null) return;
    final tip = _tips.where((tip) => path == tip.$1).firstOrNull;
    if (tip == null) return;
    final prefs = ref.read(preferencesProvider);
    final seen = {...?prefs.getStringList(_key)};
    if (seen.contains(tip.$1)) return;
    unawaited(prefs.setStringList(_key, [...seen, tip.$1]));
    // After the page is up, so the snack bar lands on its Scaffold.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final l10n = context.l10n;
      // Queued behind any message already showing ("saved"), and gone as
      // soon as the page it is about is left.
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: _TipText(
          router: widget.router,
          path: tip.$1,
          text: tip.$2(l10n),
        ),
        duration: const Duration(seconds: 8),
        // Goes by itself: a snack bar with an action would otherwise stay.
        persist: false,
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(label: l10n.gotIt, onPressed: () {}),
      ));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A tip's text. Only the snack bar on screen is built, so when its page is
/// no longer on top it can close itself without touching any other message.
class _TipText extends StatefulWidget {
  const _TipText({required this.router, required this.path, required this.text});
  final GoRouter router;
  final String path;
  final String text;

  @override
  State<_TipText> createState() => _TipTextState();
}

class _TipTextState extends State<_TipText> {
  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_check);
    super.dispose();
  }

  void _check() {
    String? path;
    try {
      path = widget.router.state.matchedLocation;
    } catch (_) {}
    if (path == widget.path) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    });
  }

  @override
  Widget build(BuildContext context) => Text(widget.text);
}

// ── Ready-made product lists (ড১) ─────────────────────────────────────────

final presetItemsProvider = FutureProvider.autoDispose<Json>((ref) async {
  ref.watch(activeStoreIdProvider);
  return ref.read(apiClientProvider).getJson('/setup/presets', cache: false);
});

class PresetItemsScreen extends ConsumerStatefulWidget {
  const PresetItemsScreen({super.key});

  @override
  ConsumerState<PresetItemsScreen> createState() => _PresetItemsScreenState();
}

class _PresetItemsScreenState extends ConsumerState<PresetItemsScreen> {
  final _picked = <String>{};
  final _key = IdempotencyKey();
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = ref.watch(presetItemsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.presetTitle)),
      body: AsyncValueView<Json>(
        value: value,
        onRetry: () => ref.invalidate(presetItemsProvider),
        data: (data) {
          final items = data.objList('items');
          final shown = _filter.isEmpty ? items : items.where((item) => item.str('name').toLowerCase().contains(_filter)).toList();
          final groups = <String, List<Json>>{};
          for (final item in shown) {
            groups.putIfAbsent(item.str('category'), () => []).add(item);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
            children: [
              Text(l10n.presetHint, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
              const SizedBox(height: Insets.sm),
              SearchField(hint: l10n.searchNameOrCode, onChanged: (v) => setState(() => _filter = v.trim().toLowerCase())),
              for (final MapEntry(key: category, value: rows) in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: Insets.lg, bottom: Insets.xs),
                  child: Row(children: [
                    Expanded(child: Text(category, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                    TextButton(
                      onPressed: () => setState(() {
                        final free = [for (final row in rows) if (!row.boolean('exists')) row.str('key')];
                        _picked.containsAll(free) ? _picked.removeAll(free) : _picked.addAll(free);
                      }),
                      child: Text(l10n.tickAll),
                    ),
                  ]),
                ),
                Card(
                  child: Column(children: [
                    for (final row in rows)
                      CheckboxListTile(
                        dense: true,
                        value: row.boolean('exists') || _picked.contains(row.str('key')),
                        onChanged: row.boolean('exists') ? null : (on) => setState(() => on == true ? _picked.add(row.str('key')) : _picked.remove(row.str('key'))),
                        title: Text(row.str('name')),
                        subtitle: Text(row.boolean('exists') ? l10n.presetAlreadyAdded : row.str('unit')),
                      ),
                  ]),
                ),
              ],
            ],
          );
        },
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(
          onPressed: _picked.isEmpty ? null : _save,
          child: Text(l10n.presetAddCount(formatNumber(_picked.length))),
        ),
      ),
    );
  }

  Future<void> _save() async {
    final body = {'keys': _picked.toList()};
    final result = await runWithProgress<Json>(
      context,
      () async => Json.from(await ref.read(apiClientProvider).post('/setup/presets', body: body, idempotencyKey: _key.forBody(body)) as Map),
    );
    if (result == null || !mounted) return;
    ref.notifyChanged(['items']);
    showSuccess(context, context.l10n.presetAdded(formatNumber(result.integer('created'))));
    context.go('/items');
  }
}
