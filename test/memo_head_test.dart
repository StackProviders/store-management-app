// NEXT_TASKS ৫৪ and ৫৫: in the memo settings the owner breaks the heading's
// lines with Enter, says which text goes on top, and picks pictures of what
// the shop sells with names of their own; all of it goes to the server.
// (How it prints: pdf_test.dart.)
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/icons.dart';
import 'package:store_management_app/core/memo_goods.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/pdf/invoice_pdf.dart';
import 'package:store_management_app/core/pdf/pdf_kit.dart';
import 'package:store_management_app/core/shop_types.dart';
import 'package:store_management_app/features/store/memo_goods_editor.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

final _puts = <Map<String, Object?>>[];

/// An electronics shop, as `GET /stores/current` sends it to its owner.
const _shop = {
  'store': {'id': 's1', 'name': 'Rahman Mobile House'},
  'role': 'owner',
  'permissions': {
    'organization': ['read', 'update'],
    'sales': ['read'],
  },
  'shopProfile': {'type': 'electronics'},
  'modules': <String>[],
};

Future<void> _open(WidgetTester tester, {Map<String, Object?> saved = const {}, Size size = const Size(412, 4800)}) async {
  _puts.clear();
  final router = await pumpRoutedApp(
    tester,
    size: size,
    store: StoreContext.fromJson(_shop),
    routes: {
      ...routes(),
      '/stores/current': (_) => {'data': _shop},
      '/invoice-settings': (options) {
        if (options.method == 'PUT') _puts.add((options.data as Map).cast());
        return {'data': options.method == 'PUT' ? options.data as Object : saved};
      },
      '/invoice-settings/templates': (_) => {'data': <Object>[]},
    },
  );
  unawaited(router.push('/invoice-settings'));
  await settleApp(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder.first);
  await settleApp(tester);
}

/// The whole set, open.
Finder get _picker => find.ancestor(of: find.text('Done'), matching: find.byType(SizedBox)).last;
Finder _tile(String name) => find.bySemanticsLabel(name);

Finder _name(String text) => find.descendant(of: find.byType(MemoGoodsEditor), matching: find.widgetWithText(TextField, text));

List<Object?> _goodsSent() => [for (final good in _puts.last['goods']! as List) '${(good as Map)['icon']}:${good['name']}'];

void main() {
  // The live preview asks the phone to draw the PDF; there is no phone here.
  const printing = MethodChannel('net.nfet.printing');
  setUpAll(() async {
    await loadAppFonts();
    await PdfKit.load();
    await loadMemoAssets();
  });
  setUp(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(printing, (_) async => 1));
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(printing, null));

  test('every picture can be drawn, has both names within the limit, and no key twice', () {
    expect({for (final good in MemoGood.all) good.key}.length, MemoGood.all.length);
    for (final good in MemoGood.all) {
      expect(good.key, matches(RegExp(r'^[a-z][a-z0-9_]{0,29}$')));
      for (final name in [good.bn, good.en]) {
        expect(name.length, inInclusiveRange(1, InvoiceGood.maxName), reason: good.key);
      }
      final bounds = memoGoodPath(good).getBounds();
      expect(bounds.longestSide, inInclusiveRange(120, 256), reason: '${good.key} $bounds');
      expect(bounds.left >= 0 && bounds.top >= 0 && bounds.right <= 256 && bounds.bottom <= 256, isTrue, reason: '${good.key} $bounds');
    }
    // Every kind of shop has enough of its own for a full row, or the general ones.
    for (final type in ShopTypeId.values.where((t) => t != ShopTypeId.other && t != ShopTypeId.paddy)) {
      expect(MemoGood.all.where((good) => good.types.contains(type)).length, greaterThan(InvoiceGood.max), reason: type.name);
    }
  });

  testWidgets('line breaks and which text is on top are saved', (tester) async {
    await _open(tester, saved: {'tagline': 'TV, fridge', 'storeAddress': 'Bogura'});
    await tester.enterText(find.widgetWithText(TextField, 'TV, fridge'), 'TV, fridge\nand fans');
    await settleApp(tester);
    await _tap(tester, find.descendant(of: find.byType(SegmentedButton<bool>), matching: find.text('Address')));
    await _tap(tester, find.text('Save settings'));
    expect(_puts.single['tagline'], 'TV, fridge\nand fans');
    expect(_puts.single['headFirst'], 'address');
    expect(_puts.single['goods'], isEmpty);
  });

  testWidgets('pictures: picked, renamed, put in order, taken off, up to eight', (tester) async {
    await _open(tester);
    await _tap(tester, find.text('Choose pictures'));
    // An electronics shop's own first.
    expect(find.text('For your kind of shop'), findsOneWidget);
    expect(tester.getTopLeft(_tile('Router').first).dy, lessThan(tester.getTopLeft(_tile('Rice').first).dy));

    for (final name in ['Router', 'Mobile', 'TV', 'Fan']) {
      await _tap(tester, _tile(name));
    }
    expect(find.text('4 of 8'), findsWidgets);
    await _tap(tester, _tile('TV')); // off again
    await _tap(tester, find.text('Done'));

    expect(_name('Router'), findsOneWidget);
    expect(_name('TV'), findsNothing);
    await tester.enterText(_name('Mobile'), 'মোবাইল ও এক্সেসরিজ');
    await settleApp(tester);
    // A name wiped out prints the picture's own.
    await tester.enterText(_name('Fan'), '');
    await settleApp(tester);

    // Mobile above Router.
    final grips = find.descendant(of: find.byType(MemoGoodsEditor), matching: find.byIcon(AppIcons.sort));
    final gesture = await tester.startGesture(tester.getCenter(grips.at(1)));
    for (var i = 0; i < 9; i++) {
      await gesture.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await settleApp(tester);

    await _tap(tester, find.text('Save settings'));
    expect(_goodsSent(), ['mobile:মোবাইল ও এক্সেসরিজ', 'router:Router', 'fan:Fan']);
    expect(tester.takeException(), isNull);

    // Taking one off, and the limit.
    await _tap(tester, find.byTooltip('Remove: Router'));
    await _tap(tester, find.textContaining('Choose pictures'));
    for (final name in ['Router', 'ONU', 'Laptop', 'TV', 'CCTV', 'Battery', 'Charger']) {
      await _tap(tester, _tile(name));
    }
    expect(find.text('8 of 8'), findsWidgets);
    expect(find.textContaining('You can have up to 8'), findsOneWidget);
    await _tap(tester, find.text('Done'));
    await _tap(tester, find.text('Save settings'));
    expect(_goodsSent(), hasLength(8));
    // What was renamed before keeps its name.
    expect(_goodsSent().take(3), ['mobile:মোবাইল ও এক্সেসরিজ', 'fan:Fan', 'router:Router']);
    expect(_goodsSent(), isNot(contains('charger:Charger')));
  });

  testWidgets('a picture is found by typing; closing the set changes nothing', (tester) async {
    await _open(tester, saved: {
      'goods': [
        {'icon': 'router', 'name': 'Wi-Fi'},
        {'icon': 'from_a_newer_app', 'name': 'Drone'},
      ],
    });
    // A picture this app does not have keeps its place and name.
    expect(_name('Drone'), findsOneWidget);
    await _tap(tester, find.textContaining('Choose pictures'));
    await tester.enterText(find.descendant(of: _picker, matching: find.byType(TextField)), 'সিমেন্ট');
    await tester.pump(const Duration(milliseconds: 400));
    await settleApp(tester);
    expect(_tile('Cement'), findsOneWidget);
    expect(_tile('Router'), findsNothing);
    await _tap(tester, _tile('Cement'));
    await tester.tapAt(const Offset(200, 10));
    await settleApp(tester);
    expect(_name('Cement'), findsNothing);

    await _tap(tester, find.byTooltip('Remove: Wi-Fi'));
    await _tap(tester, find.text('Save settings'));
    expect(_goodsSent(), ['from_a_newer_app:Drone']);
  });

  testWidgets('a name stops at the length the server takes, counted as it counts', (tester) async {
    await _open(tester, saved: {
      'goods': [
        {'icon': 'router', 'name': 'Router'},
      ],
    });
    await tester.enterText(_name('Router'), 'ক' * InvoiceGood.maxName);
    await settleApp(tester);
    await tester.enterText(_name('ক' * InvoiceGood.maxName), 'ক' * (InvoiceGood.maxName + 1));
    await settleApp(tester);
    expect(_name('ক' * InvoiceGood.maxName), findsOneWidget);
  });
}
