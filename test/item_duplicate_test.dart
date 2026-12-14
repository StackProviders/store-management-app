// Duplicating an item, and copying a serial by holding it.
//
// A copy takes the item's prices, unit, photos and the rest, but not what
// belongs to one item only: its code, its stock, its serials. Nor is it put
// online until the shop chooses to.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'finders.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';

/// The Galaxy, tracked by serial with two units in stock, a code and an
/// online listing; a POST to `/items` lands in [created].
Map<String, Object Function(RequestOptions)> _routes(List<Map<String, Object?>> created) {
  Map<String, Object?> galaxy() => {
        ...Map<String, Object?>.from(itemDetail()['data'] as Map),
        'serialNoTracking': true,
        'currentStock': 2,
        'serialNumbers': [
          {'serialNo': 'IMEI-111', 'status': 'in_stock'},
          {'serialNo': 'IMEI-222', 'status': 'in_stock'},
        ],
      };
  return {
    ...routes(),
    '/items/i3': (_) => {'data': galaxy()},
    '/items/i99': (_) => {'data': {...galaxy(), 'id': 'i99', 'itemCode': null, 'serialNumbers': <Object>[]}},
    '/items': (options) {
      if (options.method != 'POST') return page(items());
      created.add((options.data as Map).cast<String, Object?>());
      return {'data': {...galaxy(), 'id': 'i99'}};
    },
  };
}

String _text(Finder field) => (field.evaluate().single.widget as EditableText).controller.text;

void main() {
  testWidgets('holding a serial copies it', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    final router = await pumpRoutedApp(tester, routes: _routes([]), size: const Size(412, 2400));
    unawaited(router.push('/items/i3'));
    await settleApp(tester);

    await tester.longPress(find.text('IMEI-222'));
    await tester.pumpAndSettle();
    expect(copied, ['IMEI-222']);
    expect(find.text('Copied: IMEI-222'), findsOneWidget);
  });

  testWidgets('Duplicate opens a new item filled from this one, without its code, stock or serials', (tester) async {
    final created = <Map<String, Object?>>[];
    final router = await pumpRoutedApp(tester, routes: _routes(created), size: const Size(412, 2400));
    unawaited(router.push('/items/i3'));
    await settleApp(tester);

    await tester.tap(find.byTooltip('Duplicate'));
    await settleApp(tester);
    expect(_text(fieldWithLabel('Name')), 'Samsung Galaxy A35 (copy)');
    expect(_text(fieldWithLabel('Item code / barcode')), isEmpty);

    final create = find.widgetWithText(FilledButton, 'Create item');
    await tester.ensureVisible(create);
    await tester.pumpAndSettle();
    await tester.tap(create);
    await settleApp(tester);

    final body = created.single;
    expect(body['name'], 'Samsung Galaxy A35 (copy)');
    expect(body['salePrice'], 38900);
    expect(body['purchasePrice'], 31898);
    expect(body['categoryIds'], ['c1']);
    expect(body['itemCode'], isNull);
    expect(body['serialNoTracking'], isTrue);
    expect(body['serialNumbers'], isEmpty);
    expect(body['publishOnline'], isFalse);
  });

  // NEXT_TASKS ৫: a new item by a name the shop already has, in other words.
  testWidgets('a new item named like one the shop has offers that one and creates nothing', (tester) async {
    demoCatalogItems = items();
    addTearDown(() => demoCatalogItems = const []);
    final created = <Map<String, Object?>>[];
    final router = await pumpRoutedApp(tester, routes: _routes(created), size: const Size(412, 2400));
    unawaited(router.push('/items/new'));
    await settleApp(tester);

    await tester.enterText(fieldWithLabel('Name'), 'a35 samsung galaxy');
    await tester.enterText(fieldWithLabel('Sale price'), '100');
    final create = find.widgetWithText(FilledButton, 'Create item');
    await tester.ensureVisible(create);
    await tester.pumpAndSettle();
    await tester.tap(create);
    await settleApp(tester);

    expect(find.text('This item is already in your Items'), findsOneWidget);
    await tester.tap(find.text('Use this item'));
    await settleApp(tester);

    expect(created, isEmpty);
    expect(router.routerDelegate.currentConfiguration.matches.last.matchedLocation, '/items/i3', reason: 'its page opens instead');
  });

  testWidgets('no Duplicate for a role that cannot add items', (tester) async {
    final router = await pumpRoutedApp(tester, routes: _routes([]), size: const Size(412, 2400), store: demoStore(owner: false, canAddItems: false));
    unawaited(router.push('/items/i3'));
    await settleApp(tester);
    expect(find.byTooltip('Duplicate'), findsNothing);
  });
}
