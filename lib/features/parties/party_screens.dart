import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/pdf/documents_pdf.dart';
import '../../core/phone_contacts.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/digit_input.dart';
import '../../core/utils/json.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/desktop_table.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/filters.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/form_guard.dart';
import '../../core/widgets/master_detail.dart';
import '../../core/widgets/paged_list.dart';
import '../../core/widgets/party_balance.dart';
import '../../l10n/l10n.dart';
import '../branches/all_shops.dart' show CustomerDueAcrossCard;
import '../sales/installments.dart' show InstallmentCards;
import '../sales/sale_modules.dart' show PartySitesCard;
import '../sms/party_due_sms_card.dart';
import '../sms/sms_actions.dart';
import '../sms/sms_providers.dart';
import '../suppliers/supplier_access.dart';
import 'contact_picker.dart';
import 'customer_after_sales.dart';
import 'party_directory.dart';
import 'party_extra_form.dart';
import 'party_papers_section.dart';
import 'supplier_units_section.dart';

/// "Customer" / "Supplier" in the app language.
String partyTypeLabel(String type) => type == 'supplier' ? currentL10n.supplier : currentL10n.customer;

Future<void> callPhone(String phone) => launchUrl(Uri(scheme: 'tel', path: phone));

/// Opens WhatsApp chat (Bangladesh numbers normalised to +880).
Future<void> openWhatsApp(String phone, {String? text}) {
  var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('0')) digits = '88$digits';
  final uri = Uri.parse('https://wa.me/$digits${text == null ? '' : '?text=${Uri.encodeComponent(text)}'}');
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

// ── List (tab) ─────────────────────────────────────────────────────────────

class PartiesScreen extends ConsumerWidget {
  const PartiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A godown has suppliers and no customers (plan step 5খ, ঝ১৩). Built
    // afresh when a branch becomes a godown or a shop again.
    final godown = ref.watch(storeProvider.select((store) => store?.isGodown ?? false));
    return _PartiesTabs(key: ValueKey(godown), types: godown ? const ['supplier'] : const ['customer', 'supplier']);
  }
}

class _PartiesTabs extends ConsumerStatefulWidget {
  const _PartiesTabs({super.key, required this.types});
  final List<String> types;

  @override
  ConsumerState<_PartiesTabs> createState() => _PartiesScreenState();
}

/// Customers and Suppliers, each a list the shop can narrow to who owes
/// what, sort by the money, and search by name, phone or address
/// ([partyDirectoryProvider]).
class _PartiesScreenState extends ConsumerState<_PartiesTabs> with SingleTickerProviderStateMixin {
  List<String> get _types => widget.types;

  /// Opens on the list the shell's "+" was last told about, so the two
  /// agree even when this screen is built afresh (a store switch).
  late final TabController _tabs = TabController(
    length: _types.length,
    vsync: this,
    initialIndex: _types.indexOf(ref.read(partiesTabTypeProvider)).clamp(0, _types.length - 1),
  )..addListener(_onTab);

  /// Each tab's own search and filter, kept while the other tab is in front.
  final _search = ['', ''];
  final _filter = [PartyBalanceFilter.all, PartyBalanceFilter.all];
  late int _shown;

  /// The order the shop picked last, on this device.
  late PartySort _sort = PartySort.parse(ref.read(preferencesProvider).getString(PartySort.prefKey));

  String get _type => _types[_tabs.index];

  void _onTab() {
    if (_tabs.index != _shown && mounted) setState(() => _shown = _tabs.index);
    // The "+" at the bottom adds whichever kind of party is showing.
    ref.read(partiesTabTypeProvider.notifier).set(_type);
  }

  @override
  void initState() {
    super.initState();
    // Here, not when first read: that is after the tab has changed, and the
    // page would go on saying "Add customer" over the suppliers.
    _shown = _tabs.index;
    if (ref.read(partiesShowDueProvider)) _showDue();
  }

  /// Home's "who owes" card sent the shop here: Customers, those who owe.
  /// Taken once; put back after this frame (not while building).
  void _showDue() {
    final index = _types.indexOf('customer');
    if (index >= 0) _filter[index] = PartyBalanceFilter.due;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(partiesShowDueProvider.notifier).set(false);
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  /// A tab's list under its own search, filter and order.
  List<Party> _shownOf(int index, List<Party> all) => filterParties(all, filter: _filter[index], query: _search[index], sort: _sort);

  Future<void> _pickSort() async {
    final l10n = context.l10n;
    final picked = await pickOption<PartySort>(
      context,
      title: l10n.sortBy,
      options: PartySort.values,
      label: (s) => s.label(l10n),
      icon: (s) => s.icon,
      selected: _sort,
    );
    if (picked == null || !mounted) return;
    setState(() => _sort = picked);
    unawaited(ref.read(preferencesProvider).setString(PartySort.prefKey, picked.name));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final customers = _type == 'customer';
    final canCreate = ref.watch(storeProvider)?.can('parties', 'create') ?? false;
    // Sent to one list from elsewhere (Home's "Customers owe").
    ref.listen(partiesTabTypeProvider, (_, type) {
      final index = _types.indexOf(type);
      if (index >= 0 && index != _tabs.index) _tabs.animateTo(index);
    });
    ref.listen(partiesShowDueProvider, (_, show) {
      if (show) setState(_showDue);
    });
    // Both tabs load at once, so each can say how many it holds before it is opened.
    final directories = [for (final type in _types) ref.watch(partyDirectoryProvider(type))];
    return MasterDetail(
      detail: (id) => PartyDetailScreen(id: id),
      openFirst: _shownOf(_tabs.index, directories[_tabs.index].value ?? const []).firstOrNull?.id,
      listKey: _type,
      master: Scaffold(
        appBar: AppBar(
          title: LargeTitle(l10n.navParties),
          actions: [
            // Phones and tablets add from the shell's "+" at the bottom right;
            // the desktop has none, so the button lives up here.
            if (canCreate && context.isExpanded)
              HeaderAddButton(
                label: customers ? l10n.addCustomer : l10n.addSupplier,
                icon: AppIcons.personAdd,
                onPressed: () => context.push('/parties/new?type=$_type'),
              ),
            const SizedBox(width: Insets.lg),
          ],
        ),
        body: Column(
          children: [
            // One list (a godown's suppliers) needs no tabs to switch between.
            if (_types.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, 0),
                child: PillTabBar(
                  controller: _tabs,
                  labels: [for (final type in _types) type == 'customer' ? l10n.customers : l10n.suppliers],
                  icons: [for (final type in _types) type == 'customer' ? AppIcons.people : AppIcons.store],
                  badges: [for (final directory in directories) directory.value == null ? null : formatNumber(directory.value!.length)],
                ),
              ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                // Tap to switch, not swipe: a sideways swipe on a row already
                // calls the party or takes a payment (PartyTile), and a page
                // that moved under the same gesture would make that a guess.
                physics: const NeverScrollableScrollPhysics(),
                children: [for (var i = 0; i < _types.length; i++) KeepAlivePage(child: Builder(builder: (context) => _page(context, i, directories[i])))],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One tab: its search, its filters and its list.
  Widget _page(BuildContext context, int index, AsyncValue<List<Party>> directory) {
    final l10n = context.l10n;
    final type = _types[index];
    final customers = type == 'customer';
    final filter = _filter[index];
    final all = directory.value;
    final counts = {
      for (final f in PartyBalanceFilter.values) f: all?.where(f.matches).length,
    };

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
          child: SearchField(
            voice: true,
            hint: ref.watch(storeProvider)?.partySettings == null ? l10n.searchNameOrPhone : l10n.searchPartyHint,
            onChanged: (v) => setState(() => _search[index] = v),
            // In the box rather than at the end of the chips, where a phone
            // has already scrolled it off the screen. Tinted while an order
            // other than the default is in force.
            trailing: IconButton(
              tooltip: _sort == PartySort.newest ? l10n.sortBy : '${l10n.sortBy}: ${_sort.label(l10n)}',
              icon: Icon(AppIcons.sort, color: _sort == PartySort.newest ? null : context.colors.primary),
              onPressed: _pickSort,
            ),
          ),
        ),
        FilterBar(children: [
          for (final f in PartyBalanceFilter.values)
            FilterPill(
              label: [
                f.label(l10n, customers: customers, bothWays: all?.any((p) => p.bothWays) ?? false),
                if (counts[f] case final count?) formatNumber(count),
              ].join(' · '),
              active: filter == f,
              chevron: false,
              onTap: () => setState(() => _filter[index] = f),
            ),
        ]),
        if (MasterDetail.isSplit(context) && (all?.isNotEmpty ?? false)) TableHead(_partyColumns(context, customers: customers)),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.refresh(partyDirectoryProvider(type).future),
            child: _list(context, index, directory),
          ),
        ),
      ],
    );
  }

  Widget _list(BuildContext context, int index, AsyncValue<List<Party>> directory) {
    final l10n = context.l10n;
    final type = _types[index];
    final customers = type == 'customer';
    final filter = _filter[index];
    final search = _search[index];
    final all = directory.value;
    if (all == null) {
      if (directory.hasError) {
        return ListView(children: [
          const SizedBox(height: 80),
          ErrorView(error: directory.error!, onRetry: () => ref.invalidate(partyDirectoryProvider(type))),
        ]);
      }
      return const SkeletonList();
    }

    var shown = _shownOf(index, all);
    // A whole NID number is looked up on the server, which alone has it.
    final nid = nidQuery(search);
    if (nid != null) {
      final found = ref.watch(partyNidSearchProvider((type, nid))).value ?? const <Party>[];
      final listed = {for (final p in shown) p.id};
      shown = [...shown, for (final p in found) if (!listed.contains(p.id) && filter.matches(p)) p];
    }
    if (shown.isEmpty) {
      final none = all.isEmpty;
      final clear = filter == PartyBalanceFilter.due && search.isEmpty;
      return ListView(children: [
        const SizedBox(height: 80),
        EmptyState(
          icon: clear ? AppIcons.checkCircle : AppIcons.people,
          title: none
              ? (customers ? l10n.noCustomersYet : l10n.noSuppliersYet)
              : search.isNotEmpty
                  ? l10n.noMatch
                  : clear
                      ? (customers ? l10n.partyNobodyOwes : l10n.partyOweNobody)
                      : l10n.nothingHereYet,
          action: none
              ? FilledButton.icon(
                  onPressed: () => context.push('/parties/new?type=$type'),
                  icon: const Icon(AppIcons.personAdd),
                  label: Text(customers ? l10n.addCustomer : l10n.addSupplier),
                )
              : null,
        ),
      ]);
    }

    // What the money filters add up to, so "who owes me" also says how much.
    final money = filter == PartyBalanceFilter.due || filter == PartyBalanceFilter.advance;
    final bothWays = all.any((p) => p.bothWays);
    final header = !money
        ? null
        : SummaryStrip(
            icon: filter == PartyBalanceFilter.advance ? AppIcons.wallet : (customers ? AppIcons.moneyIn : AppIcons.moneyOut),
            label: filter == PartyBalanceFilter.advance && !bothWays
                ? l10n.partyTotalAdvance
                : (customers == (filter == PartyBalanceFilter.due) ? l10n.partyTotalToCollect : l10n.partyTotalToPay),
            amount: roundMoney(shown.fold<double>(0, (sum, p) => sum + p.due.abs())),
            caption: customers ? l10n.partyCustomersCount(shown.length) : l10n.partySuppliersCount(shown.length),
          );
    final offset = header == null ? 0 : 1;
    return ListView.builder(
      // A new filter or order starts at the top, not wherever the last one was.
      key: ValueKey('$type-${filter.name}-${_sort.name}'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(top: Insets.xs, bottom: tabScrollInset(context)),
      itemCount: shown.length + offset,
      itemBuilder: (context, i) {
        if (i < offset) return header!;
        if (MasterDetail.isSplit(context)) return PartyTile(party: shown[i - offset], customers: customers);
        final row = ListRowCard(child: PartyTile(party: shown[i - offset]));
        return i < 12 ? FadeSlideIn(index: i, child: row) : row;
      },
    );
  }
}

List<TableCol> _partyColumns(BuildContext context, {required bool customers}) {
  final l10n = context.l10n;
  final open = MasterDetail.selectedOf(context) != null;
  return [
    TableCol(l10n.name, flex: 5),
    TableCol(l10n.mobileColumn, flex: 3),
    if (!open) TableCol(l10n.address, flex: 4),
    TableCol(customers ? l10n.toCollectOrAdvance : l10n.toPayOrAdvance, width: 130, end: true),
    if (!open) const TableCol('', width: 130, end: true),
  ];
}

/// Party row. Swipe right to call, swipe left to collect / pay, long-press for
/// all actions (docs/UI_UX.md §4).
class PartyTile extends ConsumerWidget {
  const PartyTile({super.key, required this.party, this.customers = true});
  final Party party;

  /// Which list it is on, for the titles of the desktop table.
  final bool customers;

  String get _paymentRoute => '/payments/new?type=${party.paysShop ? 'IN' : 'OUT'}&partyId=${party.id}';

  Future<void> _actions(BuildContext context, WidgetRef ref, bool canPay, bool canEdit, bool canSms, {Offset? at}) async {
    final action = await pickOption<String>(
      context,
      title: party.name,
      at: at,
      options: [
        if (party.phone != null) ...['call', 'whatsapp'],
        if (canSms) 'sms',
        if (canPay) 'pay',
        if (canEdit) 'edit',
      ],
      label: (o) => switch (o) {
        'call' => context.l10n.callNumber(party.phone ?? ''),
        'whatsapp' => context.l10n.whatsapp,
        'sms' => context.l10n.smsSendButton,
        'pay' => party.paysShop ? context.l10n.collectPayment : context.l10n.makePayment,
        _ => context.l10n.edit,
      },
      icon: (o) => switch (o) {
        'call' => AppIcons.call,
        'whatsapp' => AppIcons.whatsapp,
        'sms' => AppIcons.sms,
        'pay' => AppIcons.payments,
        _ => AppIcons.edit,
      },
    );
    if (!context.mounted) return;
    switch (action) {
      case 'call':
        await callPhone(party.phone!);
      case 'whatsapp':
        await openWhatsApp(party.phone!);
      case 'sms':
        await sendSms(context, ref, SmsTarget.dueReminder(partyId: party.id, partyName: party.name));
      case 'pay':
        await context.push(_paymentRoute);
      case 'edit':
        await context.push('/parties/${party.id}/edit');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider);
    final canPay = store?.can('payment', 'create') ?? false;
    final canEdit = store?.can('parties', 'update') ?? false;
    // A reminder only makes sense for a customer who owes money, and only
    // once the store has SMS set up (the sheet itself explains a bad number).
    final canSms = canEdit &&
        party.paysShop &&
        party.balance > 0 &&
        (ref.watch(smsSettingsProvider).value?.canSend('due_reminder') ?? false);
    if (MasterDetail.isSplit(context)) return _tableLine(context, canPay, (at) => _actions(context, ref, canPay, canEdit, canSms, at: at));
    final tile = _tile(context, () => _actions(context, ref, canPay, canEdit, canSms));
    if (party.phone == null && !canPay) return tile;
    return Dismissible(
      key: ValueKey('party-swipe-${party.id}'),
      direction: party.phone != null && canPay
          ? DismissDirection.horizontal
          : (party.phone != null ? DismissDirection.startToEnd : DismissDirection.endToStart),
      background: _swipeBackground(context, AppIcons.call, context.l10n.call, Alignment.centerLeft, context.status.success),
      secondaryBackground: _swipeBackground(
        context,
        AppIcons.payments,
        party.paysShop ? context.l10n.collect : context.l10n.pay,
        Alignment.centerRight,
        context.colors.primary,
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await callPhone(party.phone!);
        } else {
          await context.push(_paymentRoute);
        }
        return false;
      },
      child: tile,
    );
  }

  Widget _swipeBackground(BuildContext context, IconData icon, String label, Alignment alignment, Color color) => Container(
        color: color.withValues(alpha: 0.16),
        alignment: alignment,
        padding: const EdgeInsets.symmetric(horizontal: Insets.xl),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color),
          const SizedBox(width: Insets.sm),
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
        ]),
      );

  /// A line of the desktop table: who, the number, where, what is owed.
  Widget _tableLine(BuildContext context, bool canPay, void Function(Offset at) onMenu) {
    final muted = context.text.bodySmall?.copyWith(color: context.palette.muted);
    final open = MasterDetail.selectedOf(context) != null;
    Widget text(String? value) => Text(value ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: muted);
    return TableLine(
      id: party.id,
      columns: _partyColumns(context, customers: customers),
      onOpen: () => MasterDetail.open(context, id: party.id, route: '/parties/${party.id}'),
      onMenu: onMenu,
      cells: [
        Row(children: [
          AppAvatar(imageUrl: party.image, label: party.name, size: 34),
          const SizedBox(width: Insets.md),
          Expanded(child: Text(party.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall)),
        ]),
        text(party.phone),
        if (!open) text(party.address),
        PartyBalance(party, showSettled: true),
        if (!open)
          canPay && party.due != 0
              ? TextButton(onPressed: () => context.push(_paymentRoute), child: Text(party.paysShop ? context.l10n.collect : context.l10n.pay))
              : const SizedBox.shrink(),
      ],
    );
  }

  Widget _tile(BuildContext context, VoidCallback onLongPress) {
    return AppListRow(
      onLongPress: onLongPress,
      onTap: () => context.push('/parties/${party.id}'),
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: AppAvatar(imageUrl: party.image, label: party.name, size: 46),
      title: Text(party.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Row(children: [
        if (party.phone != null) ...[Icon(AppIcons.call, size: 13, color: context.palette.subtle), const SizedBox(width: 4)],
        Flexible(child: Text(party.phone ?? party.address ?? partyTypeLabel(party.type), maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: PartyBalance(party, showSettled: true)),
          if (party.phone != null) ...[
            const SizedBox(width: Insets.sm),
            Tooltip(
              message: context.l10n.call,
              child: Pressable(
                onTap: () => callPhone(party.phone!),
                haptic: true,
                child: IconTile(AppIcons.call, color: context.status.success, size: 36, radius: 18),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Detail ─────────────────────────────────────────────────────────────────

final partyDetailProvider = FutureProvider.autoDispose.family<Party, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => (c['parties'] ?? 0) + (c['payments'] ?? 0) + (c['sales'] ?? 0) + (c['purchases'] ?? 0)));
  return Party.fromJson(await ref.read(apiClientProvider).getJson('/parties/$id'));
});

final _partyActivityProvider = FutureProvider.autoDispose.family<List<Json>, String>((ref, id) async {
  ref.watch(changesProvider.select((c) => (c['payments'] ?? 0) + (c['sales'] ?? 0) + (c['purchases'] ?? 0)));
  return ref.read(apiClientProvider).getList('/parties/$id/transactions');
});

class PartyDetailScreen extends ConsumerWidget {
  const PartyDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final party = ref.watch(partyDetailProvider(id));
    final activity = ref.watch(_partyActivityProvider(id));
    final store = ref.watch(storeProvider);
    final l10n = context.l10n;
    return DetailScaffold(
      title: party.value?.name ?? l10n.party,
      actions: [
        if (party.hasValue) ...[
          TonalIconButton(
            tooltip: l10n.shareStatement,
            icon: AppIcons.export,
            onPressed: () => _shareStatement(context, ref, party.value!, store),
          ),
          const SizedBox(width: Insets.sm),
        ],
        // Another shop's person is renamed only with that permission (round ত৩).
        if (party.hasValue &&
            (store?.can('parties', 'update') ?? false) &&
            (!party.value!.isShared || (store?.can('sharedParties', 'update') ?? false))) ...[
          TonalIconButton(tooltip: l10n.edit, icon: AppIcons.edit, onPressed: () => context.push('/parties/$id/edit')),
          const SizedBox(width: Insets.sm),
        ],
        if (party.hasValue && (store?.can('parties', 'delete') ?? false))
          TonalIconButton(
            tooltip: l10n.delete,
            icon: AppIcons.delete,
            onPressed: () async {
              final ok = await confirmAction(
                context,
                title: l10n.deleteItemTitle(party.value!.name),
                message: l10n.deletePartyBody,
                confirmLabel: l10n.delete,
                destructive: true,
              );
              if (!ok || !context.mounted) return;
              if (await runTask(context, () => ref.read(apiClientProvider).delete('/parties/$id'), success: l10n.partyDeleted)) {
                ref.notifyChanged(['parties']);
                if (context.mounted) MasterDetail.close(context);
              }
            },
          ),
        const SizedBox(width: Insets.lg),
      ],
      // The one money action lives in the bottom bar, like every other
      // detail screen; Call and WhatsApp stay on the hero where they are
      // about reaching the person, not about money
      // (docs/UI_REDESIGN.md C4).
      bottomBar: party.hasValue && (store?.can('payment', 'create') ?? false)
          ? BottomActionBar(
              child: GradientButton(
                onPressed: () => context.push('/payments/new?type=${party.value!.paysShop ? 'IN' : 'OUT'}&partyId=${party.value!.id}'),
                icon: party.value!.paysShop ? AppIcons.moneyIn : AppIcons.moneyOut,
                label: party.value!.paysShop ? l10n.collectPayment : l10n.makePayment,
              ),
            )
          : null,
      body: AsyncValueView<Party>(
        value: party,
        onRetry: () => ref.invalidate(partyDetailProvider(id)),
        data: (p) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(_partyActivityProvider(id));
            ref.invalidate(supplierUnitsProvider(id));
            ref.invalidate(supplierAccessProvider(id));
            return ref.refresh(partyDetailProvider(id).future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.xs, Insets.lg, Insets.lg),
            children: [
              FadeSlideIn(
                child: HeroCard(
                  padding: const EdgeInsets.all(Insets.xl - 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        AppAvatar(imageUrl: p.image, label: p.name, size: 56, glass: true),
                        const SizedBox(width: Insets.md),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                            Text(
                              [partyTypeLabel(p.type), ?p.phone].join(' · '),
                              style: context.text.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.78)),
                            ),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: Insets.xl),
                      Text(
                        !p.hasDue && !p.inAdvance
                            ? l10n.allSettled
                            : p.hasDue || p.bothWays
                                ? (p.paysShop ? l10n.youWillCollect : l10n.youWillPay)
                                : l10n.advanceBalance,
                        style: context.text.labelLarge?.copyWith(color: Colors.white.withValues(alpha: 0.8), fontWeight: FontWeight.w600),
                      ),
                      CountUpMoney(p.due.abs(), style: context.text.displaySmall?.copyWith(color: Colors.white)),
                      if (p.phone != null) ...[
                        const SizedBox(height: Insets.lg),
                        Row(children: [
                          Expanded(
                            child: _HeroAction(icon: AppIcons.call, label: l10n.call, onTap: () => callPhone(p.phone!)),
                          ),
                          const SizedBox(width: Insets.sm),
                          Expanded(
                            child: _HeroAction(
                              icon: AppIcons.whatsapp,
                              label: l10n.whatsapp,
                              onTap: () => openWhatsApp(
                                p.phone!,
                                text: p.balance > 0 && p.paysShop ? l10n.dueReminder(p.name, formatMoney(p.balance)) : null,
                              ),
                            ),
                          ),
                        ]),
                      ],
                    ],
                  ),
                ),
              ),
              if (p.email != null || p.address != null) ...[
                const SizedBox(height: Insets.md),
                SectionCard(
                  title: l10n.contact,
                  child: Column(children: [
                    if (p.phone != null) KeyValueRow(l10n.phone, p.phone),
                    if (p.email != null) KeyValueRow(l10n.email, p.email),
                    if (p.address != null) KeyValueRow(l10n.address, p.address),
                  ]),
                ),
              ],
              // The same customer's due in the group's other shops (plan step 5ক).
              if (p.isCustomer) CustomerDueAcrossCard(partyId: p.id),
              PartyPapersSection(party: p, onChanged: () => ref.invalidate(partyDetailProvider(id))),
              PartyDueSmsCard(party: p),
              if (p.isCustomer || p.bothWays) InstallmentCards.ofParty(p.id),
              if (p.isCustomer || p.bothWays) CustomerAfterSalesSection(partyId: p.id),
              // A customer's building sites and their dues (plan step 5, ঠ৯).
              if (p.isCustomer || p.bothWays) PartySitesCard(partyId: p.id),
              if ((!p.isCustomer || p.bothWays) && (store?.can('purchase', 'read') ?? false)) SupplierUnitsSection(partyId: p.id),
              // Their own login to see their products' stock (NEXT_TASKS ২০).
              if (!p.isCustomer || p.bothWays) SupplierAccessCard(party: p),
              SectionLabel(l10n.activity, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
              activity.when(
                loading: () => const SkeletonBox(height: 120),
                error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(_partyActivityProvider(id))),
                data: (rows) => rows.isEmpty
                    ? AppCard(child: Text(l10n.noTransactionsYet, style: context.text.bodyMedium))
                    : AppCard(
                        padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                        child: Column(children: [
                          for (final (i, row) in rows.indexed) ...[
                            if (i > 0) Divider(indent: 64, endIndent: Insets.lg, height: 1, color: context.palette.hairline),
                            AppListRow(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              leading: IconTile(_activityIcon(row.str('type')), size: 40),
                              title: Text(
                                '${_activityLabel(l10n, row.str('type'))} · ${row.str('reference')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(formatDateTime(row.date('date')), maxLines: 1, overflow: TextOverflow.ellipsis),
                              trailing: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  MoneyText(row.money('amount'), style: context.text.titleSmall, weight: FontWeight.w800),
                                  if (row.strOrNull('status') != null) ...[
                                    const SizedBox(height: 4),
                                    StatusChip(row.str('status'), dense: true),
                                  ],
                                ],
                              ),
                              onTap: () {
                                final route = switch (row.str('type')) {
                                  'sale' => '/sales/${row.str('id')}',
                                  'purchase' => '/purchases/${row.str('id')}',
                                  'payment' => '/payments/${row.str('id')}',
                                  'expense' => '/expenses/${row.str('id')}',
                                  _ => null,
                                };
                                if (route != null) context.push(route);
                              },
                            ),
                          ],
                        ]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _shareStatement(BuildContext context, WidgetRef ref, Party party, StoreContext? store) async {
    final bytes = await runWithProgress(context, () async {
      final rows = await ref.read(_partyActivityProvider(party.id).future);
      return buildPartyStatementPdf(
        party,
        rows.map(StatementRow.fromJson).toList(),
        storeName: store?.name ?? 'Store',
        storeLogo: store?.logo,
        partyFields: store?.partySettings?.forType(party.type) ?? const [],
      );
    });
    if (bytes != null) await sharePdfBytes(bytes, 'statement-${pdfFileSlug(party.name)}.pdf');
  }

  String _activityLabel(AppLocalizations l10n, String type) => switch (type) {
        'sale' => l10n.sale,
        'purchase' => l10n.purchase,
        'payment' => l10n.payment,
        'expense' => l10n.expense,
        _ => humanize(type),
      };

  IconData _activityIcon(String type) => switch (type) {
        'sale' => AppIcons.sales,
        'purchase' => AppIcons.purchase,
        'payment' => AppIcons.payments,
        'expense' => AppIcons.expense,
        _ => AppIcons.swap,
      };
}

// ── Form ───────────────────────────────────────────────────────────────────

/// Create (returns the new [Party] via pop) or edit.
///
/// Name and mobile up front; the rest, the party's details and papers
/// included (plan step 2), under "More details".
class PartyFormScreen extends ConsumerStatefulWidget {
  const PartyFormScreen({super.key, this.editId, this.initialType = 'customer'});
  final String? editId;
  final String initialType;

  @override
  ConsumerState<PartyFormScreen> createState() => _PartyFormScreenState();
}

class _PartyFormScreenState extends ConsumerState<PartyFormScreen> with UnsavedChangesGuard {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();

  /// One saved before the owner stopped asking is still shown.
  bool _hadEmail = false;
  final _address = TextEditingController();
  final _balance = TextEditingController();
  // A godown has suppliers and no customers (plan step 5খ, ঝ১৩).
  late String _type = widget.editId == null && (ref.read(storeProvider)?.isGodown ?? false) ? 'supplier' : widget.initialType;
  String _status = 'active';
  List<String> _image = [];
  bool _loading = false;
  Map<String, String> _errors = {};
  final _key = IdempotencyKey();
  final _extra = PartyExtraDraft();

  /// "More details" is open: always while editing, where what is there
  /// should be seen.
  late bool _moreOpen = _isEdit;

  bool get _isEdit => widget.editId != null;

  /// The details this kind of party carries in this store, in the owner's order.
  List<PartyFieldSetting> get _fields => ref.read(storeProvider)?.partyFields(_type) ?? const [];

  @override
  void dispose() {
    _extra.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _load();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => rememberPristine());
    }
  }

  @override
  Object? formFingerprint() => [_body(), _extra.fingerprint(_fields)];

  Map<String, dynamic> _body({bool allowSameNid = false}) => {
        'type': _type,
        'name': _name.text.trim(),
        'image': _image.isEmpty ? null : _image.first,
        'contactInfo': {'phone': _phone.text.trim(), 'email': _email.text.trim(), 'address': _address.text.trim()},
        'balance': jsonNumber(roundMoney(parseDecimal(_balance.text) ?? 0)),
        'status': _status,
        'extra': ?_extra.body(_fields),
        if (allowSameNid) 'allowSameNid': true,
      };

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final p = Party.fromJson(await ref.read(apiClientProvider).getJson('/parties/${widget.editId}'));
      _name.text = p.name;
      _phone.text = p.phone ?? '';
      _email.text = p.email ?? '';
      _hadEmail = _email.text.isNotEmpty;
      _address.text = p.address ?? '';
      _balance.text = moneyFieldText(p.balance);
      _type = p.type;
      _status = p.status;
      _image = p.image == null ? [] : [p.image!];
      _extra.load(p.extra);
      rememberPristine();
    } catch (error) {
      if (mounted) showError(context, error);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save({bool allowSameNid = false}) async {
    setState(() => _errors = {});
    if (!_form.currentState!.validate()) {
      // A problem in the closed part would otherwise go unseen.
      if (!_moreOpen) setState(() => _moreOpen = true);
      return;
    }
    final body = _body(allowSameNid: allowSameNid);
    final api = ref.read(apiClientProvider);
    ApiException? sameNid;
    var failedPapers = 0;
    final result = await runWithProgress<Party?>(
      context,
      () async {
        Party party;
        try {
          party = _isEdit
              ? Party.fromJson(Json.from(await api.patch('/parties/${widget.editId}', body: body) as Map))
              : Party.fromJson(Json.from(await api.create('/parties', body, idempotencyKey: _key.forBody(body)) as Map));
        } on ApiException catch (error) {
          // Another party has this NID: a warning, asked below (API_CONTRACT 3.4).
          if (error.code != 'NID_IN_USE') rethrow;
          sameNid = error;
          return null;
        }
        // Papers need the party saved first.
        if (_extra.pending.isNotEmpty) {
          failedPapers = await uploadPapers(api, party.id, _extra.pending);
          _extra.pending.clear();
        }
        return party;
      },
      onFieldErrors: (errors) => setState(() {
        _errors = errors;
        if (errors.keys.any((k) => k.startsWith('extra.') || k.startsWith('contactInfo.'))) _moreOpen = true;
      }),
    );
    if (!mounted) return;
    if (sameNid != null) {
      final l10n = context.l10n;
      final again = await confirmAction(
        context,
        title: l10n.nidInUseTitle,
        message: l10n.nidInUseBody(sameNid!.details['partyName']?.toString() ?? ''),
        confirmLabel: l10n.saveAnyway,
      );
      if (again && mounted) await _save(allowSameNid: true);
      return;
    }
    if (result == null) return;
    markSaved();
    ref.notifyChanged(['parties']);
    if (failedPapers > 0) {
      showInfo(context, context.l10n.papersUploadFailed(failedPapers));
    } else {
      showSuccess(context, _isEdit ? context.l10n.saved : context.l10n.partyAdded(result.name));
    }
    context.pop(result);
  }

  /// The number of whoever is picked in the phone's contacts; their name too
  /// when none was typed yet.
  Future<void> _pickContact() async {
    final contact = await pickPhoneContact(context, ref, name: _name.text);
    if (contact == null || !mounted) return;
    setState(() {
      _phone.text = contact.phone;
      if (_name.text.trim().isEmpty) _name.text = contact.name;
    });
  }

  @override
  Widget build(BuildContext context) => guardPop(child: _buildForm(context));

  Widget _buildForm(BuildContext context) {
    if (_loading) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    final l10n = context.l10n;
    final store = ref.watch(storeProvider);
    final fields = store?.partyFields(_type) ?? const <PartyFieldSetting>[];
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? l10n.editParty : l10n.newParty)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
          children: [
            if (!(store?.isGodown ?? false)) ...[
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'customer', label: Text(l10n.customer)),
                  ButtonSegment(value: 'supplier', label: Text(l10n.supplier)),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
              const SizedBox(height: Insets.lg),
            ],
            AppTextField(
              controller: _name,
              label: l10n.name,
              autofocus: !_isEdit,
              textCapitalization: TextCapitalization.words,
              errorText: _errors['name'],
              validator: (v) => requiredText(v, l10n.nameRequired),
            ),
            const SizedBox(height: Insets.md),
            AppTextField(
              controller: _phone,
              label: l10n.phone,
              keyboardType: TextInputType.phone,
              prefixIcon: AppIcons.call,
              suffix: ref.watch(phoneContactsSupportedProvider)
                  ? IconButton(tooltip: l10n.contactsTitle, icon: const Icon(AppIcons.addressBook), onPressed: _pickContact)
                  : null,
            ),
            const SizedBox(height: Insets.lg),
            _MoreDetailsToggle(
              open: _moreOpen,
              hint: fields.isEmpty
                  ? l10n.partyMoreInfoHintPlain
                  : l10n.partyMoreInfoHint(fields.take(4).map((f) => partyFieldLabel(l10n, f)).join(', ')),
              onTap: () => setState(() => _moreOpen = !_moreOpen),
            ),
            // Kept in the tree while closed, so its fields still validate
            // and a value typed before closing is still sent.
            Offstage(
              offstage: !_moreOpen,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: Insets.lg),
                  AppTextField(controller: _address, label: l10n.address, maxLines: 2, prefixIcon: AppIcons.place),
                  if (fields.isNotEmpty) ...[
                    const SizedBox(height: Insets.md),
                    PartyExtraFields(
                      draft: _extra,
                      fields: fields,
                      ownsPapers: store?.ownsPartyPapers ?? false,
                      errors: _errors,
                      onChanged: () => setState(() {}),
                    ),
                  ],
                  const SizedBox(height: Insets.md),
                  TextFormField(
                    controller: _balance,
                    keyboardType: const TextInputType.numberWithOptions(signed: true, decimal: true),
                    // An opening balance may be negative (an advance) and may carry
                    // paisa, and a Bangla keyboard types ০-৯; all of it arrives as
                    // digits this can parse.
                    inputFormatters: [DigitsInputFormatter.moneySigned, LengthLimitingTextInputFormatter(15)],
                    decoration: InputDecoration(
                      labelText: _isEdit ? l10n.balance : l10n.openingBalance,
                      prefixText: '৳ ',
                      hintText: '0',
                      helperText: _type == 'customer' ? l10n.customerBalanceHelp : l10n.supplierBalanceHelp,
                    ),
                    validator: (v) => (v ?? '').trim().isEmpty || parseDecimal(v!) != null ? null : l10n.enterAmount,
                  ),
                  const SizedBox(height: Insets.md),
                  if ((store?.partySettings?.asksEmail(_type) ?? true) || _hadEmail) ...[
                    AppTextField(
                      controller: _email,
                      label: l10n.email,
                      keyboardType: TextInputType.emailAddress,
                      textCapitalization: TextCapitalization.none,
                      prefixIcon: AppIcons.mail,
                      validator: optionalEmail,
                      errorText: _errors['contactInfo.email'],
                    ),
                    const SizedBox(height: Insets.md),
                  ],
                  PhotoPickerField(urls: _image, purpose: 'parties', maxPhotos: 1, label: l10n.photo, onChanged: (v) => setState(() => _image = v)),
                  const SizedBox(height: Insets.md),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.statusActive),
                    value: _status == 'active',
                    onChanged: (v) => setState(() => _status = v ? 'active' : 'inactive'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(child: FilledButton(onPressed: () => _save(), child: Text(_isEdit ? l10n.save : l10n.addParty))),
    );
  }
}

/// The row that opens the form's "More details": the party's address,
/// opening balance, details and papers.
class _MoreDetailsToggle extends StatelessWidget {
  const _MoreDetailsToggle({required this.open, required this.hint, required this.onTap});

  final bool open;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
      child: Row(children: [
        Icon(AppIcons.moreHoriz, color: context.colors.primary),
        const SizedBox(width: Insets.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.l10n.itemMoreInfo, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            Text(hint, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
          ]),
        ),
        Icon(open ? AppIcons.expandLess : AppIcons.expandMore),
      ]),
    );
  }
}

/// Glass button on the party hero (call, WhatsApp).
class _HeroAction extends StatelessWidget {
  const _HeroAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        haptic: true,
        child: Container(
          height: context.scaled(46),
          padding: const EdgeInsets.symmetric(horizontal: Insets.sm),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: Insets.sm),
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelLarge?.copyWith(color: Colors.white)),
            ),
          ]),
        ),
      );
}
