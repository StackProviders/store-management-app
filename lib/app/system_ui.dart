import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// Draws behind the status and navigation bars and makes both transparent, so
/// the app's own canvas (and the floating tab bar's blur) runs edge to edge.
/// Android 15 forces this anyway; asking for it keeps older versions the same.
Future<void> configureSystemChrome() async {
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    systemStatusBarContrastEnforced: false,
  ));
}

/// App-wide rules that need a [BuildContext] and so can't live in the
/// [ThemeData]: a ceiling on the OS text size, app-bar and tab-bar heights
/// that follow it, and system bar icons that follow the theme.
///
/// Used by the real app (`app.dart`) and by the screenshot harness, so a
/// screenshot shows what a phone shows.
class AppSystemUi extends StatelessWidget {
  const AppSystemUi({super.key, required this.child});

  final Widget child;

  /// Text up to 200% is supported (docs/UI_UX.md §7). Past that no layout
  /// maths saves a dense till screen, so that is the ceiling.
  static const maxTextScale = 2.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: maxTextScale,
      child: Builder(
        builder: (context) {
          // Toolbars and the tab bar hold text, so they grow with it.
          final scale = context.textScale;
          return Theme(
            data: theme.copyWith(
              appBarTheme: theme.appBarTheme.copyWith(toolbarHeight: 60 * scale),
            ),
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: systemOverlayFor(theme.brightness),
              child: ScrollConfiguration(behavior: const AppScrollBehavior(), child: child),
            ),
          );
        },
      ),
    );
  }
}

/// Lists drag with a mouse or trackpad too (the Windows build and a tablet
/// with a keyboard case), and scroll with the platform's own physics.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      };
}
