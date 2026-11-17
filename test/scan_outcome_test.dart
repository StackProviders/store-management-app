import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/widgets/scan_feedback.dart';
import 'package:store_management_app/core/widgets/scanner.dart';
import 'package:store_management_app/l10n/l10n.dart';

/// A scan that is refused has to say so **on the scanner**.
///
/// The screens behind it reported with a snackbar on their own context, and a
/// continuous scan is a full-screen route sitting on top of them: an already
/// sold serial buzzed once and explained nothing, which is what a shop saw
/// when it scanned a unit that was already on someone's invoice.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('the sound a scan makes', () {
    test('tells a wrong code from a spent one', () {
      // Three tones, not two. A shop scanning a boxful hears which it was
      // without looking up from the counter.
      expect(beepKindFor(null), 'success');
      expect(beepKindFor(ScanReject.notFound), 'error');
      expect(beepKindFor(ScanReject.notForThisItem), 'error');
      expect(beepKindFor(ScanReject.failed), 'error');
      expect(beepKindFor(ScanReject.alreadySold), 'warn');
      expect(beepKindFor(ScanReject.alreadyAdded), 'warn');
      expect(beepKindFor(ScanReject.alreadyExists), 'warn');
    });

    test('an accepted scan is accepted whether or not it has something to add', () {
      expect(const ScanOutcome.accepted().accepted, isTrue);
      expect(const ScanOutcome.accepted(message: 'Red / XL').accepted, isTrue);
      expect(const ScanOutcome.rejected(ScanReject.alreadySold).accepted, isFalse);
    });
  });

  group('what the scanner shows', () {
    Future<void> pump(WidgetTester tester, Future<ScanOutcome> Function(String) onScan) async {
      // The scanner reads App settings for its beep and buzz.
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [preferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ReaderScanScreen(title: 'scan', onScan: onScan),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> scan(WidgetTester tester, String code) async {
      await tester.enterText(find.byKey(const ValueKey('reader-code')), code);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('says why a serial was refused, instead of only buzzing', (tester) async {
      await pump(tester, (code) async => const ScanOutcome.rejected(
            ScanReject.alreadySold,
            message: 'Serial SN-9 is already sold',
          ));

      await scan(tester, 'SN-9');
      expect(find.text('Serial SN-9 is already sold'), findsOneWidget);
    });

    testWidgets('falls back to the kind when the screen gave no words', (tester) async {
      await pump(tester, (code) async => const ScanOutcome.rejected(ScanReject.notFound));

      await scan(tester, 'NOPE');
      expect(find.text('Not found'), findsOneWidget);
    });

    testWidgets('an accepted scan with nothing to add shows no banner', (tester) async {
      await pump(tester, (code) async => const ScanOutcome.accepted());

      await scan(tester, 'SN-1');
      // The running count and the last code already say it was taken.
      expect(find.text('Not found'), findsNothing);
      expect(find.text('Already sold'), findsNothing);
    });

    testWidgets('scanning the same unit twice says it is already on the list', (tester) async {
      // The second read used to be swallowed in silence, which looks exactly
      // like the scanner having missed it.
      await pump(tester, (code) async => const ScanOutcome.accepted());

      await scan(tester, 'SN-1');
      await scan(tester, 'SN-1');
      expect(find.text('Already added'), findsOneWidget);
    });
  });
}
