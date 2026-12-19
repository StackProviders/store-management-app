// Which unit a stock count is in.
//
// The server keeps `currentStock` in the smallest unit, so an item set up as
// "1 Box = 305 meter" holds its stock in meters while its sale price stays per
// Box. Labelling that count with the primary unit turned 121 meters of cable
// into 121 boxes on screen, so the shop read the shelf wrong.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/dates.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/utils/stock.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/features/catalog/catalog_screens.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/features/items/stock_adjust_sheet.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _box = {'id': 'u1', 'fullName': 'Box', 'shortName': 'Box'};
const _meter = {'id': 'u2', 'fullName': 'Meter', 'shortName': 'meter'};

/// Cable: priced by the box, counted by the meter.
Map<String, Object Function(RequestOptions)> _routes() => {
      ...routes(),
      '/items/i3': (_) {
        final detail = Map<String, Object?>.from(itemDetail()['data'] as Map);
        detail['name'] = 'Cat 6 (Black Colar) Outdoor Net Work Cable';
        detail['salePrice'] = 6100;
        detail['currentStock'] = 121;
        detail['serialNoTracking'] = false;
        detail['serialNumbers'] = <Object>[];
        detail['unit'] = _box;
        detail['secondaryUnit'] = _meter;
        detail['conversionRate'] = 305;
        return {'data': detail};
      },
    };

Future<void> _pumpDetail(WidgetTester tester, List<Object> overrides, {Locale? locale}) async {
  tester.view.physicalSize = const Size(412, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        locale: locale,
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        home: const ItemDetailScreen(id: 'i3'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _BanglaUnits extends CatalogController {
  @override
  CatalogState build() => const CatalogState(loaded: true, units: [
        Unit(id: 'u1', fullName: 'পিস', shortName: 'পিস'),
        Unit(id: 'u2', fullName: 'বক্স', shortName: 'বক্স'),
        Unit(id: 'u3', fullName: 'বস্তা', shortName: 'বস্তা'),
        Unit(id: 'u4', fullName: 'Carton', shortName: 'carton'),
      ]);
}

void main() {
  testWidgets("a unit's circle never cuts a Bangla letter in half", (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [...await baseOverrides(const {}), catalogProvider.overrideWith(_BanglaUnits.new)].cast(),
      child: MaterialApp(
        locale: const Locale('bn'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light),
        home: const UnitsScreen(),
      ),
    ));
    await tester.pump();
    final marks = [for (final text in tester.widgetList<Text>(find.descendant(of: find.byType(CircleAvatar), matching: find.byType(Text)))) text.data!];
    expect(marks, ['পিস', 'বক্স', 'বস্তা', 'carton']);
  });

  group('Item.stockUnit', () {
    test('is the secondary unit once a conversion is set', () {
      final item = Item.fromJson({
        'id': 'i1',
        'name': 'Cat 6 cable',
        'currentStock': 121,
        'unit': _box,
        'secondaryUnit': _meter,
        'conversionRate': 305,
      });

      expect(item.hasSecondaryUnit, isTrue);
      expect(item.stockUnit?.shortName, 'meter');
      // The price is still quoted per box.
      expect(item.unit?.shortName, 'Box');
    });

    test('is the primary unit when the item has only one', () {
      final item = Item.fromJson({'id': 'i2', 'name': 'Charger', 'currentStock': 8, 'unit': _box});

      expect(item.hasSecondaryUnit, isFalse);
      expect(item.stockUnit?.shortName, 'Box');
    });

    test('ignores a secondary unit left without a conversion rate', () {
      final item = Item.fromJson({
        'id': 'i3',
        'name': 'Half-set-up cable',
        'currentStock': 4,
        'unit': _box,
        'secondaryUnit': _meter,
      });

      expect(item.hasSecondaryUnit, isFalse);
      expect(item.stockUnit?.shortName, 'Box');
    });

    test('has no unit at all when the item has none', () {
      expect(Item.fromJson({'id': 'i4', 'name': 'Unitless'}).stockUnit, isNull);
    });
  });

  group('reading a two-unit shelf', () {
    final cable = Item.fromJson({
      'id': 'i1',
      'name': 'Cat 6 cable',
      'salePrice': 6100,
      'currentStock': 121,
      'unit': _box,
      'secondaryUnit': _meter,
      'conversionRate': 305,
    });

    test('the count carries the unit it is counted in', () {
      expect(stockAmount(cable, 121), '121 meter');
    });

    test('and what it comes to in the unit the shop reorders by', () {
      // 121 / 305, to the nearest hundredth.
      expect(stockInPrimaryUnits(cable, 121), '≈ 0.4 Box');
      expect(stockInPrimaryUnits(cable, 498), '≈ 1.63 Box');
      // A whole number of boxes drops its decimals, and is exact.
      expect(stockInPrimaryUnits(cable, 610), '= 2 Box');
    });

    test('an empty or negative shelf still reads straight', () {
      expect(stockAmount(cable, 0), '0 meter');
      expect(stockAmount(cable, -45), '-45 meter');
      expect(stockInPrimaryUnits(cable, -610), '= -2 Box');
    });

    test('an amount too small to be a fraction of a box says nothing', () {
      // One metre is 0.003 of a box; "≈ 0 Box" beside it only reads as an
      // error, so the line is left off.
      expect(stockInPrimaryUnits(cable, 1), isNull);
      expect(stockInPrimaryUnits(cable, 0), isNull);
      // Two metres still rounds to 0.01, so it is worth showing.
      expect(stockInPrimaryUnits(cable, 2), '≈ 0.01 Box');
    });

    test('a one-unit item has nothing to convert', () {
      final charger = Item.fromJson({'id': 'i2', 'name': 'Charger', 'currentStock': 8, 'unit': _box});

      expect(stockAmount(charger, 8), '8 Box');
      expect(stockInPrimaryUnits(charger, 8), isNull);
    });

    test('an item with no unit at all is just a number', () {
      final plain = Item.fromJson({'id': 'i3', 'name': 'Unitless', 'currentStock': 3});

      expect(stockAmount(plain, 3), '3');
      expect(stockInPrimaryUnits(plain, 3), isNull);
    });

    test('the secondary price is the one POS charges by the metre', () {
      // 6100 / 305 = 20 exactly.
      expect(cable.secondaryUnitPrice, 20);
    });

    test('a price the shop set itself wins over the division', () {
      final custom = Item.fromJson({
        'id': 'i4',
        'name': 'Cat 6 cable',
        'salePrice': 6100,
        'unit': _box,
        'secondaryUnit': _meter,
        'conversionRate': 305,
        'customFields': {'secondarySalePrice': 25},
      });

      expect(custom.secondaryUnitPrice, 25);
    });

    test('a one-unit item has no secondary price', () {
      expect(Item.fromJson({'id': 'i5', 'name': 'Charger', 'salePrice': 900, 'unit': _box}).secondaryUnitPrice, isNull);
    });
  });

  group('a kg/gm shelf reads in kg', () {
    const kg = {'id': 'u3', 'fullName': 'Kilogram', 'shortName': 'kg'};
    const gm = {'id': 'u4', 'fullName': 'Gram', 'shortName': 'gm'};
    final rice = Item.fromJson({
      'id': 'i6',
      'name': 'Miniket rice',
      'salePrice': 72.5,
      'currentStock': 1500,
      'unit': kg,
      'secondaryUnit': gm,
      'conversionRate': 1000,
    });

    test('from one kg up the count is shown in kg', () {
      expect(stockAmount(rice, 1500), '1.5 kg');
      expect(stockAmount(rice, 1000), '1 kg');
      expect(stockAmount(rice, 25250), '25.25 kg');
      // With the exact grams beside it, where the detail has room.
      expect(stockInCountingUnit(rice, 1500), '= 1,500 gm');
    });

    test('under one kg it stays in grams', () {
      expect(stockAmount(rice, 500), '500 gm');
      expect(stockAmount(rice, 250.5), '250.5 gm');
      expect(stockInCountingUnit(rice, 500), isNull);
    });

    test('a count kg cannot hold exactly is never rounded', () {
      // 1500.5 gm is 1.5005 kg: a thousandth of a kg cannot say it.
      expect(stockAmount(rice, 1500.5), '1,500.5 gm');
      expect(stockInCountingUnit(rice, 1500.5), isNull);
    });

    test('a shortfall reads the same way', () {
      expect(stockAmount(rice, -2000), '-2 kg');
      expect(stockAmount(rice, -200), '-200 gm');
    });

    test('the exact count is always at hand', () {
      expect(exactStockAmount(rice, 1500), '1,500 gm');
    });

    test('cable stays in metres once boxes would be rounded', () {
      final cable = Item.fromJson({
        'id': 'i1',
        'name': 'Cat 6 cable',
        'unit': _box,
        'secondaryUnit': _meter,
        'conversionRate': 305,
      });
      expect(stockAmount(cable, 498), '498 meter');
      expect(stockAmount(cable, 610), '2 Box');
    });
  });

  group('stock typed in either unit', () {
    test('a figure typed in kg is counted in grams', () {
      expect(toCountingUnit(1.5, inPrimary: true, rate: 1000), 1500);
      expect(toCountingUnit(0.25, inPrimary: true, rate: 1000), 250);
      expect(toCountingUnit(1.234, inPrimary: true, rate: 1000), 1234);
    });

    test('a figure typed in grams, or for a one-unit item, is left alone', () {
      expect(toCountingUnit(500, inPrimary: false, rate: 1000), 500);
      expect(toCountingUnit(1.5, inPrimary: true, rate: null), 1.5);
      expect(toCountingUnit(1.5, inPrimary: true, rate: 0), 1.5);
    });

    test('back to kg, and whether kg holds it exactly', () {
      expect(toPrimaryUnit(1500, 1000), 1.5);
      expect(fitsPrimaryUnit(1500, 1000), isTrue);
      expect(fitsPrimaryUnit(1500.5, 1000), isFalse);
      // A dozen of 12: 18 pieces is 1.5 dozen, 13 is not a thousandth-exact dozen.
      expect(fitsPrimaryUnit(18, 12), isTrue);
      expect(fitsPrimaryUnit(13, 12), isFalse);
    });
  });

  group('adjusting a kg/gm shelf', () {
    const kg = {'id': 'u3', 'fullName': 'Kilogram', 'shortName': 'kg'};
    const gm = {'id': 'u4', 'fullName': 'Gram', 'shortName': 'gm'};

    /// Rice: priced by the kg, 2,500.5 gm on the shelf.
    Map<String, Object Function(RequestOptions)> riceRoutes(List<Map<String, Object?>> posted) => {
          ...routes(),
          '/items/i3': (_) {
            final detail = Map<String, Object?>.from(itemDetail()['data'] as Map);
            detail['name'] = 'Miniket rice';
            detail['salePrice'] = 72.5;
            detail['currentStock'] = 2500.5;
            detail['serialNoTracking'] = false;
            detail['serialNumbers'] = <Object>[];
            detail['unit'] = kg;
            detail['secondaryUnit'] = gm;
            detail['conversionRate'] = 1000;
            return {'data': detail};
          },
          '/items/i3/stock-adjustments': (options) {
            posted.add((options.data as Map).cast<String, Object?>());
            return {'data': {'previousStock': 2500.5, 'newStock': 4000.5, 'change': 1500}};
          },
        };

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder.first);
      await tester.pumpAndSettle();
      await tester.tap(finder.first);
      await tester.pumpAndSettle();
    }

    Finder quantityBox() => find.descendant(of: find.byType(StockAdjustSheet), matching: find.byType(TextFormField)).first;

    testWidgets('typed in kg by default, sent in grams', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pumpDetail(tester, await baseOverrides(riceRoutes(posted)));
      await tap(tester, find.text('Adjust stock'));

      // kg is picked, and what 1.5 of it comes to is spelled out.
      expect(find.text('Enter stock in'), findsOneWidget);
      await tester.enterText(quantityBox(), '1.5');
      await tester.pumpAndSettle();
      expect(find.text('= 1,500 gm'), findsOneWidget);

      await tap(tester, find.text('Add stock'));
      expect(posted.single['quantity'], 1500);
    });

    testWidgets('switching to grams retypes the amount', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pumpDetail(tester, await baseOverrides(riceRoutes(posted)));
      await tap(tester, find.text('Adjust stock'));
      await tester.enterText(quantityBox(), '1.5');
      await tester.pumpAndSettle();

      await tap(tester, find.descendant(of: find.byType(StockUnitSwitch), matching: find.text('gm')));
      expect(tester.widget<TextFormField>(quantityBox()).controller!.text, '1500');

      await tap(tester, find.text('Add stock'));
      expect(posted.single['quantity'], 1500);
    });

    testWidgets('"All" takes the exact grams even when kg can only round them', (tester) async {
      final posted = <Map<String, Object?>>[];
      await _pumpDetail(tester, await baseOverrides(riceRoutes(posted)));
      await tap(tester, find.text('Adjust stock'));
      await tap(tester, find.text('Reduce'));

      // 2,500.5 gm is 2.5005 kg: the box shows it rounded, the save does not.
      await tap(tester, find.text('All (2.501)'));
      expect(find.text('= 2,500.5 gm'), findsOneWidget);

      await tap(tester, find.text('Reduce stock'));
      expect(posted.single['quantity'], 2500.5);
    });

    testWidgets('"All" stands on one line with the box, at its height', (tester) async {
      await _pumpDetail(tester, await baseOverrides(riceRoutes([])));
      await tap(tester, find.text('Adjust stock'));
      await tester.enterText(quantityBox(), '1.5');
      await tester.pumpAndSettle();
      final adding = tester.getRect(quantityBox());

      await tap(tester, find.text('Reduce'));
      final box = tester.getRect(quantityBox());
      final all = tester.getRect(find.descendant(of: find.widgetWithText(OutlinedButton, 'All (2.501)'), matching: find.byType(Material)).first);
      expect(all.top, box.top);
      expect(all.bottom, box.bottom);
      expect(all.left - box.right, 8);
      // The box is as tall as on the other side, and still being typed in.
      expect(box.height, adding.height);
      expect(tester.widget<EditableText>(find.descendant(of: quantityBox(), matching: find.byType(EditableText))).focusNode.hasFocus, isTrue);
      // What it comes to is under both, not inside the box's height.
      expect(tester.getRect(find.text('= 1,500 gm')).top, greaterThan(box.bottom));
    });
  });

  testWidgets('item detail counts the shelf in meters and in boxes', (tester) async {
    await _pumpDetail(tester, await baseOverrides(_routes()));

    // The exact length on the reel, and what that is worth in boxes.
    expect(find.text('121 meter'), findsOneWidget);
    expect(find.text('≈ 0.4 Box'), findsOneWidget);
    expect(find.text('121 Box'), findsNothing);

    // The price is per box, with the rate the shop actually cuts at under it.
    expect(find.text('per Box'), findsOneWidget);
    expect(find.text('৳20 per meter'), findsOneWidget);
    expect(find.text('1 Box = 305 meter'), findsOneWidget);
  });

  testWidgets('the rate between the units is all in the shop\'s numerals', (tester) async {
    setMoneyLanguage('bn');
    setDateLanguage('bn');
    addTearDown(() {
      setMoneyLanguage('en');
      setDateLanguage('en');
    });
    await initializeDateFormatting('bn');
    await _pumpDetail(tester, await baseOverrides(_routes()), locale: const Locale('bn'));
    expect(find.text('১ Box = ৩০৫ meter'), findsOneWidget);
  });
}
