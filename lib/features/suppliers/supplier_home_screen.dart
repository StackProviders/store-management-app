import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/utils/search_text.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/qty_stepper.dart';
import '../../l10n/l10n.dart';
import '../sales/unsent_screens.dart' show guardSignOut;
import 'request_widgets.dart';
import 'supplier_models.dart';

/// The supplier's side (NEXT_TASKS ২০): the shops that let them in, how much
/// of their products each has, and what each asks for. No store is open here,
/// so every call goes without one and nothing of a shop's own pages is used.

/// A push that arrives while the app is open counts as a notification, and is
/// how these pages learn of a new request; there is no store to sync with.
int _pushes(Map<String, int> c) => c['notifications'] ?? 0;

final supplierShopsProvider = FutureProvider.autoDispose<List<SupplierShop>>((ref) async {
  ref.watch(changesProvider.select(_pushes));
  final data = await ref.read(apiClientProvider).getJson('/supplier/shops', noStore: true, cache: false);
  final shops = data.objList('shops').map(SupplierShop.fromJson).toList();
  // A shop may have let them in, or out, since they signed in.
  if (ref.mounted) await ref.read(sessionProvider.notifier).setSupplierShops(shops);
  return shops;
});

final supplierStockProvider = FutureProvider.autoDispose.family<List<SupplierItem>, String>((ref, shopId) async {
  final data = await ref.read(apiClientProvider).getJson('/supplier/shops/$shopId/items', noStore: true, cache: false);
  return data.objList('items').map(SupplierItem.fromJson).toList();
});

final supplierRequestProvider = FutureProvider.autoDispose.family<SupplierRequest, String>((ref, id) async {
  ref.watch(changesProvider.select(_pushes));
  return SupplierRequest.fromJson(await ref.read(apiClientProvider).getJson('/supplier/requests/$id', noStore: true, cache: false));
});

/// Waiting for this supplier's answer, across every shop.
final _waitingProvider = FutureProvider.autoDispose<List<SupplierRequest>>((ref) async {
  ref.watch(changesProvider.select(_pushes));
  final data = await ref.read(apiClientProvider).getJson('/supplier/requests', query: {'status': 'open'}, noStore: true, cache: false);
  return data.objList('requests').map(SupplierRequest.fromJson).where((r) => r.status == RequestStatus.sent).toList();
});

class SupplierHomeScreen extends ConsumerWidget {
  const SupplierHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final session = ref.watch(sessionProvider);
    final hasStore = session.status == SessionStatus.ready;
    final waiting = ref.watch(_waitingProvider).value ?? const [];
    Future<void> reload() async {
      ref.invalidate(_waitingProvider);
      final _ = await ref.refresh(supplierShopsProvider.future);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.shopsISupply),
        // Their own pages are the whole app for someone without a store.
        automaticallyImplyLeading: hasStore,
        actions: [
          if (!hasStore)
            PopupMenuButton<String>(
              onSelected: (action) async {
                switch (action) {
                  case 'signOut':
                    if (!await guardSignOut(context, ref, offerList: false) || !context.mounted) return;
                    final ok = await confirmAction(context, title: l10n.signOutThisDevice, confirmLabel: l10n.signOut, destructive: true);
                    if (ok) await ref.read(sessionProvider.notifier).signOut();
                  default:
                    await context.push(action);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: '/account', child: Text(l10n.account)),
                PopupMenuItem(value: '/settings', child: Text(l10n.appSettings)),
                PopupMenuItem(value: '/stores', child: Text(l10n.openYourShop)),
                PopupMenuItem(value: 'signOut', child: Text(l10n.signOut)),
              ],
            ),
        ],
      ),
      body: AsyncValueView<List<SupplierShop>>(
        value: ref.watch(supplierShopsProvider),
        onRetry: reload,
        data: (shops) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(
            padding: const EdgeInsets.only(bottom: Insets.xxl),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, Insets.md),
                child: Text(l10n.supplierHomeHint, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
              ),
              SectionLabel(l10n.newGoodsRequests, padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.lg, Insets.xs)),
              if (waiting.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.xs),
                  child: AppCard(
                    child: Row(children: [
                      Icon(AppIcons.checkCircle, color: context.status.success),
                      const SizedBox(width: Insets.md),
                      Expanded(child: Text(l10n.noNewRequests, style: context.text.bodyMedium)),
                    ]),
                  ),
                )
              else
                for (final request in waiting)
                  RequestRow(key: ValueKey(request.id), request: request, forSupplier: true, showStatus: false, onTap: () => context.push('/supplier/requests/${request.id}')),
              SectionLabel(l10n.suppliedShops, padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.xl, Insets.lg, Insets.xs)),
              for (final shop in shops) SupplierShopRow(key: ValueKey(shop.id), shop: shop),
            ],
          ),
        ),
      ),
    );
  }
}

/// A shop this person supplies, here and in the store switcher.
class SupplierShopRow extends StatelessWidget {
  const SupplierShopRow({super.key, required this.shop});
  final SupplierShop shop;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListRowCard(
      child: AppListRow(
        onTap: () => context.push('/supplier/shops/${shop.id}'),
        crossAxisAlignment: CrossAxisAlignment.center,
        leading: AppAvatar(imageUrl: shop.logo, label: shop.name, square: true),
        title: Text(shop.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(shop.paused ? l10n.shopNotSharing : l10n.asSupplier),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (shop.openRequests > 0) ...[Badge(label: Text(formatNumber(shop.openRequests)), largeSize: 20), const SizedBox(width: Insets.sm)],
          Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
        ]),
      ),
    );
  }
}

// ── One shop ───────────────────────────────────────────────────────────────

class SupplierShopScreen extends ConsumerStatefulWidget {
  const SupplierShopScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<SupplierShopScreen> createState() => _SupplierShopScreenState();
}

class _SupplierShopScreenState extends ConsumerState<SupplierShopScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this);
  String _search = '';
  bool _runningOut = false;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _leave(String name) async {
    final l10n = context.l10n;
    final ok = await confirmAction(context, title: l10n.leaveShopTitle(name), message: l10n.leaveShopBody, confirmLabel: l10n.leaveShop, destructive: true);
    if (!ok || !mounted) return;
    final router = GoRouter.of(context);
    final left = await runTask(context, () => ref.read(apiClientProvider).delete('/supplier/shops/${widget.id}', noStore: true));
    if (!left) return;
    ref.invalidate(supplierShopsProvider);
    final session = ref.read(sessionProvider);
    // Before the session drops the shop: the last one gone takes these pages with it.
    if (router.canPop()) router.pop();
    await ref.read(sessionProvider.notifier).setSupplierShops([for (final shop in session.supplierShops) if (shop.id != widget.id) shop]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shop = ref.watch(sessionProvider.select((s) => s.supplierShops.where((shop) => shop.id == widget.id).firstOrNull));
    final name = shop?.name ?? '';
    return Scaffold(
      appBar: AppBar(
        title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          PopupMenuButton<String>(
            onSelected: (_) => _leave(name),
            itemBuilder: (_) => [PopupMenuItem(value: 'leave', child: Text(l10n.leaveShop))],
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, 0),
          child: PillTabBar(controller: _tabs, labels: [l10n.tileStock, l10n.goodsRequests]),
        ),
        Expanded(
          child: TabBarView(controller: _tabs, children: [
            KeepAlivePage(child: _stock(l10n)),
            KeepAlivePage(
              child: RequestList(
                forSupplier: true,
                revision: ref.watch(changesProvider.select(_pushes)),
                load: ({required open, before}) async {
                  final data = await ref.read(apiClientProvider).getJson(
                        '/supplier/requests',
                        query: {'shopId': widget.id, 'status': open ? 'open' : 'done', 'before': ?before?.toUtc().toIso8601String()},
                        noStore: true,
                        cache: false,
                      );
                  return (requests: data.objList('requests').map(SupplierRequest.fromJson).toList(), hasMore: data.boolean('hasMore'));
                },
                onOpen: (request) => context.push('/supplier/requests/${request.id}'),
                empty: EmptyState(icon: AppIcons.basket, title: l10n.noGoodsRequests),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _stock(AppLocalizations l10n) {
    final provider = supplierStockProvider(widget.id);
    Future<void> reload() => ref.refresh(provider.future);
    final value = ref.watch(provider);
    if (value.error case ApiException(code: 'SHOP_PAUSED')) {
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(children: [EmptyState(icon: AppIcons.hidden, title: l10n.shopNotSharing, message: l10n.shopNotSharingHint)]),
      );
    }
    return AsyncValueView<List<SupplierItem>>(
      value: value,
      onRetry: reload,
      data: (items) {
        final found = [
          for (final item in items)
            if ((!_runningOut || item.runningOut) && matchesText(_search, item.name)) item,
        ];
        return Column(children: [
          if (items.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, 0),
              child: SearchField(hint: l10n.findItem, voice: true, onChanged: (v) => setState(() => _search = v)),
            ),
            FilterBar(children: [
              FilterPill(label: '${l10n.all} (${formatNumber(items.length)})', active: !_runningOut, chevron: false, onTap: () => setState(() => _runningOut = false)),
              FilterPill(
                label: '${l10n.onlyRunningOut} (${formatNumber(items.where((i) => i.runningOut).length)})',
                active: _runningOut,
                chevron: false,
                onTap: () => setState(() => _runningOut = true),
              ),
            ]),
          ],
          Expanded(
            child: RefreshIndicator(
              onRefresh: reload,
              child: found.isEmpty
                  ? ListView(children: [
                      items.isEmpty
                          ? EmptyState(icon: AppIcons.items, title: l10n.shopNoItems)
                          : EmptyState(icon: AppIcons.search, title: _runningOut && _search.isEmpty ? l10n.nothingRunningOut : l10n.noProductFound),
                    ])
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: Insets.xxl),
                      itemCount: found.length,
                      itemBuilder: (_, i) => _StockRow(key: ValueKey(found[i].id), item: found[i]),
                    ),
            ),
          ),
        ]);
      },
    );
  }
}

class _StockRow extends StatelessWidget {
  const _StockRow({super.key, required this.item});
  final SupplierItem item;

  @override
  Widget build(BuildContext context) => ListRowCard(
        child: AppListRow(
          leading: AppAvatar(imageUrl: item.image, label: item.name, square: true),
          title: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: item.variants.isEmpty ? null : Text([for (final v in item.variants) '${v.label}: ${formatQuantity(v.stock)}'].join(' · ')),
          trailing: StockAmount(item),
        ),
      );
}

// ── A request, and the answer ──────────────────────────────────────────────

class SupplierAnswerScreen extends ConsumerStatefulWidget {
  const SupplierAnswerScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<SupplierAnswerScreen> createState() => _SupplierAnswerScreenState();
}

class _SupplierAnswerScreenState extends ConsumerState<SupplierAnswerScreen> {
  final _note = TextEditingController();

  /// What they will send, line by line; null until the request is read, and
  /// while an answer already given is only shown.
  List<Qty>? _quantities;

  /// The answer is in: what is on screen until it is read again is the old one.
  bool _told = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _edit(SupplierRequest request) {
    _quantities = [for (final line in request.lines) line.answer ?? line.quantity];
    _note.text = request.answerNote ?? '';
  }

  Future<void> _send(List<Qty> quantities) async {
    final ok = await runTask(
      context,
      () => ref.read(apiClientProvider).post(
            '/supplier/requests/${widget.id}/answer',
            body: {'quantities': [for (final q in quantities) jsonQty(q)], if (_note.text.trim().isNotEmpty) 'note': _note.text.trim()},
            noStore: true,
          ),
      success: context.l10n.answerSent,
    );
    // Told or refused, what the server has now is what to show.
    if (!mounted) return;
    if (ok) {
      setState(() {
        _quantities = null;
        _told = true;
      });
    }
    ref
      ..invalidate(supplierRequestProvider(widget.id))
      ..invalidate(supplierShopsProvider)
      ..invalidate(_waitingProvider);
  }

  Future<void> _decline(SupplierRequest request) async {
    final l10n = context.l10n;
    if (!await confirmAction(context, title: l10n.cannotSendTitle, confirmLabel: l10n.cannotSend, destructive: true) || !mounted) return;
    await _send([for (final _ in request.lines) 0]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = ref.watch(supplierRequestProvider(widget.id));
    final request = value.value;
    // One never answered opens ready to answer.
    if (request != null && request.status == RequestStatus.sent && _quantities == null && !_told) _edit(request);
    final quantities = request != null && request.status.canAnswer ? _quantities : null;
    final all = quantities != null && [for (final (i, line) in request!.lines.indexed) quantities[i] >= line.quantity].every((full) => full);
    final none = quantities != null && quantities.every((q) => q <= 0);
    return Scaffold(
      appBar: AppBar(title: Text(request == null ? l10n.goodsRequests : l10n.shopAsked(request.otherName), maxLines: 1, overflow: TextOverflow.ellipsis)),
      bottomNavigationBar: request == null || !request.status.canAnswer
          ? null
          : BottomActionBar(
              child: quantities == null
                  ? OutlinedButton.icon(onPressed: () => setState(() => _edit(request)), icon: const Icon(AppIcons.edit, size: 18), label: Text(l10n.changeAnswer))
                  : Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _decline(request),
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
                          child: Text(l10n.cannotSend),
                        ),
                      ),
                      const SizedBox(width: Insets.md),
                      Expanded(
                        flex: 2,
                        child: GradientButton(icon: AppIcons.check, label: all ? l10n.sendAllOfIt : l10n.sendThisMuch, onPressed: none ? null : () => _send(quantities)),
                      ),
                    ]),
            ),
      body: AsyncValueView<SupplierRequest>(
        value: value,
        onRetry: () => ref.invalidate(supplierRequestProvider(widget.id)),
        data: (request) => RefreshIndicator(
          onRefresh: () => ref.refresh(supplierRequestProvider(widget.id).future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.xxl),
            children: [
              Align(alignment: AlignmentDirectional.centerStart, child: RequestChip(request.status, forSupplier: true)),
              if (request.note case final note?) RequestNote(from: request.otherName, text: note),
              const SizedBox(height: Insets.md),
              SectionCard(
                title: quantities == null ? l10n.requestProducts(formatNumber(request.lines.length)) : l10n.howManyWillYouSend,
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
                      const SizedBox(width: Insets.md),
                      if (quantities != null)
                        QtyStepper(
                          min: 0,
                          value: quantities[i],
                          onChanged: (q) => setState(() => quantities[i] = q > line.quantity ? line.quantity : q),
                        )
                      else if (line.answer case final answer?)
                        AnswerAmount(line: line, answer: answer),
                    ]),
                  ],
                ]),
              ),
              if (quantities != null) ...[
                const SizedBox(height: Insets.lg),
                AppTextField(controller: _note, label: l10n.answerNote, hint: l10n.answerNoteHint, maxLines: 2),
              ] else if (request.answerNote case final note?)
                RequestNote(from: l10n.yourAnswer, text: note),
            ],
          ),
        ),
      ),
    );
  }
}
