// Two strengths of update (README "Publishing an update"):
// * normal: a banner across the tabs, put off with "Later" for a day, and the
//   app keeps working;
// * important: the update-required screen with the whole update on it and no
//   way to skip it.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/app_gate.dart';
import 'package:store_management_app/core/auth/device_profile.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/update/app_updater.dart';
import 'package:store_management_app/features/auth/blocked_screen.dart';
import 'package:store_management_app/features/update/update_banner.dart';
import 'package:store_management_app/l10n/l10n.dart';

const _release = AppRelease(
  version: '2.15.0',
  buildNumber: 32,
  title: 'My Store 2.15.0',
  notes: '- Faster search.\n- Find who owes you.',
  apks: [ReleaseApk(id: 1, abi: 'arm64-v8a', fileName: 'my-store.apk', size: 26 * 1024 * 1024)],
);

class _FixedGate extends AppGateController {
  _FixedGate(this.fixed);
  final AppGateState fixed;
  @override
  AppGateState build() => fixed;
}

/// The release is already known; nothing goes to the network.
class _FixedUpdate extends AppUpdateController {
  _FixedUpdate(this.fixed);
  final UpdateState fixed;
  @override
  UpdateState build() => fixed;
  @override
  Future<void> check() async {}
}

class _AndroidInstaller extends ApkInstaller {
  @override
  bool get supported => true;
}

const _normal = AppGateState(latestVersion: '2.15.0', updateAvailable: true, storeUrl: 'https://play.example/app');
const _important = AppGateState(reason: GateReason.upgradeRequired, latestVersion: '2.15.0');

Future<ProviderContainer> _pump(WidgetTester tester, Widget child, {AppGateState gate = _normal, Map<String, Object> prefs = const {}}) async {
  tester.view.physicalSize = const Size(412, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  final preferences = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      preferencesProvider.overrideWithValue(preferences),
      deviceProfileProvider.overrideWithValue(const DeviceProfile(name: 'Pixel', platform: 'android', osVersion: '15', appVersion: '2.14.0+31')),
      appGateProvider.overrideWith(() => _FixedGate(gate)),
      appUpdateProvider.overrideWith(() => _FixedUpdate(UpdateState(phase: UpdatePhase.available, release: _release, apk: _release.apks.first))),
      apkInstallerProvider.overrideWithValue(_AndroidInstaller()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        home: child,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  return container;
}

const _tabs = UpdateBanner(child: Scaffold(body: Center(child: Text('Home tab'))));

void main() {
  group('"Later" on a normal update', () {
    final at = DateTime(2026, 11, 22, 10);
    String stored(DateTime when, [String version = '2.15.0']) => '$version|${when.millisecondsSinceEpoch}';

    test('puts that version off for a day', () {
      expect(AppGateController.isSnoozed(stored(at), '2.15.0', at), isTrue);
      expect(AppGateController.isSnoozed(stored(at), '2.15.0', at.add(const Duration(hours: 23, minutes: 59))), isTrue);
      expect(AppGateController.isSnoozed(stored(at), '2.15.0', at.add(AppGateController.updateSnooze)), isFalse);
    });

    test('never covers a newer version', () {
      expect(AppGateController.isSnoozed(stored(at), '2.16.0', at), isFalse);
    });

    test('shows the banner again when unsure', () {
      expect(AppGateController.isSnoozed(null, '2.15.0', at), isFalse);
      expect(AppGateController.isSnoozed('2.15.0', '2.15.0', at), isFalse);
      expect(AppGateController.isSnoozed('2.15.0|soon', '2.15.0', at), isFalse);
      // A clock set back before the "Later".
      expect(AppGateController.isSnoozed(stored(at), '2.15.0', at.subtract(const Duration(minutes: 1))), isFalse);
    });
  });

  group('a normal update', () {
    testWidgets('shows a banner over the tabs, which keep working', (tester) async {
      await _pump(tester, _tabs);
      expect(find.text('My Store 2.15.0 is ready'), findsOneWidget);
      expect(find.text('Update'), findsOneWidget);
      expect(find.text('Home tab'), findsOneWidget);
    });

    testWidgets('"Later" hides it, for this version only', (tester) async {
      final container = await _pump(tester, _tabs);
      await tester.tap(find.byTooltip('Later'));
      await tester.pumpAndSettle();
      expect(find.text('My Store 2.15.0 is ready'), findsNothing);
      expect(find.text('Home tab'), findsOneWidget);
      final saved = container.read(preferencesProvider).getString('gate.updateSnooze');
      expect(saved, startsWith('2.15.0|'));
    });

    testWidgets('stays hidden after "Later" until a newer version', (tester) async {
      final now = DateTime.now().millisecondsSinceEpoch;
      await _pump(tester, _tabs, prefs: {'gate.updateSnooze': '2.15.0|$now'});
      expect(find.text('My Store 2.15.0 is ready'), findsNothing);
    });

    testWidgets('comes back for the next version', (tester) async {
      final now = DateTime.now().millisecondsSinceEpoch;
      await _pump(tester, _tabs, prefs: {'gate.updateSnooze': '2.14.5|$now'});
      expect(find.text('My Store 2.15.0 is ready'), findsOneWidget);
    });

    testWidgets('opens the update with what is new', (tester) async {
      await _pump(tester, _tabs);
      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();
      expect(find.text('Find who owes you.'), findsOneWidget);
      expect(find.text('Download and install · 26.0 MB'), findsOneWidget);
      // The sheet can be put off too.
      expect(find.text('Later'), findsOneWidget);
    });

    testWidgets('is not shown when up to date', (tester) async {
      await _pump(tester, _tabs, gate: const AppGateState(latestVersion: '2.14.0'));
      expect(find.text('Update'), findsNothing);
      expect(find.text('Home tab'), findsOneWidget);
    });
  });

  group('an important update', () {
    testWidgets('blocks the app with the whole update and no way to skip it', (tester) async {
      await _pump(tester, const BlockedScreen(), gate: _important);
      expect(find.text('Update required'), findsOneWidget);
      expect(find.text('Installed 2.14.0+31 · needs 2.15.0'), findsOneWidget);
      expect(find.text('Find who owes you.'), findsOneWidget);
      expect(find.text('Download and install · 26.0 MB'), findsOneWidget);
      expect(find.text('Later'), findsNothing);
      expect(find.byTooltip('Later'), findsNothing);
    });

    testWidgets('shows no banner: the update screen is the only way on', (tester) async {
      await _pump(tester, _tabs, gate: _important);
      expect(find.text('My Store 2.15.0 is ready'), findsNothing);
    });
  });
}
