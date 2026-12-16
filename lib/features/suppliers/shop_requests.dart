import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/network/api_client.dart' show IdempotencyKey;
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/search_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/qty_stepper.dart';
import '../../l10n/l10n.dart';
import 'request_widgets.dart';
import 'supplier_access.dart';
import 'supplier_models.dart';

/// What the shop asked its suppliers for (NEXT_TASKS ২০). A request moves no
/// stock and no money: when the goods arrive they are bought in as ever, on a
/// purchase that opens with them on it.

int _purchases(Map<String, int> c) => c['purchases'] ?? 0;

class ShopRequestsScreen extends ConsumerWidget {
  const ShopRequestsScreen({super.key, this.partyId});

  /// Only this supplier's, opened from their page.
  final String? partyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.goodsRequests)),
      body: RequestList(
        revision: (ref.watch(activeStoreIdProvider), ref.watch(changesProvider.select(_purchases))),
        load: ({required open, before}) async {
          final data = await ref.read(apiClientProvider).getJson(
                '/supplier-requests',
                query: {'partyId': ?partyId, 'status': open ? 'open' : 'done', 'before': ?before?.toUtc().toIso8601String()},
                cache: false,
              );
          return (requests: data.objList('requests').map(SupplierRequest.fromJson).toList(), hasMore: data.boolean('hasMore'));
        },
        onOpen: (request) => context.push('/supplier-requests/${request.id}'),
        empty: EmptyState(icon: AppIcons.basket, title: l10n.noGoodsRequests, message: partyId == null ? l10n.noGoodsRequestsHint : null),
      ),
    );
  }
}

// ── One request ────────────────────────────────────────────────────────────

final shopRequestProvider = FutureProvider.autoDispose.family<SupplierRequest, String>((ref, id) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select(_purchases));
  return SupplierRequest.fromJson(await ref.read(apiClientProvider).getJson('/supplier-requests/$id', cache: false));
});

class ShopRequestScreen extends ConsumerWidget {
  const ShopRequestScreen({super.key, required this.id});
  final String id;

  Future<void> _post(BuildContext context, WidgetRef ref, String action) async {
    await runTask(context, () => ref.read(apiClientProvider).post('/supplier-requests/$id/$action'), success: context.l10n.saved);
    // Refused because it had moved on, too: show where it stands.
    ref
      ..invalidate(shopRequestProvider(id))
      ..notifyChanged(['purchases']);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final value = ref.watch(shopRequestProvider(id));
    final request = value.value;
    final buys = ref.watch(storeProvider)?.can('purchase', 'create') ?? false;
    final open = request != null && request.status.isOpen && buys;
    return Scaffold(
      appBar: AppBar(
        title: Text(request?.otherName ?? l10n.goodsRequests, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (open)
            PopupMenuButton<String>(
              onSelected: (action) async {
                if (action == 'cancel' &&
                    !await confirmAction(context, title: l10n.cancelRequest, message: l10n.cancelRequestBody, confirmLabel: l10n.cancelRequest, destructive: true)) {
                  return;
                }
                if (context.mounted) await _post(context, ref, action);
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'received', child: Text(l10n.goodsAlreadyIn)),
                PopupMenuItem(value: 'cancel', child: Text(l10n.cancelRequest)),
              ],
            ),
        ],
      ),
      bottomNavigationBar: open
          ? BottomActionBar(
              child: GradientButton(icon: AppIcons.stockBox, label: l10n.goodsArrived, onPressed: () => context.push('/purchases/new?request=$id')),
            )
          : null,
      body: AsyncValueView<SupplierRequest>(
        value: value,
        onRetry: () => ref.invalidate(shopRequestProvider(id)),
        data: (request) => RefreshIndicator(
          onRefresh: () => ref.refresh(shopRequestProvider(id).future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
            children: [
              Wrap(spacing: Insets.sm, runSpacing: Insets.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                RequestChip(request.status),
                Text(formatDateTime(request.createdAt), style: context.text.bodySmall),
              ]),
              if (request.status == RequestStatus.sent) _NotSignedIn(partyId: request.otherId),
              if (request.answerNote case final note?) RequestNote(from: request.otherName, text: note),
              const SizedBox(height: Insets.md),
              SectionCard(
                title: l10n.requestProducts(formatNumber(request.lines.length)),
                child: Column(children: [
                  for (final (i, line) in request.lines.indexed) ...[
                    if (i > 0) Divider(height: Insets.xl, color: context.palette.hairline),
                    Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(line.name, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text('${l10n.requestAsked}: ${line.amount(line.quantity)}', style: context.text.bodySmall),
                        ]),
                      ),
                      if (line.answer case final answer?) ...[const SizedBox(width: Insets.md), AnswerAmount(line: line, answer: answer)],
                    ]),
                  ],
                ]),
              ),
              if (request.note case final note?) RequestNote(from: l10n.yourNote, text: note),
            ],
          ),
        ),
      ),
    );
  }
}

/// Says so when nobody has signed in with the supplier's number yet: the
/// request waits for them, and the shop may want to call.
class _NotSignedIn extends ConsumerWidget {
  const _NotSignedIn({required this.partyId});
  final String partyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(supplierAccessProvider(partyId)).value?.objOrNull('access');
    if (access == null || access.boolean('joined')) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Insets.md),
      child: AppCard(
        child: Row(children: [
          Icon(AppIcons.info, size: 20, color: context.status.warning),
          const SizedBox(width: Insets.md),
          Expanded(child: Text(context.l10n.requestNotSignedIn, style: context.text.bodyMedium)),
        ]),
      ),
    );
  }
}

// ── Asking ─────────────────────────────────────────────────────────────────

/// One thing that can be asked for: a product, or one option of it.
class _Choice {
  _Choice(this.item, {this.variantId, this.variantLabel, required this.stock});
  final SupplierItem item;
  final String? variantId;
  final String? variantLabel;
  final Qty stock;

  Qty quantity = 0;
  bool useSecondaryUnit = false;

  String get key => '${item.id}:${variantId ?? ''}';
  String get name => variantLabel == null ? item.name : '${item.name} ($variantLabel)';
}

class NewRequestScreen extends ConsumerStatefulWidget {
  const NewRequestScreen({super.key, required this.partyId});
  final String partyId;

  @override
  ConsumerState<NewRequestScreen> createState() => _NewRequestScreenState();
}

class _NewRequestScreenState extends ConsumerState<NewRequestScreen> with UnsavedChangesGuard {
  final _note = TextEditingController();
  final _key = IdempotencyKey();

  /// Kept across a list read again while the page is open.
  final _choices = <String, _Choice>{};
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => rememberPristine());
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Object? formFingerprint() => [for (final c in _picked) '${c.key} ${c.quantity} ${c.useSecondaryUnit}', _note.text];

  Iterable<_Choice> get _picked => _choices.values.where((c) => c.quantity > 0);

  List<_Choice> _all(List<SupplierItem> items) => [
        for (final item in items)
          if (item.shown)
            if (item.variants.isEmpty)
              _choices.putIfAbsent('${item.id}:', () => _Choice(item, stock: item.stock))
            else
              for (final v in item.variants)
                _choices.putIfAbsent('${item.id}:${v.id}', () => _Choice(item, variantId: v.id, variantLabel: v.label, stock: v.stock)),
      ];

  String? _unit(_Choice choice) {
    final item = ref.read(catalogProvider).byId(choice.item.id);
    return choice.useSecondaryUnit ? item?.secondaryUnit?.shortName : (item?.unit?.shortName ?? choice.item.unit);
  }

  Future<void> _send(String name) async {
    final l10n = context.l10n;
    final picked = _picked.toList();
    final ok = await showAppSheet<bool>(
      context,
      title: l10n.requestReview(name),
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          // The name gets the room: it is the long part.
          for (final choice in picked)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(child: Text(choice.name, style: context.text.bodyLarge)),
                const SizedBox(width: Insets.md),
                Text([formatQuantity(choice.quantity), ?_unit(choice)].join(' '), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              ]),
            ),
          const SizedBox(height: Insets.md),
          AppTextField(controller: _note, label: l10n.requestNote, hint: l10n.requestNoteHint, maxLines: 2),
          const SizedBox(height: Insets.lg),
          FilledButton.icon(onPressed: () => Navigator.pop(sheet, true), icon: const Icon(AppIcons.basket, size: 18), label: Text(l10n.sendRequest)),
        ]),
      ),
    );
    if (ok != true || !mounted) return;
    final body = {
      'partyId': widget.partyId,
      'lines': [
        for (final choice in picked)
          {'itemId': choice.item.id, 'variantId': ?choice.variantId, 'quantity': jsonQty(choice.quantity), 'useSecondaryUnit': choice.useSecondaryUnit},
      ],
      if (_note.text.trim().isNotEmpty) 'note': _note.text.trim(),
    };
    String? id;
    final sent = await runTask(context, () async {
      final made = await ref.read(apiClientProvider).create('/supplier-requests', body, idempotencyKey: _key.forBody(body));
      id = Json.from(made as Map).str('id');
    }, success: l10n.requestWasSent);
    if (!sent || !mounted) return;
    markSaved();
    ref.notifyChanged(['purchases']);
    context.pushReplacement('/supplier-requests/$id');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = ref.watch(supplierChoiceProvider(widget.partyId));
    final name = ref.watch(supplierAccessProvider(widget.partyId)).value?.strOrNull('partyName') ?? l10n.supplier;
    final known = value.value;
    Widget page(List<SupplierItem> items) {
      final all = _all(items);
      final found = [for (final choice in all) if (matchesText(_search, choice.name)) choice];
      if (all.isEmpty) return EmptyState(icon: AppIcons.items, title: l10n.supplierNoItems, message: l10n.supplierNoItemsHint);
      return Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, Insets.sm),
          child: SearchField(hint: l10n.findItem, voice: true, onChanged: (v) => setState(() => _search = v)),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: Insets.xxl),
            itemCount: found.isEmpty ? 2 : found.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.sm),
                  child: Text(l10n.requestPickHint, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
                );
              }
              if (found.isEmpty) return EmptyState(icon: AppIcons.search, title: l10n.noProductFound);
              return _row(l10n, found[index - 1]);
            },
          ),
        ),
      ]);
    }

    final count = _picked.length;
    return guardPop(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.askForGoods)),
        bottomNavigationBar: BottomActionBar(
          child: GradientButton(
            icon: AppIcons.basket,
            label: count == 0 ? l10n.askForGoods : '${l10n.askForGoods} · ${l10n.requestProducts(formatNumber(count))}',
            onPressed: count == 0 ? null : () => _send(name),
          ),
        ),
        body: known != null ? page(known) : AsyncValueView<List<SupplierItem>>(value: value, onRetry: () => ref.invalidate(supplierChoiceProvider(widget.partyId)), data: page),
      ),
    );
  }

  Widget _row(AppLocalizations l10n, _Choice choice) {
    final item = choice.item;
    final units = ref.read(catalogProvider).byId(item.id);
    return ListRowCard(
      key: ValueKey(choice.key),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Row(children: [
          AppAvatar(imageUrl: item.image, label: item.name, square: true),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(choice.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Wrap(spacing: Insets.sm, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(l10n.stockCountNow([formatQuantity(choice.stock), ?item.unit].join(' ')), style: context.text.bodySmall),
                if (item.runningOut) StatusChip(item.state, dense: true),
              ]),
            ]),
          ),
          const SizedBox(width: Insets.sm),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            QtyStepper(min: 0, value: choice.quantity, onChanged: (q) => setState(() => choice.quantity = q)),
            // The unit asked in; the arrow goes to the product's other one.
            if (choice.quantity > 0 && (units?.hasSecondaryUnit ?? false))
              TextButton.icon(
                onPressed: () => setState(() => choice.useSecondaryUnit = !choice.useSecondaryUnit),
                icon: const Icon(AppIcons.swap, size: 14),
                label: Text(_unit(choice) ?? ''),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              ),
          ]),
        ]),
      ),
    );
  }
}
