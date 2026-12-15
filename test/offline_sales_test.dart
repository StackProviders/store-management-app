// Memos and due payments made without the internet (plan step 4খ): kept on
// the phone, numbered from the phone's own run, sent by themselves when the
// shop's server can be reached, booked once however often they go, and
// held with the reason when the shop's account refuses one.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/network/api_exception.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/sync/memo_numbers.dart';
import 'package:store_management_app/core/sync/outbox.dart';
import 'package:store_management_app/core/utils/memo_number.dart';
import 'package:store_management_app/features/sales/unsent_screens.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

typedef Routes = Map<String, Object Function(RequestOptions)>;

/// The shop's server cannot be reached.
Never offline(RequestOptions options) =>
    throw DioException(requestOptions: options, type: DioExceptionType.connectionError);

(int, Object) refusal(int status, String code, String message, [Map<String, Object>? details]) => (
      status,
      {
        'error': {'code': code, 'message': message, 'details': ?details},
      },
    );

/// A memo the way the POS posts it.
Map<String, dynamic> memoBody({String? clientRef, String invoiceNumber = 'ক-৩'}) => {
      'invoiceNumber': invoiceNumber,
      'clientRef': ?clientRef,
      'partyId': 'p3',
      'partyName': 'Dhaka Gadget House',
      'customerPhone': '01911889900',
      'items': [
        {'itemId': 'i3', 'itemName': 'Samsung Galaxy A35', 'quantity': 1, 'unitPrice': 38900, 'warrantyLabel': '1 year'},
        {'itemId': 'i6', 'itemName': 'Type-C to Lightning cable', 'quantity': 2, 'unitPrice': 450},
      ],
      'discount': 300,
      'paymentMethod': 'cash',
      'receivedAmount': 30000,
      'status': 'completed',
    };

Future<ProviderContainer> makeContainer(Routes routes, {Map<String, Object> prefs = const {}, bool online = true}) async {
  final overrides = await baseOverrides(routes, prefs: prefs, online: online);
  final container = ProviderContainer(
    overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
  );
  addTearDown(container.dispose);
  await container.read(storeContextProvider.future);
  container.listen(storeProvider, (_, _) {});
  return container;
}

/// The run of numbers the server hands a phone.
List<String> run(int from, int count) => [for (var i = from; i < from + count; i++) 'INV-A-$i'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    setCurrentL10n(lookupAppLocalizations(const Locale('en')));
    demoCatalogItems = items();
  });

  group('a memo kept on the phone', () {
    test('carries its own id and the time it was made', () {
      final at = DateTime.utc(2026, 12, 9, 5, 30);
      final entry = OutboxEntry.sale(storeId: 's1', body: memoBody(clientRef: 'phone-memo-1'), now: at);
      expect(entry.id, 'phone-memo-1');
      expect(entry.body['clientRef'], 'phone-memo-1');
      expect(entry.body['soldOfflineAt'], '2026-12-09T05:30:00.000Z');
      // Worked out the way the server does: 38,900 + 2 × 450 − 300.
      expect(entry.subtotal, 39800);
      expect(entry.total, 39500);
      expect(entry.received, 30000);
      expect(entry.due, 9500);
    });

    test('survives being written down and read back', () {
      final entry = OutboxEntry.sale(storeId: 's1', body: memoBody(), cart: {'v': 1}, sendSms: true).refused('No', 'SERIAL_SOLD');
      final back = OutboxEntry.fromJson(jsonDecode(jsonEncode(entry.toJson())))!;
      expect(back.id, entry.id);
      expect(back.invoiceNumber, 'ক-৩');
      expect(back.cart, {'v': 1});
      expect(back.sendSms, isTrue);
      expect(back.stuck, isTrue);
      expect(back.problemCode, 'SERIAL_SOLD');
      expect(back.retry().stuck, isFalse);
    });

    test('prints without the internet', () {
      final entry = OutboxEntry.sale(storeId: 's1', body: {...memoBody(), 'partyId': null, 'partyName': null});
      final invoice = localInvoice(entry, store: demoStore());
      expect(invoice['referenceNumber'], 'ক-৩');
      expect(invoice['orgName'], 'Shakib Electronics');
      expect(invoice['partyName'], 'Walk-in customer');
      expect(invoice['total'], 39500);
      expect(invoice['paidAmount'], 30000);
      expect(invoice['paymentStatus'], 'partial');
      final lines = invoice['items'] as List;
      expect(lines.first, containsPair('name', 'Samsung Galaxy A35'));
      expect(lines.first['extras'], {'Warranty': '1 year'});
      expect(lines.last, containsPair('total', 900));
    });

    test('takes the stock its lines sell, in the units the catalog counts', () {
      expect(
        stockTaken({
          'items': [
            {'itemId': 'i3', 'quantity': 1},
            {'itemId': 'i6', 'quantity': 2, 'useSecondaryUnit': false, 'conversionRate': 12},
            {'itemName': 'Repair charge', 'quantity': 1},
            {'itemId': 'i4', 'variantId': 'v1', 'quantity': 1},
            {'itemId': 'i3', 'quantity': 2},
          ],
        }),
        {'i3': 3, 'i6': 24},
      );
    });
  });

  group('what is worth keeping on the phone', () {
    ApiException from(Object answer) => ApiException.from(answer);

    test('no network, a timeout, a server that is down', () {
      final options = RequestOptions(path: '/sales');
      expect(keepOnPhone(DioException(requestOptions: options, type: DioExceptionType.connectionError)), isTrue);
      expect(keepOnPhone(DioException(requestOptions: options, type: DioExceptionType.receiveTimeout)), isTrue);
      expect(
        keepOnPhone(DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response(requestOptions: options, statusCode: 503, data: 'Service Unavailable'),
        )),
        isTrue,
      );
    });

    test('not the server saying no: the cashier hears it at the counter', () {
      final options = RequestOptions(path: '/sales');
      final belowCost = from(DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: options, statusCode: 422, data: {
          'error': {'code': 'BELOW_COST', 'message': 'Below cost: Anker', 'details': {'items': 'Anker'}},
        }),
      ));
      expect(keepOnPhone(belowCost), isFalse);
    });
  });

  group('sending what the phone holds', () {
    test('waits while the server cannot be reached, then goes once, with its SMS', () async {
      var reachable = false;
      final posted = <Map<String, dynamic>>[];
      final keys = <Object?>[];
      final shops = <Object?>[];
      var texts = 0;
      final container = await makeContainer({
        '/sales': (o) {
          if (!reachable) offline(o);
          posted.add(Map<String, dynamic>.from(o.data as Map));
          keys.add(o.headers['Idempotency-Key']);
          shops.add(o.headers['X-Store-Id']);
          return (201, {'data': {'id': 'sa9', 'invoiceNumber': 'ক-৩'}});
        },
        '/sms/sales/sa9/notify': (_) {
          texts++;
          return (201, {'data': {'id': 'sms1', 'status': 'sent'}});
        },
      });
      final outbox = container.read(outboxProvider.notifier);
      final entry = OutboxEntry.sale(storeId: 's1', body: memoBody(), sendSms: true);

      await outbox.add(entry);
      await outbox.flush();
      expect(container.read(outboxProvider).entries.single.stuck, isFalse, reason: 'waiting, not refused');
      // Written down: a closed app or a dead battery loses nothing.
      final prefs = container.read(preferencesProvider);
      expect(prefs.getString('outbox.u1'), contains(entry.id));

      reachable = true;
      await outbox.flush();
      expect(container.read(outboxProvider).isEmpty, isTrue);
      expect(prefs.getString('outbox.u1'), isNull);
      expect(posted, hasLength(1));
      expect(posted.single['clientRef'], entry.id);
      expect(posted.single['soldOfflineAt'], isNotNull);
      expect(posted.single['invoiceNumber'], 'ক-৩');
      expect(keys.single, entry.sendKey);
      expect(shops.single, 's1');
      await pumpEventQueue();
      expect(texts, 1, reason: 'the SMS ticked at the counter goes once the memo is in');
    });

    test('a memo the shop refuses is held with the reason; the rest still go', () async {
      final container = await makeContainer({
        '/sales': (o) => (o.data as Map)['clientRef'] == 'phone-memo-1'
            ? refusal(409, 'SERIAL_SOLD', 'Already sold: 356789012345678', {'serials': '356789012345678'})
            : (201, {'data': {'id': 'sa9', 'invoiceNumber': 'ক-৪'}}),
      });
      final outbox = container.read(outboxProvider.notifier);
      await outbox.add(OutboxEntry.sale(storeId: 's1', body: memoBody(clientRef: 'phone-memo-1')));
      await outbox.add(OutboxEntry.sale(storeId: 's1', body: memoBody(clientRef: 'phone-memo-2', invoiceNumber: 'ক-৪')));
      await outbox.flush();

      final state = container.read(outboxProvider);
      expect(state.entries, hasLength(1));
      final held = state.entries.single;
      expect(held.id, 'phone-memo-1');
      expect(held.problemCode, 'SERIAL_SOLD');
      expect(held.problem, '356789012345678: this unit was sold on another memo. Pick another unit.');
      expect(state.waiting, 0, reason: 'nothing is sent again by itself until it is fixed');
    });

    test('a server that is down or busy is waited for, not taken as a refusal', () async {
      final container = await makeContainer({'/sales': (_) => refusal(503, 'MAINTENANCE', 'Back soon')});
      final outbox = container.read(outboxProvider.notifier);
      await outbox.add(OutboxEntry.sale(storeId: 's1', body: memoBody()));
      await outbox.flush();
      expect(container.read(outboxProvider).entries.single.stuck, isFalse);
    });

    test('what a phone held when it was closed goes when it opens', () async {
      final entry = OutboxEntry.sale(storeId: 's1', body: memoBody());
      final posted = <String>[];
      final container = await makeContainer(
        {
          '/sales': (o) {
            posted.add('${(o.data as Map)['clientRef']}');
            return (201, {'data': {'id': 'sa9', 'invoiceNumber': 'ক-৩'}});
          },
        },
        prefs: {
          'outbox.u1': jsonEncode([entry.toJson()]),
        },
      );
      expect(container.read(outboxProvider).entries, hasLength(1));
      await pumpEventQueue();
      await container.read(outboxProvider.notifier).flush();
      expect(posted, [entry.id]);
      expect(container.read(outboxProvider).isEmpty, isTrue);
    });

    test('a due payment taken offline goes the same way', () async {
      final posted = <Map<String, dynamic>>[];
      final container = await makeContainer({
        '/payments': (o) {
          posted.add(Map<String, dynamic>.from(o.data as Map));
          return (201, {'data': {'id': 'pay9'}});
        },
      });
      final outbox = container.read(outboxProvider.notifier);
      await outbox.add(OutboxEntry.payment(
        storeId: 's1',
        body: {'type': 'IN', 'partyId': 'p3', 'amount': 5000, 'paymentMethod': 'cash', 'clientRef': 'phone-pay-1'},
        partyName: 'Dhaka Gadget House',
      ));
      await outbox.flush();
      expect(posted.single['clientRef'], 'phone-pay-1');
      expect(container.read(outboxProvider).isEmpty, isTrue);
    });
  });

  group('memo numbers in hand', () {
    test('a run of 20 from the server; each memo takes the next', () async {
      final asked = <Object?>[];
      var next = 1;
      final container = await makeContainer({
        '/sales/memo-numbers': (o) {
          asked.add((o.data as Map)['count']);
          final numbers = run(next, 20);
          next += 20;
          return (201, {'data': {'numbers': numbers}});
        },
      });
      final numbers = container.read(memoNumbersProvider);
      await numbers.topUp();
      expect(asked, [20]);
      expect(numbers.left, 20);
      expect(numbers.take(), 'INV-A-1');
      expect(numbers.take(), 'INV-A-2');
      expect(numbers.left, 18);

      // Dropped from the cart: the number is the next one again.
      numbers.giveBack('INV-A-2');
      expect(numbers.take(), 'INV-A-2');
    });

    // NEXT_TASKS ১৫: numbers read INV-A-125, never Bangla letters or digits.
    test('numbers taken before the new style go out in it, the same book and serial', () async {
      final container = await makeContainer({}, prefs: {
        'memonums.u1.s1': jsonEncode(['ক-১২৫', 'ক-126', 'INV-A-127', 'MIR-খ-৭']),
      });
      final numbers = container.read(memoNumbersProvider);
      expect([numbers.take(), numbers.take(), numbers.take(), numbers.take()], ['INV-A-125', 'INV-A-126', 'INV-A-127', 'MIR-INV-B-7']);
      // One of the old style handed back is not kept twice.
      numbers.giveBack('ক-১২৫');
      numbers.giveBack('INV-A-125');
      expect(numbers.left, 1);

      expect(modernMemoNumber('হ-৯'), 'INV-AE-9');
      expect(modernMemoNumber('কখ-১'), 'INV-AG-1');
      // Not ours to rewrite: a typed number, a purchase's, an older INV.
      for (final other in ['INV-1043', 'PUR-A-3', '2026/15', 'ক১২']) {
        expect(modernMemoNumber(other), other);
      }
    });

    test('asks for more while it can, once few are left', () async {
      var batches = 0;
      final container = await makeContainer({
        '/sales/memo-numbers': (_) {
          batches++;
          return (201, {'data': {'numbers': run(batches * 100, 20)}});
        },
      }, prefs: {
        'memonums.u1.s1': jsonEncode(run(1, 5)),
      });
      final numbers = container.read(memoNumbersProvider);
      expect(numbers.take(), 'INV-A-1');
      await pumpEventQueue();
      expect(batches, 1);
      expect(numbers.left, 24);
    });

    test('without the internet there are simply no new ones; the memo gets its number later', () async {
      final container = await makeContainer({'/sales/memo-numbers': offline});
      final numbers = container.read(memoNumbersProvider);
      await numbers.topUp();
      expect(numbers.take(), isNull);
    });
  });

  group('on screen', () {
    Routes salesRoutes({Object Function(RequestOptions)? post}) {
      final base = routes();
      final list = base['/sales']!;
      return {
        ...base,
        '/sales': (o) => o.method == 'POST' ? (post ?? offline)(o) : list(o),
        '/sales/memo-numbers': (_) => (201, {'data': {'numbers': run(1, 20)}}),
      };
    }

    ProviderContainer containerOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

    String waiting({String? problem, Map<String, Object?>? cart}) {
      var entry = OutboxEntry.sale(
        storeId: 's1',
        body: memoBody(clientRef: 'phone-memo-1', invoiceNumber: 'ক-7'),
        cart: cart,
        now: DateTime.now().subtract(const Duration(minutes: 20)),
      );
      if (problem != null) entry = entry.refused(problem, 'SERIAL_SOLD');
      return jsonEncode([entry.toJson()]);
    }

    testWidgets('a sale with no internet is kept on the phone with its number', (tester) async {
      final router = await pumpRoutedApp(tester, routes: salesRoutes(), prefs: posDraftPrefs());
      unawaited(router.push('/pos'));
      await settleApp(tester);
      await tester.tap(find.text('Collect'));
      await settleApp(tester);
      await tester.ensureVisible(find.text('Complete sale'));
      await tester.tap(find.text('Complete sale'));
      await settleApp(tester);

      expect(find.text('Saved on this phone'), findsOneWidget);
      expect(find.text('INV-A-1'), findsOneWidget);
      final container = containerOf(tester);
      final kept = container.read(outboxProvider).entries.single;
      expect(kept.invoiceNumber, 'INV-A-1');
      expect(kept.body['clientRef'], kept.id);
      expect(kept.cart, isNotNull, reason: 'to make it again if the shop refuses it');
      // The shelf on this phone follows: one Galaxy A35 of 14 is gone.
      expect(container.read(catalogProvider).byId('i3')!.currentStock, 13);

      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('New sale')));
      await settleApp(tester);
      expect(container.read(preferencesProvider).getString('draft.pos.s1'), isNull, reason: 'the counter is clear');
      // The number is on the memo: it is not handed out again.
      expect(container.read(memoNumbersProvider).take(), 'INV-A-2');
    });

    testWidgets('Home and Sales say what is on the phone; the memo opens and shares', (tester) async {
      final router = await pumpRoutedApp(tester, routes: salesRoutes(), prefs: {'outbox.u1': waiting()});
      expect(find.textContaining('1 memo or payment is on this phone'), findsOneWidget);

      router.go('/sales');
      await settleApp(tester);
      expect(find.text('Not sent yet'), findsOneWidget);
      expect(find.text('Not sent'), findsOneWidget);
      expect(find.textContaining('ক-7 · '), findsOneWidget);

      await tester.tap(find.text('Not sent'));
      await settleApp(tester);
      expect(find.text('Waiting for the internet'), findsOneWidget);
      expect(find.text('Share invoice'), findsOneWidget);
      expect(find.text('Samsung Galaxy A35'), findsOneWidget);
    });

    testWidgets('a refused memo says why, and is made again with the same number', (tester) async {
      final cart = jsonDecode(posDraftPrefs()['draft.pos.s1']! as String) as Map<String, Object?>;
      final router = await pumpRoutedApp(
        tester,
        routes: salesRoutes(),
        prefs: {'outbox.u1': waiting(problem: '356789012345678: this unit was sold on another memo. Pick another unit.', cart: cart)},
      );
      expect(find.textContaining("1 could not go to the shop's account"), findsOneWidget);

      unawaited(router.push('/sales/unsent/phone-memo-1'));
      await settleApp(tester);
      expect(find.text('356789012345678: this unit was sold on another memo. Pick another unit.'), findsOneWidget);
      await tester.ensureVisible(find.text('Fix it in a new sale'));
      await tester.tap(find.text('Fix it in a new sale'));
      await settleApp(tester);

      final container = containerOf(tester);
      expect(container.read(outboxProvider).isEmpty, isTrue);
      expect(find.text('New sale'), findsWidgets, reason: 'the POS is open');
      expect(find.text('Samsung Galaxy A35'), findsOneWidget, reason: 'with the cart it was made from');
      expect(container.read(memoNumbersProvider).take(), 'INV-A-7', reason: 'its own number comes back first, in today\'s style');
    });

    testWidgets('signing out waits until the phone has sent everything', (tester) async {
      final router = await pumpRoutedApp(tester, routes: salesRoutes(), prefs: {'outbox.u1': waiting()});
      router.go('/more');
      await settleApp(tester);
      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await settleApp(tester);

      expect(find.text('Send these first'), findsOneWidget);
      expect(find.text('Sign out of this device?'), findsNothing);
      expect(containerOf(tester).read(sessionProvider).status, SessionStatus.ready);
      expect(router.routerDelegate.currentConfiguration.uri.path, '/more');
    });
  });
}
