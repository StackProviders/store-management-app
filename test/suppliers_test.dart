// Suppliers with their own login (NEXT_TASKS ২০): the shop gives a number and
// asks for goods; the supplier, who has no store, sees their products and
// answers; the goods come in on a purchase that opens with them on it.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/router.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/auth/token_store.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/notifications/deep_links.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/features/account/account_screens.dart';
import 'package:store_management_app/features/auth/store_picker_screen.dart';
import 'package:store_management_app/features/parties/party_screens.dart';
import 'package:store_management_app/features/purchases/purchase_payment_sheet.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/features/suppliers/shop_requests.dart';
import 'package:store_management_app/features/suppliers/supplier_access.dart';
import 'package:store_management_app/features/suppliers/supplier_home_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Json _item(String id, String name, num stock, String state, {bool shown = true, List<Json> variants = const []}) =>
    {'id': id, 'name': name, 'image': null, 'unit': 'pcs', 'stock': stock, 'state': state, 'variants': variants, 'bought': true, 'shown': shown};

final _items = [
  _item('fan', 'Osaka Fan', 0, 'out'),
  _item('bulb', 'Osaka Bulb', 3, 'low'),
  _item('shirt', 'Osaka Plug', 12, 'ok', variants: [{'id': 'v1', 'label': 'White', 'stock': 12}]),
  _item('hidden', 'Osaka Wire', 30, 'ok', shown: false),
];

Json _request({String status = 'sent', List<num?> answers = const [null, null], String? answerNote}) => {
      'id': 'r1',
      'status': status,
      'note': 'By Friday',
      'answerNote': answerNote,
      'createdAt': '2026-12-16T05:30:00.000Z',
      'lines': [
        {'itemId': 'fan', 'variantId': null, 'name': 'Osaka Fan', 'unit': 'pcs', 'useSecondaryUnit': false, 'quantity': 10, 'answer': answers[0]},
        {'itemId': 'bulb', 'variantId': null, 'name': 'Osaka Bulb', 'unit': 'pcs', 'useSecondaryUnit': false, 'quantity': 50, 'answer': answers[1]},
      ],
    };
Json _forShop(Json request) => {...request, 'party': {'id': 'p1', 'name': 'Z-Osaka', 'image': null}};
Json _forSupplier(Json request) => {...request, 'shop': {'id': 's9', 'name': 'Rahim Electric', 'logo': null}};

Json _access({bool joined = true, bool on = true}) => {
      'partyId': 'p1',
      'partyName': 'Z-Osaka',
      'partyPhone': '01711000001',
      'openRequests': 1,
      'access': on ? {'phone': '01711000001', 'joined': joined, 'name': joined ? 'Rep' : null, 'lastSeenAt': null, 'items': 23} : null,
    };

const _shops = [SupplierShop(id: 's9', name: 'Rahim Electric')];

/// Someone with no store of their own.
class _SupplierSession extends FakeSession {
  @override
  SessionState build() => SessionState(status: SessionStatus.needsStore, user: demoUser, supplierShops: _shops);

  @override
  Future<void> setSupplierShops(List<SupplierShop> shops) async {}
}

/// Each thing sent: the method, the path and the body.
typedef _Sent = List<List<Object?>>;

/// [page] as the app shows it; what it sends is in the returned list.
Future<_Sent> _open(
  WidgetTester tester,
  Widget page, {
  Map<String, Object Function(RequestOptions)> answers = const {},
  StoreContext? store,
  bool supplier = false,
  Size size = const Size(412, 1800),
  double textScale = 1,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  setMoneyLanguage(locale.languageCode);
  setDateLanguage(locale.languageCode);
  addTearDown(() {
    setMoneyLanguage('en');
    setDateLanguage('en');
  });
  final _Sent sent = [];
  Object Function(RequestOptions) keep(Object Function(RequestOptions) answer) => (options) {
        if (options.method != 'GET') sent.add([options.method, options.uri.path.split('/v1').last, options.data]);
        return answer(options);
      };
  final overrides = await baseOverrides({
    ...routes(),
    for (final entry in {
      '/parties/p1': (RequestOptions _) => {'data': {'id': 'p1', 'type': 'supplier', 'name': 'Z-Osaka', 'contactInfo': {'phone': '01711000001'}, 'balance': 0, 'status': 'active'}} as Object,
      '/supplier-access/p1': (RequestOptions _) => {'data': _access()} as Object,
      '/supplier-access/p1/items': (RequestOptions _) => {'data': {'items': _items}} as Object,
      '/supplier-requests': (RequestOptions o) => {'data': o.method == 'POST' ? _forShop(_request()) : {'requests': [_forShop(_request())], 'hasMore': false}} as Object,
      '/supplier-requests/r1': (RequestOptions _) => {'data': _forShop(_request())} as Object,
      '/supplier/shops': (RequestOptions _) => {'data': {'shops': [{'id': 's9', 'name': 'Rahim Electric', 'logo': null, 'openRequests': 1, 'paused': false}]}} as Object,
      '/supplier/shops/s9/items': (RequestOptions _) => {'data': {'items': _items}} as Object,
      '/supplier/requests': (RequestOptions _) => {'data': {'requests': [_forSupplier(_request())], 'hasMore': false}} as Object,
      '/supplier/requests/r1': (RequestOptions _) => {'data': _forSupplier(_request())} as Object,
      '/supplier/requests/r1/answer': (RequestOptions _) => {'data': _forSupplier(_request(status: 'accepted', answers: [10, 50]))} as Object,
      ...answers,
    }.entries)
      entry.key: keep(entry.value),
  }, store: store, session: supplier ? _SupplierSession.new : null);
  final router = GoRouter(
    initialLocation: '/page',
    routes: [
      // Over another page, as it is in the app, so it can be left.
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('home')), routes: [GoRoute(path: 'page', builder: (_, _) => page)]),
      GoRoute(path: '/:rest(.*)', builder: (_, s) => Scaffold(body: Text('at ${s.uri}'))),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
    child: MaterialApp.router(
      theme: buildTheme(Brightness.light),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        setCurrentL10n(context.l10n);
        return MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: AppSystemUi(child: child!));
      },
      routerConfig: router,
    ),
  ));
  await tester.pumpAndSettle();
  return sent;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

/// The + or − on the [index]th stepper.
Finder _step(IconData icon, int index) => find.byIcon(icon).at(index);

void main() {
  setUp(() => demoCatalogItems = [
        {'id': 'fan', 'name': 'Osaka Fan', 'purchasePrice': 2400, 'unit': {'id': 'u1', 'fullName': 'Piece', 'shortName': 'pcs'}},
        {
          'id': 'bulb',
          'name': 'Osaka Bulb',
          'purchasePrice': 1200,
          'unit': {'id': 'u2', 'fullName': 'Box', 'shortName': 'box'},
          'secondaryUnit': {'id': 'u1', 'fullName': 'Piece', 'shortName': 'pcs'},
          'conversionRate': 10,
        },
      ]);
  tearDown(() => demoCatalogItems = const []);

  group('someone who only supplies shops', () {
    test('lands on their own pages, and is asked for no store', () {
      String? go(String location, {bool supplier = true, SessionStatus session = SessionStatus.needsStore}) =>
          appRedirect(location: location, session: session, locked: false, blocked: false, supplier: supplier);
      for (final from in ['/home', '/otp', '/items', '/supplier-requests', '/supplierx']) {
        expect(go(from), '/supplier', reason: from);
      }
      for (final theirs in ['/supplier', '/supplier/shops/s9', '/supplier/requests/r1', '/account', '/account/password', '/settings', '/devices', '/stores', '/stores/new']) {
        expect(go(theirs), isNull, reason: theirs);
      }
      // Nobody lets them in: the store picker, as before.
      expect(go('/supplier', supplier: false), '/stores');
      expect(go('/settings', supplier: false), '/stores');
      // With a shop of their own it is one more page.
      expect(go('/supplier', session: SessionStatus.ready), isNull);
      expect(go('/home', session: SessionStatus.ready), isNull);
    });

    test('is remembered on the phone, and forgotten on sign-out', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final tokens = TokenStore();
      await tokens.load();
      await tokens.saveAuthResult({
        'accessToken': 'a', 'refreshToken': 'r', 'deviceId': 'd', 'accessTokenExpiresAt': '2026-12-17T00:00:00Z',
        'user': demoUser.toJson(), 'stores': <Object>[], 'activeStoreId': null,
        'supplierShops': [{'id': 's9', 'name': 'Rahim Electric', 'logo': null}],
      });
      final again = TokenStore();
      await again.load();
      expect(again.supplierShops.single.name, 'Rahim Electric');
      // A server from before supplier logins says nothing of them.
      await again.saveAuthResult({'accessToken': 'a', 'refreshToken': 'r', 'deviceId': 'd', 'user': demoUser.toJson(), 'stores': <Object>[]});
      expect(again.supplierShops, isEmpty);
      await tokens.clear();
      final after = TokenStore();
      await after.load();
      expect(after.supplierShops, isEmpty);
    });

    test('is taken to a request by a push, and a shop to its answer', () {
      expect(appRouteForWebLink('/supplier/requests/6b224235d48728d8a98c4b1f'), '/supplier/requests/6b224235d48728d8a98c4b1f');
      expect(appRouteForWebLink('/supplier-requests/6b224235d48728d8a98c4b1f'), '/supplier-requests/6b224235d48728d8a98c4b1f');
      // Names no store, so a tap switches none.
      expect(PushPayload.fromData({'route': '/supplier/requests/6b224235d48728d8a98c4b1f', 'storeId': '', 'notificationId': ''}).appRoute(), '/supplier/requests/6b224235d48728d8a98c4b1f');
    });

    testWidgets('sees who waits for an answer, and their shops', (tester) async {
      await _open(tester, const SupplierHomeScreen(), supplier: true);
      expect(find.text('WAITING FOR YOUR ANSWER'), findsOneWidget);
      expect(find.textContaining('Osaka Fan 10 pcs'), findsOneWidget);
      await _tap(tester, find.text('As a supplier'));
      expect(find.text('at /supplier/shops/s9'), findsOneWidget);
    });

    testWidgets('sees the stock, what is running out, and no price', (tester) async {
      await _open(tester, const SupplierShopScreen(id: 's9'), supplier: true);
      expect(find.text('Rahim Electric'), findsOneWidget);
      expect(find.text('3 pcs'), findsOneWidget);
      expect(find.textContaining('৳'), findsNothing);
      await _tap(tester, find.text('Running out (2)'));
      expect(find.text('Osaka Fan'), findsOneWidget);
      expect(find.text('Osaka Plug'), findsNothing);
    });

    testWidgets('sees their answer in the shop\'s list when they come back', (tester) async {
      var status = 'sent';
      await _open(tester, const SupplierShopScreen(id: 's9'), supplier: true, answers: {
        '/supplier/requests': (_) => {'data': {'requests': [_forSupplier(_request(status: status, answers: [10, 50]))], 'hasMore': false}},
      });
      await _tap(tester, find.text('Goods asked for'));
      expect(find.text('Waiting for your answer'), findsOneWidget);
      await _tap(tester, find.textContaining('Osaka Fan 10 pcs'));
      status = 'accepted';
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      expect(find.text('You will send'), findsOneWidget);
    });

    testWidgets('is told when a shop has stopped showing its stock', (tester) async {
      await _open(tester, const SupplierShopScreen(id: 's9'), supplier: true, answers: {
        '/supplier/shops/s9/items': (_) => (403, {'error': {'code': 'SHOP_PAUSED', 'message': 'x'}}),
      });
      expect(find.text('This shop is not showing its stock now'), findsOneWidget);
    });

    testWidgets('can open the account, settings and store list with no store', (tester) async {
      for (final page in const [AccountScreen(), AppSettingsScreen(), StorePickerScreen()]) {
        await _open(tester, page, supplier: true);
        expect(tester.takeException(), isNull, reason: '$page');
      }
      expect(find.text('Shops you supply'), findsOneWidget);
      // What only a store has is not offered.
      await _open(tester, const AppSettingsScreen(), supplier: true);
      expect(find.text('Language'), findsOneWidget);
      for (final gone in ['Notifications', 'Home buttons', 'Invoices & scanning', 'Invoice format']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
    });
  });

  group('the answer', () {
    testWidgets('is all of it with one tap', (tester) async {
      final sent = await _open(tester, const SupplierAnswerScreen(id: 'r1'), supplier: true);
      expect(find.text('By Friday'), findsOneWidget);
      await _tap(tester, find.text('Will send all'));
      expect(sent, [['POST', '/supplier/requests/r1/answer', {'quantities': [10, 50]}]]);
    });

    testWidgets('is as much as they have, never more than was asked, with a word', (tester) async {
      final sent = await _open(tester, const SupplierAnswerScreen(id: 'r1'), supplier: true);
      await _tap(tester, _step(AppIcons.add, 0));
      expect(find.text('Will send all'), findsOneWidget, reason: 'asked for 10: still 10');
      for (var i = 0; i < 4; i++) {
        await _tap(tester, _step(AppIcons.remove, 0));
      }
      await tester.enterText(find.byType(TextFormField), 'Tomorrow');
      await _tap(tester, find.text('Will send this much'));
      expect(sent.single[2], {'quantities': [6, 50], 'note': 'Tomorrow'});
    });

    testWidgets('is no, after asking once', (tester) async {
      final sent = await _open(tester, const SupplierAnswerScreen(id: 'r1'), supplier: true);
      await _tap(tester, find.text("Can't send"));
      expect(sent, isEmpty);
      // The button on the sheet that asks, over the page's own.
      await tester.tap(find.text("Can't send").last);
      await tester.pumpAndSettle();
      expect(sent.single[2], {'quantities': [0, 0]});
    });

    testWidgets('is shown once given, and can be put right until the goods are in', (tester) async {
      Object answered(RequestOptions _) => {'data': _forSupplier(_request(status: 'partial', answers: [6, 50], answerNote: 'Tomorrow'))};
      final sent = await _open(tester, const SupplierAnswerScreen(id: 'r1'), supplier: true, answers: {'/supplier/requests/r1': answered});
      expect(find.text('6 pcs'), findsOneWidget);
      expect(find.text('Will send this much'), findsNothing);
      await _tap(tester, find.text('Change the answer'));
      await _tap(tester, _step(AppIcons.remove, 1));
      await _tap(tester, find.text('Will send this much'));
      expect(sent.single[2], {'quantities': [6, 49], 'note': 'Tomorrow'});

      await _open(tester, const SupplierAnswerScreen(id: 'r1'), supplier: true, answers: {
        '/supplier/requests/r1': (_) => {'data': _forSupplier(_request(status: 'received', answers: [6, 50]))},
      });
      expect(find.text('The shop got the goods'), findsOneWidget);
      expect(find.text('Change the answer'), findsNothing);
    });
  });

  group('the shop', () {
    testWidgets('gives a login on the supplier\'s page, with the number it has', (tester) async {
      var on = false;
      final sent = await _open(tester, const PartyDetailScreen(id: 'p1'), answers: {
        '/supplier-access/p1': (o) {
          if (o.method == 'PUT') {
            if ((o.data as Map)['phone'] == '01711000001') {
              return (409, {'error': {'code': 'NUMBER_IN_USE', 'message': 'x', 'details': {'partyName': 'Walton'}}});
            }
            on = true;
          }
          return {'data': _access(on: on, joined: false)};
        },
      });
      await _tap(tester, find.text('Give them a login'));
      await _tap(tester, find.text('Save'));
      // The number another supplier signs in with: said under it.
      expect(find.text('Walton already signs in with this number.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '01711000009');
      await _tap(tester, find.text('Save'));
      expect(sent.last, ['PUT', '/supplier-access/p1', {'phone': '01711000009'}]);
      expect(find.textContaining('Has not signed in yet'), findsOneWidget);
    });

    testWidgets('offers it only to who may, and not at all on an older server', (tester) async {
      Future<void> expectNone({StoreContext? store, Object Function(RequestOptions)? answer}) async {
        await _open(tester, const PartyDetailScreen(id: 'p1'), store: store, answers: {'/supplier-access/p1': answer ?? (_) => {'data': _access(on: false)}});
        expect(find.text('Give them a login'), findsNothing);
      }

      await expectNone(store: demoStore(role: 'seller'));
      await expectNone(answer: (_) => (404, {'error': {'code': 'NOT_FOUND', 'message': 'Route not found'}}));
    });

    testWidgets('on a plan without it is told which plan has it', (tester) async {
      final basic = StoreBilling.fromJson({'enforced': true, 'plan': 'basic', 'planName': 'Basic', 'effectivePlan': 'basic', 'effectivePlanName': 'Basic', 'status': 'active', 'features': ['returns']});
      final sent = await _open(tester, const PartyDetailScreen(id: 'p1'), store: demoStore(billing: basic), answers: {'/supplier-access/p1': (_) => {'data': _access(on: false)}});
      await _tap(tester, find.text('Give them a login'));
      expect(find.byType(TextFormField), findsNothing);
      expect(find.textContaining('Business'), findsWidgets);
      expect(sent, isEmpty);
    });

    testWidgets('says which products they see, one switch each', (tester) async {
      final sent = await _open(tester, const SupplierItemsScreen(partyId: 'p1'));
      expect(find.text('What they see: 3 products'), findsOneWidget);
      await _tap(tester, find.byType(Switch).at(0));
      await _tap(tester, find.byType(Switch).at(3));
      expect(sent, [
        ['PATCH', '/supplier-access/p1/items', {'hide': ['fan']}],
        ['PATCH', '/supplier-access/p1/items', {'show': ['hidden']}],
      ]);
    });

    testWidgets('asks for goods: only what they see, in either unit, after a look at it all', (tester) async {
      final sent = await _open(tester, const NewRequestScreen(partyId: 'p1'));
      expect(find.text('Osaka Wire'), findsNothing);
      expect(tester.widget<GradientButton>(find.byType(GradientButton)).onPressed, isNull);
      await _tap(tester, _step(AppIcons.add, 0));
      await _tap(tester, _step(AppIcons.add, 1));
      await _tap(tester, _step(AppIcons.add, 1));
      // The bulb is bought by the box or the piece.
      await _tap(tester, find.text('box'));
      await _tap(tester, _step(AppIcons.add, 2));
      await _tap(tester, find.text('Ask for goods · 3 products'));
      expect(find.text('Send to Z-Osaka?'), findsOneWidget);
      expect(find.text('2 pcs'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'By Friday');
      await _tap(tester, find.widgetWithText(FilledButton, 'Send'));
      expect(sent.single, [
        'POST',
        '/supplier-requests',
        {
          'partyId': 'p1',
          'lines': [
            {'itemId': 'fan', 'quantity': 1, 'useSecondaryUnit': false},
            {'itemId': 'bulb', 'quantity': 2, 'useSecondaryUnit': true},
            {'itemId': 'shirt', 'variantId': 'v1', 'quantity': 1, 'useSecondaryUnit': false},
          ],
          'note': 'By Friday',
        },
      ]);
      expect(find.text('at /supplier-requests/r1'), findsOneWidget);
    });

    testWidgets('sees the answer, and buys the goods in when they come', (tester) async {
      Object answered(RequestOptions _) => {'data': _forShop(_request(status: 'partial', answers: [6, 50], answerNote: 'Tomorrow'))};
      await _open(tester, const ShopRequestScreen(id: 'r1'), answers: {'/supplier-requests/r1': answered});
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(find.text('6 pcs'), findsOneWidget);
      await _tap(tester, find.text('Goods are in: add to stock'));
      expect(find.text('at /purchases/new?request=r1'), findsOneWidget);
    });

    testWidgets('a purchase does not open for goods already taken in', (tester) async {
      await _open(tester, const PurchaseFormScreen(requestId: 'r1'), answers: {'/supplier-requests/r1': (_) => {'data': _forShop(_request(status: 'received', answers: [6, 50]))}});
      expect(find.text('home'), findsOneWidget);
      expect(find.text('This request is finished already.'), findsOneWidget);
    });

    testWidgets('a product this phone has not synced is still on the bill', (tester) async {
      demoCatalogItems = const [];
      await _open(tester, const PurchaseFormScreen(requestId: 'r1'));
      expect(find.text('Osaka Fan'), findsOneWidget);
      expect(find.text('Osaka Bulb'), findsOneWidget);
      // An empty catalog asks for itself again in a while.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });

    testWidgets('a request nobody may act on has no buttons', (tester) async {
      await _open(tester, const ShopRequestScreen(id: 'r1'), store: demoStore(role: 'seller'));
      expect(find.text('Goods are in: add to stock'), findsNothing);
      await _open(tester, const ShopRequestScreen(id: 'r1'), answers: {'/supplier-requests/r1': (_) => {'data': _forShop(_request(status: 'cancelled'))}});
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.text('Goods are in: add to stock'), findsNothing);
    });

    testWidgets('a purchase opens with the goods that are coming, and closes the request', (tester) async {
      final request = _request(status: 'partial', answers: [0, 50]);
      (request['lines'] as List).cast<Map<String, Object?>>()[1]['useSecondaryUnit'] = true;
      final sent = await _open(tester, const PurchaseFormScreen(requestId: 'r1'), answers: {
        '/supplier-requests/r1': (_) => {'data': _forShop(request)},
        '/purchases': (_) => {'data': {'id': 'pu1'}},
      });
      expect(find.text('Z-Osaka'), findsOneWidget);
      // None of the fans are coming. The bulbs come by the piece, at the piece's cost.
      expect(find.text('Osaka Fan'), findsNothing);
      await _tap(tester, find.widgetWithText(GradientButton, 'Receive stock'));
      await _tap(tester, find.descendant(of: find.byType(PurchasePaymentSheet), matching: find.text('Receive stock')));
      final body = sent.single[2]! as Map;
      expect(body['supplierRequestId'], 'r1');
      expect(body['partyId'], 'p1');
      final line = (body['items'] as List).single as Map;
      expect([line['itemId'], line['quantity'], line['unitPrice'], line['useSecondaryUnit']], ['bulb', 50, 120, true]);
    });
  });

  testWidgets('every page fits a small phone at large Bangla text', (tester) async {
    for (final (page, supplier) in const [
      (PartyDetailScreen(id: 'p1'), false),
      (SupplierItemsScreen(partyId: 'p1'), false),
      (NewRequestScreen(partyId: 'p1'), false),
      (ShopRequestsScreen(), false),
      (ShopRequestScreen(id: 'r1'), false),
      (SupplierHomeScreen(), true),
      (SupplierShopScreen(id: 's9'), true),
      (SupplierAnswerScreen(id: 'r1'), true),
    ]) {
      await _open(tester, page, supplier: supplier, size: const Size(320, 640), textScale: 1.6, locale: const Locale('bn'));
      expect(tester.takeException(), isNull, reason: '$page');
    }
  });
}
