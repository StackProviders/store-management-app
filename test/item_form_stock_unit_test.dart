// Typing an item's stock in the unit the shop thinks in.
//
// Stock is counted in the smallest unit (rice in grams once "1 kg = 1000 gm"
// is set), but nobody weighs out 1,500 gm in their head: the form takes
// opening stock and the low-stock alert in kg by default, says what that comes
// to in grams, and saves grams — or takes grams straight, at a tap.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/features/items/item_form_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'finders.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _kg = {'id': 'u3', 'fullName': 'Kilogram', 'shortName': 'kg'};
const _gm = {'id': 'u4', 'fullName': 'Gram', 'shortName': 'gm'};

/// A catalog that knows the two units, so the form's dropdowns can show them.
class _UnitsCatalog extends CatalogController {
  @override
  CatalogState build() => CatalogState(
        units: [Unit.fromJson(_kg), Unit.fromJson(_gm)],
        loaded: true,
        lastSyncedAt: DateTime.now().subtract(const Duration(minutes: 2)),
      );
}

/// Rice kept by the gram: [opening] and [alert] are what the server holds.
Map<String, Object Function(RequestOptions)> _routes(List<Map<String, Object?>> saved, {num opening = 1500, num alert = 200}) => {
      ...routes(),
      '/items/i3': (options) {
        if (options.method == 'PATCH') {
          saved.add((options.data as Map).cast<String, Object?>());
          return {'data': {'id': 'i3'}};
        }
        final detail = Map<String, Object?>.from(itemDetail()['data'] as Map);
        detail['name'] = 'Miniket rice';
        detail['type'] = 'product';
        detail['salePrice'] = 72.5;
        detail['stockManagement'] = true;
        detail['serialNoTracking'] = false;
        detail['serialNumbers'] = <Object>[];
        detail['images'] = <Object>[];
        detail['openingStock'] = opening;
        detail['currentStock'] = opening;
        detail['minStockAlert'] = alert;
        detail['unitId'] = 'u3';
        detail['secondaryUnitId'] = 'u4';
        detail['unit'] = _kg;
        detail['secondaryUnit'] = _gm;
        detail['conversionRate'] = 1000;
        return {'data': detail};
      },
    };

Future<void> _pumpEdit(WidgetTester tester, List<Object> overrides) async {
  tester.view.physicalSize = const Size(412, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(body: TextButton(onPressed: () => context.push('/edit'), child: const Text('open'))),
      ),
      GoRoute(path: '/edit', builder: (_, _) => const ItemFormScreen(editId: 'i3')),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [...overrides, catalogProvider.overrideWith(_UnitsCatalog.new)].cast(),
      child: MaterialApp.router(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return child!;
        },
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

String _text(Finder field) => (field.evaluate().single.widget as EditableText).controller.text;

Future<void> _save(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Save changes');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('stock the server keeps in grams opens in kg', (tester) async {
    await _pumpEdit(tester, await baseOverrides(_routes([])));

    expect(find.byType(StockUnitSwitch), findsOneWidget);
    expect(_text(fieldWithLabel('Opening stock')), '1.5');
    expect(_text(fieldWithLabel('Low stock alert at')), '0.2');
    // What each comes to in the unit the shelf is counted in.
    expect(find.text('= 1,500 gm'), findsOneWidget);
    expect(find.text('= 200 gm'), findsOneWidget);
  });

  testWidgets('a figure typed in kg is saved in grams', (tester) async {
    final saved = <Map<String, Object?>>[];
    await _pumpEdit(tester, await baseOverrides(_routes(saved)));

    await tester.enterText(fieldWithLabel('Opening stock'), '2.25');
    await tester.pumpAndSettle();
    expect(find.text('= 2,250 gm'), findsOneWidget);

    await _save(tester);
    expect(saved.single['openingStock'], 2250);
    expect(saved.single['minStockAlert'], 200);
  });

  testWidgets('switching to grams retypes both boxes and saves the same', (tester) async {
    final saved = <Map<String, Object?>>[];
    await _pumpEdit(tester, await baseOverrides(_routes(saved)));

    final gm = find.descendant(of: find.byType(StockUnitSwitch), matching: find.text('gm'));
    await tester.ensureVisible(gm);
    await tester.tap(gm);
    await tester.pumpAndSettle();
    expect(_text(fieldWithLabel('Opening stock')), '1500');
    expect(_text(fieldWithLabel('Low stock alert at')), '200');

    await tester.enterText(fieldWithLabel('Opening stock'), '1750.5');
    await _save(tester);
    expect(saved.single['openingStock'], 1750.5);
    expect(saved.single['minStockAlert'], 200);
  });

  testWidgets('a count only grams can hold opens in grams', (tester) async {
    await _pumpEdit(tester, await baseOverrides(_routes([], opening: 1500.5)));

    // 1.5005 kg cannot be typed to a thousandth, so the exact grams show.
    expect(_text(fieldWithLabel('Opening stock')), '1500.5');
    expect(find.textContaining(RegExp(r'^= ')), findsNothing);
  });
}
