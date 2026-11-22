// Taking stock off the shelf, and finding the items that are kept that way.
//
// For a serial-tracked item one serial is one unit, and the server only takes
// back a serial it holds unsold (`assertSerialsRemovable`). Scanning was the
// only way to name those units, which is no help when the box is already in a
// customer's hands — so the sheet lists what is in stock and lets a shop tick
// it off. The Items tab filters by the same distinction: units chased by IMEI,
// or stock kept as a plain count.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/utils/json.dart';
import 'package:store_management_app/core/widgets/filters.dart';
import 'package:store_management_app/core/widgets/serial_sheet.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/features/items/items_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

Map<String, Object?> _serial(String no, {String status = 'in_stock'}) => {
      'serialNo': no,
      'isSold': status == 'sold',
      'status': status,
      'purchasePrice': 30000,
    };

/// A serial-tracked item with two units on the shelf and one already sold.
Map<String, Object Function(RequestOptions)> _routes({List<Json> posted = const []}) {
  final body = posted;
  return {
    ...routes(),
    '/items/i3': (_) {
      final detail = Map<String, Object?>.from(itemDetail()['data'] as Map);
      detail['serialNoTracking'] = true;
      detail['currentStock'] = 2;
      detail['serialNumbers'] = [_serial('SN-A1'), _serial('SN-A2'), _serial('SN-SOLD', status: 'sold')];
      return {'data': detail};
    },
    '/items/i3/stock-adjustments': (options) {
      body.add((options.data as Map).cast<String, Object?>());
      return {'data': {'previousStock': 2, 'newStock': 0, 'change': -2}};
    },
  };
}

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

Future<void> _pumpItems(WidgetTester tester, List<Object> overrides) async {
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
        home: const ItemsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

/// Open the sheet and switch it to taking stock off the shelf.
Future<void> _openReduce(WidgetTester tester) async {
  await _tap(tester, find.text('Adjust stock'));
  await _tap(tester, find.text('Reduce'));
}

void main() {
  group('reducing a serial-tracked item', () {
    testWidgets('offers the units in stock instead of only a scanner', (tester) async {
      await _pumpDetail(tester, await baseOverrides(_routes()));
      await _openReduce(tester);

      // The shelf, not a blank field: the count says what there is to pick.
      expect(find.text('Choose from 2 in stock'), findsOneWidget);
      expect(find.text('Pick the units leaving the shelf.'), findsOneWidget);
    });

    testWidgets('ticking the whole shelf sends those serials, not a bare count', (tester) async {
      final posted = <Json>[];
      await _pumpDetail(tester, await baseOverrides(_routes(posted: posted)));
      await _openReduce(tester);

      await _tap(tester, find.text('Choose from 2 in stock'));
      // The sold unit is not on the shelf, so it is not on offer.
      expect(find.widgetWithText(CheckboxListTile, 'SN-A1'), findsOneWidget);
      expect(find.text('SN-SOLD'), findsNothing);

      await _tap(tester, find.text('Select all (2)'));
      await _tap(tester, find.text('Remove 2 serials'));

      expect(find.text('2 of 2 selected'), findsOneWidget);
      // Behind a count, not spelled out: a chip per serial pushed the sheet's
      // own controls off the screen once a shelf ran to dozens.
      expect(find.byType(SerialSummaryRow), findsOneWidget);
      expect(find.byType(InputChip), findsNothing);

      await _tap(tester, find.widgetWithText(FilledButton, 'Reduce stock'));

      expect(posted, hasLength(1));
      expect(posted.single['mode'], 'reduce');
      expect(posted.single['quantity'], 2);
      expect(posted.single['serialNumbers'], ['SN-A1', 'SN-A2']);
    });

    testWidgets('switching back to adding forgets the units picked to remove', (tester) async {
      // They name units already on the shelf; an addition would be refused as
      // a duplicate serial.
      await _pumpDetail(tester, await baseOverrides(_routes()));
      await _openReduce(tester);
      await _tap(tester, find.text('Choose from 2 in stock'));
      await _tap(tester, find.text('Select all (2)'));
      await _tap(tester, find.text('Remove 2 serials'));
      expect(find.text('2 of 2 selected'), findsOneWidget);

      await _tap(tester, find.text('Add'));
      expect(find.text('0 serial(s) = quantity'), findsOneWidget);
      expect(find.widgetWithText(InputChip, 'SN-A1'), findsNothing);
    });
  });

  group('the Items tab', () {
    tearDown(() => demoCatalogItems = const []);

    testWidgets('filters to the items kept serial by serial, and to the rest', (tester) async {
      demoCatalogItems = [
        for (final row in items())
          {...row, 'serialNoTracking': row['id'] == 'i1' || row['id'] == 'i3'},
      ];
      await _pumpItems(tester, [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]);

      expect(find.textContaining('7 products'), findsOneWidget);
      expect(find.widgetWithText(FilterPill, 'Tracking', skipOffstage: false), findsOneWidget);

      await _tap(tester, find.widgetWithText(FilterPill, 'Tracking', skipOffstage: false));
      await _tap(tester, find.text('Serial numbers'));
      expect(find.textContaining('2 products'), findsOneWidget);
      expect(find.text('Redmi Note 13 (8/256)'), findsOneWidget);
      expect(find.text('JBL Tune 510BT'), findsNothing);

      await _tap(tester, find.widgetWithText(FilterPill, 'Serial numbers', skipOffstage: false));
      await _tap(tester, find.text('Quantity only'));
      expect(find.textContaining('5 products'), findsOneWidget);
      expect(find.text('Redmi Note 13 (8/256)'), findsNothing);
      expect(find.text('JBL Tune 510BT'), findsOneWidget);
    });

    testWidgets('marks the serial-tracked rows, so the filter has a visible reason', (tester) async {
      demoCatalogItems = [
        for (final row in items()) {...row, 'serialNoTracking': row['id'] == 'i1'},
      ];
      await _pumpItems(tester, [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]);
      expect(find.text('Serial'), findsOneWidget);
    });

    testWidgets('services are counted by neither, so the chip stays out of the way', (tester) async {
      demoCatalogItems = items();
      await _pumpItems(tester, [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]);

      await _tap(tester, find.text('Services'));
      expect(find.widgetWithText(FilterPill, 'Tracking'), findsNothing);
      expect(find.widgetWithText(FilterPill, 'Stock'), findsNothing);
    });
  });
}
