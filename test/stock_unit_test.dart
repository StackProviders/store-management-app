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
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/utils/stock.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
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

Future<void> _pumpDetail(WidgetTester tester, List<Object> overrides) async {
  tester.view.physicalSize = const Size(412, 1800);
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
          return child!;
        },
        home: const ItemDetailScreen(id: 'i3'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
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
      // A whole number of boxes drops its decimals.
      expect(stockInPrimaryUnits(cable, 610), '≈ 2 Box');
    });

    test('an empty or negative shelf still reads straight', () {
      expect(stockAmount(cable, 0), '0 meter');
      expect(stockAmount(cable, -45), '-45 meter');
      expect(stockInPrimaryUnits(cable, -610), '≈ -2 Box');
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
}
