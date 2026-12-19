import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/widgets/premium.dart';

/// A see-through tint on a card that casts a shadow let the shadow show through as grey (the cash result, 3.9.0).
void main() {
  for (final dark in [false, true]) {
    testWidgets('a tinted card hides its own shadow, ${dark ? 'dark' : 'light'}', (tester) async {
      const tint = Color(0x14FF0000);
      Future<Color> painted({required bool flat}) async {
        await tester.pumpWidget(MaterialApp(
          theme: buildTheme(dark ? Brightness.dark : Brightness.light),
          home: Scaffold(body: AppCard(color: tint, flat: flat, child: const Text('x'))),
        ));
        final box = tester.widget<DecoratedBox>(find.descendant(of: find.byType(AppCard), matching: find.byType(DecoratedBox)).first);
        return (box.decoration as BoxDecoration).color!;
      }

      expect((await painted(flat: false)).a, 1);
      // No shadow under a flat card: its tint goes over whatever it lies on.
      expect(await painted(flat: true), tint);
    });
  }
}
