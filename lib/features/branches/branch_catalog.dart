import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme.dart';
import '../../core/catalog.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/shop_types.dart' show normalizeBdMobile;
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../l10n/l10n.dart';
import '../auth/phone_prompts.dart';
import '../store/store_screens.dart' show roleLabel;

/// Plan step 5গ: the main store's products and people across its branches
/// (answers ঞ১–ঞ১৪). Every page here is the main store owner's, in the main
/// store; the server refuses anyone else.

// ── Models ────────────────────────────────────────────────────────────────

/// A shop of the group, as `shopRef` sends it.
class GroupShop {
  const GroupShop({required this.id, required this.name, this.code, this.isMain = false, this.isGodown = false});
  final String id;
  final String name;
  final String? code;
  final bool isMain;
  final bool isGodown;

  String get label => code == null ? name : '$name ($code)';

  factory GroupShop.fromJson(Json json) => GroupShop(
        id: json.str('id'),
        name: json.str('name'),
        code: json.strOrNull('code'),
        isMain: json.boolean('isMain'),
        isGodown: json.boolean('isGodown'),
      );
}

typedef ShopPrices = ({String storeId, String? itemId, Money? sale, Money? wholesale, Money? mrp});

/// A main store product whose price differs in a branch, or that a branch lacks (ঞ৬).
class PriceDiff {
  const PriceDiff({required this.id, required this.name, this.itemCode, required this.sale, this.wholesale, this.mrp, required this.shops});
  final String id;
  final String name;
  final String? itemCode;
  final Money sale;
  final Money? wholesale;
  final Money? mrp;
  final List<ShopPrices> shops;

  factory PriceDiff.fromJson(Json json) => PriceDiff(
        id: json.str('id'),
        name: json.str('name'),
        itemCode: json.strOrNull('itemCode'),
        sale: json.money('salePrice'),
        wholesale: json.moneyOrNull('wholesalePrice'),
        mrp: json.moneyOrNull('mrp'),
        shops: [
          for (final row in json.objList('shops'))
            (
              storeId: row.str('storeId'),
              itemId: row.strOrNull('itemId'),
              sale: row.moneyOrNull('salePrice'),
              wholesale: row.moneyOrNull('wholesalePrice'),
              mrp: row.moneyOrNull('mrp'),
            ),
        ],
      );
}

class PriceDiffs {
  const PriceDiffs({required this.shops, required this.count, required this.items});
  final List<GroupShop> shops;
  final int count;
  final List<PriceDiff> items;

  factory PriceDiffs.fromJson(Json json) => PriceDiffs(
        shops: json.objList('shops').map(GroupShop.fromJson).toList(),
        count: json.integer('count'),
        items: json.objList('items').map(PriceDiff.fromJson).toList(),
      );
}

/// A product a branch made itself (ঞ৮).
class OwnItem {
  const OwnItem({required this.id, required this.storeId, required this.name, this.itemCode, required this.stock, required this.sale});
  final String id;
  final String storeId;
  final String name;
  final String? itemCode;
  final Qty stock;
  final Money sale;

  factory OwnItem.fromJson(Json json) => OwnItem(
        id: json.str('id'),
        storeId: json.str('storeId'),
        name: json.str('name'),
        itemCode: json.strOrNull('itemCode'),
        stock: json.qty('stock'),
        sale: json.money('salePrice'),
      );
}

class OwnItems {
  const OwnItems({required this.shops, required this.items});
  final List<GroupShop> shops;
  final List<OwnItem> items;

  factory OwnItems.fromJson(Json json) =>
      OwnItems(shops: json.objList('shops').map(GroupShop.fromJson).toList(), items: json.objList('items').map(OwnItem.fromJson).toList());
}

class GroupPerson {
  const GroupPerson({required this.userId, required this.name, this.phone, required this.shops});
  final String userId;
  final String name;
  final String? phone;

  /// (storeId, role) in each shop they work in.
  final List<(String, String)> shops;

  factory GroupPerson.fromJson(Json json) => GroupPerson(
        userId: json.str('userId'),
        name: json.str('name'),
        phone: json.strOrNull('phone'),
        shops: [for (final row in json.objList('shops')) (row.str('storeId'), row.str('role'))],
      );
}

class GroupPeople {
  const GroupPeople({required this.shops, required this.people, required this.invited});
  final List<GroupShop> shops;
  final List<GroupPerson> people;

  /// (contact, [(storeId, role, invitationId)]).
  final List<(String?, List<(String, String, String)>)> invited;

  GroupShop? shop(String id) => shops.where((shop) => shop.id == id).firstOrNull;

  factory GroupPeople.fromJson(Json json) => GroupPeople(
        shops: json.objList('shops').map(GroupShop.fromJson).toList(),
        people: json.objList('people').map(GroupPerson.fromJson).toList(),
        invited: [
          for (final row in json.objList('invited'))
            (row.strOrNull('email'), [for (final shop in row.objList('shops')) (shop.str('storeId'), shop.str('role'), shop.str('invitationId'))]),
        ],
      );
}

// ── Providers ─────────────────────────────────────────────────────────────

int _items(Ref ref) => ref.watch(changesProvider.select((c) => c['items'] ?? 0));

final priceDiffsProvider = FutureProvider.autoDispose<PriceDiffs>((ref) async {
  ref.watch(activeStoreIdProvider);
  _items(ref);
  return PriceDiffs.fromJson(await ref.read(apiClientProvider).getJson('/branches/price-diffs', cache: false));
});

final ownItemsProvider = FutureProvider.autoDispose<OwnItems?>((ref) async {
  ref.watch(activeStoreIdProvider);
  if (!ref.watch(storeProvider.select(mayPushToBranches))) return null;
  _items(ref);
  return OwnItems.fromJson(await ref.read(apiClientProvider).getJson('/branches/own-items', cache: false));
});

final groupPeopleProvider = FutureProvider.autoDispose<GroupPeople>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['members'] ?? 0));
  return GroupPeople.fromJson(await ref.read(apiClientProvider).getJson('/branches/people', cache: false));
});

/// The main store's owner, in the main store of a group (ঞ৭): products and
/// prices go from here to every branch.
bool mayPushToBranches(StoreContext? store) => store != null && store.seesAllShops && (store.branch?.isMain ?? false);

/// "শাখার ম্যানেজার" in a branch, "ম্যানেজার" in the main store (ঞ১০).
String shopRoleLabel(String role, {required bool inBranch}) =>
    role == 'manager' && inBranch ? currentL10n.roleBranchManager : roleLabel(role);

// ── "শাখাতেও যোগ করুন / বদলান" on the product form (ঞ১, ঞ৩, ঞ৪) ────────

class BranchPushTick extends StatelessWidget {
  const BranchPushTick({super.key, required this.value, required this.isEdit, required this.onChanged});
  final bool value;
  final bool isEdit;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      child: CheckboxListTile(
        value: value,
        onChanged: (v) => onChanged(v ?? false),
        secondary: const Icon(AppIcons.branches),
        title: Text(isEdit ? l10n.pushToBranchesEdit : l10n.pushToBranchesNew),
        subtitle: Text(isEdit ? l10n.pushToBranchesEditHelp : l10n.pushToBranchesNewHelp),
      ),
    );
  }
}

/// Before an edited product goes to the branches: "২টি শাখায় দাম আলাদা ছিল"
/// (ঞ৩). False when the owner stops.
Future<bool> confirmBranchPrices(
  BuildContext context,
  WidgetRef ref, {
  required String itemId,
  required Money sale,
  Money? wholesale,
  Money? mrp,
}) async {
  Json data;
  try {
    data = await ref.read(apiClientProvider).getJson('/branches/item-stock/$itemId', cache: false);
  } catch (_) {
    return true;
  }
  bool same(Money? a, Money? b) => roundMoney(a ?? 0) == roundMoney(b ?? 0);
  final differing = [
    for (final shop in data.objList('shops'))
      if (!shop.boolean('isCurrent') &&
          shop.strOrNull('itemId') != null &&
          (!same(shop.moneyOrNull('salePrice'), sale) ||
              !same(shop.moneyOrNull('wholesalePrice'), wholesale) ||
              !same(shop.moneyOrNull('mrp'), mrp)))
        shop.str('name'),
  ];
  if (differing.isEmpty || !context.mounted) return true;
  return confirmAction(
    context,
    title: context.l10n.branchPricesDiffered(formatNumber(differing.length)),
    message: '${differing.join(', ')}\n${context.l10n.mainPriceWins}',
    confirmLabel: context.l10n.pushToBranchesEdit,
  );
}

// ── "শাখায় দাম মেলান" (ঞ৬) ─────────────────────────────────────────────

class PriceSyncScreen extends ConsumerStatefulWidget {
  const PriceSyncScreen({super.key});

  @override
  ConsumerState<PriceSyncScreen> createState() => _PriceSyncScreenState();
}

class _PriceSyncScreenState extends ConsumerState<PriceSyncScreen> {
  final _picked = <String>{};
  final _key = IdempotencyKey();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = ref.watch(priceDiffsProvider);
    final data = value.value;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.matchBranchPrices)),
      body: AsyncValueView<PriceDiffs>(
        value: value,
        onRetry: () => ref.invalidate(priceDiffsProvider),
        data: (data) {
          if (data.items.isEmpty) {
            return EmptyState(icon: AppIcons.checkCircle, title: l10n.branchPricesMatch, message: l10n.branchPricesMatchHelp);
          }
          final all = data.items.every((item) => _picked.contains(item.id));
          return ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
            children: [
              Text(l10n.matchBranchPricesHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: all,
                onChanged: (v) => setState(() => v == true ? _picked.addAll(data.items.map((i) => i.id)) : _picked.clear()),
                title: Text(l10n.selectAllCount(data.count)),
              ),
              for (final item in data.items) _PriceRow(item: item, shops: data.shops, picked: _picked.contains(item.id), onChanged: (v) => setState(() => v ? _picked.add(item.id) : _picked.remove(item.id))),
            ],
          );
        },
      ),
      bottomNavigationBar: data == null || data.items.isEmpty
          ? null
          : BottomActionBar(
              child: FilledButton.icon(
                onPressed: _picked.isEmpty ? null : _push,
                icon: const Icon(AppIcons.sync),
                label: Text(l10n.pushToBranchesCount(formatNumber(_picked.length))),
              ),
            ),
    );
  }

  Future<void> _push() async {
    final l10n = context.l10n;
    final ok = await confirmAction(context, title: l10n.pushToBranchesCount(formatNumber(_picked.length)), message: l10n.mainPriceWins);
    if (!ok || !mounted) return;
    final body = {'itemIds': _picked.toList()};
    final result = await runWithProgress<Json>(context, () async => Json.from(await ref.read(apiClientProvider).post('/branches/push-items', body: body, idempotencyKey: _key.forBody(body)) as Map));
    if (result == null || !mounted) return;
    showSuccess(context, l10n.pushedToBranches(formatNumber(result.integer('updated')), formatNumber(result.integer('created'))));
    setState(_picked.clear);
    ref.notifyChanged(['items']);
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({required this.item, required this.shops, required this.picked, required this.onChanged});
  final PriceDiff item;
  final List<GroupShop> shops;
  final bool picked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = context.text.bodySmall?.copyWith(color: context.palette.muted);
    String price(Money? sale, Money? wholesale, Money? mrp) => [
          formatMoney(sale ?? 0),
          if (wholesale != null && wholesale > 0) '${l10n.wholesaleShort} ${formatMoney(wholesale)}',
          if (mrp != null && mrp > 0) 'MRP ${formatMoney(mrp)}',
        ].join(' · ');
    return Card(
      child: CheckboxListTile(
        value: picked,
        onChanged: (v) => onChanged(v ?? false),
        title: Text(item.itemCode == null ? item.name : '${item.name} (${item.itemCode})', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${l10n.mainStore}: ${price(item.sale, item.wholesale, item.mrp)}', style: context.text.bodySmall),
          for (final shop in item.shops)
            Text(
              '${shops.where((s) => s.id == shop.storeId).firstOrNull?.label ?? ''}: '
              '${shop.itemId == null ? l10n.notInShop : price(shop.sale, shop.wholesale, shop.mrp)}',
              style: shop.itemId == null || roundMoney(shop.sale ?? 0) != roundMoney(item.sale) ? context.text.bodySmall?.copyWith(color: context.status.danger) : muted,
            ),
        ]),
      ),
    );
  }
}

// ── "শাখার নিজের পণ্য" (ঞ৮, ঞ৯) ─────────────────────────────────────────

/// The count on the main store's Items list; nothing when there are none.
class OwnItemsBanner extends ConsumerWidget {
  const OwnItemsBanner({super.key, required this.onOpen});
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(ownItemsProvider).value?.items.length ?? 0;
    if (count == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
      child: AppCard(
        onTap: onOpen,
        child: Row(children: [
          IconTile(AppIcons.branches, color: context.status.info, size: 36),
          const SizedBox(width: Insets.md),
          Expanded(child: Text(context.l10n.branchOwnItems(formatNumber(count)), style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
          const Icon(AppIcons.chevronRight, size: 18),
        ]),
      ),
    );
  }
}

class OwnItemsScreen extends ConsumerStatefulWidget {
  const OwnItemsScreen({super.key});

  @override
  ConsumerState<OwnItemsScreen> createState() => _OwnItemsScreenState();
}

class _OwnItemsScreenState extends ConsumerState<OwnItemsScreen> {
  final _picked = <String>{};

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = ref.watch(ownItemsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.branchOwnItemsTitle)),
      body: AsyncValueView<OwnItems?>(
        value: value,
        onRetry: () => ref.invalidate(ownItemsProvider),
        data: (data) {
          if (data == null || data.items.isEmpty) {
            return EmptyState(icon: AppIcons.items, title: l10n.noBranchOwnItems);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
            children: [
              Text(l10n.branchOwnItemsHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
              for (final shop in data.shops)
                if (data.items.any((item) => item.storeId == shop.id)) ...[
                  SectionLabel(shop.label, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm)),
                  Card(
                    child: Column(children: [
                      for (final item in data.items.where((item) => item.storeId == shop.id))
                        CheckboxListTile(
                          value: _picked.contains(item.id),
                          onChanged: (v) => setState(() => v == true ? _picked.add(item.id) : _picked.remove(item.id)),
                          title: Text(item.itemCode == null ? item.name : '${item.name} (${item.itemCode})'),
                          subtitle: Text('${formatMoney(item.sale)} · ${l10n.inStockCount(formatQuantity(item.stock))}'),
                        ),
                    ]),
                  ),
                ],
            ],
          );
        },
      ),
      bottomNavigationBar: (value.value?.items.isEmpty ?? true)
          ? null
          : BottomActionBar(
              child: FilledButton.icon(
                onPressed: _picked.isEmpty ? null : () => _promote(value.value!),
                icon: const Icon(AppIcons.arrowUp),
                label: Text(l10n.promoteToAllShops),
              ),
            ),
    );
  }

  Future<void> _promote(OwnItems data) async {
    final l10n = context.l10n;
    final api = ref.read(apiClientProvider);
    String shopName(String id) => data.shops.where((s) => s.id == id).firstOrNull?.label ?? l10n.mainStore;
    final preview = await runWithProgress<Json>(context, () async => Json.from(await api.post('/branches/promote', body: {'itemIds': _picked.toList(), 'confirm': false}) as Map));
    if (preview == null || !mounted) return;
    // What joins what first (ঞ৯): a product already in another shop is linked, not made twice.
    final lines = [
      for (final plan in preview.objList('items'))
        [
          plan.str('name'),
          for (final join in plan.objList('joins')) '  ${l10n.promoteJoins(shopName(join.str('storeId')), join.str('name'))}',
          if (plan.strList('makes').isNotEmpty) '  ${l10n.promoteMakes(plan.strList('makes').map(shopName).join(', '))}',
        ].join('\n'),
    ];
    final ok = await confirmAction(context, title: l10n.promoteToAllShops, message: lines.join('\n\n'), confirmLabel: l10n.promoteConfirm);
    if (!ok || !mounted) return;
    final done = await runWithProgress<bool>(context, () async {
      await api.post('/branches/promote', body: {'itemIds': _picked.toList(), 'confirm': true});
      return true;
    });
    if (done != true || !mounted) return;
    showSuccess(context, l10n.promoted(formatNumber(_picked.length)));
    setState(_picked.clear);
    ref.notifyChanged(['items']);
    await ref.read(catalogProvider.notifier).sync();
  }
}

// ── People across the shops (ঞ১৪) ───────────────────────────────────────

const _shopRoles = ['manager', 'seller', 'viewer'];

class BranchPeopleScreen extends ConsumerWidget {
  const BranchPeopleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final value = ref.watch(groupPeopleProvider);
    final me = ref.watch(sessionProvider).user?.id;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.peopleInShops)),
      floatingActionButton: value.value == null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'add-person',
              onPressed: () => _add(context, ref, value.value!),
              icon: const Icon(AppIcons.personAdd),
              label: Text(l10n.addPerson),
            ),
      body: AsyncValueView<GroupPeople>(
        value: value,
        onRetry: () => ref.invalidate(groupPeopleProvider),
        data: (data) => ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
          children: [
            Card(
              child: Column(children: [
                for (final person in data.people)
                  ListTile(
                    title: Text(person.name),
                    subtitle: Text([
                      if (person.phone != null) person.phone!,
                      for (final (storeId, role) in person.shops)
                        '${data.shop(storeId)?.label ?? ''}: ${shopRoleLabel(role, inBranch: !(data.shop(storeId)?.isMain ?? false))}',
                    ].join('\n')),
                    isThreeLine: person.shops.length > 1,
                    onTap: person.userId == me ? null : () => _edit(context, ref, data, person),
                  ),
              ]),
            ),
            if (data.invited.isNotEmpty) ...[
              SectionLabel(l10n.pendingInvitations, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
              Card(
                child: Column(children: [
                  for (final (contact, shops) in data.invited)
                    for (final (storeId, role, invitationId) in shops)
                      ListTile(
                        title: Text(contact ?? l10n.invitedByMobile),
                        subtitle: Text('${data.shop(storeId)?.label ?? ''}: ${shopRoleLabel(role, inBranch: !(data.shop(storeId)?.isMain ?? false))}'),
                        trailing: IconButton(
                          tooltip: l10n.cancel,
                          icon: const Icon(AppIcons.close),
                          onPressed: () async {
                            await runWithProgress(context, () => ref.read(apiClientProvider).delete('/branches/people/invitations/$invitationId'));
                            ref.invalidate(groupPeopleProvider);
                          },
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

  Future<void> _add(BuildContext context, WidgetRef ref, GroupPeople data) async {
    final done = await showAppSheet<bool>(context, title: context.l10n.addPerson, subtitle: context.l10n.addPersonHelp, builder: (_) => _PersonForm(data: data));
    if (done == true) ref.invalidate(groupPeopleProvider);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, GroupPeople data, GroupPerson person) async {
    final done = await showAppSheet<bool>(context, title: person.name, builder: (_) => _PersonForm(data: data, person: person));
    if (done == true) ref.invalidate(groupPeopleProvider);
  }
}

/// A number and a role per ticked shop, or a person's roles to change.
class _PersonForm extends ConsumerStatefulWidget {
  const _PersonForm({required this.data, this.person});
  final GroupPeople data;
  final GroupPerson? person;

  @override
  ConsumerState<_PersonForm> createState() => _PersonFormState();
}

class _PersonFormState extends ConsumerState<_PersonForm> {
  final _phone = TextEditingController();
  final _key = IdempotencyKey();

  /// storeId → role; a missing key is "not in this shop".
  late final Map<String, String> _roles = {for (final (storeId, role) in widget.person?.shops ?? const <(String, String)>[]) storeId: role};

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final person = widget.person;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (person == null) PhoneNumberField(controller: _phone, autofocus: true),
      const SizedBox(height: Insets.sm),
      for (final shop in widget.data.shops)
        Row(children: [
          Expanded(
            child: CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _roles.containsKey(shop.id),
              // An owner is changed from that shop's own members page.
              onChanged: _roles[shop.id] == 'owner' ? null : (v) => setState(() => v == true ? _roles[shop.id] = 'seller' : _roles.remove(shop.id)),
              title: Text(shop.label),
            ),
          ),
          if (_roles.containsKey(shop.id))
            DropdownButton<String>(
              value: _roles[shop.id],
              items: [
                for (final role in _roles[shop.id] == 'owner' ? const ['owner'] : _shopRoles)
                  DropdownMenuItem(value: role, child: Text(shopRoleLabel(role, inBranch: !shop.isMain))),
              ],
              onChanged: _roles[shop.id] == 'owner' ? null : (v) => setState(() => _roles[shop.id] = v!),
            ),
        ]),
      const SizedBox(height: Insets.md),
      FilledButton(onPressed: _save, child: Text(person == null ? l10n.invite : l10n.saveChanges)),
    ]);
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final api = ref.read(apiClientProvider);
    final person = widget.person;
    if (person == null) {
      final number = normalizeBdMobile(_phone.text);
      if (number == null) return showInfo(context, l10n.invalidMobileNumber);
      if (_roles.isEmpty) return showInfo(context, l10n.pickAShop);
      final body = {
        'phone': number,
        'shops': [for (final entry in _roles.entries) {'storeId': entry.key, 'role': entry.value}],
      };
      final ok = await runWithProgress<bool>(context, () async {
        await api.create('/branches/people', body, idempotencyKey: _key.forBody(body));
        return true;
      });
      if (ok == true && mounted) {
        showSuccess(context, l10n.invitationReadyByMobile);
        Navigator.of(context).pop(true);
      }
      return;
    }
    final before = {for (final (storeId, role) in person.shops) storeId: role};
    final changes = [
      for (final shop in widget.data.shops)
        if (before[shop.id] != _roles[shop.id] && before[shop.id] != 'owner' && before.containsKey(shop.id))
          {'storeId': shop.id, 'role': _roles[shop.id]},
    ];
    final added = [for (final shop in widget.data.shops) if (!before.containsKey(shop.id) && _roles.containsKey(shop.id)) shop.id];
    final ok = await runWithProgress<bool>(context, () async {
      if (changes.isNotEmpty) await api.put('/branches/people/${person.userId}', body: {'shops': changes});
      // A shop they are not in yet: an invitation to their number.
      if (added.isNotEmpty && person.phone != null) {
        final body = {
          'phone': normalizeBdMobile(person.phone!) ?? person.phone!,
          'shops': [for (final id in added) {'storeId': id, 'role': _roles[id]}],
        };
        await api.create('/branches/people', body, idempotencyKey: _key.forBody(body));
      }
      return true;
    });
    if (ok == true && mounted) Navigator.of(context).pop(true);
  }
}

// ── "ম্যানেজার কেনা দাম দেখবেন" (ঞ১২) ────────────────────────────────────

/// On a shop's members page, for its owner, in a group of shops. On by
/// default; off hides cost and profit from the manager everywhere but the
/// purchase screens.
class ManagerCostSwitch extends ConsumerStatefulWidget {
  const ManagerCostSwitch({super.key});

  @override
  ConsumerState<ManagerCostSwitch> createState() => _ManagerCostSwitchState();
}

final _managerCostProvider = FutureProvider.autoDispose<bool>((ref) async {
  ref.watch(activeStoreIdProvider);
  ref.watch(changesProvider.select((c) => c['members'] ?? 0));
  final json = await ref.read(apiClientProvider).getJson('/stores/current/roles', cache: false);
  final manager = json.objList('roles').where((role) => role.str('role') == 'manager').firstOrNull;
  return manager == null ? true : manager.boolean('viewPurchasePrice');
});

class _ManagerCostSwitchState extends ConsumerState<ManagerCostSwitch> {
  bool? _value;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final value = _value ?? ref.watch(_managerCostProvider).value;
    if (value == null) return const SizedBox.shrink();
    return Card(
      child: SwitchListTile(
        title: Text(l10n.managerSeesCost),
        subtitle: Text(l10n.managerSeesCostHelp),
        value: value,
        onChanged: (v) async {
          setState(() => _value = v);
          final ok = await runWithProgress<bool>(context, () async {
            await ref.read(apiClientProvider).put('/stores/current/roles/manager', body: {'viewPurchasePrice': v});
            return true;
          });
          if (ok != true && mounted) setState(() => _value = !v);
        },
      ),
    );
  }
}
