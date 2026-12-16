import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_actions/quick_actions.dart';

import '../core/app_gate.dart';
import '../core/app_prefs.dart';
import '../core/catalog.dart';
import '../core/device_caps.dart';
import '../core/notifications/push_controller.dart';
import '../core/providers.dart';
import '../core/sync/live_sync.dart';
import '../core/sync/memo_numbers.dart';
import '../core/sync/outbox.dart';
import '../core/update/app_updater.dart';
import '../core/utils/dates.dart';
import '../core/utils/money.dart';
import '../core/widgets/offline_banner.dart';
import '../features/auth/app_lock.dart';
import '../features/home/getting_started.dart' show FirstTimeTips;
import '../l10n/l10n.dart';
import 'app_frame.dart';
import 'keyboard_shortcuts.dart';
import 'router.dart';
import 'system_ui.dart';
import 'theme.dart';
import 'window_bar.dart';

class StoreManagementApp extends ConsumerStatefulWidget {
  const StoreManagementApp({super.key});

  @override
  ConsumerState<StoreManagementApp> createState() => _StoreManagementAppState();
}

class _StoreManagementAppState extends ConsumerState<StoreManagementApp> with WidgetsBindingObserver {
  final _quickActions = const QuickActions();
  DateTime _lastSync = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupQuickActions();
    // The app-icon menu offers Scan & sell or Price checker as the store's
    // serial tracking says, and follows it when it is switched.
    ref.listenManual(serialTrackingProvider, fireImmediately: true, (_, serials) {
      _serials = serials;
      _applyShortcuts();
    });
    unawaited(AppUpdateController.cleanUpDownloads(ref.read(apkInstallerProvider), ref.read(deviceProfileProvider).appVersion));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// App-icon long-press shortcuts (docs/UI_UX.md §4).
  void _setupQuickActions() {
    if (!DeviceCaps.appShortcuts) return;
    const routes = {
      'new_sale': '/pos',
      'scan_sell': '/pos?scan=1',
      'price_check': '/price-checker',
      'expense': '/expenses/new',
    };
    try {
      unawaited(_quickActions.initialize((type) {
        final route = routes[type];
        if (route == null) return;
        // Let the router settle (session restore / lock) before pushing.
        Future<void>.delayed(const Duration(milliseconds: 400), () {
          if (ref.read(sessionProvider).status == SessionStatus.ready) {
            unawaited(ref.read(routerProvider).push(route));
          }
        });
      }));
      // Shortcut titles are set in _applyLanguage, in the app language.
    } catch (_) {
      // Not supported on this platform.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = ref.read(appLockProvider.notifier);
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      lock.onBackground();
    } else if (state == AppLifecycleState.resumed) {
      lock.onForeground();
      // Back from "Install unknown apps" settings or the system installer.
      unawaited(ref.read(appUpdateProvider.notifier).onResumed());
      // The user may have turned notifications on or off in system settings
      // while the app was away; the settings screen must not claim otherwise.
      unawaited(ref.read(pushProvider.notifier).refresh());
      if (DateTime.now().difference(_lastSync) > const Duration(minutes: 5)) {
        _lastSync = DateTime.now();
        unawaited(ref.read(appGateProvider.notifier).check());
        if (ref.read(sessionProvider).status == SessionStatus.ready) {
          unawaited(ref.read(catalogProvider.notifier).sync());
          ref.invalidate(storeContextProvider);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);
    // Keep the catalog alive (and syncing) for the active store without
    // rebuilding the whole app on every sync.
    ref.listen(catalogProvider, (_, _) {});
    // Live updates from other devices and the web (long-poll on /sync).
    ref.listen(liveSyncProvider, (_, _) {});
    // Memos and payments made without the internet go when it is back; a
    // shop just opened gets its run of memo numbers (plan step 4খ).
    ref.listen(outboxProvider, (_, _) {});
    ref.listen(storeProvider.select((store) => (store?.id, store?.can('sales', 'create'))), (_, next) {
      if (next.$2 ?? false) unawaited(ref.read(memoNumbersProvider).topUp());
    });
    // Push: starts with the session, routes a tapped notification, and keeps
    // the FCM token registered (docs/NOTIFICATIONS.md).
    ref.listen(pushProvider, (_, _) {});

    return MaterialApp.router(
      title: 'My Store',
      debugShowCheckedModeBanner: false,
      // The locale picks the typeface as well as the words: see `buildTheme`.
      theme: buildTheme(Brightness.light, locale: locale),
      darkTheme: buildTheme(Brightness.dark, locale: locale),
      themeMode: themeMode,
      locale: locale,
      routerConfig: router,
      onGenerateTitle: (context) => context.l10n.appTitle,
      builder: (context, child) {
        _applyLanguage(context);
        // The desktop sidebar frames every page, and the keyboard's keys reach
        // every page, so they live here, above the router, not in the tab shell.
        // A page's one-line tip, the first time it opens (plan step 6, ড২).
        // The window's bar is outside the offline line: on Windows it is the
        // top edge of the window itself.
        return AppSystemUi(
          child: KeyboardShortcuts(
            router: router,
            child: WindowBar(
              router: router,
              child: OfflineBanner(child: FirstTimeTips(router: router, child: AppFrame(child: child ?? const SizedBox.shrink()))),
            ),
          ),
        );
      },
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    );
  }

  String? _language;

  /// Keeps the context-free helpers (money, dates, status labels) and the
  /// API's Accept-Language in step with the resolved app locale.
  void _applyLanguage(BuildContext context) {
    final l10n = context.l10n;
    final code = Localizations.localeOf(context).languageCode;
    setCurrentL10n(l10n);
    if (code == _language) return;
    _language = code;
    setMoneyLanguage(code);
    setDateLanguage(code);
    ref.read(apiClientProvider).language = code;
    _l10n = l10n;
    _applyShortcuts();
  }

  AppLocalizations? _l10n;
  bool _serials = true;
  String? _shortcuts;

  /// The app-icon long-press menu, in the app language: Scan & sell for a
  /// store that tracks serial numbers, else Price checker in its place, as in
  /// the create sheet and on Home ([QuickAction.available]).
  void _applyShortcuts() {
    final l10n = _l10n;
    if (l10n == null || !DeviceCaps.appShortcuts) return;
    final key = '${l10n.localeName}/$_serials';
    if (key == _shortcuts) return;
    _shortcuts = key;
    unawaited(_quickActions.setShortcutItems([
      ShortcutItem(type: 'new_sale', localizedTitle: l10n.qaNewSale),
      if (_serials)
        ShortcutItem(type: 'scan_sell', localizedTitle: l10n.qaScanSell)
      else
        ShortcutItem(type: 'price_check', localizedTitle: l10n.qaPriceCheck),
      ShortcutItem(type: 'expense', localizedTitle: l10n.qaAddExpense),
    ]).catchError((Object _) {}));
  }
}
