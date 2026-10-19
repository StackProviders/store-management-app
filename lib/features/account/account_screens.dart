import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/app_prefs.dart';
import '../../core/catalog.dart';
import '../../core/config/env.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/json.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/form_fields.dart';
import '../../l10n/l10n.dart';
import '../auth/app_lock.dart';
import '../auth/lock_screen.dart';
import '../update/update_sheet.dart';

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
    final ok = await confirmAction(
      context,
      title: context.l10n.deleteAccountTitle,
      message: context.l10n.deleteAccountBody,
      confirmLabel: context.l10n.emailMeTheLink,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await runTask(context, () => ref.read(apiClientProvider).delete('/me', noStore: true), success: context.l10n.confirmationEmailSent);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).user;
    if (user == null) return const Scaffold(body: SizedBox.shrink());
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.account)),
      body: ListView(
        padding: const EdgeInsets.all(Insets.lg),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Insets.lg),
              child: Column(children: [
                Stack(children: [
                  AppAvatar(imageUrl: user.image, label: user.name, size: 84),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconButton.filled(
                      iconSize: 18,
                      onPressed: () async {
                        final picked = await showModalBottomSheet<List<String>>(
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
                Text(user.name, style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                Text(user.email, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
              ]),
            ),
          ),
          const SizedBox(height: Insets.md),
          Card(
            child: Column(children: [
              ListTile(leading: const Icon(AppIcons.badge), title: Text(context.l10n.name), subtitle: Text(user.name), trailing: const Icon(AppIcons.edit), onTap: () => _editName(user)),
              ListTile(leading: const Icon(AppIcons.email), title: Text(context.l10n.email), subtitle: Text(user.email), trailing: const Icon(AppIcons.edit), onTap: _changeEmail),
              ListTile(leading: const Icon(AppIcons.devices), title: Text(context.l10n.signedInDevices), trailing: const Icon(AppIcons.chevronRight), onTap: () => context.push('/devices')),
              ListTile(leading: const Icon(AppIcons.settings), title: Text(context.l10n.appSettings), trailing: const Icon(AppIcons.chevronRight), onTap: () => context.push('/settings')),
            ]),
          ),
          SectionLabel(context.l10n.signInMethods, padding: const EdgeInsets.fromLTRB(0, Insets.lg, 0, Insets.sm)),
          const _LinkedAccounts(),
          const SizedBox(height: Insets.md),
          Card(
            child: Column(children: [
              ListTile(
                leading: const Icon(AppIcons.logout),
                title: Text(context.l10n.signOut),
                onTap: () async {
                  final ok = await confirmAction(context, title: context.l10n.signOutThisDevice, confirmLabel: context.l10n.signOut);
                  if (ok) await signOutEverywhere(ref);
                },
              ),
              ListTile(
                leading: Icon(AppIcons.personRemove, color: context.status.danger),
                title: Text(context.l10n.deleteAccount, style: TextStyle(color: context.status.danger)),
                onTap: _deleteAccount,
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

final _accountsProvider = FutureProvider.autoDispose<List<Json>>((ref) => ref.read(apiClientProvider).getList('/me/accounts', noStore: true));

/// Providers linked to this user (`GET /me/accounts`): Google, email, …
/// The last one can't be removed, or the user couldn't sign in again.
class _LinkedAccounts extends ConsumerWidget {
  const _LinkedAccounts();

  (String, IconData) _describe(String providerId) => switch (providerId) {
        'google' => ('Google', AppIcons.google),
        'credential' => (currentL10n.emailAndPassword, AppIcons.password),
        'email-otp' || 'email' => (currentL10n.emailSignInCode, AppIcons.mail),
        _ => (humanize(providerId), AppIcons.link),
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(_accountsProvider);
    return accounts.when(
      loading: () => const Card(child: Padding(padding: EdgeInsets.all(Insets.lg), child: SkeletonBox(height: 40))),
      error: (error, _) => Card(child: ErrorView(error: error, compact: true, onRetry: () => ref.invalidate(_accountsProvider))),
      data: (list) => Card(
        child: Column(children: [
          ListTile(
            leading: const Icon(AppIcons.mail),
            title: Text(context.l10n.emailSignInCode),
            subtitle: Text(context.l10n.emailCodeAlwaysAvailable),
          ),
          for (final account in list.where((a) => a.str('providerId') != 'email-otp'))
            Builder(builder: (context) {
              final (label, icon) = _describe(account.str('providerId'));
              return ListTile(
                leading: Icon(icon),
                title: Text(label),
                subtitle: Text(context.l10n.linkedOn(formatDate(account.date('createdAt')))),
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
                    if (done) ref.invalidate(_accountsProvider);
                  },
                  child: Text(context.l10n.unlink),
                ),
              );
            }),
        ]),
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
          padding: const EdgeInsets.all(Insets.lg),
          children: [
            Text(
              context.l10n.devicesHelp,
              style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
            ),
            const SizedBox(height: Insets.md),
            Card(
              child: Column(children: [
                for (final d in list)
                  ListTile(
                    leading: Icon(_icon(d.platform)),
                    title: Text(d.current ? context.l10n.thisDevice(d.name ?? d.platform) : d.name ?? d.platform),
                    subtitle: Text([?d.osVersion, if (d.appVersion != null) context.l10n.appVersionShort(d.appVersion!), context.l10n.activeAgo(timeAgo(d.lastUsedAt))].join(' · ')),
                    trailing: d.current
                        ? null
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
              ]),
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
    final l10n = context.l10n;
    String languageName(String? code) => switch (code) { 'en' => 'English', 'bn' => 'বাংলা', _ => l10n.usePhoneLanguage };
    String formatName(String format) => switch (format) { 'a4' => l10n.a4Invoice, 'roll80' => l10n.receipt80mmPrinter, _ => l10n.askEveryTime };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appSettings)),
      body: ListView(
        children: [
          SectionLabel(l10n.security),
          SwitchListTile(
            secondary: const Icon(AppIcons.lock),
            title: Text(l10n.appLock),
            subtitle: Text(lock.biometricAvailable ? l10n.appLockBiometric : l10n.appLockPin),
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
          if (lock.enabled) ...[
            ListTile(
              leading: const Icon(AppIcons.timer),
              title: Text(l10n.lockAfter),
              subtitle: Text(lock.timeoutMinutes == 0 ? l10n.lockImmediately : l10n.lockAfterMinutes(lock.timeoutMinutes)),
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
            ListTile(
              leading: const Icon(AppIcons.pin),
              title: Text(l10n.changePin),
              onTap: () async {
                final pin = await askNewPin(context);
                if (pin != null) {
                  await ref.read(appLockProvider.notifier).setPin(pin);
                  if (context.mounted) showSuccess(context, l10n.pinChanged);
                }
              },
            ),
          ],
          SectionLabel(l10n.appearance),
          RadioGroup<ThemeMode>(
            groupValue: theme,
            onChanged: (mode) => ref.read(themeModeProvider.notifier).set(mode ?? ThemeMode.system),
            child: Column(children: [
              RadioListTile(value: ThemeMode.system, title: Text(l10n.themeSystem)),
              RadioListTile(value: ThemeMode.light, title: Text(l10n.themeLight)),
              RadioListTile(value: ThemeMode.dark, title: Text(l10n.themeDark)),
            ]),
          ),
          ListTile(
            leading: const Icon(AppIcons.language),
            title: Text(l10n.language),
            subtitle: Text(languageName(prefs.language)),
            onTap: () async {
              final choice = await pickOption<String>(
                context,
                title: l10n.language,
                options: const ['system', 'en', 'bn'],
                label: (o) => languageName(o == 'system' ? null : o),
                selected: prefs.language ?? 'system',
              );
              if (choice != null) await ref.read(appPrefsProvider.notifier).setLanguage(choice == 'system' ? null : choice);
            },
          ),
          SectionLabel(l10n.invoicesAndScanning),
          ListTile(
            leading: const Icon(AppIcons.print),
            title: Text(l10n.invoiceFormat),
            subtitle: Text(formatName(prefs.invoiceFormat)),
            onTap: () async {
              final choice = await pickOption<String>(
                context,
                title: l10n.invoiceFormatTitle,
                options: const ['ask', 'a4', 'roll80'],
                label: formatName,
                selected: prefs.invoiceFormat,
              );
              if (choice != null) await ref.read(appPrefsProvider.notifier).setInvoiceFormat(choice);
            },
          ),
          SwitchListTile(
            secondary: const Icon(AppIcons.sound),
            title: Text(l10n.beepOnScan),
            value: prefs.scanSound,
            onChanged: (v) => ref.read(appPrefsProvider.notifier).setScanSound(v),
          ),
          SwitchListTile(
            secondary: const Icon(AppIcons.vibrate),
            title: Text(l10n.vibrateOnScan),
            value: prefs.scanVibrate,
            onChanged: (v) => ref.read(appPrefsProvider.notifier).setScanVibrate(v),
          ),
          SwitchListTile(
            secondary: const Icon(AppIcons.zoomIn),
            title: Text(l10n.autoZoomOnScan),
            subtitle: Text(l10n.autoZoomOnScanHint),
            isThreeLine: true,
            value: prefs.scanAutoZoom,
            onChanged: (v) => ref.read(appPrefsProvider.notifier).setScanAutoZoom(v),
          ),
          SectionLabel(l10n.data),
          ListTile(
            leading: const Icon(AppIcons.sync),
            title: Text(l10n.syncCatalogNow),
            subtitle: Text([l10n.itemsSavedOnDevice(catalog.items.length), if (catalog.lastSyncedAt != null) timeAgo(catalog.lastSyncedAt)].join(' · ')),
            trailing: catalog.syncing ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : null,
            onTap: () => ref.read(catalogProvider.notifier).sync(full: true),
          ),
          SectionLabel(l10n.about),
          ListTile(
            leading: const Icon(AppIcons.update),
            title: Text(l10n.updateCheck),
            subtitle: Text('${l10n.version} ${device.appVersion}'),
            trailing: const Icon(AppIcons.chevronRight),
            onTap: () => showUpdateSheet(context, ref),
          ),
          ListTile(leading: const Icon(AppIcons.cloud), title: Text(l10n.server), subtitle: Text(Env.webOrigin)),
          const SizedBox(height: Insets.xxl),
        ],
      ),
    );
  }
}
