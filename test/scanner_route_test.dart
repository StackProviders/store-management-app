import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/widgets/scanner.dart';
import 'package:store_management_app/l10n/l10n.dart';

/// The tab screens (Sales, Items, Parties) sit inside the shell's
/// StatefulShellBranch navigators, which live in an IndexedStack. A scanner
/// pushed onto one of those is a child of that stack rather than a page over
/// the app: it mounted and ran the camera but never painted, Back didn't reach
/// it, and the shell then stopped switching tabs. So the route has to land on
/// the root navigator.
void main() {
  testWidgets('scanOnce opens over the app, not inside the tab it was called from', (tester) async {
    final rootKey = GlobalKey<NavigatorState>();
    final branchKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          navigatorKey: rootKey,
          theme: buildTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // Stands in for a shell branch: its own Navigator, nested under the
          // root one, exactly where a tab screen is built.
          home: Navigator(
            key: branchKey,
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => scanOnce(context, title: 'scan'),
                    child: const Text('scan'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(rootKey.currentState!.canPop(), isFalse);
    expect(branchKey.currentState!.canPop(), isFalse);

    await tester.tap(find.text('scan'));
    await tester.pumpAndSettle();

    expect(rootKey.currentState!.canPop(), isTrue, reason: 'the scanner belongs on the root navigator');
    expect(branchKey.currentState!.canPop(), isFalse, reason: 'pushing it into the branch wedges the shell');
  });
}
