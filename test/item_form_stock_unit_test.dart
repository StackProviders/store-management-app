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

Future<void> _pumpEdit(WidgetTester tester, List<Object> overrides, {ItemFormScreen form = const ItemFormScreen(editId: 'i3')}) async {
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
      GoRoute(path: '/edit', builder: (_, _) => form),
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

    // One for the prices, one for the stock.
    expect(find.byType(StockUnitSwitch), findsNWidgets(2));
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

    final gm = find.descendant(of: find.byType(StockUnitSwitch).last, matching: find.text('gm'));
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
    expect(find.textContaining(RegExp(r'^= [0-9,.]+ gm')), findsNothing);
  });

  group('a second unit, in a shop with Two units off', () {
    /// The rice kept in kg only, in an electronics shop.
    Future<List<Object?>> open(WidgetTester tester, {String? role, Set<String> modules = const {}}) async {
      final switched = <Object?>[];
      final base = demoStore(role: role);
      await _pumpEdit(
        tester,
        await baseOverrides(
          {
            ..._routes([]),
            '/items/i3': (_) {
              final detail = Map<String, Object?>.from((_routes([])['/items/i3']!(RequestOptions()) as Map)['data'] as Map);
              return {'data': detail..['secondaryUnitId'] = null..['secondaryUnit'] = null..['conversionRate'] = null};
            },
            '/stores/current/shop-profile': (options) {
              switched.add(options.data);
              return {'data': <String, Object>{}};
            },
            '/stores/current': (_) => {
                  'data': {
                    'store': {'id': 's1', 'name': 'Shakib Electronics'},
                    'member': {'id': 'm1', 'role': 'owner'},
                    'permissions': ownerPermissions(),
                    'modules': ['dualUnit'],
                  },
                },
          },
          store: StoreContext(
            id: base.id,
            name: base.name,
            role: base.role,
            memberId: base.memberId,
            permissions: {...base.permissions, 'items': ['read', 'create', 'update']},
            viewPurchasePrice: true,
            manageAllSales: true,
            itemSettings: base.itemSettings,
            modules: modules,
          ),
        ),
      );
      return switched;
    }

    final add = find.text('Secondary unit (1 box = 12 pcs)');
    final box = find.widgetWithText(AppDropdownField<String?>, 'Secondary unit');

    testWidgets('is one tap away on the form, and stays on for the shop', (tester) async {
      final switched = await open(tester);
      await tester.enterText(fieldWithLabel('Name'), 'Copper wire');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(switched.single, {'module': {'id': 'dualUnit', 'on': true}});
      expect(add, findsNothing);
      expect(box, findsOneWidget);
      // What was typed is still there.
      expect(_text(fieldWithLabel('Name')), 'Copper wire');
    });

    testWidgets('is there for someone who may not change the shop, for this item', (tester) async {
      final switched = await open(tester, role: 'seller');
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(switched, isEmpty);
      expect(box, findsOneWidget);
    });

    testWidgets('needs no button where the shop has it on', (tester) async {
      await open(tester, modules: {'dualUnit'});
      expect(add, findsNothing);
      expect(box, findsOneWidget);
    });
  });

  testWidgets('a new item takes both units right under its opening stock', (tester) async {
    final saved = <Map<String, Object?>>[];
    await _pumpEdit(
      tester,
      await baseOverrides({
        ...routes(),
        '/items': (options) {
          if (options.method == 'POST') saved.add((options.data as Map).cast<String, Object?>());
          return {'data': {'id': 'i9'}};
        },
      }),
      form: const ItemFormScreen(),
    );
    Future<void> pick(String label, String unit) async {
      await tester.tap(find.widgetWithText(AppDropdownField<String?>, label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(unit).last);
      await tester.pumpAndSettle();
    }

    await tester.enterText(fieldWithLabel('Name'), 'Rice');
    await tester.enterText(fieldWithLabel('Sale price'), '70');
    // More details stays closed all along.
    await tester.tap(find.text('Secondary unit (1 box = 12 pcs)'));
    await tester.pumpAndSettle();
    expect(find.text('Pick the first unit above'), findsOneWidget);
    await pick('Unit', 'kg');
    await pick('Secondary unit', 'gm');
    await tester.enterText(fieldWithLabel('1 kg = how many gm?'), '1000');
    await tester.pumpAndSettle();
    // The price switch came in above; the cursor stayed where it was.
    expect(tester.widget<EditableText>(fieldWithLabel('1 kg = how many gm?')).focusNode.hasFocus, isTrue);
    await tester.enterText(fieldWithLabel('Opening stock'), '2');
    await tester.pumpAndSettle();
    expect(find.text('= 2,000 gm'), findsOneWidget);

    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(saved.single, containsPair('unitId', 'u3'));
    expect(saved.single, containsPair('secondaryUnitId', 'u4'));
    expect(saved.single, containsPair('conversionRate', 1000));
    expect(saved.single, containsPair('openingStock', 2000));
  });

  group('which unit a price is for (NEXT_TASKS ২৪)', () {
    Finder price(String unit) => find.descendant(of: find.byType(StockUnitSwitch).first, matching: find.text(unit));

    testWidgets('it says so, and turns over to the other unit at a tap', (tester) async {
      final saved = <Map<String, Object?>>[];
      await _pumpEdit(tester, await baseOverrides(_routes(saved)));
      // ৳72.5 a kilo of 1,000 grams.
      expect(_text(fieldWithLabel('Sale price')), '72.5');
      expect(find.text('/ kg'), findsWidgets);
      expect(find.text('= ৳0.07 per gm'), findsOneWidget);

      // A look at the gram's price and back changes nothing, rounding or not.
      await tester.tap(price('gm'));
      await tester.pumpAndSettle();
      expect(_text(fieldWithLabel('Sale price')), '0.07');
      expect(find.text('= ৳72.50 per kg'), findsOneWidget);
      await _save(tester);
      expect(saved.single['salePrice'], 72.5);
    });

    testWidgets('a price typed for the small unit is saved for the first one', (tester) async {
      final saved = <Map<String, Object?>>[];
      await _pumpEdit(tester, await baseOverrides(_routes(saved)));
      await tester.tap(price('gm'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('Sale price'), '0.08');
      await tester.pumpAndSettle();
      expect(find.text('= ৳80 per kg'), findsOneWidget);
      await _save(tester);
      expect(saved.single['salePrice'], 80);
      expect((saved.single['customFields']! as Map).containsKey('secondarySalePrice'), isFalse);
    });

    testWidgets('a price of its own for the small unit stays its own', (tester) async {
      final saved = <Map<String, Object?>>[];
      final own = {
        ..._routes(saved),
        '/items/i3': (RequestOptions options) {
          final answer = _routes(saved)['/items/i3']!(options) as Map;
          if (options.method == 'PATCH') return answer;
          return {
            'data': {
              ...(answer['data'] as Map).cast<String, Object?>(),
              'customFields': {'secondarySalePrice': 0.1},
            },
          };
        },
      };
      await _pumpEdit(tester, await baseOverrides(own));
      expect(find.text('= ৳0.10 per gm'), findsOneWidget);
      await tester.tap(price('gm'));
      await tester.pumpAndSettle();
      expect(_text(fieldWithLabel('Sale price')), '0.1');
      await tester.enterText(fieldWithLabel('Sale price'), '0.12');
      await tester.pumpAndSettle();
      await _save(tester);
      expect(saved.single['salePrice'], 72.5, reason: 'the kilo keeps its price');
      expect((saved.single['customFields']! as Map)['secondarySalePrice'], 0.12);
    });
  });
}
