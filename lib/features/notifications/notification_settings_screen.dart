import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/app_platform.dart';
import '../../core/models/models.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/notifications/push_controller.dart';
import '../../core/providers.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_guard.dart';
import '../../l10n/l10n.dart';
import '../billing/billing_screen.dart' show ifPlanAllows, planName, showPlanUpgradeSheet;

/// What this member wants to be told about in this store
/// (`GET/PUT /notifications/preferences`, API_CONTRACT §13).
///
/// Three levels, shown as three levels, because confusing them is how a
/// settings screen ends up lying:
///
/// 1. **The phone's permission**, which only the OS can grant. Shown first,
///    with the one thing the user can do about it.
/// 2. **The store's switches**, which belong to the owner. A kind the owner
///    turned off is visibly unavailable rather than looking like this
///    person's choice.
/// 3. **This member's own switches**, which is everything else here.
///
/// Saving is explicit. A switch that wrote on every tap would mean a shop on
/// a bad connection watching its switches flip back.
final notificationPrefsProvider = FutureProvider.autoDispose<NotificationPrefsView>((ref) async {
  ref.watch(activeStoreIdProvider);
  final json = await ref.read(apiClientProvider).getJson('/notifications/preferences');
  return NotificationPrefsView.fromJson(json);
});

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends ConsumerState<NotificationSettingsScreen>
    with UnsavedChangesGuard {
  /// The edited copy; null until the server's record arrives.
  NotificationPrefs? _draft;

  @override
  Object? formFingerprint() => _draft?.toJson();

  void _adopt(NotificationPrefs prefs) {
    _draft = prefs;
    rememberPristine();
  }

  Future<void> _save() async {
    final draft = _draft;
    if (draft == null) return;
    final saved = await runWithProgress<NotificationPrefs>(
      context,
      () async {
        final response = await ref.read(apiClientProvider).put(
              '/notifications/preferences',
              body: draft.toJson(),
            );
        final json = Map<String, dynamic>.from(response as Map);
        return NotificationPrefs.fromJson(json.obj('preferences'));
      },
      success: context.l10n.settingsSaved,
    );
    if (saved == null || !mounted) return;
    markSaved();
    setState(() => _adopt(saved));
    ref.invalidate(notificationPrefsProvider);
  }

  /// The plan feature a kind of notification needs and this store lacks.
  String? _lockedFeature(String kind, StoreContext? store) {
    final feature = switch (kind) {
      'daily_report' => PlanFeature.dailyReport,
      'weekly_report' || 'monthly_report' => PlanFeature.reportDigests,
      _ => null,
    };
    return feature == null || (store?.has(feature) ?? true) ? null : feature;
  }

  IconData _kindIcon(String kind) => switch (kind) {
        'payment_reminder' => AppIcons.due,
        'payment_received' => AppIcons.moneyIn,
        'order_status' => AppIcons.cart,
        'low_stock' => AppIcons.warning,
        'subscription_expiry' => AppIcons.event,
        'daily_report' || 'weekly_report' => AppIcons.chart,
        'warranty' => AppIcons.shield,
        'broadcast' => AppIcons.bell,
        'system' => AppIcons.info,
        _ => AppIcons.bell,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(notificationPrefsProvider);
    final push = ref.watch(pushProvider);
    final warranty = ref.watch(warrantyProvider);
    final store = ref.watch(storeProvider);
    final soon = store?.has(PlanFeature.lowStockSoon) ?? true;

    // Adopt the server's copy once; a background refresh must not discard
    // edits the user is in the middle of.
    if (_draft == null && async.hasValue) _adopt(async.value!.preferences);
    final draft = _draft;
    final view = async.value;

    return guardPop(
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.notificationSettingsTitle)),
        bottomNavigationBar: draft == null
            ? null
            : BottomActionBar(
                child: FilledButton(
                  onPressed: hasUnsavedChanges ? _save : null,
                  child: Text(l10n.saveSettings),
                ),
              ),
        body: draft == null || view == null
            ? AsyncValueView<NotificationPrefsView>(
                value: async,
                onRetry: () => ref.invalidate(notificationPrefsProvider),
                data: (_) => const SizedBox.shrink(),
              )
            : ListView(
                padding: const EdgeInsets.only(bottom: Insets.xxl),
                children: [
                  _PermissionCard(status: push, serverReady: view.pushAvailable),

                  if (!view.storeEnabled)
                    _NoticeCard(
                      icon: AppIcons.bellOff,
                      color: context.status.warning,
                      title: l10n.notificationsStoreOffTitle,
                      body: l10n.notificationsStoreOffBody,
                    ),

                  SettingsSection(
                    children: [
                      SettingsSwitchRow(
                        icon: AppIcons.bell,
                        iconColor: context.colors.primary,
                        title: l10n.notificationsPushToggle,
                        subtitle: l10n.notificationsPushHelp,
                        value: draft.push && push.active,
                        // Nothing to toggle when the phone or the server
                        // cannot do push at all: the card above says why.
                        onChanged: push.active && view.pushAvailable
                            ? (value) => setState(() => _draft = draft.copyWith(push: value))
                            : null,
                      ),
                    ],
                  ),

                  SectionLabel(l10n.notificationsKindsSection),
                  SettingsSection(
                    children: [
                      for (final kind in view.kinds)
                        // Claim news has no place in a store with warranty
                        // off; the choice stays saved for when it is back on.
                        if (kind != 'warranty' || warranty)
                          // A report the plan leaves out says which plan has it.
                          if (_lockedFeature(kind, store) case final feature?)
                            SettingsRow(
                              icon: _kindIcon(kind),
                              iconColor: context.palette.muted,
                              title: notificationKindLabel(l10n, kind),
                              subtitle: l10n.featureNeedsPlan(notificationKindLabel(l10n, kind), planName(l10n, PlanFeature.cheapestPlan(feature))),
                              trailing: Icon(AppIcons.lock, size: 18, color: context.palette.subtle),
                              onTap: () => unawaited(showPlanUpgradeSheet(context, feature: feature)),
                            )
                          else
                            SettingsSwitchRow(
                              icon: _kindIcon(kind),
                              iconColor: context.status.info,
                              title: notificationKindLabel(l10n, kind),
                              subtitle: view.storeAllows(kind) ? null : l10n.notificationsKindOffForStore,
                              value: draft.wants(kind) && view.storeAllows(kind),
                              onChanged: view.storeAllows(kind)
                                  ? (value) => setState(() {
                                        _draft = draft.copyWith(kinds: {...draft.kinds, kind: value});
                                      })
                                  : null,
                            ),
                    ],
                  ),

                  // The owner's wait before a low-stock alert (NEXT_TASKS ৯): a
                  // store setting, saved at once, apart from this member's own.
                  if (view.storeAllows('low_stock') && (store?.can('organization', 'update') ?? false))
                    SettingsSection(children: [
                      SettingsRow(
                        icon: AppIcons.clockCounter,
                        iconColor: context.status.warning,
                        title: l10n.lowStockDelayTitle,
                        // Without the plan's quick alerts the shop is told once a day.
                        subtitle: soon ? l10n.minutesCount(view.lowStockDelayMinutes) : l10n.lowStockNightly,
                        trailing: soon ? null : Icon(AppIcons.lock, size: 18, color: context.palette.subtle),
                        onTap: () => ifPlanAllows(
                          context,
                          ref,
                          PlanFeature.lowStockSoon,
                          () => unawaited(_pickLowStockDelay(view.lowStockDelayMinutes)),
                        ),
                      ),
                    ]),

                  SectionLabel(l10n.notificationsQuietSection),
                  SettingsSection(
                    children: [
                      SettingsSwitchRow(
                        icon: AppIcons.event,
                        iconColor: context.status.warning,
                        title: l10n.notificationsQuietToggle,
                        subtitle: l10n.notificationsQuietHelp,
                        value: draft.quietHoursEnabled,
                        onChanged: (value) =>
                            setState(() => _draft = draft.copyWith(quietHoursEnabled: value)),
                      ),
                      if (draft.quietHoursEnabled) ...[
                        SettingsRow(
                          icon: AppIcons.clockCounter,
                          title: l10n.notificationsQuietFrom,
                          subtitle: draft.quietStart,
                          onTap: () => unawaited(_pickTime(
                            draft.quietStart,
                            (value) => setState(() => _draft = draft.copyWith(quietStart: value)),
                          )),
                        ),
                        SettingsRow(
                          icon: AppIcons.clockCounter,
                          title: l10n.notificationsQuietTo,
                          subtitle: draft.quietEnd,
                          onTap: () => unawaited(_pickTime(
                            draft.quietEnd,
                            (value) => setState(() => _draft = draft.copyWith(quietEnd: value)),
                          )),
                        ),
                      ],
                    ],
                  ),

                  if (!view.schedulesAvailable)
                    _NoticeCard(
                      icon: AppIcons.info,
                      color: context.status.info,
                      title: l10n.notificationsNoSchedulerTitle,
                      body: l10n.notificationsNoSchedulerBody,
                    ),
                ],
              ),
      ),
    );
  }

  Future<void> _pickLowStockDelay(int current) async {
    final l10n = context.l10n;
    final picked = await pickOption<int>(
      context,
      title: l10n.lowStockDelayTitle,
      options: const [15, 20, 30],
      label: l10n.minutesCount,
      selected: current,
    );
    if (picked == null || picked == current || !mounted) return;
    final api = ref.read(apiClientProvider);
    final ok = await runTask(
      context,
      () async {
        // The store's switches go back whole (PUT replaces them): read, change one, write.
        final settings = Map<String, dynamic>.from(await api.getJson('/notifications/settings', cache: false))
          ..remove('pushConfigured')
          ..remove('schedulerConfigured')
          ..['lowStockDelayMinutes'] = picked;
        await api.put('/notifications/settings', body: settings);
      },
      success: l10n.settingsSaved,
    );
    if (ok) ref.invalidate(notificationPrefsProvider);
  }

  Future<void> _pickTime(String current, ValueChanged<String> onPicked) async {
    final parts = current.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 22,
        minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
      ),
    );
    if (picked == null) return;
    onPicked('${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}');
  }
}

/// The phone's own permission, and the one thing the user can do about it.
///
/// Four states, four different actions: never asked → ask; allowed → nothing;
/// refused → say that it is in system settings now, because the OS refuses a
/// second prompt and a button that silently does nothing is worse than none;
/// unavailable → say why, so nobody waits for notifications that cannot come.
class _PermissionCard extends ConsumerWidget {
  const _PermissionCard({required this.status, required this.serverReady});

  final PushStatus status;
  final bool serverReady;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;

    if (!serverReady || status.permission == PushPermission.unavailable) {
      return _NoticeCard(
        icon: AppIcons.bellOff,
        color: context.palette.subtle,
        title: l10n.notificationsPushUnavailableTitle,
        body: AppPlatform.isAndroid || AppPlatform.isIOS
            ? l10n.notificationsPushNotSetUp
            : l10n.notificationsPushNoPlatform,
      );
    }

    if (status.permission == PushPermission.denied) {
      return _NoticeCard(
        icon: AppIcons.bellOff,
        color: context.status.warning,
        title: l10n.notificationsPushDeniedTitle,
        body: l10n.notificationsPushDeniedBody,
      );
    }

    if (status.active) {
      return _NoticeCard(
        icon: AppIcons.bell,
        color: context.status.success,
        title: l10n.notificationsPushOnTitle,
        body: status.tokenRegistered ? l10n.notificationsPushOnBody : l10n.notificationsPushConnecting,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              IconTile(AppIcons.bell, color: context.colors.primary, size: 38),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.notificationsPushAskTitle, style: context.text.titleSmall),
                    const SizedBox(height: 2),
                    Text(l10n.notificationsPushAskBody, style: context.text.bodySmall),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: Insets.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(AppIcons.bell),
                label: Text(l10n.notificationsPushEnable),
                onPressed: () => unawaited(ref.read(pushProvider.notifier).enable()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The setup-notice card the SMS settings screen uses, for the same job.
class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
      child: AppCard(
        child: Row(children: [
          IconTile(icon, color: color, size: 38),
          const SizedBox(width: Insets.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.titleSmall),
                const SizedBox(height: 2),
                Text(body, style: context.text.bodySmall),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

/// What a kind of notification is called, here and in the settings search.
String notificationKindLabel(AppLocalizations l10n, String kind) => switch (kind) {
      'payment_reminder' => l10n.notifKindPaymentReminder,
      'payment_received' => l10n.notifKindPaymentReceived,
      'order_status' => l10n.notifKindOrderStatus,
      'low_stock' => l10n.notifKindLowStock,
      'subscription_expiry' => l10n.notifKindSubscription,
      'daily_report' => l10n.notifKindDailyReport,
      'weekly_report' => l10n.notifKindWeeklyReport,
      'monthly_report' => l10n.notifKindMonthlyReport,
      'warranty' => l10n.notifKindWarranty,
      'broadcast' => l10n.notifKindBroadcast,
      'system' => l10n.notifKindSystem,
      _ => l10n.notifKindCustom,
    };
