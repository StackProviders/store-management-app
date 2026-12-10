// Plan step 5খ: goods between the shops of a group, and godowns. Home says
// when goods are coming (ঝ৩); the list keeps what is on the way at the top
// (ঝ২); a challan shows its counts, and money only with cost (চ১৩, ছ২); the
// receiving shop counts goods in with every count filled (ঝ৪); a godown has
// its own Home and sells nothing (ঝ১৩, ঝ১৪).
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/shell.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_exception.dart';
import 'package:store_management_app/core/notifications/deep_links.dart';
import 'package:store_management_app/features/transfers/transfer_models.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _mainOwner = StoreBranchInfo(mainStoreId: 's1', mainStoreName: 'Shakib Electronics', isMain: true, branchCount: 1, seesAllShops: true);
const _branchStaff = StoreBranchInfo(mainStoreId: 's1', mainStoreName: 'Shakib Electronics', isBranch: true, code: 'MIR', branchCount: 1);
const _godown = StoreBranchInfo(mainStoreId: 's1', mainStoreName: 'Shakib Electronics', isBranch: true, isGodown: true, branchCount: 1, seesAllShops: true);

Map<String, Object?> _line({int index = 0, num quantity = 5, num received = 0, bool cost = true, List<String> serials = const []}) => {
      'index': index,
      'fromItemId': 'i1',
      'toItemId': 'i9',
      'name': serials.isEmpty ? 'Walton Fan 16' : 'Phone T5',
      'unit': serials.isEmpty ? 'pcs' : null,
      'variantLabel': null,
      'serialTracked': serials.isNotEmpty,
      'quantity': quantity,
      'received': received,
      'returned': 0,
      'lost': 0,
      'pending': quantity - received,
      'serials': serials,
      'receivedSerials': <String>[],
      'returnedSerials': <String>[],
      'lostSerials': <String>[],
      'pendingSerials': serials,
      'unitCost': cost ? 2000 : null,
      'value': cost ? quantity * 2000 : null,
      'createdItem': false,
    };

Map<String, Object?> _transfer({
  String status = 'on_the_way',
  String direction = 'in',
  bool cost = true,
  Map<String, bool> can = const {'receive': true, 'cancel': false, 'settle': false},
  List<Map<String, Object?>>? lines,
}) {
  final all = lines ?? [_line(cost: cost)];
  final quantity = all.fold<num>(0, (sum, line) => sum + (line['quantity']! as num));
  final pending = all.fold<num>(0, (sum, line) => sum + (line['pending']! as num));
  return {
    'id': 't1',
    'number': 'চালান-১২',
    'status': status,
    'note': null,
    'from': {'id': 's1', 'name': 'Shakib Electronics'},
    'to': {'id': 's2', 'name': 'Mirpur'},
    'direction': direction,
    'lines': all,
    'totals': {
      'quantity': quantity,
      'received': quantity - pending,
      'pending': pending,
      'returned': 0,
      'lost': 0,
      'value': cost ? quantity * 2000 : null,
      'pendingValue': cost ? pending * 2000 : null,
      'lostValue': cost ? 0 : null,
    },
    'createdBy': {'id': 'u1', 'name': 'Rahim Uddin'},
    'createdAt': '2026-12-10T05:00:00Z',
    'receivedAt': null,
    'receivedBy': null,
    'settledAt': null,
    'settledAs': null,
    'canceledAt': null,
    'canceledBy': null,
    'can': can,
  };
}

Map<String, Object?> _row({String id = 't1', String status = 'on_the_way', String direction = 'in', bool cost = true}) => {
      'id': id,
      'number': 'চালান-১২',
      'status': status,
      'from': {'id': 's1', 'name': 'Shakib Electronics'},
      'to': {'id': 's2', 'name': 'Mirpur'},
      'direction': direction,
      'products': 1,
      'quantity': 5,
      'pending': status == 'received' ? 0 : 5,
      'value': cost ? 10000 : null,
      'pendingValue': cost ? 10000 : null,
      'createdAt': '2026-12-10T05:00:00Z',
      'receivedAt': null,
    };

final _posts = <String, Object?>{};

ApiException _refusal(String code, String message, [Map<String, Object>? fieldErrors]) => ApiException.fromResponse(
      Response(
        requestOptions: RequestOptions(path: '/transfers'),
        statusCode: 422,
        data: {
          'error': {
            'code': code,
            'message': message,
            if (fieldErrors != null) 'details': {'fieldErrors': fieldErrors},
          },
        },
      ),
    );

Map<String, Object Function(RequestOptions)> _routes({
  int incoming = 1,
  Map<String, Object?>? transfer,
  bool cost = true,
}) =>
    {
      ...routes(),
      '/transfers/summary': (_) => {
            'data': {
              'incoming': {
                'count': incoming,
                'transfers': [if (incoming > 0) _row(cost: cost)],
              },
              'outgoingCount': 0,
              'today': {
                'sent': <Object>[],
                'received': [_row(id: 't2', status: 'received')],
              },
            },
          },
      '/transfers': (options) {
        final pending = options.queryParameters['status'] == 'pending';
        return {
          'data': {
            'isOwner': true,
            'canSend': true,
            'onTheWay': {'count': 1, 'value': cost ? 10000 : null},
            'transfers': [pending ? _row(cost: cost) : _row(id: 't2', status: 'received', cost: cost)],
            'nextBefore': null,
          },
        };
      },
      '/transfers/t1': (_) => {'data': transfer ?? _transfer(cost: cost)},
      '/transfers/t1/receive': (options) {
        _posts['receive'] = options.data;
        return {'data': _transfer(status: 'received')};
      },
    };

void main() {
  setUp(_posts.clear);

  group('the rules the app reads', () {
    test('a godown sells nothing and has no customers; the rest is as the role allows (ঝ১৩)', () {
      final godown = demoStore(branch: _godown);
      expect(godown.isGodown, isTrue);
      expect(godown.inGroup, isTrue);
      expect(godown.can('sales', 'create'), isFalse);
      expect(godown.can('sales', 'read'), isFalse);
      expect(godown.can('onlineOrders', 'read'), isFalse);
      expect(godown.can('purchase', 'create'), isTrue);
      expect(godown.can('expenses', 'create'), isTrue);
      expect(godown.can('parties', 'create'), isTrue);

      final shop = demoStore(branch: _mainOwner);
      expect(shop.isGodown, isFalse);
      expect(shop.can('sales', 'create'), isTrue);
      expect(demoStore().inGroup, isFalse);
    });

    test('a challan reads its counts, and no money without cost', () {
      final staff = Transfer.fromJson(_transfer(cost: false));
      expect(staff.number, 'চালান-১২');
      expect(staff.status, TransferStatus.onTheWay);
      expect(staff.direction, TransferDirection.inbound);
      expect(staff.lines.single.pending, 5);
      expect(staff.lines.single.unitCost, isNull);
      expect(staff.totals.value, isNull);
      expect(staff.canReceive, isTrue);
      expect(staff.createdByName, 'Rahim Uddin');
      expect(TransferStatus.parse('short').pending, isTrue);
      expect(TransferStatus.parse('canceled').pending, isFalse);
    });

    test("the server's refusals read in Bangla", () {
      setCurrentL10n(lookupAppLocalizations(const Locale('bn')));
      addTearDown(() => setCurrentL10n(lookupAppLocalizations(const Locale('en'))));
      final short = _refusal('NOT_ENOUGH_STOCK', 'Only 3 of Walton Fan in stock.', {
        'lines.0.quantity': ['3'],
      });
      expect(short.message, 'কিছু পণ্য স্টকে এর চেয়ে কম আছে। দাগ দেওয়া লাইন দেখুন।');
      expect(short.fieldErrors['lines.0.quantity'], ['3'], reason: 'the form marks the line with it');
      expect(_refusal('GODOWN_NO_SALES', "A godown doesn't sell. Sell from a shop.").message, 'গুদাম থেকে বিক্রি হয় না। দোকান থেকে বিক্রি করুন।');
      expect(
        _refusal('SERIAL_NOT_ON_TRANSFER', 'Not on the way any more: IMEI-2.', {
          'serials': ['IMEI-2'],
        }).message,
        'এগুলো আর পথে নেই: IMEI-2',
      );
      expect(_refusal('NOT_SHORT', 'Only goods counted short can be sent back or written off.').message, 'এই চালানের কোনো মাল আর পথে নেই।');
      // A memo selling a unit that is on the way (details.serials, as SERIAL_SOLD).
      final away = ApiException.fromResponse(
        Response(
          requestOptions: RequestOptions(path: '/sales'),
          statusCode: 409,
          data: {
            'error': {
              'code': 'SERIAL_ON_THE_WAY',
              'message': 'On the way to another shop: IMEI-3',
              'details': {'serials': 'IMEI-3'},
            },
          },
        ),
      );
      expect(away.message, 'অন্য দোকানে পাঠানো, পথে আছে: IMEI-3');
    });

    test('a notification about a challan opens it', () {
      expect(appRouteForWebLink('/transfers/6b1ac36dd5f63a57b4c01a8b'), '/transfers/6b1ac36dd5f63a57b4c01a8b');
      expect(appRouteForWebLink('/transfers'), '/transfers');
    });
  });

  group('Home', () {
    testWidgets('says goods are coming until they are counted in, and opens the challan (ঝ৩)', (tester) async {
      await pumpRoutedApp(tester, routes: _routes(), store: demoStore(owner: false, branch: _branchStaff));
      expect(find.text('Goods coming (1)'), findsOneWidget);
      expect(find.text('চালান-১২ from Shakib Electronics'), findsOneWidget);

      await tester.tap(find.text('Goods coming (1)'));
      await settleApp(tester);
      expect(find.text('Count them in'), findsOneWidget);
    });

    testWidgets('has no bar when nothing is coming, nor in a shop with no branches', (tester) async {
      await pumpRoutedApp(tester, routes: _routes(incoming: 0), store: demoStore(branch: _mainOwner));
      expect(find.textContaining('Goods coming'), findsNothing);
      await pumpRoutedApp(tester, routes: _routes(), store: demoStore());
      expect(find.textContaining('Goods coming'), findsNothing);
    });

    testWidgets("a godown's Home: goods coming, buy and send, today's challans; no sales (ঝ১৪)", (tester) async {
      await pumpRoutedApp(tester, routes: _routes(), store: demoStore(branch: _godown));
      expect(find.text('Godown · today'), findsOneWidget);
      expect(find.text('Goods coming (1)'), findsOneWidget);
      expect(find.text('Buy goods'), findsOneWidget);
      expect(find.text('Send goods'), findsOneWidget);
      expect(find.text('Received today'), findsOneWidget);
      expect(find.text('Nothing yet today'), findsOneWidget);
      expect(find.text("Today's sales"), findsNothing);
      expect(find.text('New sale'), findsNothing);
    });
  });

  group('the list', () {
    testWidgets('puts what is on the way first, with its value at cost (ঝ২)', (tester) async {
      final router = await pumpRoutedApp(tester, routes: _routes(), store: demoStore(branch: _mainOwner));
      unawaited(router.push('/transfers'));
      await settleApp(tester);
      expect(find.text('CHALLANS ON THE WAY: 1 · ৳10,000'), findsOneWidget);
      expect(find.text('EARLIER CHALLANS'), findsOneWidget);
      expect(find.text('New challan'), findsOneWidget);
    });

    testWidgets('leaves the money out without cost', (tester) async {
      final router = await pumpRoutedApp(tester, routes: _routes(cost: false), store: demoStore(owner: false, branch: _branchStaff));
      unawaited(router.push('/transfers'));
      await settleApp(tester);
      expect(find.text('CHALLANS ON THE WAY: 1'), findsOneWidget);
      expect(find.textContaining('৳'), findsNothing);
    });
  });

  group('a challan', () {
    testWidgets('shows staff the counts and no prices, and the receive button (চ১৩)', (tester) async {
      final router = await pumpRoutedApp(tester, routes: _routes(cost: false), store: demoStore(owner: false, branch: _branchStaff));
      unawaited(router.push('/transfers/t1'));
      await settleApp(tester);
      expect(find.text('Walton Fan 16'), findsOneWidget);
      expect(find.text('Sent 5 pcs'), findsOneWidget);
      expect(find.text('On the way 5 pcs'), findsOneWidget);
      expect(find.textContaining('৳'), findsNothing);
      expect(find.text('Count them in'), findsOneWidget);
      expect(find.text('Cancel challan'), findsNothing);
    });

    testWidgets("gives the owner the value and the cancel before it's received (ঝ৬)", (tester) async {
      final router = await pumpRoutedApp(
        tester,
        routes: _routes(transfer: _transfer(direction: 'out', can: const {'receive': false, 'cancel': true, 'settle': false})),
        store: demoStore(branch: _mainOwner),
      );
      unawaited(router.push('/transfers/t1'));
      await settleApp(tester);
      expect(find.text('Value at cost'), findsOneWidget);
      expect(find.text('৳10,000'), findsWidgets);
      expect(find.text('Cancel challan'), findsOneWidget);
      expect(find.text('Count them in'), findsNothing);
    });

    testWidgets('a short one offers to settle what did not arrive (ঝ৫)', (tester) async {
      final router = await pumpRoutedApp(
        tester,
        routes: _routes(
          transfer: _transfer(status: 'short', direction: 'out', lines: [_line(received: 3)], can: const {'receive': false, 'cancel': false, 'settle': true}),
        ),
        store: demoStore(branch: _mainOwner),
      );
      unawaited(router.push('/transfers/t1'));
      await settleApp(tester);
      expect(find.text('2 still on the way'), findsOneWidget);
      await tester.tap(find.text("What didn't arrive"));
      await settleApp(tester);
      expect(find.text('Arrived later'), findsOneWidget);
      expect(find.text('Back to Shakib Electronics'), findsOneWidget);
      expect(find.text('Lost'), findsWidgets);
    });
  });

  group('counting goods in (ঝ৪)', () {
    testWidgets('every count starts full: one tap takes it all', (tester) async {
      final router = await pumpRoutedApp(tester, routes: _routes(), store: demoStore(owner: false, branch: _branchStaff));
      unawaited(router.push('/transfers/t1/receive'));
      await settleApp(tester);
      expect(find.text('5 of 5'), findsOneWidget);
      await tester.tap(find.text('Got them all'));
      await settleApp(tester);
      expect(_posts['receive'], isEmpty, reason: 'no lines: everything still on the way arrived');
    });

    testWidgets('a lower count says what is missing and sends the counts', (tester) async {
      final router = await pumpRoutedApp(tester, routes: _routes(), store: demoStore(owner: false, branch: _branchStaff));
      unawaited(router.push('/transfers/t1/receive'));
      await settleApp(tester);
      await tester.tap(find.byIcon(AppIcons.remove).first);
      await settleApp(tester);
      expect(find.text('4 of 5'), findsOneWidget);
      await tester.tap(find.byIcon(AppIcons.remove).first);
      await settleApp(tester);
      expect(find.text('3 of 5'), findsOneWidget);
      await tester.tap(find.text('Got 3'));
      await settleApp(tester);
      expect(find.text('Fewer than sent?'), findsOneWidget);
      expect(find.text("2 didn't arrive. They stay on the way until the owner decides."), findsOneWidget);
      await tester.tap(find.text('Got 3').last);
      await settleApp(tester);
      expect(_posts['receive'], {
        'lines': [
          {'index': 0, 'quantity': 3.0},
        ],
      });
    });

    testWidgets('units with serials are ticked, all of them to start', (tester) async {
      final router = await pumpRoutedApp(
        tester,
        routes: _routes(transfer: _transfer(lines: [_line(quantity: 2, serials: ['IMEI-1', 'IMEI-2'])])),
        store: demoStore(owner: false, branch: _branchStaff),
      );
      unawaited(router.push('/transfers/t1/receive'));
      await settleApp(tester);
      expect(find.text('2 of 2'), findsOneWidget);
      await tester.tap(find.text('IMEI-2'));
      await settleApp(tester);
      await tester.tap(find.text('Got 1'));
      await settleApp(tester);
      await tester.tap(find.text('Got 1').last);
      await settleApp(tester);
      expect(_posts['receive'], {
        'lines': [
          {'index': 0, 'serials': ['IMEI-1']},
        ],
      });
    });
  });

  group('a godown', () {
    test('offers no sale and no payment in to create (ঝ১৩)', () {
      final ids = QuickAction.available(demoStore(branch: _godown)).map((a) => a.id);
      expect(ids, isNot(contains('new_sale')));
      expect(ids, isNot(contains('payment_in')));
      expect(ids, containsAll(['payment_out', 'purchase', 'expense', 'party']));
      expect(QuickAction.available(demoStore(branch: _mainOwner)).map((a) => a.id), contains('payment_in'));
    });

    testWidgets('adds a supplier, with no customer to pick', (tester) async {
      final router = await pumpRoutedApp(tester, routes: _routes(), store: demoStore(branch: _godown));
      unawaited(router.push('/parties/new'));
      await settleApp(tester);
      expect(find.text('New party'), findsOneWidget);
      expect(find.text('Customer'), findsNothing);
      expect(find.text('Supplier'), findsNothing, reason: 'no switch to pick from');
    });

    testWidgets('has suppliers and no customers', (tester) async {
      final router = await pumpRoutedApp(tester, routes: {..._routes(), '/parties/directory': (_) => {'data': <Object>[]}}, store: demoStore(branch: _godown));
      router.go('/parties');
      await settleApp(tester);
      expect(find.text('Customers'), findsNothing);
    });
  });
}
