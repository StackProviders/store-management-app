// A party's number from the phone's contacts (NEXT_TASKS ৩৬): opened on the
// name typed, found in either script, and only in the Android app.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/icons.dart';
import 'package:store_management_app/core/phone_contacts.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

void main() {
  const channel = MethodChannel('mystore/contacts');
  void phone(Future<Object?> Function(MethodCall) answer) {
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(channel, answer);
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
  }

  Future<Object?> people(MethodCall _) async => [
        {'name': 'Karim Bhai', 'phone': '+880 1711-223344'},
        {'name': 'Karim Bhai', 'phone': '01711223344'},
        {'name': 'Rahima Khala', 'phone': '01811-556677'},
        {'name': 'Office', 'phone': '02 9551234'},
      ];

  Future<void> open(WidgetTester tester, {bool android = true}) async {
    final router = await pumpRoutedApp(
      tester,
      routes: routes(),
      size: const Size(412, 900),
      extra: [phoneContactsSupportedProvider.overrideWithValue(android)],
    );
    unawaited(router.push('/parties/new'));
    await settleApp(tester);
  }

  TextField box(WidgetTester tester, int i) => tester.widgetList<TextField>(find.byType(TextField)).elementAt(i);

  test('numbers come as the form keeps them, each once', () async {
    phone(people);
    final all = await PhoneContacts().all();
    expect([for (final c in all) '${c.name} ${c.phone}'], ['Karim Bhai 01711223344', 'Rahima Khala 01811556677', 'Office 02 9551234']);
  });

  testWidgets('the name typed finds its contact, in Bangla too, and fills the number', (tester) async {
    phone(people);
    await open(tester);
    await tester.enterText(find.byType(TextField).first, 'করিম');
    await tester.tap(find.byIcon(AppIcons.addressBook));
    await settleApp(tester);
    expect(find.text('Karim Bhai'), findsOneWidget);
    expect(find.text('Rahima Khala'), findsNothing);
    await tester.tap(find.text('Karim Bhai'));
    await settleApp(tester);
    expect(box(tester, 1).controller!.text, '01711223344');
    // The name stays as it was typed.
    expect(box(tester, 0).controller!.text, 'করিম');
  });

  testWidgets('nobody by that name: says so and shows everyone; an empty name takes theirs', (tester) async {
    phone(people);
    await open(tester);
    await tester.enterText(find.byType(TextField).first, 'Zubair');
    await tester.tap(find.byIcon(AppIcons.addressBook));
    await settleApp(tester);
    expect(find.textContaining('Nobody called "Zubair"'), findsOneWidget);
    expect(find.text('Office'), findsOneWidget);
    await tester.tapAt(const Offset(200, 10));
    await settleApp(tester);

    await tester.enterText(find.byType(TextField).first, '');
    await tester.tap(find.byIcon(AppIcons.addressBook));
    await settleApp(tester);
    await tester.tap(find.text('Rahima Khala'));
    await settleApp(tester);
    expect((box(tester, 0).controller!.text, box(tester, 1).controller!.text), ('Rahima Khala', '01811556677'));
  });

  testWidgets('a refusal says how to allow it, and the number can be typed', (tester) async {
    phone((_) async => throw PlatformException(code: 'NO_PERMISSION'));
    await open(tester);
    await tester.tap(find.byIcon(AppIcons.addressBook));
    await settleApp(tester);
    expect(find.textContaining('may not see your contacts'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), '01711000000');
    expect(box(tester, 1).controller!.text, '01711000000');
  });

  testWidgets('a computer has no such button', (tester) async {
    await open(tester, android: false);
    expect(find.byIcon(AppIcons.addressBook), findsNothing);
  });
}
