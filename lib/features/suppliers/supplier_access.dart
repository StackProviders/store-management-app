import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../core/config/env.dart';
import '../../core/models/models.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/search_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/pickers.dart' show pickItem;
import '../../l10n/l10n.dart';
import '../billing/billing_screen.dart' show ifPlanAllows;
import 'supplier_models.dart';

/// The shop's side of a supplier's login (NEXT_TASKS ২০): the card on their
/// page that gives it, changes the number or takes it away, and the page that
/// says which products they see.

int _changes(Map<String, int> c) => (c['parties'] ?? 0) + (c['purchases'] ?? 0);

/// Null on a server that has no supplier logins yet.
final supplierAccessProvider = FutureProvider.autoDispose.family<Json?, String>((ref, partyId) async {
  ref.watch(changesProvider.select(_changes));
  try {
    return await ref.read(apiClientProvider).getJson('/supplier-access/$partyId', cache: false);
  } on ApiException catch (error) {
    if (error.status == 404) return null;
    rethrow;
  }
});

final supplierChoiceProvider = FutureProvider.autoDispose.family<List<SupplierItem>, String>((ref, partyId) async {
  ref.watch(changesProvider.select((c) => _changes(c) + (c['items'] ?? 0)));
  final data = await ref.read(apiClientProvider).getJson('/supplier-access/$partyId/items', cache: false);
  return data.objList('items').map(SupplierItem.fromJson).toList();
});

class SupplierAccessCard extends ConsumerWidget {
  const SupplierAccessCard({super.key, required this.party});
  final Party party;

  Future<void> _giveNumber(BuildContext context, WidgetRef ref, {String? current}) async {
    final l10n = context.l10n;
    final number = await showAppSheet<String>(
      context,
      title: current == null ? l10n.supplierStockTitle : l10n.supplierChangeNumber,
      builder: (_) => _NumberForm(partyId: party.id, initial: current ?? party.phone ?? '', hint: current == null ? l10n.supplierStockIntro : l10n.supplierChangeNumberHint),
    );
    if (number == null) return;
    ref.invalidate(supplierAccessProvider(party.id));
    // A new number has to be told, or they never look.
    if (context.mounted) await _tell(context, ref, number);
  }

  Future<void> _tell(BuildContext context, WidgetRef ref, String phone) => SharePlus.instance.share(
        ShareParams(text: context.l10n.supplierInvite(ref.read(storeProvider)?.name ?? 'My Store', phone, Env.webOrigin)),
      );

  Future<void> _stop(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final ok = await confirmAction(context, title: l10n.supplierStop, message: l10n.supplierStopBody(party.name), confirmLabel: l10n.supplierStop, destructive: true);
    if (!ok || !context.mounted) return;
    await runTask(context, () => ref.read(apiClientProvider).delete('/supplier-access/${party.id}'), success: l10n.saved);
    ref.invalidate(supplierAccessProvider(party.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    if (store == null || !store.can('purchase', 'read')) return const SizedBox.shrink();
    final data = ref.watch(supplierAccessProvider(party.id)).value;
    if (data == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final manages = store.can('member', 'create');
    final access = data.objOrNull('access');
    final plan = store.has(PlanFeature.supplierLogin);
    if (access == null) {
      if (!manages) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: Insets.md),
        child: SectionCard(
          title: l10n.supplierStockTitle,
          trailing: plan ? null : Icon(AppIcons.lock, size: 18, color: context.palette.subtle),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(l10n.supplierStockIntro, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
            const SizedBox(height: Insets.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: () => ifPlanAllows(context, ref, PlanFeature.supplierLogin, () => _giveNumber(context, ref)),
                icon: const Icon(AppIcons.phone, size: 18),
                label: Text(l10n.supplierLetIn),
              ),
            ),
          ]),
        ),
      );
    }
    final phone = access.str('phone');
    final seen = access.date('lastSeenAt');
    final open = data.integer('openRequests');
    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: SectionCard(
        title: l10n.supplierLoginOn,
        trailing: manages
            ? PopupMenuButton<String>(
                icon: const Icon(AppIcons.dotsVertical),
                onSelected: (action) => switch (action) {
                  'tell' => _tell(context, ref, phone),
                  'number' => _giveNumber(context, ref, current: phone),
                  _ => _stop(context, ref),
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'tell', child: Text(l10n.supplierTell)),
                  PopupMenuItem(value: 'number', child: Text(l10n.supplierChangeNumber)),
                  PopupMenuItem(value: 'stop', child: Text(l10n.supplierStop)),
                ],
              )
            : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(access.boolean('joined') ? AppIcons.checkCircleFilled : AppIcons.clockCounter, size: 20, color: access.boolean('joined') ? context.status.success : context.status.warning),
            const SizedBox(width: Insets.sm),
            Expanded(
              child: Text(
                [
                  phone,
                  if (!access.boolean('joined')) l10n.supplierNotIn else if (seen == null) l10n.supplierNotLooked else l10n.supplierLooked(timeAgo(seen)),
                ].join(' · '),
                style: context.text.bodyMedium,
              ),
            ),
          ]),
          const SizedBox(height: Insets.sm),
          // On the card already: their own side padding would set them in.
          ListTileTheme.merge(
            contentPadding: EdgeInsets.zero,
            child: Column(children: [
              SettingsRow(
                icon: AppIcons.visible,
                title: l10n.supplierSees(formatNumber(access.integer('items'))),
                onTap: () => context.push('/supplier-access/${party.id}/items'),
              ),
              SettingsRow(
                icon: AppIcons.basket,
                iconColor: context.status.info,
                title: l10n.goodsRequests,
                trailing: open == 0 ? null : Badge(label: Text(formatNumber(open)), largeSize: 20),
                onTap: () => context.push('/supplier-requests?party=${party.id}'),
              ),
            ]),
          ),
          if (store.can('purchase', 'create')) ...[
            const SizedBox(height: Insets.sm),
            FilledButton.icon(
              onPressed: () => ifPlanAllows(context, ref, PlanFeature.supplierLogin, () => context.push('/supplier-requests/new?party=${party.id}')),
              icon: const Icon(AppIcons.basket, size: 18),
              label: Text(l10n.askForGoods),
            ),
          ],
        ]),
      ),
    );
  }
}

class _NumberForm extends ConsumerStatefulWidget {
  const _NumberForm({required this.partyId, required this.initial, required this.hint});
  final String partyId;
  final String initial;
  final String hint;

  @override
  ConsumerState<_NumberForm> createState() => _NumberFormState();
}

class _NumberFormState extends ConsumerState<_NumberForm> {
  late final _phone = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final done = await runWithProgress<String?>(context, () async {
      try {
        final data = Json.from(await ref.read(apiClientProvider).put('/supplier-access/${widget.partyId}', body: {'phone': _phone.text.trim()}) as Map);
        return data.obj('access').str('phone');
      } on ApiException catch (error) {
        // Said under the number: it is what has to change.
        final why = switch (error.code) {
          'NUMBER_IN_USE' => l10n.supplierNumberInUse(error.details['partyName']?.toString() ?? ''),
          'VALIDATION_FAILED' => l10n.invalidMobileNumber,
          _ => null,
        };
        if (why == null) rethrow;
        if (mounted) setState(() => _error = why);
        return null;
      }
    });
    if (done != null && mounted) Navigator.pop(context, done);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.hint, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
        const SizedBox(height: Insets.lg),
        AppTextField(
          controller: _phone,
          label: l10n.supplierLoginNumber,
          hint: '01XXXXXXXXX',
          keyboardType: TextInputType.phone,
          prefixIcon: AppIcons.phone,
          errorText: _error,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: Insets.lg),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
      ]),
    );
  }
}

// ── What they see ──────────────────────────────────────────────────────────

class SupplierItemsScreen extends ConsumerStatefulWidget {
  const SupplierItemsScreen({super.key, required this.partyId});
  final String partyId;

  @override
  ConsumerState<SupplierItemsScreen> createState() => _SupplierItemsScreenState();
}

class _SupplierItemsScreenState extends ConsumerState<SupplierItemsScreen> {
  String _search = '';

  /// Switched here and not yet read back, so a switch moves at once.
  final _switched = <String, bool>{};

  Future<void> _set(String itemId, bool show) async {
    setState(() => _switched[itemId] = show);
    await runTask(
      context,
      () => ref.read(apiClientProvider).patch('/supplier-access/${widget.partyId}/items', body: {
        show ? 'show' : 'hide': [itemId],
      }),
    );
    if (!mounted) return;
    ref.invalidate(supplierAccessProvider(widget.partyId));
    // Read back either way: what the server has is what they see.
    try {
      final _ = await ref.refresh(supplierChoiceProvider(widget.partyId).future);
    } catch (_) {
      // The page shows it.
    }
    if (mounted) setState(() => _switched.remove(itemId));
  }

  Future<void> _add() async {
    final item = await pickItem(context, type: 'product', title: context.l10n.addAnotherProduct);
    if (item != null && mounted) await _set(item.id, true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final manages = ref.watch(storeProvider)?.can('member', 'create') ?? false;
    final value = ref.watch(supplierChoiceProvider(widget.partyId));
    final known = value.value;
    Widget page(List<SupplierItem> items) {
      final found = [for (final item in items) if (matchesText(_search, item.name)) item];
      return Column(children: [
        if (items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, Insets.sm),
            child: SearchField(hint: l10n.findItem, voice: true, onChanged: (v) => setState(() => _search = v)),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: Insets.xxl),
            children: [
              if (items.isEmpty)
                EmptyState(icon: AppIcons.items, title: l10n.supplierNoItems, message: l10n.supplierNoItemsHint)
              else ...[
                if (_search.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
                    child: Text(l10n.supplierItemsHint, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
                  ),
                if (found.isEmpty) EmptyState(icon: AppIcons.search, title: l10n.noProductFound),
                for (final item in found)
                  ListRowCard(
                    key: ValueKey(item.id),
                    child: AppListRow(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      leading: AppAvatar(imageUrl: item.image, label: item.name, square: true),
                      title: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text(l10n.stockCountNow([formatQuantity(item.stock), ?item.unit].join(' '))),
                      onTap: manages ? () => _set(item.id, !(_switched[item.id] ?? item.shown)) : null,
                      trailing: Switch(value: _switched[item.id] ?? item.shown, onChanged: manages ? (show) => _set(item.id, show) : null),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ]);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.supplierSees(known == null ? '…' : formatNumber(known.where((i) => _switched[i.id] ?? i.shown).length)))),
      bottomNavigationBar: manages && known != null
          ? BottomActionBar(child: OutlinedButton.icon(onPressed: _add, icon: const Icon(AppIcons.add, size: 18), label: Text(l10n.addAnotherProduct)))
          : null,
      // What is on screen stays while a switch is read back.
      body: known != null ? page(known) : AsyncValueView<List<SupplierItem>>(value: value, onRetry: () => ref.invalidate(supplierChoiceProvider(widget.partyId)), data: page),
    );
  }
}
