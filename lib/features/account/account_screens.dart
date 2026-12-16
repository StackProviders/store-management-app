import 'dart:async';

import 'package:store_management_app/core/widgets/app_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/config/env.dart';
import '../../core/models/models.dart';
import '../../core/print/bluetooth_printer.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/visual_search/embedding_index.dart';
import '../../core/visual_search/model_manager.dart';
import '../../core/visual_search/visual_search.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import '../auth/app_lock.dart';
import '../auth/lock_screen.dart';
import '../auth/phone_prompts.dart';
import '../update/update_sheet.dart';
import '../visual_search/visual_search_sheet.dart';

/// One line on the state of on-device photo search, for the App settings row.
String _visualSearchSubtitle(BuildContext context, WidgetRef ref) {
  final l10n = context.l10n;
  final model = ref.watch(visualModelProvider);
  final index = ref.watch(visualIndexProvider);
  return switch (model.phase) {
    VisualModelPhase.ready || VisualModelPhase.updateAvailable => [
        if (model.phase == VisualModelPhase.updateAvailable) l10n.aiStatusUpdateAvailable,
        if (index.busy) l10n.aiStatusIndexing else l10n.aiStatusReady,
        if (index.indexed > 0) l10n.aiIndexedPhotos(index.indexed),
      ].join(' · '),
    VisualModelPhase.downloading => l10n.aiStatusDownloading,
    VisualModelPhase.verifying => l10n.aiStatusVerifying,
    VisualModelPhase.installing => l10n.aiStatusInstalling,
    VisualModelPhase.checking => l10n.aiStatusChecking,
    VisualModelPhase.failed => l10n.aiStatusFailed,
    VisualModelPhase.unavailable || VisualModelPhase.notInstalled => l10n.aiStatusNotInstalled,
  };
}

/// Signs out on this device: server session, then PIN lock and every local
/// cache (the session controller wipes them whenever a session ends).
Future<void> signOutEverywhere(WidgetRef ref) => ref.read(sessionProvider.notifier).signOut();

// ── Account ────────────────────────────────────────────────────────────────

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  Future<void> _editName(AppUser user) async {
    final controller = TextEditingController(text: user.name);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.yourName),
        content: TextField(controller: controller, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: Text(dialogContext.l10n.save)),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    await _patch({'name': name});
  }

  Future<void> _patch(Map<String, dynamic> body) async {
    final result = await runWithProgress(context, () => ref.read(apiClientProvider).patch('/me', body: body, noStore: true), success: context.l10n.profileUpdated);
    if (result is Map) await ref.read(sessionProvider.notifier).updateUser(AppUser.fromJson(Json.from(result)));
  }

  Future<void> _changeEmail() async {
    final controller = TextEditingController();
    final email = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.l10n.changeEmail),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(dialogContext.l10n.changeEmailHelp),
          const SizedBox(height: Insets.md),
          TextField(controller: controller, autofocus: true, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: dialogContext.l10n.newEmail)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: Text(dialogContext.l10n.sendLink)),
        ],
      ),
    );
    if (email == null || email.isEmpty || !mounted) return;
    await runTask(context, () => ref.read(apiClientProvider).post('/me/change-email', body: {'newEmail': email}, noStore: true), success: context.l10n.checkEmailToConfirm);
  }

  Future<void> _deleteAccount() async {
    final user = ref.read(sessionProvider).user;
    // An account made from a number has no mailbox: it confirms by SMS code.
    final phone = user != null && user.email.isEmpty ? user.localPhone : null;
    final l10n = context.l10n;
    final ok = await confirmAction(
      context,
      title: l10n.deleteAccountTitle,
      message: phone == null ? l10n.deleteAccountBody : l10n.deleteAccountBodyPhone(phone),
      confirmLabel: phone == null ? l10n.emailMeTheLink : l10n.sendSmsCode,
      destructive: true,
    );
    if (!ok || !mounted) return;
    if (phone == null) {
      await runTask(context, () => ref.read(apiClientProvider).delete('/me', noStore: true), success: l10n.confirmationEmailSent);
      return;
    }
    final sent = await runWithProgress<bool>(context, () async {
      try {
        await ref.read(sessionProvider.notifier).requestAccountDeletion();
        return true;
      } catch (error) {
        if (mounted) showInfo(context, authErrorText(error));
        return false;
      }
    });
    if (sent == true && mounted) unawaited(context.push('/delete-account/code?phone=$phone'));
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).user;
    if (user == null) return const Scaffold(body: SizedBox.shrink());
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.account)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: Insets.xxl),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
            child: AppCard(
              child: Column(children: [
                Stack(children: [
                  AppAvatar(imageUrl: user.image, label: user.name, size: 84),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconButton.filled(
                      iconSize: 18,
                      onPressed: () async {
                        final picked = await showAppModal<List<String>>(
                          context: context,
                          builder: (sheetContext) {
                            var urls = <String>[];
                            return StatefulBuilder(
                              builder: (sheetContext, setSheet) => Padding(
                                padding: const EdgeInsets.fromLTRB(Insets.xl, 0, Insets.xl, Insets.xl),
                                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                  PhotoPickerField(urls: urls, purpose: 'avatars', maxPhotos: 1, label: sheetContext.l10n.profilePhoto, onChanged: (v) => setSheet(() => urls = v)),
                                  const SizedBox(height: Insets.lg),
                                  FilledButton(onPressed: urls.isEmpty ? null : () => Navigator.pop(sheetContext, urls), child: Text(sheetContext.l10n.usePhoto)),
                                ]),
                              ),
                            );
                          },
                        );
                        if (picked != null && picked.isNotEmpty) await _patch({'image': picked.first});
                      },
                      icon: const Icon(AppIcons.camera),
                    ),
                  ),
                ]),
                const SizedBox(height: Insets.md),
                Text(user.name, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                Text(user.contact, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant), textAlign: TextAlign.center),
              ]),
            ),
          ),
          SettingsSection(
            children: [
              SettingsRow(icon: AppIcons.badge, title: context.l10n.name, subtitle: user.name, trailing: const Icon(AppIcons.edit, size: 18), onTap: () => _editName(user)),
              // Plan step 3: the login number, added or changed with an SMS code.
              if (user.knowsPhone)
                SettingsRow(
                  key: const ValueKey('account-phone'),
                  icon: AppIcons.phone,
                  iconColor: context.status.success,
                  title: context.l10n.mobileNumber,
                  subtitle: user.localPhone ?? context.l10n.noMobileNumber,
                  trailing: Icon(user.phoneNumber == null ? AppIcons.add : AppIcons.edit, size: 18),
                  onTap: () => context.push<bool>('/add-phone'),
                ),
              // An account made from a number has no address to change: the
              // change is confirmed by mail to the old one.
              if (user.email.isNotEmpty)
                SettingsRow(icon: AppIcons.email, iconColor: context.status.info, title: context.l10n.email, subtitle: user.email, trailing: const Icon(AppIcons.edit, size: 18), onTap: _changeEmail),
              if (user.hasPassword != null)
                SettingsRow(
                  icon: AppIcons.password,
                  iconColor: context.status.info,
                  title: context.l10n.passwordLabel,
                  subtitle: user.hasPassword! ? context.l10n.passwordIsSet : context.l10n.passwordNotSet,
                  onTap: () => context.push('/account/password'),
                ),
              SettingsRow(icon: AppIcons.devices, iconColor: context.status.violet, title: context.l10n.signedInDevices, onTap: () => context.push('/devices')),
            ],
          ),
          const _LinkedAccounts(),
          // Sign out is on More, once; App settings is its own row there.
          // Deleting is confirmed by a mailed link, or by SMS code for an
          // account made from a number.
          if (user.email.isNotEmpty || user.localPhone != null)
            SettingsSection(
              children: [
                SettingsRow(
                  icon: AppIcons.personRemove,
                  destructive: true,
                  title: context.l10n.deleteAccount,
                  trailing: const SizedBox.shrink(),
                  onTap: _deleteAccount,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

final _accountsProvider = FutureProvider.autoDispose<List<Json>>((ref) {
  // A password set or removed elsewhere adds or drops a row here.
  ref.watch(sessionProvider.select((s) => s.user?.hasPassword));
  return ref.read(apiClientProvider).getList('/me/accounts', noStore: true);
});

/// Providers linked to this user (`GET /me/accounts`): Google, email, …
/// The last one can't be removed, or the user couldn't sign in again.
class _LinkedAccounts extends ConsumerWidget {
  const _LinkedAccounts();

  (String, IconData) _describe(String providerId) => switch (providerId) {
        'google' => ('Google', AppIcons.google),
        'credential' => (currentL10n.passwordLabel, AppIcons.password),
        'email-otp' || 'email' => (currentL10n.emailSignInCode, AppIcons.mail),
        _ => (humanize(providerId), AppIcons.link),
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(_accountsProvider);
    final user = ref.watch(sessionProvider).user;
    return accounts.when(
      loading: () => const Padding(padding: EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0), child: AppCard(child: SkeletonBox(height: 40))),
      error: (error, _) => Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
        child: ErrorView(error: error, compact: true, onRetry: () => ref.invalidate(_accountsProvider)),
      ),
      data: (list) => SettingsSection(
        title: context.l10n.signInMethods,
        children: [
          if (user?.phoneNumber != null)
            SettingsRow(icon: AppIcons.sms, title: context.l10n.smsSignInCode, subtitle: user!.localPhone),
          if (user?.email.isNotEmpty ?? true)
            SettingsRow(
              icon: AppIcons.mail,
              title: context.l10n.emailSignInCode,
              subtitle: context.l10n.emailCodeAlwaysAvailable,
            ),
          for (final account in list.where((a) => a.str('providerId') != 'email-otp'))
            Builder(builder: (context) {
              final (label, icon) = _describe(account.str('providerId'));
              return SettingsRow(
                icon: icon,
                iconColor: context.status.info,
                title: label,
                subtitle: context.l10n.linkedOn(formatDate(account.date('createdAt'))),
                trailing: TextButton(
                  onPressed: () async {
                    final ok = await confirmAction(
                      context,
                      title: context.l10n.unlinkTitle(label),
                      message: context.l10n.unlinkBody,
                      confirmLabel: context.l10n.unlink,
                      destructive: true,
                    );
                    if (!ok || !context.mounted) return;
                    final done = await runTask(
                      context,
                      () => ref.read(apiClientProvider).delete('/me/accounts/${account.str('providerId')}', noStore: true),
                      success: context.l10n.unlinked(label),
                    );
                    if (!done) return;
                    ref.invalidate(_accountsProvider);
                    // An unlinked password leaves "set" on the password row until re-read.
                    if (account.str('providerId') == 'credential') await ref.read(sessionProvider.notifier).reloadMe();
                  },
                  child: Text(context.l10n.unlink),
                ),
              );
            }),
        ],
      ),
    );
  }
}

// ── Devices ────────────────────────────────────────────────────────────────

final _devicesProvider = FutureProvider.autoDispose<List<AppDevice>>((ref) async {
  final page = await ref.read(apiClientProvider).getList('/auth/devices', noStore: true);
  return page.map(AppDevice.fromJson).toList();
});

class DevicesScreen extends ConsumerWidget {
  const DevicesScreen({super.key});

  IconData _icon(String platform) => switch (platform) {
        'windows' || 'macos' || 'linux' => AppIcons.computer,
        'ios' => AppIcons.phone,
        _ => AppIcons.phoneAndroid,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devices = ref.watch(_devicesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.signedInDevices)),
      body: AsyncValueView<List<AppDevice>>(
        value: devices,
        onRetry: () => ref.invalidate(_devicesProvider),
        data: (list) => ListView(
          padding: const EdgeInsets.only(bottom: Insets.xxl),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.lg, Insets.lg, 0),
              child: Text(
                context.l10n.devicesHelp,
                style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ),
            SettingsSection(
              children: [
                for (final d in list)
                  SettingsRow(
                    icon: _icon(d.platform),
                    iconColor: d.current ? context.colors.primary : context.palette.muted,
                    title: d.current ? context.l10n.thisDevice(d.name ?? d.platform) : d.name ?? d.platform,
                    subtitle: [?d.osVersion, if (d.appVersion != null) context.l10n.appVersionShort(d.appVersion!), context.l10n.activeAgo(timeAgo(d.lastUsedAt))].join(' · '),
                    trailing: d.current
                        ? const SizedBox.shrink()
                        : TextButton(
                            onPressed: () async {
                              final ok = await confirmAction(context, title: context.l10n.signOutDeviceTitle(d.name ?? context.l10n.thisDeviceLower), confirmLabel: context.l10n.signOut, destructive: true);
                              if (!ok || !context.mounted) return;
                              if (await runTask(context, () => ref.read(apiClientProvider).delete('/auth/devices/${d.id}', noStore: true), success: context.l10n.deviceSignedOut)) {
                                ref.invalidate(_devicesProvider);
                              }
                            },
                            child: Text(context.l10n.signOut),
                          ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── App settings ───────────────────────────────────────────────────────────

class AppSettingsScreen extends ConsumerWidget {
  const AppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lock = ref.watch(appLockProvider);
    final theme = ref.watch(themeModeProvider);
    final prefs = ref.watch(appPrefsProvider);
    final catalog = ref.watch(catalogProvider);
    final device = ref.watch(deviceProfileProvider);
    // Someone who only supplies shops (NEXT_TASKS ২০) has no store these are for.
    final inStore = ref.watch(sessionProvider.select((session) => session.status == SessionStatus.ready));
    final l10n = context.l10n;
    String languageName(String? code) => switch (code) { 'en' => 'English', 'bn' => 'বাংলা', _ => l10n.usePhoneLanguage };
    String formatName(String format) => switch (format) {
          'a4' => l10n.a4Invoice,
          'a5' => l10n.a5Invoice,
          'roll80' => l10n.receipt80mmPrinter,
          'roll58' => l10n.receipt58mmPrinter,
          _ => l10n.askEveryTime,
        };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appSettings)),
      // Grouped cards, the same shape as More and Account. Every row keeps a
      // leading tile — the theme choice included — so the labels line up
      // (docs/UI_REDESIGN.md C1).
      body: ListView(
        padding: const EdgeInsets.only(bottom: Insets.xxl),
        children: [
          // Only for whoever runs the service (API_CONTRACT 16). The flag comes
          // from `/me`; every console call is checked again on the server, so
          // this decides what is shown and nothing more.
          if (ref.watch(platformAdminProvider))
            SettingsSection(
              title: l10n.adminPlatform,
              children: [
                SettingsRow(
                  icon: AppIcons.shieldStar,
                  title: l10n.adminConsole,
                  subtitle: l10n.adminConsoleHelp,
                  onTap: () => context.push('/admin'),
                ),
              ],
            ),
          SettingsSection(
            title: l10n.security,
            children: [
              SettingsSwitchRow(
                icon: AppIcons.lock,
                title: l10n.appLock,
                subtitle: lock.biometricAvailable ? l10n.appLockBiometric : l10n.appLockPin,
                value: lock.enabled,
                onChanged: (enable) async {
                  if (enable) {
                    final pin = await askNewPin(context);
                    if (pin != null) await ref.read(appLockProvider.notifier).enable(pin: pin);
                  } else {
                    await ref.read(appLockProvider.notifier).disable();
                  }
                },
              ),
              if (lock.enabled)
                SettingsRow(
                  icon: AppIcons.timer,
                  iconColor: context.status.info,
                  title: l10n.lockAfter,
                  subtitle: lock.timeoutMinutes == 0 ? l10n.lockImmediately : l10n.lockAfterMinutes(lock.timeoutMinutes),
                  onTap: () async {
                    final minutes = await pickOption<int>(
                      context,
                      title: l10n.lockAfter,
                      options: const [0, 1, 5, 15, 30, 60],
                      label: (m) => m == 0 ? l10n.lockImmediately : l10n.minutesCount(m),
                      selected: lock.timeoutMinutes,
                    );
                    if (minutes != null) await ref.read(appLockProvider.notifier).setTimeout(minutes);
                  },
                ),
              if (lock.enabled)
                SettingsRow(
                  icon: AppIcons.pin,
                  iconColor: context.status.violet,
                  title: l10n.changePin,
                  onTap: () async {
                    final pin = await askNewPin(context);
                    if (pin != null) {
                      await ref.read(appLockProvider.notifier).setPin(pin);
                      if (context.mounted) showSuccess(context, l10n.pinChanged);
                    }
                  },
                ),
              // Plan step 4ঙ: per device, for a role that sees cost at all.
              // Hiding is one tap; showing again asks for the app lock.
              if (ref.watch(storeProvider.select((store) => store?.viewPurchasePrice ?? false)))
                SettingsSwitchRow(
                  icon: AppIcons.hidden,
                  iconColor: context.status.warning,
                  title: l10n.hideCost,
                  subtitle: l10n.hideCostHelp,
                  value: prefs.hideCost,
                  onChanged: (hide) async {
                    if (!hide && !await confirmShowCost(context, ref)) return;
                    await ref.read(appPrefsProvider.notifier).setHideCost(hide);
                  },
                ),
            ],
          ),
          // Moved here from More, where it sat beside the notification list
          // under the same name.
          if (inStore)
            SettingsSection(
              children: [
                SettingsRow(
                  icon: AppIcons.bell,
                  iconColor: context.status.danger,
                  title: l10n.notificationSettingsTitle,
                  subtitle: l10n.notificationSettingsHint,
                  onTap: () => context.push('/notification-settings'),
                ),
              ],
            ),
          SettingsSection(
            title: l10n.appearance,
            children: [
              // Three options read faster as one control than as three rows
              // of radio buttons, and it keeps the card the same width.
              Padding(
                padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, Insets.md),
                child: PillSegments<ThemeMode>(
                  expand: true,
                  segments: [
                    // Short, so the three fit a phone's width at any text size.
                    (ThemeMode.system, l10n.themeSystemShort),
                    (ThemeMode.light, l10n.themeLight),
                    (ThemeMode.dark, l10n.themeDark),
                  ],
                  selected: theme,
                  onChanged: (mode) => ref.read(themeModeProvider.notifier).set(mode),
                ),
              ),
              SettingsRow(
                icon: AppIcons.language,
                iconColor: context.status.info,
                title: l10n.language,
                subtitle: languageName(prefs.language ?? 'bn'),
                onTap: () async {
                  final choice = await pickOption<String>(
                    context,
                    title: l10n.language,
                    options: const ['bn', 'en'],
                    label: languageName,
                    selected: prefs.language ?? 'bn',
                  );
                  if (choice != null) await ref.read(appPrefsProvider.notifier).setLanguage(choice);
                },
              ),
              if (inStore)
                SettingsRow(
                  icon: AppIcons.homeTab,
                  iconColor: context.colors.primary,
                  title: l10n.homeTilesTitle,
                  subtitle: l10n.homeTilesHint,
                  onTap: () => context.push('/home-tiles'),
                ),
            ],
          ),
          if (inStore)
            SettingsSection(
              title: l10n.invoicesAndScanning,
              children: [
                // Straight to a Bluetooth receipt printer: Android only (plan answer 4ঘ).
                if (ref.watch(bluetoothPrintingSupportedProvider))
                  Builder(builder: (context) {
                    final printer = ref.watch(printerSettingsProvider);
                    return SettingsRow(
                      icon: AppIcons.bluetooth,
                      iconColor: context.status.info,
                      title: l10n.bluetoothPrinter,
                      subtitle: printer.isSet
                          ? '${printer.name ?? printer.address} · ${printer.paper == PrinterPaper.mm58 ? l10n.paper58 : l10n.paper80}'
                          : l10n.printerNotChosen,
                      onTap: () => context.push('/settings/printer'),
                    );
                  }),
                SettingsRow(
                  icon: AppIcons.print,
                  title: l10n.invoiceFormat,
                  subtitle: formatName(prefs.invoiceFormat),
                  onTap: () async {
                    final choice = await pickOption<String>(
                      context,
                      title: l10n.invoiceFormatTitle,
                      options: const ['ask', 'a5', 'a4', 'roll80', 'roll58'],
                      label: formatName,
                      selected: prefs.invoiceFormat,
                    );
                    if (choice != null) await ref.read(appPrefsProvider.notifier).setInvoiceFormat(choice);
                  },
                ),
                SettingsSwitchRow(
                  icon: AppIcons.sound,
                  iconColor: context.status.warning,
                  title: l10n.beepOnScan,
                  value: prefs.scanSound,
                  onChanged: (v) => ref.read(appPrefsProvider.notifier).setScanSound(v),
                ),
                SettingsSwitchRow(
                  icon: AppIcons.vibrate,
                  iconColor: context.status.warning,
                  title: l10n.vibrateOnScan,
                  value: prefs.scanVibrate,
                  onChanged: (v) => ref.read(appPrefsProvider.notifier).setScanVibrate(v),
                ),
                SettingsSwitchRow(
                  icon: AppIcons.zoomIn,
                  iconColor: context.status.info,
                  title: l10n.autoZoomOnScan,
                  subtitle: l10n.autoZoomOnScanHint,
                  value: prefs.scanAutoZoom,
                  onChanged: (v) => ref.read(appPrefsProvider.notifier).setScanAutoZoom(v),
                ),
                SettingsSwitchRow(
                  icon: AppIcons.mic,
                  iconColor: context.status.info,
                  title: l10n.voiceInputSetting,
                  subtitle: l10n.voiceInputSettingHint,
                  value: prefs.voiceInput,
                  onChanged: (v) => ref.read(appPrefsProvider.notifier).setVoiceInput(v),
                ),
              ],
            ),
          if (inStore)
            SettingsSection(
              title: l10n.data,
              children: [
                SettingsRow(
                  icon: AppIcons.sync,
                  iconColor: AppColors.teal,
                  title: l10n.syncCatalogNow,
                  subtitle: [l10n.itemsSavedOnDevice(catalog.items.length), if (catalog.lastSyncedAt != null) timeAgo(catalog.lastSyncedAt)].join(' · '),
                  trailing: catalog.syncing
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(AppIcons.refresh, size: 18),
                  onTap: () => ref.read(catalogProvider.notifier).sync(full: true),
                ),
                // Only where a model is configured for this build. Opening the
                // row reads one preference key; it downloads nothing.
                if (ref.watch(visualSearchConfiguredProvider))
                  SettingsRow(
                    icon: AppIcons.sparkle,
                    iconColor: context.status.violet,
                    title: l10n.aiVisualSearch,
                    subtitle: _visualSearchSubtitle(context, ref),
                    onTap: () => showVisualModelSheet(context),
                  ),
              ],
            ),
          SettingsSection(
            title: l10n.about,
            children: [
              SettingsRow(
                icon: AppIcons.update,
                title: l10n.updateCheck,
                subtitle: '${l10n.version} ${device.appVersion}',
                onTap: () => showUpdateSheet(context, ref),
              ),
              SettingsRow(
                icon: AppIcons.cloud,
                iconColor: context.palette.muted,
                title: l10n.server,
                subtitle: Env.webOrigin,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
