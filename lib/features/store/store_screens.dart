import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';

const memberRoles = ['owner', 'manager', 'seller', 'viewer'];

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
  List<String> _logo = [];
  bool _initialized = false;

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    if (store == null) return Scaffold(appBar: AppBar(), body: const SkeletonList());
    if (!_initialized) {
      _name.text = store.name;
      _slug.text = store.slug ?? '';
      _logo = store.logo == null ? [] : [store.logo!];
      _initialized = true;
    }
    final canEdit = store.can('organization', 'update');
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.storeSettings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 120),
        children: [
          SectionCard(
            title: context.l10n.profile,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PhotoPickerField(urls: _logo, purpose: 'logos', maxPhotos: 1, label: context.l10n.logo, onChanged: canEdit ? (v) => setState(() => _logo = v) : (_) {}),
              const SizedBox(height: Insets.md),
              AppTextField(controller: _name, label: context.l10n.storeName, enabled: canEdit),
              const SizedBox(height: Insets.md),
              AppTextField(controller: _slug, label: context.l10n.storeUrlName, enabled: canEdit, textCapitalization: TextCapitalization.none),
              if (canEdit) ...[
                const SizedBox(height: Insets.md),
                FilledButton(
                  onPressed: () async {
                    final ok = await runTask(
                      context,
                      () => ref.read(apiClientProvider).patch('/stores/current', body: {
                        'name': _name.text.trim(),
                        'slug': _slug.text.trim().toLowerCase(),
                        'logo': _logo.isEmpty ? null : _logo.first,
                      }),
                      success: context.l10n.storeUpdated,
                    );
                    if (ok) {
                      await ref.read(storeContextProvider.notifier).reload();
                      await ref.read(sessionProvider.notifier).reloadMe();
                    }
                  },
                  child: Text(context.l10n.save),
                ),
              ],
            ]),
          ),
          const SizedBox(height: Insets.md),
          Card(
            child: Column(children: [
              ListTile(leading: const Icon(Icons.group_outlined), title: Text(context.l10n.membersAndInvitations), trailing: const Icon(Icons.chevron_right_rounded), onTap: () => context.push('/members')),
              if (store.can('items', 'update'))
                ListTile(leading: const Icon(Icons.tune_rounded), title: Text(context.l10n.itemSettings), trailing: const Icon(Icons.chevron_right_rounded), onTap: () => context.push('/item-settings')),
              if (canEdit)
                ListTile(leading: const Icon(Icons.key_outlined), title: Text(context.l10n.apiKeys), subtitle: Text(context.l10n.forOnlineStorefront), trailing: const Icon(Icons.chevron_right_rounded), onTap: () => context.push('/api-keys')),
            ]),
          ),
          SectionLabel(context.l10n.dangerZone, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
          Card(
            child: Column(children: [
              if (!store.isOwner)
                ListTile(
                  leading: Icon(Icons.logout_rounded, color: context.status.danger),
                  title: Text(context.l10n.leaveThisStore),
                  onTap: () async {
                    final ok = await confirmAction(context, title: context.l10n.leaveStoreTitle(store.name), message: context.l10n.leaveStoreBody, confirmLabel: context.l10n.leave, destructive: true);
                    if (!ok || !context.mounted) return;
                    if (await runTask(context, () => ref.read(apiClientProvider).post('/stores/current/leave'))) {
                      await ref.read(sessionProvider.notifier).reloadMe();
                    }
                  },
                ),
              if (store.can('organization', 'delete'))
                ListTile(
                  leading: Icon(Icons.delete_forever_outlined, color: context.status.danger),
                  title: Text(context.l10n.deleteThisStore),
                  subtitle: Text(context.l10n.deleteStoreHelp),
                  onTap: () => _deleteStore(context, store),
                ),
            ]),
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
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.members)),
      floatingActionButton: (store?.can('invitation', 'create') ?? false)
          ? FloatingActionButton.extended(heroTag: 'invite', onPressed: () => _invite(context, ref, store!), icon: const Icon(Icons.person_add_alt_1_outlined), label: Text(context.l10n.invite))
          : null,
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
                Card(
                  child: Column(children: [
                    for (final m in members)
                      ListTile(
                        leading: AppAvatar(imageUrl: m.image, label: m.name, size: 40),
                        title: Text(m.userId == me?.id ? context.l10n.you(m.name) : m.name),
                        subtitle: Text(m.email),
                        trailing: StatusChip(m.role, label: roleLabel(m.role), tone: Tone.primary, dense: true),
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
                          leading: const CircleAvatar(child: Icon(Icons.mail_outline_rounded)),
                          title: Text(invite.str('email')),
                          subtitle: Text(context.l10n.roleExpires(roleLabel(invite.str('role', 'member')), formatDate(invite.date('expiresAt')))),
                          trailing: (store?.can('invitation', 'cancel') ?? false)
                              ? IconButton(
                                  tooltip: context.l10n.cancelInvitation,
                                  icon: const Icon(Icons.close_rounded),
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
    final roles = memberRoles.where((r) => r != 'owner' || store.isOwner).toList();
    final choice = await pickOption<String>(
      context,
      title: member.name,
      options: [...roles.map((r) => 'role:$r'), if (store.can('member', 'delete')) 'remove'],
      label: (o) => o == 'remove' ? context.l10n.removeFromStore : context.l10n.makeRole(roleLabel(o.substring(5))),
      selected: 'role:${member.role}',
      icon: (o) => o == 'remove' ? Icons.person_remove_outlined : Icons.badge_outlined,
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

  Future<void> _invite(BuildContext context, WidgetRef ref, StoreContext store) async {
    final email = TextEditingController();
    var role = 'seller';
    final key = IdempotencyKey();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(sheetContext.l10n.inviteTo(store.name), style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Insets.lg),
            AppTextField(controller: email, label: sheetContext.l10n.email, autofocus: true, keyboardType: TextInputType.emailAddress, textCapitalization: TextCapitalization.none),
            const SizedBox(height: Insets.md),
            RadioGroup<String>(
              groupValue: role,
              onChanged: (v) => setSheet(() => role = v ?? role),
              child: Column(children: [
                for (final r in memberRoles.where((r) => r != 'owner' || store.isOwner))
                  RadioListTile<String>(value: r, title: Text(roleLabel(r)), subtitle: Text(roleDescription(r))),
              ]),
            ),
            const SizedBox(height: Insets.md),
            FilledButton(
              onPressed: () async {
                if (optionalEmail(email.text) != null || email.text.trim().isEmpty) {
                  showInfo(sheetContext, sheetContext.l10n.invalidEmail);
                  return;
                }
                final body = {'email': email.text.trim().toLowerCase(), 'role': role};
                final ok = await runTask(
                  sheetContext,
                  () => ref.read(apiClientProvider).create('/stores/current/invitations', body, idempotencyKey: key.forBody(body)),
                  success: sheetContext.l10n.invitationSent,
                );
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
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.apiKeys)),
      floatingActionButton: FloatingActionButton.extended(heroTag: 'new-key', onPressed: () => _create(context, ref), icon: const Icon(Icons.add_rounded), label: Text(context.l10n.newKey)),
      body: AsyncValueView<List<Json>>(
        value: keys,
        onRetry: () => ref.invalidate(_apiKeysProvider),
        data: (list) => list.isEmpty
            ? EmptyState(icon: Icons.key_outlined, title: context.l10n.noApiKeys, message: context.l10n.noApiKeysHelp)
            : ListView(
                padding: const EdgeInsets.all(Insets.lg),
                children: [
                  for (final key in list)
                    Card(
                      margin: const EdgeInsets.only(bottom: Insets.sm),
                      child: ListTile(
                        leading: const Icon(Icons.key_rounded),
                        title: Text(key.str('name', 'API key')),
                        subtitle: Text('${key.str('start', '••••')}… · ${key.date('expiresAt') == null ? context.l10n.neverExpires : context.l10n.expiresOn(formatDate(key.date('expiresAt')))}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline_rounded),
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
