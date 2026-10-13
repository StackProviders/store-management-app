import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// The status-bar style Home asks for: the deepest region wins on the device.
SystemUiOverlayStyle _statusBarStyle(WidgetTester tester) =>
    tester.widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>)).last.value;

/// Opacity of the frosted band behind the status bar.
double _bandOpacity(WidgetTester tester) => tester.widget<AnimatedOpacity>(find.byKey(const ValueKey('status-bar-band'))).opacity;

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  setUpAll(() => demoCatalogItems = items());

  testWidgets('scrolled Home keeps content out of the status bar and its icons readable', (tester) async {
    tester.view.physicalSize = phoneSize * 2.5;
    tester.view.devicePixelRatio = 2.5;
    tester.view.padding = const FakeViewPadding(top: 40 * 2.5, bottom: 20 * 2.5);
    tester.view.viewPadding = const FakeViewPadding(top: 40 * 2.5, bottom: 20 * 2.5);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: (await baseOverrides(routes())).cast(),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomeScreen(),
        ),
      ),
    );
    await _settle(tester);

    // Over the gradient header: white icons, no band.
    expect(_statusBarStyle(tester).statusBarIconBrightness, Brightness.light);
    expect(_bandOpacity(tester), 0);

    // Scrolled past the header: the band covers the status bar, dark icons on the light page.
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -900));
    await _settle(tester);
    expect(_bandOpacity(tester), 1);
    expect(_statusBarStyle(tester).statusBarIconBrightness, Brightness.dark);

    // Back at the top: as before.
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 2000));
    await _settle(tester);
    expect(_bandOpacity(tester), 0);
    expect(_statusBarStyle(tester).statusBarIconBrightness, Brightness.light);
  });
}
