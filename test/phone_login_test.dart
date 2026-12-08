// Login by mobile number (plan step 3, API_CONTRACT 2): the number up front
// with email behind a small link, the name asked once, a number asked once of
// an account without one, and staff invited by number.
import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/router.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_exception.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/features/auth/phone_prompts.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

class _SignedOut extends SessionController {
  @override
  SessionState build() => const SessionState(status: SessionStatus.signedOut);
}

/// Signed in with an account that has no login number yet.
class _NoNumber extends SessionController {
  @override
  SessionState build() => const SessionState(
        status: SessionStatus.ready,
        user: AppUser(id: 'u1', name: 'Rahim Uddin', email: 'rahim@example.com', knowsPhone: true),
        stores: demoStores,
        activeStoreId: 's1',
        phonePrompted: false,
      );
}

/// Signed in with an account made from a number: no email at all.
class _NumberOnly extends SessionController {
  @override
  SessionState build() => const SessionState(
        status: SessionStatus.ready,
        user: AppUser(id: 'u9', name: 'Karim', email: '', phoneNumber: '8801712345678', knowsPhone: true),
        stores: demoStores,
        activeStoreId: 's1',
      );
}

Json _authResult({required bool needsName}) => {
      'accessToken': 'access-token-0000000000',
      'accessTokenExpiresAt': '2030-01-01T00:00:00Z',
      'refreshToken': 'smr_refresh-token-000000',
      'deviceId': 'd1',
      'user': {
        'id': 'u9',
        'name': needsName ? '01712345678' : 'Karim',
        'email': null,
        'image': null,
        'emailVerified': false,
        'phoneNumber': '8801712345678',
        'needsName': needsName,
        'platformAdmin': false,
      },
      'stores': <Json>[],
      'activeStoreId': null,
    };

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('where the app goes', () {
    String? go(String location, {SessionStatus session = SessionStatus.ready, bool needsName = false, bool askPhone = false}) =>
        appRedirect(location: location, session: session, locked: false, blocked: false, needsName: needsName, askPhone: askPhone);

    test('the name first, then the number, then the shop', () {
      expect(go('/home', needsName: true, askPhone: true), '/your-name');
      expect(go('/your-name', needsName: true), isNull);
      expect(go('/home', askPhone: true), '/add-phone');
      expect(go('/add-phone/code', askPhone: true), isNull);
      expect(go('/home', session: SessionStatus.needsStore, askPhone: true), '/add-phone');
      // Both done.
      expect(go('/your-name'), '/home');
      expect(go('/add-phone'), isNull, reason: 'the account page opens it too');
      expect(go('/add-phone', session: SessionStatus.needsStore), isNull);
      expect(go('/home', session: SessionStatus.needsStore), '/stores');
    });

    test('signed out, only the sign-in pages', () {
      expect(go('/your-name', session: SessionStatus.signedOut, needsName: true), '/welcome');
      expect(go('/otp', session: SessionStatus.signedOut), isNull);
    });
  });

  group('the account', () {
    test('a number account has no email, and shows its number instead', () {
      final user = AppUser.fromJson(_authResult(needsName: true).obj('user'));
      expect(user.email, isEmpty);
      expect(user.localPhone, '01712345678');
      expect(user.contact, '01712345678');
      expect(user.needsName, isTrue);
      expect(user.knowsPhone, isTrue);
      // Kept across a restart.
      expect(AppUser.fromJson(user.toJson()).knowsPhone, isTrue);
    });

    test('the admin console shows the number of an account without email', () {
      final user = AdminUser.fromJson({'id': 'u9', 'name': 'Karim', 'email': '', 'phoneNumber': '8801712345678'});
      expect(user.contact, '01712345678');
      expect(AdminUser.fromJson({'id': 'u1', 'name': 'Rahim', 'email': 'r@example.com'}).contact, 'r@example.com');
    });

    test('asked for a number once, and never by a server that cannot take one', () {
      const noNumber = AppUser(id: 'u1', name: 'Rahim', email: 'r@example.com', knowsPhone: true);
      expect(const SessionState(status: SessionStatus.ready, user: noNumber, phonePrompted: false).askPhone, isTrue);
      expect(const SessionState(status: SessionStatus.ready, user: noNumber).askPhone, isFalse, reason: 'already asked');
      // A user saved by an older app, or sent by an older server.
      final old = AppUser.fromJson({'id': 'u1', 'name': 'Rahim', 'email': 'r@example.com'});
      expect(SessionState(status: SessionStatus.ready, user: old, phonePrompted: false).askPhone, isFalse);
      const withNumber = AppUser(id: 'u1', name: 'Rahim', email: '', phoneNumber: '8801712345678', knowsPhone: true);
      expect(const SessionState(status: SessionStatus.ready, user: withNumber, phonePrompted: false).askPhone, isFalse);
    });

    test('sign-in problems in the shopkeeper\'s words', () {
      setCurrentL10n(lookupAppLocalizations(const Locale('bn')));
      ApiException err(String code, [Map<String, List<String>> fields = const {}]) => ApiException(code: code, message: 'server text', fieldErrors: fields);
      expect(authErrorText(err('INVALID_OTP')), 'কোড মেলেনি। আবার দেখে লিখুন।');
      expect(authErrorText(err('OTP_EXPIRED')), 'কোডের সময় শেষ। নতুন কোড নিন।');
      expect(authErrorText(err('SMS_FAILED')), 'কোড পাঠানো যায়নি। এক মিনিট পরে আবার চেষ্টা করুন।');
      expect(authErrorText(err('PHONE_IN_USE')), 'এই নম্বর দিয়ে অন্য একটা অ্যাকাউন্টে ঢোকা হয়।');
      expect(authErrorText(err('VALIDATION_FAILED', {'phone': ['x']})), startsWith('সঠিক মোবাইল নম্বর দিন'));
      expect(authErrorText(err('SOMETHING_ELSE')), 'server text');
      setCurrentL10n(lookupAppLocalizations(const Locale('en')));
    });
  });

  group('screens', () {
    testWidgets('a new number: code by SMS, the name, then the shop list', (tester) async {
      final sent = <Json>[];
      final router = await pumpRoutedApp(
        tester,
        session: _SignedOut.new,
        routes: {
          ...routes(),
          '/auth/phone/send': (RequestOptions o) {
            sent.add(Json.from(o.data as Map));
            return (204, <String, Object>{});
          },
          '/auth/phone/verify': (RequestOptions o) {
            sent.add(Json.from(o.data as Map));
            return {'data': _authResult(needsName: true)};
          },
          '/me': (RequestOptions o) {
            sent.add(Json.from(o.data as Map));
            return {'data': _authResult(needsName: false).obj('user')};
          },
          '/me/invitations': (_) => {'data': <Json>[]},
        },
      );
      expect(router.state.matchedLocation, '/welcome');
      // Email is there, but out of the way.
      expect(find.text('Sign in with email'), findsOneWidget);
      expect(find.text('Email'), findsNothing);

      // A Bangla keyboard, with a dash.
      await tester.enterText(find.byKey(const ValueKey('phone-field')).first, '০১৭১২-৩৪৫৬৭৮');
      await tester.tap(find.text('Send code by SMS'));
      await settleApp(tester);
      expect(sent.single, {'phone': '01712345678'});
      expect(find.text('Check your SMS'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('otp-field')), '123456');
      await settleApp(tester);
      expect(sent[1], containsPair('code', '123456'));
      expect(sent[1], containsPair('phone', '01712345678'));
      expect(router.state.matchedLocation, '/your-name');

      await tester.enterText(find.byKey(const ValueKey('name-field')).first, 'Karim');
      await tester.tap(find.text('Save'));
      await settleApp(tester);
      expect(sent[2], {'name': 'Karim'});
      expect(router.state.matchedLocation, '/stores');
    });

    testWidgets('email still signs in, behind the link', (tester) async {
      final sent = <String>[];
      await pumpRoutedApp(
        tester,
        session: _SignedOut.new,
        routes: {
          ...routes(),
          '/auth/otp/send': (RequestOptions o) {
            sent.add(o.uri.path);
            return (204, <String, Object>{});
          },
        },
      );
      await tester.tap(find.byKey(const ValueKey('sign-in-other-way')));
      await settleApp(tester);
      await tester.enterText(find.byType(TextFormField).first, 'rahim@example.com');
      await tester.tap(find.text('Email me a sign-in code'));
      await settleApp(tester);
      expect(sent, hasLength(1));
      expect(find.text('Check your email'), findsOneWidget);
    });

    testWidgets('an account without a number is asked once; "Later" goes on', (tester) async {
      final router = await pumpRoutedApp(tester, session: _NoNumber.new, routes: routes());
      expect(router.state.matchedLocation, '/add-phone');
      expect(find.text('Add your mobile number'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('phone-later')));
      await settleApp(tester);
      expect(router.state.matchedLocation, '/home');
      expect(await const FlutterSecureStorage().read(key: 'phone_prompted_users'), 'u1');
    });

    testWidgets('the number another account uses is refused in words', (tester) async {
      await pumpRoutedApp(
        tester,
        session: _NoNumber.new,
        routes: {
          ...routes(),
          '/me/phone/send': (_) => (409, {'error': {'code': 'PHONE_IN_USE', 'message': 'This number already logs in to another account.'}}),
        },
      );
      await tester.enterText(find.byKey(const ValueKey('phone-field')).first, '01712345678');
      await tester.tap(find.text('Send code by SMS'));
      await settleApp(tester);
      expect(find.text('This number already signs in to another account.'), findsOneWidget);
    });

    testWidgets('an account made from a number is deleted with an SMS code', (tester) async {
      // Signing out empties the image cache, which asks path_provider for a
      // folder; a widget test has no plugin behind that channel.
      const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
      final tmp = Directory.systemTemp.createTempSync('phone_login_test');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(pathProvider, (_) async => tmp.path);
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(pathProvider, null);
        tmp.deleteSync(recursive: true);
      });
      final calls = <String>[];
      final router = await pumpRoutedApp(
        tester,
        session: _NumberOnly.new,
        routes: {
          ...routes(),
          '/me': (RequestOptions o) {
            calls.add('${o.method} /me');
            return (202, {'data': {'status': 'code_sent'}});
          },
          '/me/delete/confirm': (RequestOptions o) {
            calls.add('confirm ${(o.data as Map)['code']}');
            return {'data': {'status': 'deleted'}};
          },
        },
      );
      unawaited(router.push('/account'));
      await settleApp(tester);
      await tester.scrollUntilVisible(find.text('Delete account'), 200);
      await tester.tap(find.text('Delete account'));
      await settleApp(tester);
      expect(find.textContaining('code by SMS to 01712345678'), findsOneWidget);
      await tester.tap(find.text('Send code by SMS'));
      await settleApp(tester);
      expect(calls, ['DELETE /me']);
      expect(router.state.matchedLocation, '/delete-account/code');
      expect(find.text('Verify and delete'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('otp-field')), '654321');
      await settleApp(tester);
      expect(calls.last, 'confirm 654321');
      expect(router.state.matchedLocation, '/welcome');
      expect(find.text('Your account has been deleted.'), findsOneWidget);
    });

    testWidgets('the owner invites staff by mobile number', (tester) async {
      Json? body;
      final router = await pumpRoutedApp(
        tester,
        routes: {
          ...routes(),
          '/stores/current/members': (_) => {'data': <Json>[]},
          '/stores/current/invitations': (RequestOptions o) {
            if (o.method == 'POST') {
              body = Json.from(o.data as Map);
              return (201, {'data': {'id': 'inv1'}});
            }
            return {'data': <Json>[]};
          },
        },
      );
      unawaited(router.push('/members'));
      await settleApp(tester);
      await tester.tap(find.text('Invite'));
      await settleApp(tester);
      await tester.enterText(find.byKey(const ValueKey('phone-field')).first, '01712-345678');
      await tester.tap(find.text('Send invitation'));
      await settleApp(tester);
      expect(body, {'phone': '01712345678', 'role': 'seller'});
    });
  });
}
