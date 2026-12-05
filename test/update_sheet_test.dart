// The update sheet: which version, what is new (in the app's language), and
// one obvious thing to tap at each step.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/app_gate.dart';
import 'package:store_management_app/core/auth/device_profile.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/update/app_updater.dart';
import 'package:store_management_app/features/update/update_sheet.dart';
import 'package:store_management_app/l10n/l10n.dart';

const _notes = '''**What's new in 2.13.0**

- Low-stock alerts open the right list.
- Find who owes you.

**২.১৩.০-তে নতুন**

- স্টক কমের নোটিফিকেশনে চাপলে তালিকা খোলে।''';

const _release = AppRelease(
  version: '2.13.0',
  buildNumber: 30,
  title: 'My Store 2.13.0',
  notes: _notes,
  apks: [ReleaseApk(id: 1, abi: 'arm64-v8a', fileName: 'my-store.apk', size: 26 * 1024 * 1024)],
);

const _windowsRelease = AppRelease(
  version: '2.22.4',
  buildNumber: 43,
  title: 'My Store 2.22.4',
  notes: '- Updates itself on Windows.',
  apks: [],
  windows: ReleaseApk(id: 2, abi: ReleaseApk.windowsAbi, fileName: 'my-store-2.22.4+43-windows-x64-setup.exe', size: 20 * 1024 * 1024),
);

class _Fixed extends AppUpdateController {
  _Fixed(this.fixed);
  final UpdateState fixed;
  @override
  UpdateState build() => fixed;
}

/// `/config` already read: on Windows the link to the latest installer.
class _Gate extends AppGateController {
  @override
  AppGateState build() => const AppGateState(storeUrl: 'https://api.test/app/releases/latest/download?platform=windows');
}

Future<void> _pump(WidgetTester tester, UpdateState state, {Locale locale = const Locale('en'), VoidCallback? onLater}) async {
  tester.view.physicalSize = const Size(412, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appUpdateProvider.overrideWith(() => _Fixed(state)),
        appGateProvider.overrideWith(_Gate.new),
        deviceProfileProvider.overrideWithValue(const DeviceProfile(name: 'Pixel', platform: 'android', osVersion: '15', appVersion: '2.12.0+29')),
      ],
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        home: Scaffold(body: SingleChildScrollView(child: UpdatePanel(onLater: onLater))),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('notesForLanguage', () {
    test('keeps only the section in the app\'s language', () {
      final english = notesForLanguage(_notes, bangla: false);
      expect(english, contains('Find who owes you'));
      expect(english, isNot(contains('নতুন')));
      final bangla = notesForLanguage(_notes, bangla: true);
      expect(bangla, contains('স্টক কমের'));
      expect(bangla, isNot(contains('Find who owes you')));
    });

    test('leaves notes in one language, or without headings, whole', () {
      const plain = '- fix(windows): take ONNX Runtime from NuGet\n- Release 2.12.0';
      expect(notesForLanguage(plain, bangla: true), plain);
      const english = '## Fixes\n- One\n## More\n- Two';
      expect(notesForLanguage(english, bangla: true), english);
    });
  });

  group('the update sheet', () {
    testWidgets('says which version, from which, how big, and what is new', (tester) async {
      await _pump(tester, UpdateState(phase: UpdatePhase.available, release: _release, apk: _release.apks.first));
      expect(find.text('My Store 2.13.0'), findsOneWidget);
      expect(find.text('2.12.0 → 2.13.0'), findsOneWidget);
      expect(find.text('26.0 MB'), findsOneWidget);
      expect(find.text('Find who owes you.'), findsOneWidget);
      // The Bangla half is for Bangla readers.
      expect(find.textContaining('স্টক'), findsNothing);
      expect(find.text('Download and install · 26.0 MB'), findsOneWidget);
    });

    testWidgets('in Bangla shows the Bangla notes', (tester) async {
      await _pump(tester, UpdateState(phase: UpdatePhase.available, release: _release, apk: _release.apks.first), locale: const Locale('bn'));
      expect(find.textContaining('স্টক কমের'), findsOneWidget);
      expect(find.text('Find who owes you.'), findsNothing);
    });

    testWidgets('while installing, says what to tap in Android\'s installer', (tester) async {
      await _pump(tester, UpdateState(phase: UpdatePhase.installing, release: _release, apk: _release.apks.first, received: _release.apks.first.size));
      expect(find.text('Finish the update in the Android installer.'), findsOneWidget);
      expect(find.textContaining('tap Update, then Open'), findsOneWidget);
      // The steps strip, on its last step.
      for (final step in ['Download', 'Check', 'Install']) {
        expect(find.text(step), findsOneWidget);
      }
      // Nothing to put off once it is running.
      expect(find.text('Later'), findsNothing);
    });

    testWidgets('shows how far the download has got', (tester) async {
      await _pump(tester, UpdateState(phase: UpdatePhase.downloading, release: _release, apk: _release.apks.first, received: 13 * 1024 * 1024));
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('13.0 MB of 26.0 MB'), findsOneWidget);
    });

    testWidgets('can be put off while nothing is running', (tester) async {
      var later = 0;
      await _pump(tester, UpdateState(phase: UpdatePhase.available, release: _release, apk: _release.apks.first), onLater: () => later++);
      await tester.tap(find.text('Later'));
      expect(later, 1);
    });

    testWidgets('on Windows, says the installer closes and reopens My Store', (tester) async {
      final setup = _windowsRelease.windows!;
      await _pump(tester, UpdateState(phase: UpdatePhase.installing, release: _windowsRelease, apk: setup, received: setup.size));
      expect(find.text('Installing the update. My Store opens again in a moment.'), findsOneWidget);
      expect(find.textContaining('opens again by itself'), findsOneWidget);
      expect(find.textContaining('Android'), findsNothing);
    });

    testWidgets('on Windows, a failed update offers the installer download', (tester) async {
      final setup = _windowsRelease.windows!;
      await _pump(tester, UpdateState(phase: UpdatePhase.failed, release: _windowsRelease, apk: setup, failure: UpdateFailure.installer));
      expect(find.text("Couldn't start the Windows installer."), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Download the installer instead'), findsOneWidget);
    });

    testWidgets('an Android update that fails has no installer link', (tester) async {
      await _pump(tester, UpdateState(phase: UpdatePhase.failed, release: _release, apk: _release.apks.first, failure: UpdateFailure.network));
      expect(find.text('Download the installer instead'), findsNothing);
    });
  });
}
