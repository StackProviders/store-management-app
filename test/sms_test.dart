// Due-reminder SMS (../store-management/docs/mobile-api/API_CONTRACT.md §15):
// what a message costs, which numbers can be texted, and what the sheet and
// the template editor show.
//
// The measurement cases are the same ones the server pins in
// `../store-management/tests/unit/mobile-sms.test.ts`, so the live counter the
// user watches and the count the gateway bills by cannot drift apart.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/utils/sms_text.dart';
import 'package:store_management_app/features/notifications/notification_detail_screen.dart';
import 'package:store_management_app/features/parties/party_screens.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/features/sms/send_sms_sheet.dart';
import 'package:store_management_app/features/sms/sms_actions.dart';
import 'package:store_management_app/features/sms/sms_providers.dart';
import 'package:store_management_app/features/sms/sms_settings_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _defaultEn = 'Dear {name}, your due at {store} is {due}. Please clear it at your earliest convenience. Thank you.';
const _defaultBn = 'প্রিয় {name}, {store}-এ আপনার বাকি {due}। অনুগ্রহ করে দ্রুত পরিশোধ করুন। ধন্যবাদ।';

Map<String, Object> _settings({
  bool enabled = true,
  bool configured = true,
  String defaultLanguage = 'en',
  Map<String, Object> events = const {},
}) =>
    {
      'data': {
        'enabled': enabled,
        'configured': configured,
        'defaultLanguage': defaultLanguage,
        'events': {
          'dueReminder': true,
          'saleDue': true,
          'salePaid': true,
          'dueToday': true,
          'paymentReceived': true,
          ...events,
        },
        'templates': {
          'dueReminderEn': _defaultEn,
          'dueReminderBn': _defaultBn,
          'saleDueEn': '{store}: bill {total}, paid {received}, due {due}. Thank you.',
          'saleDueBn': '{store}: bn sale {due}',
          'saleDueDatedEn': '{store}: bill {total}, paid {received}, due {due}. Please pay by {payDate}. Thank you.',
          'saleDueDatedBn': '{store}: bn dated {due} {payDate}',
          'salePaidEn': '{store}: bill {total} paid in full. Thank you.',
          'salePaidBn': '{store}: bn paid {total}',
          'dueTodayEn': '{store}: {due} is due today, as agreed. Please pay today. Thank you.',
          'dueTodayBn': '{store}: bn due today {due}',
          'paymentReceivedEn': '{store}: {received} received, thank you. Due now {due}.',
          'paymentReceivedBn': '{store}: bn payment {received}',
        },
        'kinds': const ['due_reminder', 'sale_due', 'sale_due_dated', 'sale_paid', 'payment_due_today', 'payment_received'],
        'placeholders': const {
          'due_reminder': ['store', 'name', 'due', 'date', 'storePhone'],
          'sale_due': ['store', 'name', 'total', 'received', 'due', 'invoice', 'date', 'storePhone'],
          'sale_due_dated': ['store', 'name', 'total', 'received', 'due', 'invoice', 'date', 'payDate', 'storePhone'],
          'sale_paid': ['store', 'name', 'total', 'invoice', 'date', 'storePhone'],
          'payment_due_today': ['store', 'name', 'due', 'invoice', 'date', 'payDate', 'storePhone'],
          'payment_received': ['store', 'name', 'received', 'due', 'reference', 'date', 'storePhone'],
        },
        'templateMaxLength': 480,
      },
    };

Map<String, Object> _preview({
  bool canSend = true,
  String? reason,
  String kind = 'due_reminder',
  String language = 'en',
  String body = 'Dear Dhaka Gadget House, your due at Shakib Electronics is Tk 32,000. Thank you.',
  String? to = '8801911889900',
}) =>
    {
      'data': {
        'kind': kind,
        'party': {'id': 'p3', 'name': 'Dhaka Gadget House', 'type': 'customer', 'due': 32000},
        'to': to,
        'toDisplay': to == null ? null : '01911-889900',
        'language': language,
        'body': body,
        'encoding': 'gsm7',
        'characters': body.length,
        'segments': 1,
        'charactersPerSegment': 160,
        'canSend': canSend,
        'reason': reason,
      },
    };

Map<String, Object> _messages(List<Map<String, Object?>> rows) => {'data': rows};

Map<String, Object?> _messageRow({String status = 'sent', String? errorMessage, String kind = 'due_reminder'}) => {
      'id': 'sm1',
      'kind': kind,
      'partyId': 'p3',
      'language': 'bn',
      'to': '8801911889900',
      'toDisplay': '01911-889900',
      'body': 'প্রিয় Dhaka Gadget House, বাকি ৳৩২,০০০।',
      'encoding': 'unicode',
      'segments': 2,
      'dueAmount': 32000,
      'status': status,
      'errorMessage': errorMessage,
      'sentBy': {'id': 'u1', 'name': 'Rahim Uddin'},
      'createdAt': DateTime.now().subtract(const Duration(hours: 3)).toIso8601String(),
    };

/// Lets the fake server answer and the entrance animations run.
///
/// Not `pumpAndSettle`: a loading skeleton shimmers forever, so a settle that
/// starts while a request is in flight never finishes.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _pump(WidgetTester tester, Widget screen, List<Object> overrides) async {
  // Tall enough that every card is built: these tests are about what the
  // screens show, not about scrolling a lazy list.
  tester.view.physicalSize = const Size(412, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return Material(child: child!);
        },
        home: screen,
      ),
    ),
  );
  await _settle(tester);
}

void main() {
  group('what a message costs', () {
    test('a plain English message is GSM-7, 160 per part', () {
      final one = measureSms('a' * 160);
      expect(one.encoding, SmsEncoding.gsm7);
      expect(one.segments, 1);
      expect(one.remaining, 0);
      // One character over and the whole message is split, at 153 a part.
      expect(measureSms('a' * 161).segments, 2);
      expect(measureSms('a' * 161).charactersPerSegment, 153);
      expect(measureSms('a' * 306).segments, 2);
      expect(measureSms('a' * 307).segments, 3);
    });

    test('a GSM extension character costs two septets', () {
      expect(measureSms('€' * 80).segments, 1);
      expect(measureSms('€' * 81).segments, 2);
    });

    test('Bangla is unicode, 70 per part', () {
      final bangla = measureSms('ক' * 70);
      expect(bangla.encoding, SmsEncoding.unicode);
      expect(bangla.segments, 1);
      expect(measureSms('ক' * 71).segments, 2);
      expect(measureSms('ক' * 71).charactersPerSegment, 67);
    });

    test('names the character that forced unicode', () {
      final measured = measureSms('Due: 500 ৳');
      expect(measured.isUnicode, isTrue);
      expect(measured.unicodeTrigger, '৳');
      expect(measureSms('Due: 500 Tk').isUnicode, isFalse);
    });

    test('an empty message is no message', () {
      expect(measureSms('').segments, 0);
    });

    test('never splits a surrogate pair across a part', () {
      // 35 emoji is 70 UTF-16 units: one full part.
      expect(measureSms('😀' * 35).segments, 1);
      expect(measureSms('😀' * 35).characters, 35);
      expect(measureSms('😀' * 36).segments, 2);
    });

    test('the shipped defaults sit on the right side of the alphabet line', () {
      expect(measureSms(_defaultEn).encoding, SmsEncoding.gsm7);
      expect(measureSms(_defaultBn).encoding, SmsEncoding.unicode);
    });
  });

  group('who can be texted', () {
    test('every shape a shop types reaches the same subscriber', () {
      for (final raw in [
        '01712345678',
        '+8801712345678',
        '8801712345678',
        '1712345678',
        '01712-345678',
        ' 017 1234 5678 ',
        '008801712345678',
        '০১৭১২৩৪৫৬৭৮',
      ]) {
        expect(smsRecipient(raw).msisdn, '8801712345678', reason: raw);
      }
      expect(smsRecipient('01712345678').display, '01712-345678');
    });

    test('refuses what the gateway would bill and drop', () {
      expect(smsRecipient(null).problem, PhoneProblem.missing);
      expect(smsRecipient('').problem, PhoneProblem.missing);
      expect(smsRecipient('no digits').problem, PhoneProblem.missing);
      expect(smsRecipient('0171234567').problem, PhoneProblem.invalid);
      expect(smsRecipient('01212345678').problem, PhoneProblem.invalid);
      expect(smsRecipient('+919876543210').problem, PhoneProblem.invalid);
    });
  });

  group('the template preview', () {
    test('writes money as the server writes it into a message', () {
      expect(smsMoney(125000, 'en'), 'Tk 1,25,000');
      expect(smsMoney(125000, 'bn'), '৳১,২৫,০০০');
      // Tk, not ৳, keeps an English message at 160 characters a part.
      expect(measureSms(smsMoney(500, 'en')).encoding, SmsEncoding.gsm7);
    });

    test('writes the date in the store timezone and language', () {
      // 23:30 UTC is already the next day in Dhaka (UTC+6).
      final when = DateTime.utc(2026, 11, 5, 23, 30);
      expect(smsDate(when, 'en'), '06 Nov 2026');
      expect(smsDate(when, 'bn'), '০৬ নভেম্বর ২০২৬');
    });

    test('fills the placeholders with the sample the server previews with', () {
      final body = smsSampleBody(
        '{name} owes {store} {due}. Call {storePhone}.',
        'en',
        storeName: 'Shakib Electronics',
        storePhone: '01712345678',
      );
      expect(body, 'Karim Mia owes Shakib Electronics Tk 2,500. Call 01712345678.');
    });

    test('leaves a placeholder the server cannot fill visible, not blank', () {
      final body = smsSampleBody('Pay {nothing} now', 'en', storeName: 'S', storePhone: '');
      expect(body, 'Pay {nothing} now');
    });

    test('a bill on installments reads whole in the example', () {
      final body = smsSampleBody('বাকি {due}: {count} কিস্তি, {every} {each}। পরের কিস্তি {payDate}।', 'bn', storeName: 'S', storePhone: '', now: DateTime.utc(2026, 12, 1));
      expect(body, 'বাকি ৳২,৫০০: ৫ কিস্তি, প্রতি মাসে ৳৫০০। পরের কিস্তি ০৪ ডিসেম্বর ২০২৬।');
    });

    test('inserts a placeholder at the cursor', () {
      final controller = TextEditingController(text: 'Dear , pay up');
      controller.selection = const TextSelection.collapsed(offset: 5);
      insertSmsPlaceholder(controller, 'name');
      expect(controller.text, 'Dear {name}, pay up');
      expect(controller.selection.baseOffset, 11);
    });
  });

  group('send sheet', () {
    testWidgets('shows the server-rendered message, the recipient and the cost', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/parties/p3/preview': (_) => _preview(),
      });
      await _pump(tester, SendSmsSheetBody(target: SmsTarget.dueReminder(partyId: 'p3', partyName: 'Dhaka Gadget House')), base);

      expect(find.textContaining('your due at Shakib Electronics'), findsOneWidget);
      expect(find.text('To 01911-889900'), findsOneWidget);
      expect(find.text('1 SMS'), findsOneWidget);
      expect(find.text('Send SMS'), findsOneWidget);
    });

    testWidgets('comes in the shop\'s own message language, which is not asked here', (tester) async {
      final asked = <Object?>[];
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(defaultLanguage: 'bn'),
        '/sms/parties/p3/preview': (o) {
          asked.add(o.queryParameters['language']);
          return _preview(body: 'আপনার বাকি ৳৫০০', language: 'bn');
        },
      });
      await _pump(tester, SendSmsSheetBody(target: SmsTarget.dueReminder(partyId: 'p3', partyName: 'Dhaka Gadget House')), base);
      expect(asked.last, 'bn');
      expect(find.text('English'), findsNothing);
      expect(find.text('বাংলা'), findsNothing);
      // Bangla is always unicode: how long and how many, and no more.
      expect(find.text('1 SMS'), findsOneWidget);
      expect(find.text('Unicode'), findsNothing);
      expect(find.textContaining('unicode', findRichText: true), findsNothing);
    });

    testWidgets('recounts as the sender edits, and warns at the second part', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/parties/p3/preview': (_) => _preview(body: 'Short message'),
      });
      await _pump(tester, SendSmsSheetBody(target: SmsTarget.dueReminder(partyId: 'p3', partyName: 'Dhaka Gadget House')), base);
      expect(find.text('1 SMS'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'a' * 200);
      await _settle(tester);
      expect(find.text('2 SMS'), findsOneWidget);

      // One Bangla word and the same text needs three parts, not two.
      await tester.enterText(find.byType(TextFormField).first, '${'a' * 200}ধন্যবাদ');
      await _settle(tester);
      expect(find.text('Unicode'), findsOneWidget);
      expect(find.text('4 SMS'), findsOneWidget);
    });

    testWidgets('posts what is on screen and reports the send', (tester) async {
      final posted = <Map<String, dynamic>>[];
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/parties/p3/preview': (_) => _preview(),
        '/sms/parties/p3/messages': (_) => _messages([]),
        '/sms/parties/p3/due-reminder': (options) {
          posted.add(Map<String, dynamic>.from(options.data as Map));
          return {'data': _messageRow()};
        },
      });
      await _pump(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () => sendSms(
                    context,
                    ref,
                    SmsTarget.dueReminder(partyId: 'p3', partyName: 'Dhaka Gadget House'),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
        base,
      );
      await tester.tap(find.text('open'));
      await _settle(tester);

      await tester.enterText(find.byType(TextFormField).first, 'Pay up please');
      await _settle(tester);
      await tester.tap(find.text('Send SMS'));
      await _settle(tester);

      expect(posted, hasLength(1));
      expect(posted.first['body'], 'Pay up please');
      expect(posted.first['language'], 'en');
      expect(find.text('Reminder sent'), findsOneWidget);
    });

    testWidgets('a dry-run send says nothing was really sent', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/parties/p3/preview': (_) => _preview(),
        '/sms/parties/p3/messages': (_) => _messages([]),
        '/sms/parties/p3/due-reminder': (_) => {'data': _messageRow(status: 'simulated')},
      });
      await _pump(
        tester,
        Consumer(
          builder: (context, ref, _) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => sendSms(
                  context,
                  ref,
                  SmsTarget.dueReminder(partyId: 'p3', partyName: 'Dhaka Gadget House'),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        base,
      );
      await tester.tap(find.text('open'));
      await _settle(tester);
      await tester.tap(find.text('Send SMS'));
      await _settle(tester);

      expect(find.text('Test mode: nothing was actually sent'), findsOneWidget);
    });

    testWidgets('a gateway refusal reaches the user in its own words', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/parties/p3/preview': (_) => _preview(),
        '/sms/parties/p3/messages': (_) => _messages([]),
        '/sms/parties/p3/due-reminder': (_) => (
              502,
              {
                'error': {
                  'code': 'SMS_BALANCE',
                  'message': 'Your SMS balance is not enough. Recharge bulksmsbd and try again.',
                },
              },
            ),
      });
      await _pump(
        tester,
        Consumer(
          builder: (context, ref, _) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => sendSms(
                  context,
                  ref,
                  SmsTarget.dueReminder(partyId: 'p3', partyName: 'Dhaka Gadget House'),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        base,
      );
      await tester.tap(find.text('open'));
      await _settle(tester);
      await tester.tap(find.text('Send SMS'));
      await _settle(tester);

      expect(find.textContaining('Recharge bulksmsbd'), findsOneWidget);
      expect(find.text('Reminder sent'), findsNothing);
    });

    testWidgets('a customer with no number gets the reason, not a dead button', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/parties/p3/preview': (_) => _preview(canSend: false, reason: 'phone_missing', to: null),
      });
      await _pump(tester, SendSmsSheetBody(target: SmsTarget.dueReminder(partyId: 'p3', partyName: 'Dhaka Gadget House')), base);

      expect(find.text('This customer has no phone number saved.'), findsOneWidget);
      expect(find.text('Add a phone number'), findsOneWidget);
      expect(find.text('Send SMS'), findsNothing);
    });
  });

  group('party detail', () {
    testWidgets('offers the reminder on a customer who owes, with what was sent before', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/parties/p3/messages': (_) => _messages([_messageRow()]),
      });
      await _pump(tester, const PartyDetailScreen(id: 'p3'), base);

      expect(find.text('Due reminder'), findsOneWidget);
      expect(find.text('Send SMS'), findsOneWidget);
      expect(find.textContaining('Last sent'), findsOneWidget);
      expect(find.text('1 reminder sent'), findsOneWidget);
    });

    testWidgets('says a failed attempt failed, and why', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/parties/p3/messages': (_) =>
            _messages([_messageRow(status: 'failed', errorMessage: 'Your SMS balance is not enough.')]),
      });
      await _pump(tester, const PartyDetailScreen(id: 'p3'), base);

      expect(find.textContaining('failed'), findsWidgets);
      expect(find.text('Your SMS balance is not enough.'), findsOneWidget);
    });

    testWidgets('no card while the server has no gateway credentials', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(configured: false),
        '/sms/parties/p3/messages': (_) => _messages([]),
      });
      await _pump(tester, const PartyDetailScreen(id: 'p3'), base);

      expect(find.text('Due reminder'), findsNothing);
      expect(find.text('Send SMS'), findsNothing);
    });

    testWidgets('no card for a member who may not edit the customer', (tester) async {
      final base = await baseOverrides(
        {...routes(), '/sms/settings': (_) => _settings(), '/sms/parties/p3/messages': (_) => _messages([])},
        store: demoStore(role: 'viewer'),
      );
      await _pump(tester, const PartyDetailScreen(id: 'p3'), base);

      expect(find.text('Due reminder'), findsNothing);
    });
  });

  group('template settings', () {
    testWidgets('shows both templates with a filled-in example', (tester) async {
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings()});
      await _pump(tester, const SmsSettingsScreen(), base);

      // One switch per message, wording collapsed behind a disclosure.
      expect(find.text('Due reminder'), findsOneWidget);
      expect(find.text('Sale with a due'), findsOneWidget);
      expect(find.text('Paid-in-full receipt'), findsOneWidget);
      expect(find.text('Payment received'), findsOneWidget);
      expect(find.text('English message'), findsNothing);

      await tester.tap(find.byTooltip('Edit the wording').first);
      await _settle(tester);
      expect(find.text('English message'), findsOneWidget);
      expect(find.text('বাংলা message'), findsOneWidget);
      // The example resolves the placeholders, so the owner reads the real
      // message and the real length rather than `{name}` and `{due}`.
      expect(find.textContaining('Dear Karim Mia'), findsOneWidget);
      expect(find.textContaining('Tk 2,500'), findsWidgets);
    });

    testWidgets('a placeholder chip inserts into the template', (tester) async {
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings()});
      await _pump(tester, const SmsSettingsScreen(), base);

      await tester.tap(find.byTooltip('Edit the wording').first);
      await _settle(tester);
      final english = find.byType(TextFormField).first;
      await tester.enterText(english, 'Hello ');
      await _settle(tester);
      await tester.tap(find.text('{name}').first);
      await _settle(tester);

      expect(find.text('Hello {name}'), findsOneWidget);
      expect(find.text('Save settings'), findsOneWidget);
    });

    testWidgets('saves the whole record', (tester) async {
      final saved = <Map<String, dynamic>>[];
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (options) {
          if (options.method == 'PUT') {
            saved.add(Map<String, dynamic>.from(options.data as Map));
            return _settings();
          }
          return _settings();
        },
      });
      await _pump(tester, const SmsSettingsScreen(), base);
      await tester.tap(find.byTooltip('Edit the wording').first);
      await _settle(tester);

      await tester.enterText(find.byType(TextFormField).first, 'Pay {due} please');
      await _settle(tester);
      await tester.tap(find.text('Save settings'));
      await _settle(tester);

      expect(saved, hasLength(1));
      final templates = saved.first['templates'] as Map;
      expect(templates['dueReminderEn'], 'Pay {due} please');
      expect(templates['dueReminderBn'], _defaultBn);
      // The whole record goes back, switches included.
      expect(saved.first.containsKey('enabled'), isTrue);
      expect((saved.first['events'] as Map)['saleDue'], isTrue);
    });

    testWidgets('an unknown placeholder comes back on the field that has it', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (options) => options.method == 'PUT'
            ? (
                422,
                {
                  'error': {
                    'code': 'VALIDATION_FAILED',
                    'message': 'Some fields are invalid',
                    'details': {
                      'fieldErrors': {
                        'templates.dueReminderEn': [
                          'Unknown placeholder {total}. This message can use {store}, {name}, {due}, {date}, {storePhone}.',
                        ],
                      },
                    },
                  },
                },
              )
            : _settings(),
      });
      await _pump(tester, const SmsSettingsScreen(), base);
      await tester.tap(find.byTooltip('Edit the wording').first);
      await _settle(tester);

      await tester.enterText(find.byType(TextFormField).first, 'Pay {total}');
      await _settle(tester);
      await tester.tap(find.text('Save settings'));
      await _settle(tester);

      expect(find.textContaining('Unknown placeholder {total}'), findsWidgets);
    });

    testWidgets('a member who may not edit sees the message but no save button', (tester) async {
      final base = await baseOverrides(
        {...routes(), '/sms/settings': (_) => _settings()},
        store: demoStore(role: 'seller'),
      );
      await _pump(tester, const SmsSettingsScreen(), base);

      expect(find.text('Due reminder'), findsOneWidget);
      expect(find.text('Save settings'), findsNothing);
    });

    testWidgets('says so when the server has no gateway key', (tester) async {
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings(configured: false)});
      await _pump(tester, const SmsSettingsScreen(), base);

      expect(find.text('Not set up yet'), findsOneWidget);
    });
  });

  group('the on/off hierarchy', () {
    testWidgets('the master switch disables every message under it', (tester) async {
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings(enabled: false)});
      await _pump(tester, const SmsSettingsScreen(), base);

      expect(find.text('Turn on Send customer SMS above to use these.'), findsOneWidget);
      // Each message's switch is present but cannot be touched, rather than
      // reading "on" while nothing happens.
      final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
      expect(switches, hasLength(6));
      expect(switches.first.onChanged, isNotNull, reason: 'the master switch itself stays live');
      expect(switches.skip(1).every((s) => s.onChanged == null), isTrue);
    });

    testWidgets('with the master on, each message can be switched on its own', (tester) async {
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings()});
      await _pump(tester, const SmsSettingsScreen(), base);

      final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
      expect(switches.every((s) => s.onChanged != null), isTrue);
    });

    testWidgets('a message switched off hides nothing else', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(events: const {'dueReminder': false}),
        '/sms/parties/p3/messages': (_) => _messages([]),
      });
      await _pump(tester, const PartyDetailScreen(id: 'p3'), base);
      // The reminder is off, so its card is gone.
      expect(find.text('Due reminder'), findsNothing);
    });
  });

  // NEXT_TASKS ৪৪, step 4. It goes by itself, so all the app has is the switch
  // and the wording.
  group('a warranty item that is ready', () {
    Map<String, Object> settings({bool on = false}) {
      final data = _settings(events: {'warrantyReady': on})['data']! as Map;
      return {
        'data': {
          ...data,
          'templates': {
            ...data['templates'] as Map,
            'warrantyReadyEn': '{store}: your {item} is ready ({claim}).',
            'warrantyReadyBn': '{store}: আপনার {item} তৈরি আছে।',
          },
          // In `placeholders` only, for the apps that do not know it.
          'placeholders': {
            ...data['placeholders'] as Map,
            'warranty_ready': ['store', 'name', 'item', 'claim', 'date', 'storePhone'],
          },
        },
      };
    }

    testWidgets('is off until switched on, and is saved with the rest', (tester) async {
      final saved = <Map<String, dynamic>>[];
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (options) {
          if (options.method == 'PUT') saved.add(Map<String, dynamic>.from(options.data as Map));
          return settings(on: options.method == 'PUT');
        },
      });
      await _pump(tester, const SmsSettingsScreen(), base);
      expect(find.text('Warranty item is ready'), findsOneWidget);
      final toggle = find.byType(Switch).last;
      expect(tester.widget<Switch>(toggle).value, isFalse);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await _settle(tester);
      await tester.tap(find.byTooltip('Edit the wording').last);
      await _settle(tester);
      expect(find.textContaining('your Tenda N301 is ready (WC-1005).'), findsOneWidget);
      expect(find.text('{claim}'), findsWidgets);
      await tester.tap(find.text('Save settings'));
      await _settle(tester);
      expect((saved.single['events'] as Map)['warrantyReady'], isTrue);
    });

    testWidgets('is not there for a shop without warranty, or a server without the message', (tester) async {
      final without = await baseOverrides({...routes(), '/sms/settings': (_) => settings()}, store: demoStore(warranty: false));
      await _pump(tester, const SmsSettingsScreen(), without);
      expect(find.text('Due reminder'), findsOneWidget);
      expect(find.text('Warranty item is ready'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      final old = await baseOverrides({...routes(), '/sms/settings': (_) => _settings()});
      await _pump(tester, const SmsSettingsScreen(), old);
      expect(find.text('Due reminder'), findsOneWidget);
      expect(find.text('Warranty item is ready'), findsNothing);
    });
  });

  group('telling a customer about a bill', () {
    testWidgets('states the total, what was paid and what is left', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/sales/sa3/preview': (_) => _preview(
              kind: 'sale_due',
              body: 'Shakib Electronics: bill Tk 3,000, paid Tk 500, due Tk 2,500. Thank you.',
            ),
      });
      await _pump(
        tester,
        SendSmsSheetBody(
          target: SmsTarget.sale(saleId: 'sa3', partyId: 'p3', partyName: 'Dhaka Gadget House', paidInFull: false),
        ),
        base,
      );

      expect(find.textContaining('bill Tk 3,000, paid Tk 500, due Tk 2,500'), findsOneWidget);
      expect(find.text('Send SMS'), findsOneWidget);
    });

    testWidgets('posts to the sale, not to the party', (tester) async {
      final posted = <String>[];
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/sales/sa3/preview': (_) => _preview(kind: 'sale_due'),
        '/sms/sales/sa3/notify': (options) {
          posted.add(options.uri.path);
          return {'data': _messageRow(kind: 'sale_due')};
        },
      });
      await _pump(
        tester,
        SendSmsSheetBody(
          target: SmsTarget.sale(saleId: 'sa3', partyId: 'p3', partyName: 'Dhaka Gadget House', paidInFull: false),
        ),
        base,
      );
      await tester.tap(find.text('Send SMS'));
      await _settle(tester);

      expect(posted.single, endsWith('/sms/sales/sa3/notify'));
    });

    testWidgets('a paid-in-full receipt says so instead of naming a due', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/sales/sa3/preview': (_) => _preview(
              kind: 'sale_paid',
              body: 'Shakib Electronics: bill Tk 3,000 paid in full. Thank you.',
            ),
      });
      await _pump(
        tester,
        SendSmsSheetBody(
          target: SmsTarget.sale(saleId: 'sa3', partyId: 'p3', partyName: 'Dhaka Gadget House', paidInFull: true),
        ),
        base,
      );

      expect(find.text('Paid in full'), findsOneWidget);
      expect(find.textContaining('paid in full. Thank you.'), findsOneWidget);
    });

    testWidgets('a message turned off explains itself and offers settings', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/sales/sa3/preview': (_) => _preview(kind: 'sale_paid', canSend: false, reason: 'event_off'),
      });
      await _pump(
        tester,
        SendSmsSheetBody(
          target: SmsTarget.sale(saleId: 'sa3', partyId: 'p3', partyName: 'Dhaka Gadget House', paidInFull: true),
        ),
        base,
      );

      expect(find.text('This message is turned off in SMS settings.'), findsOneWidget);
      expect(find.text('Open SMS settings'), findsOneWidget);
      expect(find.text('Send SMS'), findsNothing);
    });
  });

  group('telling a customer about a payment', () {
    testWidgets('states what was taken and what is left', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/payments/pay1/preview': (_) => _preview(
              kind: 'payment_received',
              body: 'Shakib Electronics: Tk 1,000 received, thank you. Due now Tk 1,500.',
            ),
      });
      await _pump(
        tester,
        SendSmsSheetBody(
          target: SmsTarget.payment(paymentId: 'pay1', partyId: 'p3', partyName: 'Dhaka Gadget House'),
        ),
        base,
      );

      expect(find.textContaining('Tk 1,000 received'), findsOneWidget);
      expect(find.textContaining('Due now Tk 1,500'), findsOneWidget);
    });

    testWidgets('posts to the payment', (tester) async {
      final posted = <String>[];
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/payments/pay1/preview': (_) => _preview(kind: 'payment_received'),
        '/sms/payments/pay1/notify': (options) {
          posted.add(options.uri.path);
          return {'data': _messageRow(kind: 'payment_received')};
        },
      });
      await _pump(
        tester,
        SendSmsSheetBody(
          target: SmsTarget.payment(paymentId: 'pay1', partyId: 'p3', partyName: 'Dhaka Gadget House'),
        ),
        base,
      );
      await tester.tap(find.text('Send SMS'));
      await _settle(tester);

      expect(posted.single, endsWith('/sms/payments/pay1/notify'));
    });
  });

  // The gate the POS and the payment form ask before offering the message.
  // It has to answer from the server's settings even where nothing has
  // watched them, and it must never throw into the path of a saved sale.
  group('whether to offer the message at all', () {
    Future<bool> ask(
      WidgetTester tester,
      List<Object> overrides, {
      required String kind,
      required String? phone,
    }) async {
      late bool answer;
      await _pump(
        tester,
        Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () async => answer = await smsAvailable(ref, kind: kind, phone: phone),
            child: const Text('ask'),
          ),
        ),
        overrides,
      );
      await tester.tap(find.text('ask'));
      await _settle(tester);
      return answer;
    }

    testWidgets('yes for a customer with a number and the message switched on', (tester) async {
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings()});
      expect(await ask(tester, base, kind: 'sale_due', phone: '01712345678'), isTrue);
    });

    testWidgets('no when that one message is switched off', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(events: const {'saleDue': false}),
      });
      expect(await ask(tester, base, kind: 'sale_due', phone: '01712345678'), isFalse);
      // The other messages are unaffected.
      expect(await ask(tester, base, kind: 'payment_received', phone: '01712345678'), isTrue);
    });

    testWidgets('no when the master switch is off', (tester) async {
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings(enabled: false)});
      expect(await ask(tester, base, kind: 'sale_due', phone: '01712345678'), isFalse);
    });

    testWidgets('no when the server has no gateway key', (tester) async {
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings(configured: false)});
      expect(await ask(tester, base, kind: 'sale_due', phone: '01712345678'), isFalse);
    });

    testWidgets('no for a walk-in, or a number the gateway would drop', (tester) async {
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings()});
      expect(await ask(tester, base, kind: 'sale_due', phone: null), isFalse);
      expect(await ask(tester, base, kind: 'sale_due', phone: '12345'), isFalse);
    });

    testWidgets('no, quietly, when the settings cannot be fetched', (tester) async {
      // A sale is already saved by this point: a settings request that fails
      // must not throw into the success path.
      final base = await baseOverrides({...routes()}..remove('/sms/settings'));
      expect(await ask(tester, base, kind: 'sale_due', phone: '01712345678'), isFalse);
    });

    testWidgets('offering it opens the sheet and sends', (tester) async {
      final posted = <String>[];
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(),
        '/sms/sales/sa3/preview': (_) => _preview(kind: 'sale_due'),
        '/sms/sales/sa3/notify': (options) {
          posted.add(options.uri.path);
          return {'data': _messageRow(kind: 'sale_due')};
        },
      });
      await _pump(
        tester,
        Consumer(
          builder: (context, ref, _) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => offerTransactionSms(
                  context,
                  ref,
                  target: SmsTarget.sale(
                    saleId: 'sa3',
                    partyId: 'p3',
                    partyName: 'Dhaka Gadget House',
                    paidInFull: false,
                  ),
                  phone: '01712345678',
                ),
                child: const Text('offer'),
              ),
            ),
          ),
        ),
        base,
      );
      await tester.tap(find.text('offer'));
      await _settle(tester);
      expect(find.text('Send SMS'), findsOneWidget);

      await tester.tap(find.text('Send SMS'));
      await _settle(tester);
      expect(posted.single, endsWith('/sms/sales/sa3/notify'));
      expect(find.text('Reminder sent'), findsOneWidget);
    });

    testWidgets('a message that is off opens nothing at all', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/sms/settings': (_) => _settings(events: const {'saleDue': false}),
      });
      await _pump(
        tester,
        Consumer(
          builder: (context, ref, _) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => offerTransactionSms(
                  context,
                  ref,
                  target: SmsTarget.sale(
                    saleId: 'sa3',
                    partyId: 'p3',
                    partyName: 'Dhaka Gadget House',
                    paidInFull: false,
                  ),
                  phone: '01712345678',
                ),
                child: const Text('offer'),
              ),
            ),
          ),
        ),
        base,
      );
      await tester.tap(find.text('offer'));
      await _settle(tester);
      expect(find.text('Send SMS'), findsNothing);
      expect(find.text('offer'), findsOneWidget);
    });
  });

  // The checkout sheet: the one place a cashier decides whether the customer
  // hears about an unpaid bill, and by when they promised to settle it.
  group('at the counter', () {
    Future<CheckoutResult?> complete(
      WidgetTester tester, {
      required Money total,
      required Money received,
      bool smsOffered = true,
      Future<void> Function(WidgetTester tester)? before,
    }) async {
      CheckoutResult? result;
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings()});
      await _pump(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  result = await showModalBottomSheet<CheckoutResult>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => CheckoutSheet(
                      total: total,
                      initialReceived: received,
                      initialMethod: 'cash',
                      initialNotes: '',
                      hasParty: true,
                      smsOffered: smsOffered,
                    ),
                  );
                },
                child: const Text('checkout'),
              ),
            ),
          ),
        ),
        base,
      );
      await tester.tap(find.text('checkout'));
      await _settle(tester);
      if (before != null) await before(tester);
      await tester.tap(find.text('Complete sale'));
      await _settle(tester);
      return result;
    }

    testWidgets('a fully paid sale offers neither a promise nor a message', (tester) async {
      await complete(tester, total: 3000, received: 3000);
      // Nothing to promise and nothing to chase.
      expect(find.text('Payment date'), findsNothing);
      expect(find.text('Text the customer'), findsNothing);
    });

    testWidgets('an unpaid sale offers both, and both start off', (tester) async {
      final result = await complete(
        tester,
        total: 3000,
        received: 500,
        before: (tester) async {
          expect(find.text('Payment date'), findsOneWidget);
          expect(find.text('Text the customer'), findsOneWidget);
          // Off until the cashier asks: an SMS costs money, and a date
          // nobody asked for would be a promise the shop never took.
          for (final s in tester.widgetList<Switch>(find.byType(Switch))) {
            expect(s.value, isFalse);
          }
          expect(find.text('Take a date if the customer will pay later'), findsOneWidget);
        },
      );
      expect(result, isNotNull);
      expect(result!.dueDate, isNull);
      expect(result.sendSms, isFalse);
    });

    testWidgets('switching the date on offers the next midday in the shop', (tester) async {
      final result = await complete(
        tester,
        total: 3000,
        received: 500,
        before: (tester) async {
          await tester.tap(find.byType(Switch).first);
          await _settle(tester);
        },
      );
      final promised = result!.dueDate!;
      final wall = storeWallClock(promised);
      expect(wall.hour, 12, reason: 'midday in the shop');
      expect(wall.minute, 0);
      expect(promised.isAfter(DateTime.now()), isTrue, reason: 'never a moment already gone');
      // Changing nothing else leaves the message switch alone.
      expect(result.sendSms, isFalse);
    });

    testWidgets('switching the message on carries that choice out of the sheet', (tester) async {
      final result = await complete(
        tester,
        total: 3000,
        received: 500,
        before: (tester) async {
          await tester.tap(find.text('Text the customer'));
          await _settle(tester);
        },
      );
      expect(result!.sendSms, isTrue);
      expect(result.dueDate, isNull, reason: 'the two switches are independent');
    });

    testWidgets('a bill that already carries a promise opens with it', (tester) async {
      final promised = DateTime.utc(2026, 11, 12, 6);
      CheckoutResult? result;
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings()});
      await _pump(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  result = await showModalBottomSheet<CheckoutResult>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => CheckoutSheet(
                      total: 3000,
                      initialReceived: 500,
                      initialMethod: 'cash',
                      initialNotes: '',
                      hasParty: true,
                      smsOffered: true,
                      initialDueDate: promised,
                    ),
                  );
                },
                child: const Text('checkout'),
              ),
            ),
          ),
        ),
        base,
      );
      await tester.tap(find.text('checkout'));
      await _settle(tester);
      // Switched on, showing what was promised rather than the hint.
      expect(find.text('Take a date if the customer will pay later'), findsNothing);
      await tester.tap(find.text('Complete sale'));
      await _settle(tester);
      expect(result!.dueDate, promised);
    });

    testWidgets('no switch at all where the store would not text this customer', (tester) async {
      await complete(
        tester,
        total: 3000,
        received: 500,
        smsOffered: false,
        before: (tester) async {
          expect(find.text('Payment date'), findsOneWidget);
          expect(find.text('Text the customer'), findsNothing);
        },
      );
    });
  });

  group('the dated sale wording', () {
    testWidgets('the sale card holds both wordings under one switch', (tester) async {
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings()});
      await _pump(tester, const SmsSettingsScreen(), base);

      // Five wordings, four switches: a sale left unpaid is one moment in the
      // shop's day whether or not a date was taken.
      expect(find.byType(Switch), findsNWidgets(6), reason: 'the master plus one per moment');

      await tester.tap(find.byTooltip('Edit the wording').at(1));
      await _settle(tester);
      expect(find.textContaining('With a payment date'), findsNWidgets(2));
      expect(find.textContaining('Sale with a due \u00b7'), findsNWidgets(2));
    });

    testWidgets('only the dated wording offers the date to insert', (tester) async {
      final base = await baseOverrides({...routes(), '/sms/settings': (_) => _settings()});
      await _pump(tester, const SmsSettingsScreen(), base);

      await tester.tap(find.byTooltip('Edit the wording').first);
      await _settle(tester);
      // A due reminder is about a running balance; there is no promised date.
      expect(find.text('{payDate}'), findsNothing);

      // One card is open at a time, and the open one reads "Hide", so the
      // next "Edit" is the sale card's.
      await tester.tap(find.byTooltip('Edit the wording').first);
      await _settle(tester);
      expect(find.text('{payDate}'), findsNWidgets(2));
    });
  });

  // A promised payment is exactly the notice someone needs the detail of, so
  // tapping it lands on a page that says who, how much, and by when — not in
  // the middle of an invoice.
  group('notification details', () {
    const linkedSaleId = '64b0000000000000000000a3';

    Map<String, Object> notificationRow({String link = '/sales/$linkedSaleId', String type = 'info'}) => {
      'data': {
        'metadata': {'total': 1, 'limit': 50, 'offset': 0, 'hasMore': false},
        'data': [
            {
              'id': 'n1',
              'title': 'পেমেন্টের তারিখ দেওয়া হয়েছে',
              'message': 'Minhaj Vai ০৬ নভেম্বর ২০২৬-এর মধ্যে ৳১০ দেবেন বলেছেন।',
              'type': type,
              'isRead': false,
              'link': link,
              'createdAt': DateTime.now().subtract(const Duration(minutes: 4)).toIso8601String(),
          },
        ],
      },
    };

    testWidgets('shows the notice, and the bill it is about', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/notifications': (_) => notificationRow(),
        '/sales/$linkedSaleId': (_) => saleDetail(),
      });
      await _pump(tester, const NotificationDetailScreen(id: 'n1'), base);

      expect(find.text('পেমেন্টের তারিখ দেওয়া হয়েছে'), findsOneWidget);
      expect(find.textContaining('দেবেন বলেছেন'), findsOneWidget);
      // The sale behind it: customer, what is owed, what they promised.
      expect(find.text('Nusrat Jahan'), findsOneWidget);
      expect(find.text('Customer promised to pay'), findsOneWidget);
      expect(find.text('Due'), findsOneWidget);
    });

    testWidgets('offers the three things to do next', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/notifications': (_) => notificationRow(),
        '/sales/$linkedSaleId': (_) => saleDetail(),
      });
      await _pump(tester, const NotificationDetailScreen(id: 'n1'), base);

      expect(find.text('Call'), findsOneWidget);
      expect(find.text('Customer'), findsWidgets);
      expect(find.text('Collect payment'), findsOneWidget);
      expect(find.text('View sale'), findsOneWidget);
    });

    testWidgets('a notice about something else still opens it', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/notifications': (_) => notificationRow(link: '/items/products/edit/64b0000000000000000000i3'.replaceAll('i3', 'a3'), type: 'warning'),
      });
      await _pump(tester, const NotificationDetailScreen(id: 'n1'), base);

      // No sale card, but the notice and its destination are both there.
      expect(find.text('Customer promised to pay'), findsNothing);
      expect(find.text('Open'), findsOneWidget);
    });

    testWidgets('says so when the notification is no longer there', (tester) async {
      final base = await baseOverrides({
        ...routes(),
        '/notifications': (_) => {
          'data': {'data': <Object>[], 'metadata': {'total': 0, 'limit': 50, 'offset': 0, 'hasMore': false}},
        },
      });
      await _pump(tester, const NotificationDetailScreen(id: 'gone'), base);

      expect(find.text('This notification is no longer here'), findsOneWidget);
    });
  });
}
