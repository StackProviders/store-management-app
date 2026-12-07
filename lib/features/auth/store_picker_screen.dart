import 'package:flutter/material.dart';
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
import '../branches/branches_screen.dart' show BranchCodeChip;

final myInvitationsProvider = FutureProvider.autoDispose<List<Json>>((ref) {
  return ref.watch(apiClientProvider).getList('/me/invitations', noStore: true);
});

/// Pick (or create) the store to work in. Also lists pending invitations.
class StorePickerScreen extends ConsumerWidget {
  const StorePickerScreen({super.key, this.switching = false});

  /// Opened from the store switcher (has a back button) vs. forced after sign-in.
  final bool switching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final invitations = ref.watch(myInvitationsProvider);
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(switching ? l10n.switchStoreTitle : l10n.chooseStore),
        automaticallyImplyLeading: switching,
        actions: [
          if (!switching)
            TextButton(onPressed: () => ref.read(sessionProvider.notifier).signOut(), child: Text(l10n.signOut)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myInvitationsProvider);
          await ref.read(sessionProvider.notifier).reloadMe();
        },
        child: ListView(
          padding: const EdgeInsets.all(Insets.lg),
          children: [
            if (session.user != null) ...[
              Text(l10n.signedInAs(session.user!.email), style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
              const SizedBox(height: Insets.lg),
            ],
            if (session.stores.isEmpty)
              EmptyState(
                icon: AppIcons.store,
                title: l10n.noStoresTitle,
                message: l10n.noStoresMessage,
              ),
            // A main store with its branches under it (API_CONTRACT 3.2).
            for (final group in groupStores(session.stores)) ...[
              if (group.main case final main?)
                _StoreTile(store: main, switching: switching, isMainStore: group.hasBranches),
              for (final branch in group.branches) _StoreTile(store: branch, switching: switching, indent: group.main != null),
            ],
            const SizedBox(height: Insets.sm),
            OutlinedButton.icon(
              onPressed: () => showCreateStoreSheet(context, ref),
              icon: const Icon(AppIcons.addStore),
              label: Text(l10n.createNewStore),
            ),
            // A platform admin may run no shop of their own, and this screen is
            // where the app holds them until they pick one: the console has to
            // be reachable from here too (API_CONTRACT 16).
            if (ref.watch(platformAdminProvider)) ...[
              const SizedBox(height: Insets.sm),
              OutlinedButton.icon(
                onPressed: () => context.push('/admin'),
                icon: const Icon(AppIcons.shieldStar),
                label: Text(l10n.adminConsole),
              ),
            ],
            invitations.when(
              data: (list) => list.isEmpty
                  ? const SizedBox.shrink()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionLabel(l10n.invitations, padding: const EdgeInsets.fromLTRB(0, Insets.xl, 0, Insets.sm)),
                        for (final invite in list) _InvitationTile(invite: invite),
                      ],
                    ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoreTile extends ConsumerWidget {
  const _StoreTile({required this.store, required this.switching, this.isMainStore = false, this.indent = false});
  final StoreSummary store;
  final bool switching;

  /// Heads a group of branches.
  final bool isMainStore;

  /// A branch listed under its main store.
  final bool indent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = store.id == ref.watch(sessionProvider.select((session) => session.activeStoreId));
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.only(bottom: Insets.sm, left: indent ? Insets.xl : 0),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: 6),
          leading: AppAvatar(imageUrl: store.logo, label: store.name, square: true),
          title: Row(
            children: [
              Flexible(child: Text(store.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
              if (store.code != null) ...[const SizedBox(width: 6), BranchCodeChip(store.code!)],
            ],
          ),
          subtitle: Text(isMainStore ? '${humanize(store.role)} · ${l10n.mainStore}' : humanize(store.role)),
          trailing: active ? Icon(AppIcons.checkCircleFilled, color: context.colors.primary) : const Icon(AppIcons.chevronRight),
          onTap: () async {
            // Held before the await: the new store refreshes the router,
            // which rebuilds the stack from this page's own URL, so by then
            // there is nothing to pop back to — hence `go` to the new
            // store's home, not `pop`.
            final router = GoRouter.of(context);
            await ref.read(sessionProvider.notifier).selectStore(store.id);
            if (switching) router.go('/home');
          },
        ),
      ),
    );
  }
}

/// One pending invitation, opened from a notification or link
/// (`/accept-invitation/:id` on the web → `/invitations/:id`).
class InvitationScreen extends ConsumerWidget {
  const InvitationScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invitations = ref.watch(myInvitationsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.invitation)),
      body: AsyncValueView<List<Json>>(
        value: invitations,
        onRetry: () => ref.invalidate(myInvitationsProvider),
        data: (list) {
          final invite = list.where((i) => i.str('id') == id).firstOrNull;
          if (invite == null) {
            return EmptyState(
              icon: AppIcons.mailRead,
              title: context.l10n.invitationNotFound,
              message: context.l10n.invitationNotFoundMessage,
              action: OutlinedButton(onPressed: () => context.go('/stores'), child: Text(context.l10n.yourStores)),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(Insets.lg),
            children: [
              Text(context.l10n.invitedToJoin, style: context.text.bodyLarge),
              const SizedBox(height: Insets.md),
              _InvitationTile(invite: invite, onResponded: (accepted) => context.go(accepted ? '/home' : '/stores')),
            ],
          );
        },
      ),
    );
  }
}

class _InvitationTile extends ConsumerWidget {
  const _InvitationTile({required this.invite, this.onResponded});
  final Json invite;
  final ValueChanged<bool>? onResponded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final org = invite.obj('organization');
    final inviter = invite.obj('inviter');
    Future<void> respond(bool accept) async {
      final id = invite.str('id');
      final done = await runTask(context, () async {
        if (accept) {
          final result = await ref.read(apiClientProvider).post('/invitations/$id/accept', noStore: true) as Map;
          final stores = Json.from(result).objList('stores').map(StoreSummary.fromJson).toList();
          await ref.read(sessionProvider.notifier).setStores(stores, select: org.str('id'));
        } else {
          await ref.read(apiClientProvider).post('/invitations/$id/reject', noStore: true);
        }
        ref.invalidate(myInvitationsProvider);
      }, success: accept ? context.l10n.joinedStore(org.str('name')) : context.l10n.invitationDeclined);
      if (done) onResponded?.call(accept);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Insets.md),
        child: Row(
          children: [
            AppAvatar(imageUrl: org.strOrNull('logo'), label: org.str('name'), square: true),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(org.str('name'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(context.l10n.invitationFrom(humanize(invite.str('role', 'member')), inviter.str('name', inviter.str('email'))), style: context.text.bodySmall),
                ],
              ),
            ),
            IconButton(tooltip: context.l10n.decline, onPressed: () => respond(false), icon: const Icon(AppIcons.close)),
            FilledButton(onPressed: () => respond(true), style: FilledButton.styleFrom(minimumSize: const Size(72, 40)), child: Text(context.l10n.join)),
          ],
        ),
      ),
    );
  }
}

Future<void> showCreateStoreSheet(BuildContext context, WidgetRef ref) async {
  final name = TextEditingController();
  final slug = TextEditingController();
  final form = GlobalKey<FormState>();
  final key = IdempotencyKey();
  var slugTouched = false;

  String slugify(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(sheetContext.l10n.newStore, style: sheetContext.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: Insets.lg),
            AppTextField(
              controller: name,
              label: sheetContext.l10n.storeName,
              autofocus: true,
              validator: (v) => (v == null || v.trim().length < 2) ? sheetContext.l10n.atLeastTwoChars : null,
              onChanged: (value) {
                if (!slugTouched) slug.text = slugify(value);
              },
            ),
            const SizedBox(height: Insets.md),
            AppTextField(
              controller: slug,
              label: sheetContext.l10n.storeUrlName,
              helperText: sheetContext.l10n.storeUrlHelp,
              textCapitalization: TextCapitalization.none,
              onChanged: (_) => slugTouched = true,
              validator: (v) => RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(v ?? '') && (v ?? '').length >= 2
                  ? null
                  : sheetContext.l10n.storeUrlHelp,
            ),
            const SizedBox(height: Insets.xl),
            FilledButton(
              onPressed: () async {
                if (!form.currentState!.validate()) return;
                final created = await runWithProgress(sheetContext, () async {
                  final body = {'name': name.text.trim(), 'slug': slug.text.trim()};
                  final result = await ref.read(apiClientProvider).create('/stores', body, idempotencyKey: key.forBody(body), noStore: true);
                  return StoreSummary.fromJson(Json.from(result as Map));
                }, success: sheetContext.l10n.storeCreated);
                if (created != null) {
                  final stores = [...ref.read(sessionProvider).stores, created];
                  await ref.read(sessionProvider.notifier).setStores(stores, select: created.id);
                  if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                }
              },
              child: Text(sheetContext.l10n.createStore),
            ),
          ],
        ),
      ),
    ),
  );
}
