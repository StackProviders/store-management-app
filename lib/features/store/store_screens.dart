import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/shop_types.dart' show normalizeBdMobile;
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/app_modal.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import '../auth/phone_prompts.dart';
import '../branches/branch_catalog.dart' show ManagerCostSwitch, shopRoleLabel;
import '../sales/installment_settings_screen.dart';

const memberRoles = ['owner', 'manager', 'seller', 'viewer'];

/// The roles a store offers: owner and staff (মালিক, কর্মচারী), plus manager
/// and viewer once "Detailed permissions" is on in More features (plan
/// answer খ৫). Only an owner makes another owner. [current] keeps a member's
/// present role in the list even when it is one of the hidden two.
List<String> rolesFor(StoreContext store, {String? current}) => [
      for (final role in memberRoles)
        if ((role != 'owner' || store.isOwner) &&
            (role == 'owner' ||
                role == 'seller' ||
                role == current ||
                store.isOn('customRoles') ||
                // Every shop of a group has a manager to run it (plan step 5গ, ঞ১০).
                (role == 'manager' && store.inGroup)))
          role,
    ];

String roleDescription(String role) => switch (role) {
      'owner' => currentL10n.roleOwnerHelp,
      'manager' => currentL10n.roleManagerHelp,
      'seller' => currentL10n.roleSellerHelp,
      _ => currentL10n.roleViewerHelp,
    };

String roleLabel(String role) => switch (role) {
      'owner' => currentL10n.roleOwner,
      'manager' => currentL10n.roleManager,
      'seller' => currentL10n.roleSeller,
      'viewer' => currentL10n.roleViewer,
      _ => humanize(role),
    };

// ── Store profile ──────────────────────────────────────────────────────────

class StoreSettingsScreen extends ConsumerStatefulWidget {
  const StoreSettingsScreen({super.key});

  @override
  ConsumerState<StoreSettingsScreen> createState() => _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends ConsumerState<StoreSettingsScreen> {
  final _name = TextEditingController();
  final _slug = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _slug.dispose();
    super.dispose();
  }

  /// Name, web address and logo, in a sheet: the hub stays a short list.
  Future<void> _editProfile(StoreContext store) async {
    final l10n = context.l10n;
    _name.text = store.name;
    _slug.text = store.slug ?? '';
    var logo = store.logo == null ? <String>[] : [store.logo!];
    await showAppSheet<void>(
      context,
      title: l10n.editStoreProfile,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PhotoPickerField(urls: logo, purpose: 'logos', maxPhotos: 1, label: l10n.logo, onChanged: (v) => setSheet(() => logo = v)),
              const SizedBox(height: Insets.md),
              AppTextField(controller: _name, label: l10n.storeName),
              const SizedBox(height: Insets.md),
              AppTextField(controller: _slug, label: l10n.storeUrlName, textCapitalization: TextCapitalization.none),
              const SizedBox(height: Insets.lg),
              FilledButton(
                onPressed: () async {
                  final newLogo = logo.isEmpty ? null : logo.first;
                  final ok = await runTask(
                    sheetContext,
                    () => ref.read(apiClientProvider).patch('/stores/current', body: {
                      'name': _name.text.trim(),
                      'slug': _slug.text.trim().toLowerCase(),
                      // Only a changed logo: a server before NEXT_TASKS ১৩ refuses `logo: null`.
                      if (newLogo != store.logo) 'logo': newLogo,
                    }),
                    success: l10n.storeUpdated,
                  );
                  if (!ok) return;
                  await ref.read(storeContextProvider.notifier).reload();
                  await ref.read(sessionProvider.notifier).reloadMe();
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                },
                child: Text(l10n.save),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _leave(StoreContext store) async {
    final l10n = context.l10n;
    final ok = await confirmAction(context, title: l10n.leaveStoreTitle(store.name), message: l10n.leaveStoreBody, confirmLabel: l10n.leave, destructive: true);
    if (!ok || !mounted) return;
    if (await runTask(context, () => ref.read(apiClientProvider).post('/stores/current/leave'))) {
      await ref.read(sessionProvider.notifier).reloadMe();
    }
  }

  /// Every store-wide setting, one row each, grouped (docs/UI_UX.md §3): the
  /// store's profile on top, then its team, items, invoices and messages,
  /// the online store's keys, and leaving or deleting it. Each row shows only
  /// for a role that may open it.
  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    if (store == null) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    final l10n = context.l10n;
    final s = context.status;
    final canEdit = store.can('organization', 'update');
    void open(String route) => context.push(route);
    final slug = store.slug ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(l10n.storeSettings)),
      body: ListView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + Insets.xxl),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
            child: Pressable(
              onTap: canEdit ? () => _editProfile(store) : null,
              child: AppCard(
                child: Row(
                  children: [
                    AppAvatar(imageUrl: store.logo, label: store.name, size: 56, square: true),
                    const SizedBox(width: Insets.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(store.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          if (slug.isNotEmpty)
                            Text(slug, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
                        ],
                      ),
                    ),
                    if (canEdit) ...[
                      const SizedBox(width: Insets.sm),
                      TonalIconButton(tooltip: l10n.editStoreProfile, icon: AppIcons.edit, onPressed: () => _editProfile(store)),
                    ],
                  ],
                ),
              ),
            ),
          ),
          SettingsSection(
            title: l10n.storeTeam,
            children: [
              SettingsRow(icon: AppIcons.group, iconColor: s.info, title: l10n.membersAndInvitations, onTap: () => open('/members')),
              // The detailed permission list is for bigger shops: hidden
              // until "Detailed permissions" is on in More features (plan
              // answer খ৫). Owner and staff need nothing more.
              if (store.can('roles', 'read') && store.isOn('customRoles'))
                SettingsRow(
                  icon: AppIcons.shield,
                  iconColor: s.violet,
                  title: l10n.rolesAndPermissions,
                  subtitle: l10n.rolesAndPermissionsHelp,
                  onTap: () => open('/roles'),
                ),
              // Every shop of a group, the main store's included, lists the
              // group; the main store's owner adds and links branches there.
              if (store.can('branches', 'read'))
                SettingsRow(
                  icon: AppIcons.branches,
                  iconColor: AppColors.teal,
                  title: l10n.branches,
                  subtitle: store.isBranch ? l10n.branchOf(store.branch!.mainStoreName) : l10n.branchesHint,
                  onTap: () => open('/branches'),
                ),
            ],
          ),
          SettingsSection(
            title: l10n.navItems,
            children: [
              if (store.can('categories', 'read'))
                SettingsRow(icon: AppIcons.category, iconColor: s.warning, title: l10n.categories, onTap: () => open('/categories')),
              if (store.can('units', 'read')) SettingsRow(icon: AppIcons.units, iconColor: AppColors.teal, title: l10n.units, onTap: () => open('/units')),
              if (store.can('items', 'update'))
                SettingsRow(icon: AppIcons.filter, iconColor: s.violet, title: l10n.itemSettings, onTap: () => open('/item-settings')),
              if (InstallmentSettingsScreen.availableIn(store))
                SettingsRow(
                  icon: AppIcons.calendar,
                  iconColor: s.info,
                  title: l10n.installmentSettingsTitle,
                  subtitle: l10n.installmentSettingsHint,
                  onTap: () => open('/installment-settings'),
                ),
            ],
          ),
          // What customers and suppliers carry beyond name and mobile
          // (API_CONTRACT 3.4); an older server has no such settings.
          if (canEdit && store.partySettings != null)
            SettingsSection(
              title: l10n.navParties,
              children: [
                SettingsRow(
                  icon: AppIcons.badge,
                  iconColor: AppColors.teal,
                  title: l10n.partySettingsTitle,
                  subtitle: l10n.partySettingsHint,
                  onTap: () => open('/party-settings'),
                ),
                if (store.billParties != null && !store.isGodown) _BillParties(store: store),
              ],
            ),
          SettingsSection(
            title: l10n.invoicesAndMessages,
            children: [
              SettingsRow(icon: AppIcons.receipt, iconColor: s.info, title: l10n.invoiceSettingsTitle, onTap: () => open('/invoice-settings')),
              if (store.can('parties', 'update'))
                SettingsRow(icon: AppIcons.sms, iconColor: const Color(0xFFDB2777), title: l10n.smsSettingsTitle, onTap: () => open('/sms-settings')),
            ],
          ),
          if (canEdit && store.isOn('apiKeys'))
            SettingsSection(
              title: l10n.groupOnlineStore,
              children: [
                SettingsRow(
                  icon: AppIcons.key,
                  iconColor: context.palette.muted,
                  title: l10n.apiKeys,
                  subtitle: l10n.forOnlineStorefront,
                  onTap: () => open('/api-keys'),
                ),
              ],
            ),
          SettingsSection(
            title: l10n.dangerZone,
            children: [
              if (!store.isOwner)
                SettingsRow(icon: AppIcons.logout, destructive: true, title: l10n.leaveThisStore, trailing: const SizedBox.shrink(), onTap: () => _leave(store)),
              if (store.can('organization', 'delete'))
                SettingsRow(
                  icon: AppIcons.deleteForever,
                  destructive: true,
                  title: l10n.deleteThisStore,
                  subtitle: l10n.deleteStoreHelp,
                  trailing: const SizedBox.shrink(),
                  onTap: () => _deleteStore(context, store),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _deleteStore(BuildContext context, StoreContext store) async {
    final typed = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: Text(dialogContext.l10n.deleteItemTitle(store.name)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(dialogContext.l10n.deleteStoreBody),
            const SizedBox(height: Insets.md),
            TextField(controller: typed, onChanged: (_) => setDialog(() {}), decoration: InputDecoration(hintText: store.name)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(dialogContext.l10n.cancel)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: dialogContext.colors.error),
              onPressed: typed.text.trim() == store.name ? () => Navigator.pop(dialogContext, true) : null,
              child: Text(dialogContext.l10n.delete),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (await runTask(context, () => ref.read(apiClientProvider).delete('/stores/current'), success: context.l10n.storeDeleted)) {
      await ref.read(sessionProvider.notifier).reloadMe();
    }
  }
}

// ── Members & invitations ──────────────────────────────────────────────────

final _membersProvider = FutureProvider.autoDispose<(List<StoreMember>, List<Json>)>((ref) async {
  final api = ref.read(apiClientProvider);
  final store = ref.watch(storeProvider);
  ref.watch(changesProvider.select((c) => c['members'] ?? 0));
  final members = (await api.getList('/stores/current/members')).map(StoreMember.fromJson).toList();
  final invitations = (store?.can('invitation', 'create') ?? false) ? await api.getList('/stores/current/invitations') : <Json>[];
  return (members, invitations);
});

class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(_membersProvider);
    final store = ref.watch(storeProvider);
    final me = ref.watch(sessionProvider).user;
    final add = (store?.can('invitation', 'create') ?? false)
        ? AddAction(label: context.l10n.invite, icon: AppIcons.personAdd, onPressed: () => _invite(context, ref, store!))
        : null;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.members), actions: add?.inHeader(context)),
      floatingActionButton: add?.floating(context),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(_membersProvider.future),
        child: AsyncValueView<(List<StoreMember>, List<Json>)>(
          value: data,
          onRetry: () => ref.invalidate(_membersProvider),
          data: (value) {
            final (members, invitations) = value;
            return ListView(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 96),
              children: [
                if ((store?.inGroup ?? false) && (store?.isOwner ?? false)) ...[
                  const ManagerCostSwitch(),
                  const SizedBox(height: Insets.sm),
                ],
                Card(
                  child: Column(children: [
                    for (final m in members)
                      ListTile(
                        leading: AppAvatar(imageUrl: m.image, label: m.name, size: 40),
                        title: Text(m.userId == me?.id ? context.l10n.you(m.name) : m.name),
                        subtitle: Text(m.contact),
                        trailing: StatusChip(m.role, label: shopRoleLabel(m.role, inBranch: store?.isBranch ?? false), tone: Tone.primary, dense: true),
                        onTap: m.userId == me?.id || !(store?.can('member', 'update') ?? false) ? null : () => _memberActions(context, ref, m, store!),
                      ),
                  ]),
                ),
                if (invitations.isNotEmpty) ...[
                  SectionLabel(context.l10n.pendingInvitations, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
                  Card(
                    child: Column(children: [
                      for (final invite in invitations)
                        ListTile(
                          leading: CircleAvatar(child: Icon(invite.strOrNull('phone') != null ? AppIcons.phone : AppIcons.mail)),
                          title: Text(invite.strOrNull('phone') ?? invite.str('email')),
                          subtitle: Text(context.l10n.roleExpires(roleLabel(invite.str('role', 'member')), formatDate(invite.date('expiresAt')))),
                          trailing: (store?.can('invitation', 'cancel') ?? false)
                              ? IconButton(
                                  tooltip: context.l10n.cancelInvitation,
                                  icon: const Icon(AppIcons.close),
                                  onPressed: () async {
                                    if (await runTask(context, () => ref.read(apiClientProvider).delete('/stores/current/invitations/${invite.str('id')}'), success: context.l10n.invitationCancelled)) {
                                      ref.notifyChanged(['members']);
                                    }
                                  },
                                )
                              : null,
                        ),
                    ]),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _memberActions(BuildContext context, WidgetRef ref, StoreMember member, StoreContext store) async {
    final roles = rolesFor(store, current: member.role);
    final choice = await pickOption<String>(
      context,
      title: member.name,
      options: [...roles.map((r) => 'role:$r'), if (store.can('member', 'delete')) 'remove'],
      label: (o) => o == 'remove' ? context.l10n.removeFromStore : context.l10n.makeRole(roleLabel(o.substring(5))),
      selected: 'role:${member.role}',
      icon: (o) => o == 'remove' ? AppIcons.personRemove : AppIcons.badge,
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'remove') {
      final ok = await confirmAction(context, title: context.l10n.removeMemberTitle(member.name), confirmLabel: context.l10n.remove, destructive: true);
      if (!ok || !context.mounted) return;
      if (await runTask(context, () => ref.read(apiClientProvider).delete('/stores/current/members/${member.id}'), success: context.l10n.memberRemoved)) {
        ref.notifyChanged(['members']);
      }
      return;
    }
    final role = choice.substring(5);
    if (role == member.role) return;
    if (await runTask(context, () => ref.read(apiClientProvider).patch('/stores/current/members/${member.id}', body: {'role': role}), success: context.l10n.roleUpdated)) {
      ref.notifyChanged(['members']);
    }
  }

  /// Plan step 3: staff are invited by mobile number. They log in with it and
  /// accept; no SMS goes out, the owner tells them. Email stays for someone
  /// who signs in with Google.
  Future<void> _invite(BuildContext context, WidgetRef ref, StoreContext store) async {
    final email = TextEditingController();
    final phone = TextEditingController();
    var byEmail = false;
    var role = 'seller';
    final key = IdempotencyKey();
    await showAppModal<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(sheetContext.l10n.inviteTo(store.name), style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Insets.lg),
            if (byEmail)
              AppTextField(controller: email, label: sheetContext.l10n.email, autofocus: true, keyboardType: TextInputType.emailAddress, textCapitalization: TextCapitalization.none)
            else ...[
              PhoneNumberField(controller: phone, autofocus: true),
              const SizedBox(height: Insets.xs),
              Text(sheetContext.l10n.inviteByMobileHelp, style: sheetContext.text.bodySmall?.copyWith(color: sheetContext.palette.subtle)),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const ValueKey('invite-other-way'),
                onPressed: () => setSheet(() => byEmail = !byEmail),
                child: Text(byEmail ? sheetContext.l10n.inviteByMobileInstead : sheetContext.l10n.inviteByEmailInstead),
              ),
            ),
            RadioGroup<String>(
              groupValue: role,
              onChanged: (v) => setSheet(() => role = v ?? role),
              child: Column(children: [
                for (final r in rolesFor(store))
                  RadioListTile<String>(value: r, title: Text(roleLabel(r)), subtitle: Text(roleDescription(r))),
              ]),
            ),
            const SizedBox(height: Insets.md),
            FilledButton(
              onPressed: () async {
                final Map<String, String> body;
                if (byEmail) {
                  if (optionalEmail(email.text) != null || email.text.trim().isEmpty) {
                    showInfo(sheetContext, sheetContext.l10n.invalidEmail);
                    return;
                  }
                  body = {'email': email.text.trim().toLowerCase(), 'role': role};
                } else {
                  final number = normalizeBdMobile(phone.text);
                  if (number == null) {
                    showInfo(sheetContext, sheetContext.l10n.invalidMobileNumber);
                    return;
                  }
                  body = {'phone': number, 'role': role};
                }
                String? problem;
                final ok = await runWithProgress<bool>(sheetContext, () async {
                  try {
                    await ref.read(apiClientProvider).create('/stores/current/invitations', body, idempotencyKey: key.forBody(body));
                    return true;
                  } catch (error) {
                    // In the app's words (someone already in the store, …).
                    problem = authErrorText(error);
                    return false;
                  }
                }) ?? false;
                if (!sheetContext.mounted) return;
                if (problem != null) showInfo(sheetContext, problem!);
                if (ok) showSuccess(sheetContext, byEmail ? sheetContext.l10n.invitationSent : sheetContext.l10n.invitationReadyByMobile);
                if (ok) {
                  ref.notifyChanged(['members']);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                }
              },
              child: Text(sheetContext.l10n.sendInvitation),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── API keys ───────────────────────────────────────────────────────────────

final _apiKeysProvider = FutureProvider.autoDispose<List<Json>>((ref) {
  ref.watch(changesProvider.select((c) => c['apiKeys'] ?? 0));
  return ref.read(apiClientProvider).getList('/stores/current/api-keys');
});

class ApiKeysScreen extends ConsumerWidget {
  const ApiKeysScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keys = ref.watch(_apiKeysProvider);
    final add = AddAction(label: context.l10n.newKey, icon: AppIcons.add, onPressed: () => _create(context, ref));
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.apiKeys), actions: add.inHeader(context)),
      floatingActionButton: add.floating(context),
      body: AsyncValueView<List<Json>>(
        value: keys,
        onRetry: () => ref.invalidate(_apiKeysProvider),
        data: (list) => list.isEmpty
            ? EmptyState(icon: AppIcons.key, title: context.l10n.noApiKeys, message: context.l10n.noApiKeysHelp)
            : ListView(
                padding: const EdgeInsets.all(Insets.lg),
                children: [
                  for (final key in list)
                    Card(
                      margin: const EdgeInsets.only(bottom: Insets.sm),
                      child: ListTile(
                        leading: const Icon(AppIcons.keyFilled),
                        title: Text(key.str('name', 'API key')),
                        subtitle: Text('${key.str('start', '••••')}… · ${key.date('expiresAt') == null ? context.l10n.neverExpires : context.l10n.expiresOn(formatDate(key.date('expiresAt')))}'),
                        trailing: IconButton(
                          icon: const Icon(AppIcons.delete),
                          onPressed: () async {
                            final ok = await confirmAction(context, title: context.l10n.deleteKeyTitle, message: context.l10n.deleteKeyBody, confirmLabel: context.l10n.delete, destructive: true);
                            if (!ok || !context.mounted) return;
                            if (await runTask(context, () => ref.read(apiClientProvider).delete('/stores/current/api-keys/${key.str('id')}'))) {
                              ref.notifyChanged(['apiKeys']);
                            }
                          },
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController(text: 'Storefront');
    final created = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.newApiKey),
        content: TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: dialogContext.l10n.name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, name.text.trim()), child: Text(dialogContext.l10n.create)),
        ],
      ),
    );
    if (created == null || created.isEmpty || !context.mounted) return;
    final result = await runWithProgress(context, () => ref.read(apiClientProvider).create('/stores/current/api-keys', {'name': created}));
    if (result is! Map || !context.mounted) return;
    ref.notifyChanged(['apiKeys']);
    final key = result['key']?.toString() ?? '';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.copyKeyNow),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(dialogContext.l10n.copyKeyBody),
          const SizedBox(height: Insets.md),
          SelectableText(key, style: const TextStyle(fontFamily: 'monospace')),
        ]),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: key));
              if (dialogContext.mounted) showSuccess(dialogContext, dialogContext.l10n.copied);
            },
            child: Text(dialogContext.l10n.copy),
          ),
          FilledButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.done)),
        ],
      ),
    );
  }
}

/// Whose list a new sale and a new purchase open on (NEXT_TASKS ৩২). Either
/// can be switched on the bill itself; this is only where it starts.
class _BillParties extends ConsumerWidget {
  const _BillParties({required this.store});
  final StoreContext store;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    Future<void> save({String? sale, String? purchase}) => runTask(context, () async {
          await ref.read(apiClientProvider).put(
            '/stores/current/bill-parties',
            body: {'sale': sale ?? store.saleParty, 'purchase': purchase ?? store.purchaseParty},
          );
          await ref.read(storeContextProvider.notifier).reload();
        }, success: l10n.settingsSaved);

    Widget choice(String label, String selected, ValueChanged<String> onChanged) => Padding(
          padding: const EdgeInsets.only(top: Insets.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(label, style: context.text.bodyMedium),
            const SizedBox(height: Insets.xs),
            PillSegments<String>(
              expand: true,
              segments: [('customer', l10n.customer), ('supplier', l10n.supplier)],
              selected: selected,
              onChanged: onChanged,
            ),
          ]),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, Insets.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SettingTitle(l10n.billPartiesTitle, style: context.text.titleSmall),
        Text(l10n.billPartiesHint, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
        choice(l10n.billPartySale, store.saleParty, (side) => save(sale: side)),
        choice(l10n.billPartyPurchase, store.purchaseParty, (side) => save(purchase: side)),
      ]),
    );
  }
}
