// NEXT_TASKS ২: App settings' voice switch hides every mic.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/core/widgets/voice_search.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Future<void> _pump(WidgetTester tester, Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [preferencesProvider.overrideWithValue(preferences)],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: VoiceSearchButton(onText: (_) {})),
    ),
  ));
}

void main() {
  testWidgets('the mic shows by default', (tester) async {
    await _pump(tester, {});
    expect(find.byIcon(AppIcons.mic), findsOneWidget);
  });

  testWidgets("a new item's name can be said", (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes());
    await settleApp(tester);
    unawaited(router.push('/items/new'));
    await settleApp(tester);
    // Labels sit above the input (LabeledField), so look under the label's field.
    final nameField = find.ancestor(of: find.text('Name'), matching: find.byType(LabeledField)).first;
    expect(find.descendant(of: nameField, matching: find.byIcon(AppIcons.mic)), findsOneWidget);
  });

  testWidgets('switched off, there is no mic', (tester) async {
    await _pump(tester, {'pref.voiceInput': false});
    expect(find.byIcon(AppIcons.mic), findsNothing);
  });
}
