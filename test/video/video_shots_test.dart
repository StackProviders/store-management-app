// Screens for the feature tutorial videos (the sibling `mystore-tutorials`
// project, see its PLAYBOOK.md), drawn by the real app in Bangla with a phone shop's demo data and
// saved as 1080x2400 PNGs: the phone the videos show. A tall shot is the same
// screen laid out taller, so a video can scroll it.
//
//   $env:VIDEO_SHOTS = 'C:/Projects/mystore-tutorials/public/shots'; flutter test test/video --plain-name "add item"
//
// Skipped unless VIDEO_SHOTS names the folder to write to. marks.json there
// says where each field and button is, in the shots' pixels.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:store_management_app/app/app_frame.dart';
import 'package:store_management_app/app/router.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/features/auth/app_lock.dart';
import 'package:store_management_app/l10n/l10n.dart';

import '../screens/fixtures.dart';
import '../screens/harness.dart';

final _out = Platform.environment['VIDEO_SHOTS'];

/// VIDEO_DARK=1 makes the same shots in dark mode.
final _dark = Platform.environment['VIDEO_DARK'] == '1';

/// The light palette with darker hairlines and firmer card shadows. A 1 px field border reads on a phone,
/// but fades to nothing once the screen is scaled into a video and compressed (the user saw borderless,
/// pale fields), so the video shows the same design a little crisper than the app.
final _videoPalette = AppPalette(
  canvas: const Color(0xFFE4ECE8), // a shade darker than the app's, so white cards and fields stand off it
  card: AppPalette.light.card,
  cardRaised: AppPalette.light.cardRaised,
  field: AppPalette.light.field,
  hairline: const Color(0xFFC3CEC9),
  muted: AppPalette.light.muted,
  subtle: AppPalette.light.subtle,
  hero: AppPalette.light.hero,
  heroForeground: AppPalette.light.heroForeground,
  shadow: AppPalette.light.shadow,
  cardShadow: const [
    BoxShadow(color: Color(0x1C0F2A20), blurRadius: 16, offset: Offset(0, 5)),
    BoxShadow(color: Color(0x120F2A20), blurRadius: 3, offset: Offset(0, 1)),
  ],
);

/// The dark palette with brighter hairlines, for the same reason.
final _videoPaletteDark = AppPalette(
  canvas: AppPalette.dark.canvas,
  card: AppPalette.dark.card,
  cardRaised: AppPalette.dark.cardRaised,
  field: AppPalette.dark.field,
  hairline: const Color(0xFF3E5048),
  muted: AppPalette.dark.muted,
  subtle: AppPalette.dark.subtle,
  hero: AppPalette.dark.hero,
  heroForeground: AppPalette.dark.heroForeground,
  shadow: AppPalette.dark.shadow,
  cardShadow: AppPalette.dark.cardShadow,
);
const _ratio = 2.625; // 1080 px across, as on a 420 dpi phone

// A phone shop's units, as the server makes them for a new electronics shop (lib/shop-profile.ts).
const _pcs = {'id': 'u1', 'fullName': 'পিস', 'shortName': 'পিস'};
const _box = {'id': 'u2', 'fullName': 'বক্স', 'shortName': 'বক্স'};
const _set = {'id': 'u3', 'fullName': 'সেট', 'shortName': 'সেট'};

/// The demo shop of the videos (mystore-videos/tools/seed-demo.mjs).
List<Map<String, Object?>> _items() => [
      for (final (i, name, sale, cost, stock, code, serial) in [
        (1, 'Anker 33W Charger', 1650, 1200, 14, '8901001', false),
        (2, 'JBL Tune 510BT হেডফোন', 5200, 4300, 6, '8901003', false),
        (3, 'Realme C67 (8/128)', 19990, 17800, 4, null, true),
        (4, 'Redmi Note 13 (8/128)', 24500, 22000, 1, null, true),
        (5, 'Samsung Galaxy A35 (8/256)', 38900, 35500, 3, null, true),
        (6, 'Smart Watch T800', 1850, 1350, 1, '8901007', false),
        (7, 'Tecno Spark 20 (8/256)', 15990, 14200, 2, null, true),
        (8, 'Type-C ডাটা ক্যাবল', 350, 180, 40, '8901002', false),
        (9, 'Vivo Y28 (6/128)', 17500, 15600, 3, null, true),
        (10, 'Xiaomi 20000mAh পাওয়ার ব্যাংক', 2950, 2400, 9, '8901004', false),
        (11, 'টেম্পারড গ্লাস', 250, 70, 60, '8901005', false),
        (12, 'সিলিকন ব্যাক কভার', 300, 110, 45, '8901006', false),
      ])
        {
          'id': 'd$i',
          'name': name,
          'itemCode': code,
          'type': 'product',
          'status': 'active',
          'salePrice': sale,
          'purchasePrice': cost,
          'currentStock': stock,
          'minStockAlert': serial ? 1 : 2,
          'stockManagement': true,
          'serialNoTracking': serial,
          if (serial) 'availableSerialCount': stock,
          'unitId': 'u1',
          'unit': _pcs,
          'images': <String>[],
        },
    ];

/// The products the videos add.
const _earphone = {
  'id': 'd20',
  'name': 'Oraimo Earphone',
  'itemCode': '8901008',
  'type': 'product',
  'status': 'active',
  'salePrice': 450,
  'purchasePrice': 300,
  'currentStock': 20,
  'minStockAlert': 5,
  'stockManagement': true,
  'unitId': 'u1',
  'unit': _pcs,
  'images': <String>[],
};
const _cable = {
  'id': 'd21',
  'name': 'Baseus Type-C ক্যাবল',
  'itemCode': '8901009',
  'type': 'product',
  'status': 'active',
  'salePrice': 1500,
  'purchasePrice': 1000,
  'currentStock': 50,
  'minStockAlert': 10,
  'stockManagement': true,
  'unitId': 'u2',
  'unit': _box,
  'secondaryUnitId': 'u1',
  'secondaryUnit': _pcs,
  'conversionRate': 10,
  'images': <String>[],
};

class _Catalog extends CatalogController {
  @override
  CatalogState build() => CatalogState(
        items: _items().map(Item.fromJson).toList(),
        units: [_pcs, _box, _set].map(Unit.fromJson).toList(),
        loaded: true,
        lastSyncedAt: DateTime.now().subtract(const Duration(minutes: 2)),
      );
}

/// A phone shop: serials and warranty on, none of a pharmacy's or grocer's extras.
final _shop = StoreContext(
  id: 's1',
  name: 'রহমান মোবাইল হাউস',
  role: 'owner',
  memberId: 'm1',
  permissions: ownerPermissions(),
  viewPurchasePrice: true,
  manageAllSales: true,
  itemSettings: ItemSettings.fromJson({
    'taxRate': false,
    'warranty': {'enabled': true},
  }),
  modules: const {'serial', 'warranty', 'dualUnit', 'variants', 'emi', 'barcodeLabel', 'quickSale', 'photoSearch'},
);

Map<String, Object Function(RequestOptions)> _routes() => {
      ...routes(),
      '/items': (_) => page(_items()),
      '/items/count': (_) => {'data': {'count': 12}},
      for (final item in [_earphone, _cable]) ...{
        '/items/${item['id']}': (_) => {'data': item},
        '/items/${item['id']}/transactions': (_) => {'data': <Object>[]},
      },
      '/units': (_) => {'data': [_pcs, _box, _set]},
    };

Future<GoRouter> _pump(WidgetTester tester, GlobalKey key, String location, {Map<String, Object> prefs = const {}}) async {
  tester.view.devicePixelRatio = _ratio;
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.padding = const FakeViewPadding(top: 26 * _ratio, bottom: 18 * _ratio);
  tester.view.viewPadding = const FakeViewPadding(top: 26 * _ratio, bottom: 18 * _ratio);
  addTearDown(tester.view.reset);
  setMoneyLanguage('bn');
  setDateLanguage('bn');
  final overrides = [
    ...await baseOverrides(_routes(), store: _shop, prefs: prefs),
    catalogProvider.overrideWith(_Catalog.new),
    appLockProvider.overrideWith(FakeUnlocked.new),
  ];
  late GoRouter router;
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: RepaintBoundary(
        key: key,
        child: Consumer(builder: (context, ref, _) {
          router = ref.watch(routerProvider);
          return MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: _dark ? buildTheme(Brightness.dark, paletteOverride: _videoPaletteDark) : buildTheme(Brightness.light, paletteOverride: _videoPalette),
            locale: const Locale('bn'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
            builder: (context, child) {
              setCurrentL10n(context.l10n);
              return AppSystemUi(child: AppFrame(child: child!));
            },
          );
        }),
      ),
    ),
  );
  router.go(location);
  await settleApp(tester);
  return router;
}

/// Writes the screen as `<name>.png`, laid out [height] pixels tall first when given
/// (taller than the phone: every field is built, and a video can scroll it).
///
/// [marks] are things a video points at, saved to `marks.json` as
/// `{shot: {mark: [left, top, width, height]}}` in the shot's pixels.
Future<void> _shot(WidgetTester tester, GlobalKey key, String name, {double? height, Map<String, Finder> marks = const {}}) async {
  if (height != null) {
    tester.view.physicalSize = Size(1080, height);
    await settleApp(tester);
  }
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final png = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: _ratio);
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  });
  File('$_out/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!);
  _marks[name] = {
    for (final MapEntry(:key, :value) in marks.entries) key: _rect(tester, value),
  };
}

/// Where in the shot [finder]'s first match is, or null when it finds nothing (marks.json shows what to fix).
List<int>? _rect(WidgetTester tester, Finder finder) {
  final found = finder.evaluate();
  if (found.isEmpty) return null;
  final r = tester.getRect(find.byElementPredicate((e) => e == found.first));
  return [for (final v in [r.left, r.top, r.width, r.height]) (v * _ratio).round()];
}

final _marks = <String, Map<String, List<int>?>>{};

/// The card a label sits on (the product page's price and stock tiles, a cart line).
Finder _card(String text) => find.ancestor(of: find.text(text), matching: find.byType(Card));

/// The box of the dropdown labelled [label].
Finder _dropdown(String label, {bool last = false}) {
  final dropdowns = find.byWidgetPredicate((w) => w is AppDropdownField && w.label == label);
  return find.descendant(of: last ? dropdowns.last : dropdowns.first, matching: find.byType(InputDecorator));
}

/// The form field whose label is or starts with [wanted].
Finder _labelled(String wanted) => find.byWidgetPredicate((w) => switch (w) {
      AppTextField(:final label) || MoneyField(:final label) || QtyField(:final label) => label.startsWith(wanted),
      _ => false,
    });

/// Its text box.
Finder _field(String wanted) => find.descendant(of: _labelled(wanted), matching: find.byType(TextField));

/// Opens the dropdown labelled [label] and picks the entry whose value is [value].
Future<void> _pick(WidgetTester tester, String label, String value) async {
  await tester.tap(find.byWidgetPredicate((w) => w is AppDropdownField && w.label == label).first);
  await settleApp(tester);
  await tester.tap(find.byWidgetPredicate((w) => w is DropdownMenuItem && w.value == value).last);
  await settleApp(tester);
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.enterText(_field(label).first, text);
  await tester.pump();
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await initializeDateFormatting('bn'); // Bangla dates, as the app loads them at startup
  });
  tearDownAll(() {
    if (_out != null) File('$_out/marks.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert(_marks));
  });
  final skip = _out == null ? 'set VIDEO_SHOTS to the folder to write to' : null;

  testWidgets('add item', skip: skip != null, (tester) async {
    final key = GlobalKey();
    final router = await _pump(tester, key, '/items');
    await _shot(tester, key, 'add-item/list', marks: {'fab': find.byType(FloatingActionButton)});

    await tester.tap(find.text('পণ্য যোগ'));
    await settleApp(tester);
    await _shot(tester, key, 'add-item/form-empty', marks: {
      'name': _field('নাম'),
      'price': _field('বিক্রির দাম'),
      'stock': _field('শুরুর স্টক'),
      'unit': _dropdown('একক'),
      'more': find.text('আরও তথ্য'),
      'save': find.text('পণ্য তৈরি করুন'),
    });

    await _type(tester, 'নাম', 'Oraimo Earphone');
    await _type(tester, 'বিক্রির দাম', '450');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'add-item/form-name-price');

    await _type(tester, 'শুরুর স্টক', '20');
    await _pick(tester, 'একক', 'u1');
    await _shot(tester, key, 'add-item/form-stock');

    await tester.tap(find.text('আরও তথ্য'));
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 6000); // every field built, to fill them
    await settleApp(tester);
    await _type(tester, 'পণ্যের কোড / বারকোড', '8901008');
    await _type(tester, 'কেনা দাম', '300');
    await _type(tester, 'স্টক কম সতর্কতা', '5');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'add-item/form-more', height: 6000, marks: {
      'code': _field('পণ্যের কোড'),
      'scan': find.descendant(of: _labelled('পণ্যের কোড'), matching: find.byType(IconButton)),
      'cost': _field('কেনা দাম'),
      'alert': _field('স্টক কম সতর্কতা'),
      'more': find.text('আরও তথ্য'),
      'save': find.text('পণ্য তৈরি করুন'),
    });

    router.go('/items/d20');
    await settleApp(tester);
    await _shot(tester, key, 'add-item/item-detail', height: 2400, marks: {'price': _card('বিক্রির দাম'), 'stock': _card('স্টকে আছে')});
  });

  testWidgets('units: box and piece', skip: skip != null, (tester) async {
    final key = GlobalKey();
    final router = await _pump(tester, key, '/items/new');
    await _type(tester, 'নাম', 'Baseus Type-C ক্যাবল');
    await _type(tester, 'বিক্রির দাম', '1500');
    await tester.tap(find.text('আরও তথ্য'));
    await settleApp(tester);
    tester.view.physicalSize = const Size(1080, 6000);
    await settleApp(tester);
    await _shot(tester, key, 'units/form-more', height: 6000);
    await _pick(tester, 'একক', 'u2');
    await _shot(tester, key, 'units/form-unit', height: 6000);
    await _pick(tester, 'দ্বিতীয় একক', 'u1');
    await _type(tester, '১ ', '10');
    FocusManager.instance.primaryFocus?.unfocus();
    await settleApp(tester);
    await _shot(tester, key, 'units/form-conversion', height: 6000, marks: {
      'unit': _dropdown('একক', last: true),
      'second': _dropdown('দ্বিতীয় একক'),
      'rate': _field('১ '),
      'price': _field('বিক্রির দাম'),
      'stockIn': find.text('যে এককে স্টক লিখবেন'),
    });

    router.go('/items/d21');
    await settleApp(tester);
    await _shot(tester, key, 'units/item-detail', height: 2400, marks: {'price': _card('বিক্রির দাম'), 'stock': _card('স্টকে আছে')});
  });

  testWidgets('units: selling by the box or the piece', skip: skip != null, (tester) async {
    final key = GlobalKey();
    final draft = {
      'draft.pos.s1': jsonEncode({
        'v': 1,
        'party': null,
        'walkIn': {'name': '', 'phone': '', 'address': ''},
        'discount': 0,
        'lines': [
          {'item': _cable, 'quantity': 1, 'unitPrice': 1500, 'useSecondaryUnit': false, 'serials': <String>[]},
        ],
      }),
    };
    await _pump(tester, key, '/pos', prefs: draft);
    await tester.pump(const Duration(seconds: 6)); // the "cart brought back" note goes away
    await settleApp(tester);
    await _shot(tester, key, 'units/pos-box', marks: {'line': _card('Baseus Type-C ক্যাবল'), 'chip': find.byType(ActionChip)});
    await tester.tap(find.widgetWithIcon(ActionChip, AppIcons.swap).first);
    await settleApp(tester);
    await _shot(tester, key, 'units/pos-piece', marks: {'line': _card('Baseus Type-C ক্যাবল'), 'chip': find.byType(ActionChip)});
  });
}
