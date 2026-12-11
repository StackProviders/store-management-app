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
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import '../store/store_screens.dart' show roleLabel;
import 'across_shops.dart' show closeOrOpenBranch;

/// The current store's group: its main store and its branches
/// (API_CONTRACT 3.2). A shop of the group adding, renaming or unlinking a
/// branch records a `store` change for every shop, so this follows `/sync`.
final branchGroupProvider = FutureProvider.autoDispose<BranchGroup>((ref) async {
  ref.watch(changesProvider.select((changes) => changes['store'] ?? 0));
  return BranchGroup.fromJson(await ref.read(apiClientProvider).getJson('/branches'));
});

final _branchCode = RegExp(r'^[A-Z0-9]{2,6}$');

/// Null when [value] is empty or a valid branch code.
String? _codeError(BuildContext context, String value) =>
    value.trim().isEmpty || _branchCode.hasMatch(value.trim().toUpperCase()) ? null : context.l10n.branchCodeInvalid;

String? _orNull(String value) => value.trim().isEmpty ? null : value.trim();

/// A branch's short code ("MIR"), beside its name wherever shops are listed.
class BranchCodeChip extends StatelessWidget {
  const BranchCodeChip(this.code, {super.key});
  final String code;

  @override
  Widget build(BuildContext context) => StatusChip(code, label: code, tone: Tone.info, dense: true);
}

/// Switches to [storeId] and opens its home, then [to] over it if given. A
/// shop made a moment ago may not be in the session's list yet, so that is
/// reloaded first.
Future<void> openStore(BuildContext context, WidgetRef ref, String storeId, {String? to}) async {
  final router = GoRouter.of(context);
  final session = ref.read(sessionProvider.notifier);
  if (!ref.read(sessionProvider).stores.any((store) => store.id == storeId)) await session.reloadMe();
  await session.selectStore(storeId);
  router.go('/home');
  if (to != null) unawaited(router.push(to));
}

/// After a branch was added, edited or unlinked: the list, the switcher's
/// grouping (`/me`) and this store's own `branch` block all change.
Future<void> _refreshAfterChange(WidgetRef ref) async {
  // Both read before the first await: the card that asked is gone once the
  // list reloads, and its ref with it. Without this the store's own reload
  // never ran (a branch made a godown kept its shop Home).
  final session = ref.read(sessionProvider.notifier);
  final storeContext = ref.read(storeContextProvider.notifier);
  ref.invalidate(branchGroupProvider);
  await session.reloadMe();
  await storeContext.reload();
}

// ── The list ───────────────────────────────────────────────────────────────

class BranchesScreen extends ConsumerWidget {
  const BranchesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final group = ref.watch(branchGroupProvider);
    final loaded = group.value;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.branches)),
      floatingActionButton: loaded != null && loaded.canManage && loaded.maxBranches != 0
          ? FloatingActionButton.extended(
              heroTag: 'add-branch',
              onPressed: () => _addBranch(context, ref),
              icon: const Icon(AppIcons.add),
              label: Text(l10n.addBranch),
            )
          : null,
      body: AsyncValueView<BranchGroup>(
        value: group,
        onRetry: () => ref.invalidate(branchGroupProvider),
        data: (group) => RefreshIndicator(
          onRefresh: () => ref.refresh(branchGroupProvider.future),
          child: ListView(
            padding: EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, MediaQuery.paddingOf(context).bottom + 96),
            children: [
              if (group.canManage) _PlanLine(group: group),
              // Products, prices and people across the shops (plan step 5গ).
              if (group.canManage && group.branches.isNotEmpty && group.currentStoreId == group.main.id) ...[
                const SizedBox(height: Insets.sm),
                Card(
                  child: Column(children: [
                    ListTile(
                      leading: const Icon(AppIcons.priceTag),
                      title: Text(l10n.matchBranchPrices),
                      subtitle: Text(l10n.matchBranchPricesShort),
                      trailing: const Icon(AppIcons.chevronRight, size: 18),
                      onTap: () => context.push('/branches/prices'),
                    ),
                    ListTile(
                      leading: const Icon(AppIcons.items),
                      title: Text(l10n.branchOwnItemsTitle),
                      trailing: const Icon(AppIcons.chevronRight, size: 18),
                      onTap: () => context.push('/branches/own-items'),
                    ),
                    ListTile(
                      leading: const Icon(AppIcons.people),
                      title: Text(l10n.peopleInShops),
                      trailing: const Icon(AppIcons.chevronRight, size: 18),
                      onTap: () => context.push('/branches/people'),
                    ),
                  ]),
                ),
              ],
              SectionLabel(l10n.mainStore, padding: const EdgeInsets.fromLTRB(0, Insets.md, 0, Insets.sm)),
              _StoreCard(store: group.main, group: group),
              SectionLabel(l10n.branches, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm)),
              if (group.branches.isEmpty)
                EmptyState(
                  icon: AppIcons.branches,
                  title: l10n.noBranchesTitle,
                  message: l10n.noBranchesMessage,
                )
              else
                for (final branch in group.branches) _StoreCard(store: branch, group: group),
              const SizedBox(height: Insets.md),
              if (group.canManage)
                OutlinedButton.icon(
                  onPressed: () => _linkStore(context, ref, group),
                  icon: const Icon(AppIcons.link),
                  label: Text(l10n.linkStore),
                )
              else
                Text(l10n.branchesOwnerOnly, textAlign: TextAlign.center, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addBranch(BuildContext context, WidgetRef ref) async {
    final added = await showAppSheet<_AddedBranch>(
      context,
      title: context.l10n.addBranch,
      builder: (_) => const _AddBranchForm(),
    );
    if (added == null || !context.mounted) return;
    await _refreshAfterChange(ref);
    if (!context.mounted) return;
    final open = await confirmAction(
      context,
      title: context.l10n.branchCreated(added.branch.name),
      message: '${context.l10n.branchCopiedItems(added.copiedItems)}\n${context.l10n.branchStockStartsZero}',
      confirmLabel: context.l10n.openStore,
    );
    if (open && context.mounted) await openStore(context, ref, added.branch.id);
  }

  Future<void> _linkStore(BuildContext context, WidgetRef ref, BranchGroup group) async {
    final linked = await showAppSheet<bool>(
      context,
      title: context.l10n.linkStore,
      subtitle: context.l10n.linkStoreHelp,
      builder: (_) => _LinkStoreForm(group: group),
    );
    if (linked == true) await _refreshAfterChange(ref);
  }
}

/// How many branches the plan allows, for the owner: a branch uses its main
/// store's plan, so this is the main store's.
class _PlanLine extends ConsumerWidget {
  const _PlanLine({required this.group});
  final BranchGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final max = group.maxBranches;
    final full = group.atLimit;
    final store = ref.watch(storeProvider);
    // Upgrading happens in the main store, which pays for the group.
    final canUpgrade = full && (store?.billingAvailable ?? false) && !(store?.isBranch ?? true);
    final color = full ? context.status.warning : context.palette.muted;
    return Padding(
      padding: const EdgeInsets.only(top: Insets.sm),
      child: Row(
        children: [
          Icon(AppIcons.branches, size: 18, color: color),
          const SizedBox(width: Insets.sm),
          Expanded(
            child: Text(
              max == null
                  ? l10n.branchesNoLimit
                  : max == 0
                      ? l10n.branchesNeedPlan
                      : l10n.branchesUsed(group.usedBranches, max),
              style: context.text.bodySmall?.copyWith(color: color),
            ),
          ),
          if (canUpgrade) TextButton(onPressed: () => context.push('/billing'), child: Text(l10n.seePlans)),
        ],
      ),
    );
  }
}

class _StoreCard extends ConsumerWidget {
  const _StoreCard({required this.store, required this.group});
  final BranchStore store;
  final BranchGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final current = store.id == group.currentStoreId;
    // Editing a shop takes owning it; unlinking only the main store's owner.
    final canEdit = group.canManage && store.role == 'owner';
    final canUnlink = group.canManage && !store.isMain;
    final muted = context.text.bodySmall?.copyWith(color: context.palette.muted);
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.sm),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(Insets.md, Insets.md, Insets.xs, Insets.md),
        child: Row(
          children: [
            AppAvatar(imageUrl: store.logo, label: store.name, square: true),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(store.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      if (store.code != null) ...[const SizedBox(width: 6), BranchCodeChip(store.code!)],
                      if (store.isGodown) ...[
                        const SizedBox(width: 6),
                        StatusChip('godown', label: l10n.godown, tone: Tone.info, dense: true),
                      ],
                      if (store.isClosed) ...[
                        const SizedBox(width: 6),
                        StatusChip('closed', label: l10n.branchClosed, tone: Tone.danger, dense: true),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(store.isMember ? roleLabel(store.role!) : l10n.notAMember, style: muted),
                  if (store.phone != null) _Detail(icon: AppIcons.call, text: store.phone!),
                  if (store.address != null) _Detail(icon: AppIcons.place, text: store.address!),
                ],
              ),
            ),
            const SizedBox(width: Insets.xs),
            if (current)
              StatusChip('active', label: l10n.openNow, tone: Tone.success, dense: true)
            else if (store.isMember)
              TextButton(onPressed: () => openStore(context, ref, store.id), child: Text(l10n.openStore)),
            if (canEdit || canUnlink)
              IconButton(
                tooltip: l10n.edit,
                icon: const Icon(AppIcons.dotsVertical),
                onPressed: () => _actions(context, ref, canEdit: canEdit, canUnlink: canUnlink),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _actions(BuildContext context, WidgetRef ref, {required bool canEdit, required bool canUnlink}) async {
    final l10n = context.l10n;
    final action = await pickOption<String>(
      context,
      title: store.name,
      options: [if (canEdit) 'edit', if (canUnlink) 'unlink'],
      label: (option) => option == 'edit' ? (store.isMain ? l10n.edit : l10n.editBranch) : l10n.unlinkBranch,
      icon: (option) => option == 'edit' ? AppIcons.edit : AppIcons.unlink,
      destructive: (option) => option == 'unlink',
    );
    if (!context.mounted) return;
    switch (action) {
      case 'edit':
        final saved = await showAppSheet<bool>(
          context,
          title: store.isMain ? store.name : l10n.editBranch,
          builder: (_) => _EditBranchForm(store: store),
        );
        if (saved == true) await _refreshAfterChange(ref);
      case 'unlink':
        final ok = await confirmAction(
          context,
          title: l10n.unlinkBranchTitle(store.name),
          message: l10n.unlinkBranchBody,
          confirmLabel: l10n.unlinkBranch,
          destructive: true,
        );
        if (!ok || !context.mounted) return;
        final done = await runTask(
          context,
          () => ref.read(apiClientProvider).delete('/branches/${store.id}/link'),
          success: l10n.branchUnlinked,
        );
        if (done) await _refreshAfterChange(ref);
    }
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = context.palette.muted;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: Insets.xs),
          Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: color))),
        ],
      ),
    );
  }
}

// ── Add a branch ───────────────────────────────────────────────────────────

class _AddedBranch {
  const _AddedBranch(this.branch, this.copiedItems);
  final BranchStore branch;
  final int copiedItems;
}

class _AddBranchForm extends ConsumerStatefulWidget {
  const _AddBranchForm();

  @override
  ConsumerState<_AddBranchForm> createState() => _AddBranchFormState();
}

class _AddBranchFormState extends ConsumerState<_AddBranchForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _key = IdempotencyKey();
  String? _codeServerError;

  // What starts in the branch, copied from the main store (API_CONTRACT 3.2).
  var _items = true;
  var _categories = true;
  var _units = true;
  var _settings = true;
  var _roles = true;

  // Customers and suppliers are shared, not copied (round ত২).
  var _shareCustomers = 'all';
  var _shareSuppliers = 'all';

  /// Opened as a godown rather than a shop (plan step 5খ, ঝ১২).
  var _godown = false;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _codeServerError = null);
    if (!_form.currentState!.validate()) return;
    final body = {
      'name': _name.text.trim(),
      if (_orNull(_code.text) != null) 'code': _code.text.trim().toUpperCase(),
      if (_orNull(_phone.text) != null) 'phone': _phone.text.trim(),
      if (_orNull(_address.text) != null) 'address': _address.text.trim(),
      if (_godown) 'godown': true,
      'copy': {
        'items': _items,
        'categories': _categories,
        'units': _units,
        'settings': _settings,
        'roles': _roles,
      },
      'share': {'customer': _shareCustomers, 'supplier': _shareSuppliers},
    };
    final added = await runWithProgress(
      context,
      () async {
        final result = Json.from(await ref.read(apiClientProvider).create('/branches', body, idempotencyKey: _key.forBody(body)) as Map);
        return _AddedBranch(BranchStore.fromJson(result.obj('branch')), result.obj('copied').integer('items'));
      },
      onFieldErrors: (errors) => setState(() => _codeServerError = errors['code']),
    );
    // On a failure the form stays open: the error was shown, and a code
    // already in use is marked on its field.
    if (added != null && mounted) Navigator.pop(context, added);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = context.status;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: _name,
              label: l10n.branchName,
              autofocus: true,
              isRequired: true,
              validator: (value) => (value ?? '').trim().length < 2 ? l10n.atLeastTwoChars : null,
            ),
            const SizedBox(height: Insets.md),
            _CodeField(controller: _code, serverError: _codeServerError),
            const SizedBox(height: Insets.md),
            AppTextField(controller: _phone, label: l10n.phone, keyboardType: TextInputType.phone, prefixIcon: AppIcons.call),
            const SizedBox(height: Insets.md),
            AppTextField(controller: _address, label: l10n.address, prefixIcon: AppIcons.place, maxLines: 2),
            const SizedBox(height: Insets.md),
            _GodownSwitch(value: _godown, onChanged: (value) => setState(() => _godown = value)),
            SettingsSection(
              title: l10n.copyFromMain,
              padding: const EdgeInsets.only(top: Insets.lg),
              children: [
                SettingsSwitchRow(
                  icon: AppIcons.items,
                  title: l10n.copyItems,
                  subtitle: l10n.branchStockStartsZero,
                  value: _items,
                  onChanged: (value) => setState(() => _items = value),
                ),
                SettingsSwitchRow(
                  icon: AppIcons.category,
                  iconColor: s.warning,
                  title: l10n.categories,
                  value: _categories,
                  onChanged: (value) => setState(() => _categories = value),
                ),
                SettingsSwitchRow(
                  icon: AppIcons.units,
                  iconColor: AppColors.teal,
                  title: l10n.units,
                  value: _units,
                  onChanged: (value) => setState(() => _units = value),
                ),
                SettingsSwitchRow(
                  icon: AppIcons.settings,
                  iconColor: s.info,
                  title: l10n.copySettings,
                  value: _settings,
                  onChanged: (value) => setState(() => _settings = value),
                ),
                SettingsSwitchRow(
                  icon: AppIcons.shield,
                  iconColor: s.violet,
                  title: l10n.rolesAndPermissions,
                  value: _roles,
                  onChanged: (value) => setState(() => _roles = value),
                ),
              ],
            ),
            _PartyShareChoice(
              customers: _shareCustomers,
              suppliers: _shareSuppliers,
              onCustomers: (value) => setState(() => _shareCustomers = value),
              onSuppliers: (value) => setState(() => _shareSuppliers = value),
            ),
            const SizedBox(height: Insets.lg),
            FilledButton(onPressed: _submit, child: Text(l10n.createBranch)),
          ],
        ),
      ),
    );
  }
}

/// The branch code: upper-cased as typed, checked here and by the server
/// (unique in the group).
class _CodeField extends StatelessWidget {
  const _CodeField({required this.controller, this.serverError});
  final TextEditingController controller;
  final String? serverError;

  @override
  Widget build(BuildContext context) => AppTextField(
        controller: controller,
        label: context.l10n.branchCode,
        helperText: context.l10n.branchCodeHelp,
        errorText: serverError,
        textCapitalization: TextCapitalization.characters,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
          LengthLimitingTextInputFormatter(6),
          // A keyboard without a caps setting (the web, a desktop) still
          // shows the code as it will be saved.
          TextInputFormatter.withFunction((_, value) => value.copyWith(text: value.text.toUpperCase())),
        ],
        validator: (value) => _codeError(context, value ?? ''),
      );
}

// ── Link a store ───────────────────────────────────────────────────────────

class _LinkStoreForm extends ConsumerStatefulWidget {
  const _LinkStoreForm({required this.group});
  final BranchGroup group;

  @override
  ConsumerState<_LinkStoreForm> createState() => _LinkStoreFormState();
}

class _LinkStoreFormState extends ConsumerState<_LinkStoreForm> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _key = IdempotencyKey();
  String? _storeId;
  String? _codeServerError;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// Stores the user owns that could become a branch: not in this group, not
  /// a branch elsewhere, and without branches of their own.
  List<StoreSummary> _candidates(List<StoreSummary> stores) {
    final inGroup = {for (final store in widget.group.stores) store.id};
    final mainStores = {
      for (final store in stores)
        if (store.headOfficeId != null) store.headOfficeId!,
    };
    return [
      for (final store in stores)
        if (store.role == 'owner' && !store.isBranch && !inGroup.contains(store.id) && !mainStores.contains(store.id)) store,
    ];
  }

  Future<void> _submit() async {
    setState(() => _codeServerError = null);
    if (_storeId == null || !_form.currentState!.validate()) return;
    final l10n = context.l10n;
    final body = {
      'storeId': _storeId,
      if (_orNull(_code.text) != null) 'code': _code.text.trim().toUpperCase(),
    };
    final result = await runWithProgress(
      context,
      () async => Json.from(await ref.read(apiClientProvider).create('/branches/link', body, idempotencyKey: _key.forBody(body)) as Map),
      onFieldErrors: (errors) => setState(() => _codeServerError = errors['code']),
    );
    if (result == null || !mounted) return;
    final items = result.obj('items');
    showSuccess(context, l10n.storeLinked(items.integer('matched'), items.integer('unmatched')));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final candidates = _candidates(ref.watch(sessionProvider).stores);
    if (candidates.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(Insets.xl, Insets.sm, Insets.xl, Insets.xl),
        child: Text(l10n.noStoresToLink, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionLabel(l10n.pickStoreToLink, padding: const EdgeInsets.only(bottom: Insets.xs)),
            RadioGroup<String>(
              groupValue: _storeId,
              onChanged: (value) => setState(() => _storeId = value),
              child: Column(
                children: [
                  for (final store in candidates)
                    RadioListTile<String>(
                      value: store.id,
                      contentPadding: EdgeInsets.zero,
                      title: Text(store.name),
                      secondary: AppAvatar(imageUrl: store.logo, label: store.name, size: 36, square: true),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Insets.sm),
            _CodeField(controller: _code, serverError: _codeServerError),
            const SizedBox(height: Insets.lg),
            FilledButton(onPressed: _storeId == null ? null : _submit, child: Text(l10n.linkThisStore)),
          ],
        ),
      ),
    );
  }
}

// ── Edit a shop of the group ───────────────────────────────────────────────

class _EditBranchForm extends ConsumerStatefulWidget {
  const _EditBranchForm({required this.store});
  final BranchStore store;

  @override
  ConsumerState<_EditBranchForm> createState() => _EditBranchFormState();
}

class _EditBranchFormState extends ConsumerState<_EditBranchForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.store.name);
  late final _code = TextEditingController(text: widget.store.code ?? '');
  late final _phone = TextEditingController(text: widget.store.phone ?? '');
  late final _address = TextEditingController(text: widget.store.address ?? '');
  late var _godown = widget.store.isGodown;
  late var _shareCustomers = widget.store.shareCustomers;
  late var _shareSuppliers = widget.store.shareSuppliers;
  String? _codeServerError;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _codeServerError = null);
    if (!_form.currentState!.validate()) return;
    final l10n = context.l10n;
    final saved = await runWithProgress(
      context,
      () => ref.read(apiClientProvider).patch('/branches/${widget.store.id}', body: {
        'name': _name.text.trim(),
        'code': _orNull(_code.text)?.toUpperCase(),
        'phone': _phone.text.trim(),
        'address': _address.text.trim(),
        // Only a branch is ever a godown (ঝ১২); sent only when it changed.
        if (!widget.store.isMain && _godown != widget.store.isGodown) 'godown': _godown,
        if (_shareCustomers != widget.store.shareCustomers || _shareSuppliers != widget.store.shareSuppliers)
          'partyShare': {'customer': ?_shareCustomers, 'supplier': ?_shareSuppliers},
      }),
      success: l10n.branchUpdated,
      onFieldErrors: (errors) => setState(() => _codeServerError = errors['code']),
    );
    if (saved != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: _name,
              label: widget.store.isMain ? l10n.storeName : l10n.branchName,
              isRequired: true,
              validator: (value) => (value ?? '').trim().length < 2 ? l10n.atLeastTwoChars : null,
            ),
            const SizedBox(height: Insets.md),
            _CodeField(controller: _code, serverError: _codeServerError),
            const SizedBox(height: Insets.md),
            AppTextField(controller: _phone, label: l10n.phone, keyboardType: TextInputType.phone, prefixIcon: AppIcons.call),
            const SizedBox(height: Insets.md),
            AppTextField(controller: _address, label: l10n.address, prefixIcon: AppIcons.place, maxLines: 2),
            if (!widget.store.isMain) ...[
              const SizedBox(height: Insets.md),
              _GodownSwitch(value: _godown, onChanged: (value) => setState(() => _godown = value)),
            ],
            // A branch's sharing (round ত২); an older server sends none.
            if (_shareCustomers != null && _shareSuppliers != null)
              _PartyShareChoice(
                customers: _shareCustomers!,
                suppliers: _shareSuppliers!,
                onCustomers: (value) => setState(() => _shareCustomers = value),
                onSuppliers: (value) => setState(() => _shareSuppliers = value),
              ),
            const SizedBox(height: Insets.lg),
            FilledButton(onPressed: _submit, child: Text(l10n.save)),
            // Close for good, or open again (plan step 5ঘ, ট৬).
            if (!widget.store.isMain) ...[
              const SizedBox(height: Insets.sm),
              TextButton.icon(
                onPressed: () async {
                  if (await closeOrOpenBranch(context, ref, widget.store) && context.mounted) Navigator.of(context).pop(true);
                },
                icon: Icon(widget.store.isClosed ? AppIcons.refresh : AppIcons.block),
                label: Text(widget.store.isClosed ? l10n.reopenBranch : l10n.closeBranch),
                style: TextButton.styleFrom(foregroundColor: widget.store.isClosed ? null : context.status.danger),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Who a branch shares its customers and suppliers with (round ত২): all
/// branches, the main store only, or nobody. Dues stay with each shop.
class _PartyShareChoice extends StatelessWidget {
  const _PartyShareChoice({required this.customers, required this.suppliers, required this.onCustomers, required this.onSuppliers});
  final String customers;
  final String suppliers;
  final ValueChanged<String> onCustomers;
  final ValueChanged<String> onSuppliers;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String label(String mode) => switch (mode) {
          'all' => l10n.shareWithAll,
          'main' => l10n.shareWithMain,
          _ => l10n.shareOff,
        };
    Widget choice(String title, String value, ValueChanged<String> onSelected, Key key) => Padding(
          padding: const EdgeInsets.only(top: Insets.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: context.text.labelLarge),
            const SizedBox(height: Insets.xs),
            ChoiceChips<String>(key: key, options: const ['all', 'main', 'off'], selected: value, label: label, onSelected: onSelected),
          ]),
        );
    return SettingsSection(
      title: l10n.sharePartiesTitle,
      padding: const EdgeInsets.only(top: Insets.lg),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.md, Insets.sm, Insets.md, Insets.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.sharePartiesHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
            choice(l10n.customers, customers, onCustomers, const Key('share-customers')),
            choice(l10n.suppliers, suppliers, onSuppliers, const Key('share-suppliers')),
          ]),
        ),
      ],
    );
  }
}

/// "গুদাম হিসেবে চালান" (ঝ১২): a godown buys, keeps and sends goods and sells
/// nothing. Old sales stay as they were.
class _GodownSwitch extends StatelessWidget {
  const _GodownSwitch({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.xs),
      child: SettingsSwitchRow(
        icon: AppIcons.warehouse,
        iconColor: context.status.info,
        title: l10n.keepAsGodown,
        subtitle: l10n.keepAsGodownHint,
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}
