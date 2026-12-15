// Every page the app sends someone to exists. A mistyped address opens the
// "page not found" screen, and nothing else notices it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// Where the code names a page: a push or go, a menu or tile's `route:`, the
/// settings screens' `open('…')`, and the menu's fourth argument.
final _links = [
  RegExp(r"\b(?:push|pushReplacement|go|replace)(?:<[^>(]*>)?\(\s*'(/[^']*)'"),
  RegExp(r"\broute: '(/[^']*)'"),
  RegExp(r"\bopen\('(/[^']*)'"),
  RegExp(r"MenuEntry\([^']*'(/[^']*)'"),
];

void main() {
  testWidgets('every link in the app opens a page', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes());
    final broken = <String>{};
    var seen = 0;
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') || file.path.contains('l10n')) continue;
      final code = file.readAsStringSync();
      for (final link in _links.expand((pattern) => pattern.allMatches(code)).map((match) => match.group(1)!)) {
        // An id or a query written into the address stands for any value.
        final path = link.replaceAll(RegExp(r'\$\{[^}]*\}|\$\w+'), 'x');
        seen++;
        if (router.configuration.findMatch(Uri.parse(path)).isError) broken.add('$link (${file.uri.pathSegments.last})');
      }
    }
    expect(seen, greaterThan(100), reason: 'the patterns still find the links');
    expect(broken, isEmpty);
  });
}
