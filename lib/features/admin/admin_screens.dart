import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/paged_list.dart';
import '../../l10n/l10n.dart';
import '../store/store_screens.dart' show memberRoles, roleLabel;
import 'admin_billing_screens.dart' show billingBadgeLabel, billingBadgeTone;

// The platform console: every store, user, device and admin action on this
// deployment (`/admin/*`, ../store-management/docs/mobile-api/API_CONTRACT.md
// section 16). It is reachable from App settings, and only for a user the
// server reports as a platform administrator - which it re-checks on every
// call, so these screens are a convenience, never the protection.
//
// The console does not re-implement the shop screens. "Open this store" hands
// the store to the session as an admin-accessed one and the ordinary app takes
// over with an owner's permissions, with a banner up for as long as it lasts
// (`adminStoreProvider`, `app/shell.dart`).

const _adminPageSize = 20;

// ── Providers ──────────────────────────────────────────────────────────────

final _overviewProvider = FutureProvider.autoDispose<AdminOverview>((ref) async {
  final json = await ref.read(apiClientProvider).getJson('/admin/overview', noStore: true);
  return AdminOverview.fromJson(json);
});

final _storeDetailProvider = FutureProvider.autoDispose.family<AdminStoreDetail, String>((ref, storeId) async {
  final json = await ref.read(apiClientProvider).getJson('/admin/stores/$storeId', noStore: true);
  return AdminStoreDetail.fromJson(json);
});

final _userDetailProvider = FutureProvider.autoDispose.family<AdminUserDetail, String>((ref, userId) async {
  final json = await ref.read(apiClientProvider).getJson('/admin/users/$userId', noStore: true);
  return AdminUserDetail.fromJson(json);
});

/// Bumped after an admin write so the lists and detail screens reload. The
/// console is not part of a store, so the store change signals
/// (`changesProvider`) do not cover it.
class _AdminRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final adminRevisionProvider = NotifierProvider<_AdminRevision, int>(_AdminRevision.new);

void adminChanged(WidgetRef ref) => ref.read(adminRevisionProvider.notifier).bump();

// ── Overview ───────────────────────────────────────────────────────────────

class AdminHomeScreen extends ConsumerWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    ref.watch(adminRevisionProvider);
    final overview = ref.watch(_overviewProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminConsole)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(_overviewProvider.future),
        child: ListView(
          padding: const EdgeInsets.only(bottom: Insets.xxl),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
              child: Text(
                l10n.adminConsoleHelp,
                style: context.text.bodyMedium?.copyWith(color: context.palette.muted),
              ),
            ),
            overview.when(
              loading: () => const Padding(
                padding: EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                child: AppCard(child: SkeletonBox(height: 96)),
              ),
              error: (error, _) => Padding(
                padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
                child: ErrorView(error: error, compact: true, onRetry: () => ref.invalidate(_overviewProvider)),
              ),
              data: (data) => _OverviewTiles(data: data),
            ),
            SettingsSection(
              title: l10n.adminConsole,
              children: [
                SettingsRow(
                  icon: AppIcons.store,
                  title: l10n.adminStores,
                  subtitle: overview.hasValue ? l10n.adminStoresCount(formatNumber(overview.requireValue.stores)) : null,
                  onTap: () => context.push('/admin/stores'),
                ),
                SettingsRow(
                  icon: AppIcons.people,
                  iconColor: context.status.info,
                  title: l10n.adminUsers,
                  subtitle: overview.hasValue
                      ? [
                          formatNumber(overview.requireValue.users),
                          if (overview.requireValue.bannedUsers > 0)
                            l10n.adminSuspendedCount(formatNumber(overview.requireValue.bannedUsers)),
                        ].join(' · ')
                      : null,
                  onTap: () => context.push('/admin/users'),
                ),
                SettingsRow(
                  icon: AppIcons.sparkle,
                  iconColor: context.status.success,
                  title: l10n.adminBilling,
                  subtitle: l10n.adminBillingHelp,
                  onTap: () => context.push('/admin/billing'),
                ),
                SettingsRow(
                  icon: AppIcons.document,
                  iconColor: context.status.warning,
                  title: l10n.adminTemplates,
                  subtitle: l10n.adminTemplatesHelp,
                  onTap: () => context.push('/admin/templates'),
                ),
                SettingsRow(
                  icon: AppIcons.clockCounter,
                  iconColor: context.status.violet,
                  title: l10n.adminAudit,
                  subtitle: l10n.adminAuditHelp,
                  onTap: () => context.push('/admin/audit'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewTiles extends StatelessWidget {
  const _OverviewTiles({required this.data});
  final AdminOverview data;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Two to a row on a phone, more as the window grows; the tiles size
    // themselves so the labels never wrap mid-word.
    final width = (MediaQuery.sizeOf(context).width - Insets.lg * 2 - Insets.sm) / 2;
    final tileWidth = width.clamp(150.0, 260.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
      child: Wrap(
        spacing: Insets.sm,
        runSpacing: Insets.sm,
        children: [
          KpiCard(
            width: tileWidth,
            icon: AppIcons.store,
            label: l10n.adminStores,
            value: Text(formatNumber(data.stores)),
            caption: data.newStores > 0 ? l10n.adminNewThisWeek(formatNumber(data.newStores)) : null,
          ),
          KpiCard(
            width: tileWidth,
            icon: AppIcons.people,
            tone: Tone.info,
            label: l10n.adminUsers,
            value: Text(formatNumber(data.users)),
            caption: data.newUsers > 0 ? l10n.adminNewThisWeek(formatNumber(data.newUsers)) : null,
          ),
          KpiCard(
            width: tileWidth,
            icon: AppIcons.sales,
            tone: Tone.success,
            label: l10n.adminSalesToday,
            value: MoneyText(data.salesTodayTotal, compact: true),
            caption: l10n.invoicesCount(data.salesTodayCount),
          ),
          KpiCard(
            width: tileWidth,
            icon: AppIcons.chart,
            tone: Tone.primary,
            label: l10n.adminSalesLast30,
            value: MoneyText(data.salesMonthTotal, compact: true),
            caption: l10n.invoicesCount(data.salesMonthCount),
          ),
          KpiCard(
            width: tileWidth,
            icon: AppIcons.devices,
            tone: Tone.neutral,
            label: l10n.adminDevicesSignedIn,
            value: Text(formatNumber(data.devices)),
            caption: l10n.adminActiveToday(formatNumber(data.activeDevices)),
          ),
          KpiCard(
            width: tileWidth,
            icon: AppIcons.items,
            tone: Tone.warning,
            label: l10n.adminStatProducts,
            value: Text(formatNumber(data.items)),
            caption: data.pendingInvitations > 0 ? l10n.adminWaitingCount(formatNumber(data.pendingInvitations)) : null,
          ),
        ],
      ),
    );
  }
}

// ── Stores ─────────────────────────────────────────────────────────────────

class AdminStoresScreen extends ConsumerStatefulWidget {
  const AdminStoresScreen({super.key});

  @override
  ConsumerState<AdminStoresScreen> createState() => _AdminStoresScreenState();
}

class _AdminStoresScreenState extends ConsumerState<AdminStoresScreen> {
  String _query = '';
  String _sort = 'recent';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final api = ref.read(apiClientProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminStores)),
      body: PagedListView<AdminStore>(
        reloadKey: '$_query|$_sort|${ref.watch(adminRevisionProvider)}',
        pageSize: _adminPageSize,
        fetch: (offset, limit) => api.getPage(
          '/admin/stores',
          AdminStore.fromJson,
          query: {'q': _query, 'sort': _sort, 'limit': limit, 'offset': offset},
        ),
        header: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SearchField(hint: l10n.adminSearchStores, onChanged: (value) => setState(() => _query = value)),
              const SizedBox(height: Insets.sm),
              PillSegments<String>(
                expand: true,
                segments: [
                  ('recent', l10n.adminSortNewest),
                  ('name', l10n.adminSortName),
                  ('members', l10n.adminSortMembers),
                ],
                selected: _sort,
                onChanged: (value) => setState(() => _sort = value),
              ),
            ],
          ),
        ),
        empty: EmptyState(icon: AppIcons.store, title: l10n.adminNoStoresFound),
        itemBuilder: (context, store, _) => AppListRow(
          leading: AppAvatar(imageUrl: store.logo, label: store.name, square: true),
          title: Text(store.name),
          subtitle: Text(
            [
              store.owner?.contact ?? l10n.adminNoOwner,
              if (store.createdAt != null) l10n.adminCreatedOn(formatDate(store.createdAt)),
            ].join(' · '),
            maxLines: 2,
          ),
          trailing: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(l10n.adminStatMembers, style: context.text.labelSmall?.copyWith(color: context.palette.subtle)),
              Text(formatNumber(store.memberCount), style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              if (store.billing case final badge?) ...[
                const SizedBox(height: 2),
                StatusChip(badge.plan, label: billingBadgeLabel(l10n, badge), tone: billingBadgeTone(badge), dense: true),
              ],
            ],
          ),
          onTap: () => context.push('/admin/stores/${store.id}'),
        ),
      ),
    );
  }
}

class AdminStoreDetailScreen extends ConsumerWidget {
  const AdminStoreDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(adminRevisionProvider);
    final detail = ref.watch(_storeDetailProvider(id));
    return Scaffold(
      appBar: AppBar(title: Text(detail.value?.store.name ?? context.l10n.adminStores)),
      body: AsyncValueView<AdminStoreDetail>(
        value: detail,
        onRetry: () => ref.invalidate(_storeDetailProvider(id)),
        data: (data) => _StoreDetailBody(detail: data),
      ),
    );
  }
}

class _StoreDetailBody extends ConsumerWidget {
  const _StoreDetailBody({required this.detail});
  final AdminStoreDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final store = detail.store;
    final stats = detail.stats;
    final me = ref.watch(sessionProvider).user;
    return ListView(
      padding: const EdgeInsets.only(bottom: Insets.xxl),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppAvatar(imageUrl: store.logo, label: store.name, size: 52, square: true),
                    const SizedBox(width: Insets.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(store.name, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          Text(
                            [
                              if (store.slug != null) store.slug!,
                              if (store.createdAt != null) l10n.adminCreatedOn(formatDate(store.createdAt)),
                            ].join(' · '),
                            style: context.text.bodySmall?.copyWith(color: context.palette.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Insets.md),
                Text(
                  stats.lastSaleAt == null ? l10n.adminNoSales : l10n.adminLastSale(timeAgo(stats.lastSaleAt)),
                  style: context.text.bodySmall?.copyWith(color: context.palette.muted),
                ),
                const SizedBox(height: Insets.md),
                FilledButton.icon(
                  onPressed: () => _openStore(context, ref, detail),
                  icon: const Icon(AppIcons.openExternal),
                  label: Text(l10n.adminOpenStore),
                ),
                const SizedBox(height: Insets.xs),
                Text(l10n.adminOpenStoreHelp, style: context.text.bodySmall?.copyWith(color: context.palette.muted)),
              ],
            ),
          ),
        ),
        _StatsGrid(stats: stats),
        SettingsSection(
          title: l10n.members,
          children: [
            if (detail.members.isEmpty)
              SettingsRow(icon: AppIcons.group, title: l10n.adminNoOwner)
            else
              for (final member in detail.members)
                SettingsRow(
                  icon: member.platformAdmin ? AppIcons.shieldStar : AppIcons.person,
                  iconColor: member.banned ? context.status.danger : null,
                  title: member.user.id == me?.id ? l10n.you(member.user.name) : member.user.name,
                  subtitle: [
                    member.user.contact,
                    roleLabel(member.role),
                    if (member.banned) l10n.adminSuspendedLabel,
                  ].join(' · '),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StatusChip(member.role, label: roleLabel(member.role), tone: Tone.primary, dense: true),
                      const SizedBox(width: Insets.xs),
                      Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
                    ],
                  ),
                  onTap: () => _memberActions(context, ref, member),
                ),
          ],
        ),
        SettingsSection(
          title: l10n.storeSettings,
          children: [
            SettingsRow(
              icon: AppIcons.sparkle,
              iconColor: context.status.success,
              title: l10n.planAndBilling,
              subtitle: store.billing == null ? l10n.adminBillingStoreHelp : billingBadgeLabel(l10n, store.billing!),
              onTap: () => context.push('/admin/stores/${store.id}/billing'),
            ),
            SettingsRow(
              icon: AppIcons.edit,
              title: l10n.adminEditStore,
              onTap: () => _editStore(context, ref, store),
            ),
            SettingsRow(
              icon: AppIcons.deleteForever,
              destructive: true,
              title: l10n.adminDeleteStore,
              subtitle: l10n.adminDeleteStoreBody,
              trailing: const SizedBox.shrink(),
              onTap: () => _deleteStore(context, ref, store),
            ),
          ],
        ),
      ],
    );
  }

  /// Switches the app into this store with an owner's access. Asks first: the
  /// shop's data is real, and every change is recorded against the admin.
  Future<void> _openStore(BuildContext context, WidgetRef ref, AdminStoreDetail detail) async {
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.adminOpenStoreTitle(detail.store.name),
      message: l10n.adminOpenStoreBody,
      confirmLabel: l10n.adminOpenStore,
    );
    if (!ok || !context.mounted) return;
    final router = GoRouter.of(context);
    final entered = await runWithProgress(context, () async {
      final result = await ref.read(apiClientProvider).post('/admin/stores/${detail.store.id}/access', noStore: true);
      final json = result is Map ? Map<String, dynamic>.from(result) : <String, dynamic>{};
      final store = json.isEmpty ? detail.asAdminStore() : StoreSummary.fromJson(json);
      await ref.read(sessionProvider.notifier).enterStoreAsAdmin(store);
      return store;
    });
    if (entered != null) router.go('/home');
  }

  Future<void> _memberActions(BuildContext context, WidgetRef ref, AdminMember member) async {
    final l10n = context.l10n;
    final choice = await pickOption<String>(
      context,
      title: member.user.name,
      options: [...memberRoles.map((role) => 'role:$role'), 'remove', 'user'],
      label: (option) => switch (option) {
        'remove' => l10n.removeFromStore,
        'user' => l10n.adminUsers,
        _ => l10n.makeRole(roleLabel(option.substring(5))),
      },
      selected: 'role:${member.role}',
      icon: (option) => switch (option) {
        'remove' => AppIcons.personRemove,
        'user' => AppIcons.userCircle,
        _ => AppIcons.badge,
      },
      destructive: (option) => option == 'remove',
    );
    if (choice == null || !context.mounted) return;
    final api = ref.read(apiClientProvider);
    final base = '/admin/stores/${detail.store.id}/members/${member.id}';
    if (choice == 'user') {
      await context.push('/admin/users/${member.user.id}');
      return;
    }
    if (choice == 'remove') {
      final ok = await confirmAction(
        context,
        title: l10n.removeMemberTitle(member.user.name),
        confirmLabel: l10n.remove,
        destructive: true,
      );
      if (!ok || !context.mounted) return;
      if (await runTask(context, () => api.delete(base, noStore: true), success: l10n.memberRemoved)) {
        adminChanged(ref);
      }
      return;
    }
    final role = choice.substring(5);
    if (role == member.role) return;
    if (await runTask(context, () => api.patch(base, body: {'role': role}, noStore: true), success: l10n.roleUpdated)) {
      adminChanged(ref);
    }
  }

  Future<void> _editStore(BuildContext context, WidgetRef ref, AdminStore store) async {
    final name = TextEditingController(text: store.name);
    final slug = TextEditingController(text: store.slug ?? '');
    final saved = await showAppSheet<bool>(
      context,
      title: context.l10n.adminEditStore,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(controller: name, label: sheetContext.l10n.storeName, autofocus: true),
            const SizedBox(height: Insets.md),
            AppTextField(
              controller: slug,
              label: sheetContext.l10n.storeUrlName,
              helperText: sheetContext.l10n.storeUrlHelp,
              textCapitalization: TextCapitalization.none,
            ),
            const SizedBox(height: Insets.xl),
            FilledButton(
              onPressed: () async {
                final body = {
                  'name': name.text.trim(),
                  if (slug.text.trim().isNotEmpty) 'slug': slug.text.trim().toLowerCase(),
                };
                final ok = await runTask(
                  sheetContext,
                  () => ref.read(apiClientProvider).patch('/admin/stores/${store.id}', body: body, noStore: true),
                  success: sheetContext.l10n.adminStoreUpdated,
                );
                if (ok && sheetContext.mounted) Navigator.pop(sheetContext, true);
              },
              child: Text(sheetContext.l10n.save),
            ),
          ],
        ),
      ),
    );
    if (saved == true) adminChanged(ref);
  }

  /// Typing the store's name is the only guard against deleting the wrong
  /// shop: nothing about this is reversible, and the console can see them all.
  Future<void> _deleteStore(BuildContext context, WidgetRef ref, AdminStore store) async {
    final typed = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: Text(dialogContext.l10n.deleteItemTitle(store.name)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(dialogContext.l10n.adminDeleteStoreBody),
              const SizedBox(height: Insets.md),
              TextField(
                controller: typed,
                onChanged: (_) => setDialog(() {}),
                decoration: InputDecoration(hintText: store.name),
              ),
            ],
          ),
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
    final router = GoRouter.of(context);
    final done = await runTask(
      context,
      () => ref.read(apiClientProvider).delete('/admin/stores/${store.id}', noStore: true),
      success: context.l10n.adminStoreDeleted,
    );
    if (!done) return;
    adminChanged(ref);
    // The store this screen is about is gone; the list behind it reloads.
    router.pop();
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});
  final AdminStoreStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final width = (MediaQuery.sizeOf(context).width - Insets.lg * 2 - Insets.sm) / 2;
    final tileWidth = width.clamp(150.0, 260.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
      child: Wrap(
        spacing: Insets.sm,
        runSpacing: Insets.sm,
        children: [
          KpiCard(
            width: tileWidth,
            icon: AppIcons.sales,
            tone: Tone.success,
            label: l10n.adminStatRevenue,
            value: MoneyText(stats.salesTotal, compact: true),
            caption: l10n.invoicesCount(stats.salesCount),
          ),
          KpiCard(
            width: tileWidth,
            icon: AppIcons.items,
            tone: Tone.warning,
            label: l10n.adminStatProducts,
            value: Text(formatNumber(stats.itemCount)),
          ),
          KpiCard(
            width: tileWidth,
            icon: AppIcons.people,
            tone: Tone.info,
            label: l10n.adminStatParties,
            value: Text(formatNumber(stats.partyCount)),
          ),
          KpiCard(
            width: tileWidth,
            icon: AppIcons.group,
            tone: Tone.primary,
            label: l10n.adminStatMembers,
            value: Text(formatNumber(stats.memberCount)),
            caption: stats.pendingInvitations > 0 ? l10n.adminWaitingCount(formatNumber(stats.pendingInvitations)) : null,
          ),
        ],
      ),
    );
  }
}

// ── Users ──────────────────────────────────────────────────────────────────

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  String _query = '';
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final api = ref.read(apiClientProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminUsers)),
      body: PagedListView<AdminUser>(
        reloadKey: '$_query|$_filter|${ref.watch(adminRevisionProvider)}',
        pageSize: _adminPageSize,
        fetch: (offset, limit) => api.getPage(
          '/admin/users',
          AdminUser.fromJson,
          query: {'q': _query, 'filter': _filter, 'limit': limit, 'offset': offset},
        ),
        header: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SearchField(hint: l10n.adminSearchUsers, onChanged: (value) => setState(() => _query = value)),
              const SizedBox(height: Insets.sm),
              PillSegments<String>(
                expand: true,
                segments: [
                  ('all', l10n.all),
                  ('admins', l10n.adminFilterAdmins),
                  ('banned', l10n.adminFilterSuspended),
                ],
                selected: _filter,
                onChanged: (value) => setState(() => _filter = value),
              ),
            ],
          ),
        ),
        empty: EmptyState(icon: AppIcons.people, title: l10n.adminNoUsersFound),
        itemBuilder: (context, user, _) => AppListRow(
          leading: AppAvatar(imageUrl: user.image, label: user.name),
          title: Text(user.name),
          subtitle: Text(
            [
              user.contact,
              l10n.adminStoresCount(formatNumber(user.storeCount)),
            ].join(' · '),
            maxLines: 2,
          ),
          trailing: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (user.platformAdmin)
                StatusChip('admin', label: l10n.adminPlatformAdmin, tone: Tone.primary, dense: true)
              else if (user.banned)
                StatusChip('banned', label: l10n.adminSuspendedLabel, tone: Tone.danger, dense: true)
              else
                Icon(AppIcons.chevronRight, size: 16, color: context.palette.subtle),
            ],
          ),
          onTap: () => context.push('/admin/users/${user.id}'),
        ),
      ),
    );
  }
}

class AdminUserDetailScreen extends ConsumerWidget {
  const AdminUserDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(adminRevisionProvider);
    final detail = ref.watch(_userDetailProvider(id));
    return Scaffold(
      appBar: AppBar(title: Text(detail.value?.user.name ?? context.l10n.adminUsers)),
      body: AsyncValueView<AdminUserDetail>(
        value: detail,
        onRetry: () => ref.invalidate(_userDetailProvider(id)),
        data: (data) => _UserDetailBody(detail: data),
      ),
    );
  }
}

class _UserDetailBody extends ConsumerWidget {
  const _UserDetailBody({required this.detail});
  final AdminUserDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final user = detail.user;
    final isSelf = ref.watch(sessionProvider).user?.id == user.id;
    return ListView(
      padding: const EdgeInsets.only(bottom: Insets.xxl),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
          child: AppCard(
            child: Column(
              children: [
                AppAvatar(imageUrl: user.image, label: user.name, size: 72),
                const SizedBox(height: Insets.md),
                Text(user.name, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800), textAlign: TextAlign.center),
                Text(user.contact, style: context.text.bodyMedium?.copyWith(color: context.palette.muted), textAlign: TextAlign.center),
                const SizedBox(height: Insets.md),
                Wrap(
                  spacing: Insets.xs,
                  runSpacing: Insets.xs,
                  alignment: WrapAlignment.center,
                  children: [
                    if (isSelf) StatusChip('self', label: l10n.adminThisIsYou, tone: Tone.neutral, dense: true),
                    StatusChip(
                      user.platformAdmin ? 'admin' : 'client',
                      label: user.platformAdmin ? l10n.adminPlatformAdmin : l10n.adminShopUser,
                      tone: user.platformAdmin ? Tone.primary : Tone.neutral,
                      dense: true,
                    ),
                    if (user.banned)
                      StatusChip(
                        'banned',
                        label: user.banExpires == null
                            ? l10n.adminSuspendedLabel
                            : l10n.adminSuspendedUntil(formatDate(user.banExpires)),
                        tone: Tone.danger,
                        dense: true,
                      ),
                    // An account made from a number has no email to verify.
                    if (!user.emailVerified && user.email.isNotEmpty)
                      StatusChip('unverified', label: l10n.adminEmailNotVerified, tone: Tone.warning, dense: true),
                  ],
                ),
                if (user.banned && user.banReason != null) ...[
                  const SizedBox(height: Insets.sm),
                  Text(user.banReason!, style: context.text.bodySmall?.copyWith(color: context.palette.muted), textAlign: TextAlign.center),
                ],
                const SizedBox(height: Insets.sm),
                Text(
                  [
                    if (user.createdAt != null) l10n.adminCreatedOn(formatDate(user.createdAt)),
                    l10n.adminSessionsActive(formatNumber(detail.sessionCount)),
                  ].join(' · '),
                  style: context.text.bodySmall?.copyWith(color: context.palette.subtle),
                ),
              ],
            ),
          ),
        ),
        SettingsSection(
          title: l10n.adminStores,
          children: [
            if (detail.stores.isEmpty)
              SettingsRow(icon: AppIcons.store, title: l10n.noStoresTitle)
            else
              for (final store in detail.stores)
                SettingsRow(
                  icon: AppIcons.store,
                  title: store.name,
                  subtitle: [
                    roleLabel(store.role),
                    if (store.joinedAt != null) l10n.adminJoinedOn(formatDate(store.joinedAt)),
                  ].join(' · '),
                  onTap: () => context.push('/admin/stores/${store.id}'),
                ),
          ],
        ),
        if (detail.devices.isNotEmpty)
          SettingsSection(
            title: l10n.signedInDevices,
            children: [
              for (final device in detail.devices)
                SettingsRow(
                  icon: switch (device.platform) {
                    'windows' || 'macos' || 'linux' => AppIcons.computer,
                    'ios' => AppIcons.phone,
                    _ => AppIcons.phoneAndroid,
                  },
                  iconColor: context.palette.muted,
                  title: device.name ?? device.platform,
                  subtitle: [
                    ?device.osVersion,
                    if (device.appVersion != null) l10n.appVersionShort(device.appVersion!),
                    l10n.activeAgo(timeAgo(device.lastUsedAt)),
                  ].join(' · '),
                  trailing: const SizedBox.shrink(),
                ),
            ],
          ),
        SettingsSection(
          title: l10n.adminPlatform,
          children: [
            SettingsRow(
              icon: AppIcons.shieldStar,
              title: user.platformAdmin ? l10n.adminRemoveAdmin : l10n.adminMakeAdmin,
              subtitle: user.platformAdmin ? null : l10n.adminMakeAdminBody(user.name),
              onTap: () => _setRole(context, ref, user),
            ),
            if (!isSelf)
              SettingsRow(
                icon: user.banned ? AppIcons.checkCircle : AppIcons.block,
                iconColor: user.banned ? context.status.success : context.status.danger,
                destructive: !user.banned,
                title: user.banned ? l10n.adminRestore : l10n.adminSuspend,
                subtitle: user.banned ? null : l10n.adminSuspendBody,
                trailing: const SizedBox.shrink(),
                onTap: () => user.banned ? _unban(context, ref, user) : _ban(context, ref, user),
              ),
            if (!isSelf)
              SettingsRow(
                icon: AppIcons.logout,
                iconColor: context.palette.muted,
                title: l10n.adminSignOutEverywhere,
                subtitle: l10n.adminSignOutEverywhereBody,
                trailing: const SizedBox.shrink(),
                onTap: () => _revokeSessions(context, ref, user),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _setRole(BuildContext context, WidgetRef ref, AdminUser user) async {
    final l10n = context.l10n;
    final granting = !user.platformAdmin;
    final ok = await confirmAction(
      context,
      title: granting ? l10n.adminMakeAdmin : l10n.adminRemoveAdmin,
      message: granting ? l10n.adminMakeAdminBody(user.name) : null,
      confirmLabel: granting ? l10n.adminMakeAdmin : l10n.adminRemoveAdmin,
      destructive: !granting,
    );
    if (!ok || !context.mounted) return;
    final done = await runTask(
      context,
      () => ref.read(apiClientProvider).patch(
            '/admin/users/${user.id}/role',
            body: {'role': granting ? 'admin' : 'CLIENT'},
            noStore: true,
          ),
      success: l10n.adminRoleUpdated,
    );
    if (done) await _reload(ref, user.id);
  }

  Future<void> _ban(BuildContext context, WidgetRef ref, AdminUser user) async {
    final reason = TextEditingController();
    final days = TextEditingController();
    final l10n = context.l10n;
    final sent = await showAppSheet<bool>(
      context,
      title: l10n.adminSuspend,
      subtitle: user.contact,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, MediaQuery.viewInsetsOf(sheetContext).bottom + Insets.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(sheetContext.l10n.adminSuspendBody, style: sheetContext.text.bodyMedium?.copyWith(color: sheetContext.palette.muted)),
            const SizedBox(height: Insets.lg),
            AppTextField(controller: reason, label: sheetContext.l10n.adminSuspendReason, autofocus: true),
            const SizedBox(height: Insets.md),
            AppTextField(
              controller: days,
              label: sheetContext.l10n.adminSuspendDays,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: Insets.xl),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: sheetContext.colors.error, foregroundColor: sheetContext.colors.onError),
              onPressed: () async {
                final body = <String, dynamic>{
                  if (reason.text.trim().isNotEmpty) 'reason': reason.text.trim(),
                  if (parseWholeNumber(days.text) != null) 'days': parseWholeNumber(days.text),
                };
                final ok = await runTask(
                  sheetContext,
                  () => ref.read(apiClientProvider).post('/admin/users/${user.id}/ban', body: body, noStore: true),
                  success: sheetContext.l10n.adminSuspended,
                );
                if (ok && sheetContext.mounted) Navigator.pop(sheetContext, true);
              },
              child: Text(sheetContext.l10n.adminSuspend),
            ),
          ],
        ),
      ),
    );
    if (sent == true) await _reload(ref, user.id);
  }

  Future<void> _unban(BuildContext context, WidgetRef ref, AdminUser user) async {
    final done = await runTask(
      context,
      () => ref.read(apiClientProvider).post('/admin/users/${user.id}/unban', noStore: true),
      success: context.l10n.adminRestored,
    );
    if (done) await _reload(ref, user.id);
  }

  Future<void> _revokeSessions(BuildContext context, WidgetRef ref, AdminUser user) async {
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.adminSignOutEverywhere,
      message: l10n.adminSignOutEverywhereBody,
      confirmLabel: l10n.signOut,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final done = await runTask(
      context,
      () => ref.read(apiClientProvider).post('/admin/users/${user.id}/revoke-sessions', noStore: true),
      success: l10n.adminSignedOutEverywhere,
    );
    if (done) await _reload(ref, user.id);
  }

  Future<void> _reload(WidgetRef ref, String userId) async {
    adminChanged(ref);
    ref.invalidate(_userDetailProvider(userId));
  }
}

// ── Audit log ──────────────────────────────────────────────────────────────

class AdminAuditScreen extends ConsumerStatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  ConsumerState<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends ConsumerState<AdminAuditScreen> {
  String _filter = 'admin';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final api = ref.read(apiClientProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.adminAudit)),
      body: PagedListView<AdminAuditEvent>(
        reloadKey: '$_filter|${ref.watch(adminRevisionProvider)}',
        pageSize: _adminPageSize,
        fetch: (offset, limit) => api.getPage(
          '/admin/audit',
          AdminAuditEvent.fromJson,
          query: {'filter': _filter, 'limit': limit, 'offset': offset},
        ),
        header: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.sm),
          child: PillSegments<String>(
            expand: true,
            segments: [
              ('admin', l10n.adminEventsAdmin),
              ('security', l10n.adminEventsSecurity),
              ('all', l10n.all),
            ],
            selected: _filter,
            onChanged: (value) => setState(() => _filter = value),
          ),
        ),
        empty: EmptyState(icon: AppIcons.clockCounter, title: l10n.adminNoEvents),
        itemBuilder: (context, event, _) => _AuditRow(event: event),
      ),
    );
  }
}

class _AuditRow extends StatelessWidget {
  const _AuditRow({required this.event});
  final AdminAuditEvent event;

  /// Values worth showing under the action: who or what it was about. The
  /// metadata is written by the server, and shown as plain text.
  List<String> get _facts {
    const keys = ['storeName', 'storeId', 'email', 'role', 'targetUserId', 'days', 'via'];
    return [
      for (final key in keys)
        if (event.metadata[key] != null) '$key: ${event.metadata[key]}',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final destructive = event.action.contains('delete') || event.action.contains('remove') || event.action.contains('ban');
    final color = destructive ? context.status.danger : context.colors.primary;
    return AppListRow(
      leading: IconTile(
        switch (event.type) {
          'admin_store_access' => AppIcons.openExternal,
          'device_revoked' => AppIcons.devices,
          'sign_in' => AppIcons.logout,
          _ => AppIcons.shieldStar,
        },
        color: color,
        size: 36,
      ),
      title: Text(humanize(event.action)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              event.actor?.name ?? event.actor?.contact ?? '',
              ?event.ip,
              timeAgo(event.createdAt),
            ].where((part) => part.isNotEmpty).join(' · '),
          ),
          if (_facts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                _facts.join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelSmall?.copyWith(color: context.palette.subtle),
              ),
            ),
        ],
      ),
    );
  }
}
