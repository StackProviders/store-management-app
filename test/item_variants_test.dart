// Items counted by option: an item's combinations, how the item form shares
// stock out across them, and how a bill line and a purchase line say which
// combination they move (docs/VARIANT_STOCK_PLAN.md).
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/item_variants.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/features/items/item_form_screen.dart';
import 'package:store_management_app/features/items/variant_stock_editor.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'finders.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _color = CustomFieldSetting(name: 'Color', type: CustomFieldType.option, options: ['Green', 'Red', 'Black']);
const _size = CustomFieldSetting(name: 'Size', type: CustomFieldType.option, options: ['M', 'L']);

/// A phone in Green and Black, counted by Color, as the API sends it.
Item _phone({bool serials = false, List<Map<String, dynamic>>? variants, List<Map<String, dynamic>>? serialRows}) =>
    Item.fromJson({
      'id': 'i1',
      'name': 'Redmi Note 13',
      'type': 'product',
      'salePrice': 24500,
      'currentStock': 8,
      'stockManagement': true,
      'serialNoTracking': serials,
      'variantFields': ['Color'],
      'variants': variants ??
          [
            {'id': 'v-green', 'options': {'Color': 'Green'}, 'label': 'Green', 'stock': 5, 'status': 'active'},
            {'id': 'v-black', 'options': {'Color': 'Black'}, 'label': 'Black', 'stock': 3, 'status': 'active'},
          ],
      'serialNumbers': ?serialRows,
    });

void main() {
  group('one combination', () {
    test('is one key and one label, whatever the spelling or order typed', () {
      const fields = ['Color', 'Size'];
      expect(variantKeyOf(fields, {'Color': 'Green', 'Size': 'M'}), 'color=green|size=m');
      expect(variantKeyOf(fields, {'Size': 'm', 'Color': 'green'}), 'color=green|size=m');
      expect(variantLabelOf(fields, {'Color': 'Green', 'Size': 'M'}), 'Green / M');
      expect(variantFieldList(fields), 'Color and Size');
    });

    test('every pairing of the options the item comes in, in field order', () {
      final rows = variantCombinationsOf(['Color', 'Size'], {
        'Color': {'Green', 'Black'},
        'Size': {'M'},
      });
      expect(rows.map((o) => variantLabelOf(['Color', 'Size'], o)), ['Green / M', 'Black / M']);
      // A field with nothing chosen yet is not a combination at all.
      expect(variantCombinationsOf(['Color', 'Size'], {'Color': {'Green'}}), isEmpty);
    });
  });

  group('an item counted by option', () {
    test('reads its combinations and keeps the total as their sum', () {
      final item = _phone();
      expect(item.countsByOption, isTrue);
      expect(item.sellableVariants.map((v) => v.label), ['Green', 'Black']);
      expect(item.stockOf('v-green'), 5);
      expect(item.stockOf('v-black'), 3);
      expect(item.currentStock, item.sellableVariants.fold<double>(0, (sum, v) => sum + v.stock));
      // A combination the item does not have holds nothing, so nothing sells.
      expect(item.stockOf('v-red'), 0);
      expect(item.stockOf(null), 0);
    });

    test('offers only the combinations that are still sold', () {
      final item = _phone(variants: [
        {'id': 'v-green', 'options': {'Color': 'Green'}, 'label': 'Green', 'stock': 5, 'status': 'active'},
        {'id': 'v-red', 'options': {'Color': 'Red'}, 'label': 'Red', 'stock': 0, 'status': 'archived'},
        {'id': 'v-none', 'options': <String, String>{}, 'label': 'Unassigned', 'stock': 2, 'status': 'active', 'unassigned': true},
      ]);
      expect(item.sellableVariants.map((v) => v.label), ['Green']);
      // Stock put back by an old document is in stock but under no
      // combination, and the shop is told to place it.
      expect(item.unassignedVariant?.stock, 2);
      expect(item.inStockVariants.map((v) => v.id), ['v-green']);
    });

    test('keeps each unit under its own combination', () {
      final item = _phone(serials: true, serialRows: [
        {'serialNo': 'SN-G1', 'isSold': false, 'status': 'in_stock', 'variantId': 'v-green'},
        {'serialNo': 'SN-G2', 'isSold': false, 'status': 'in_stock', 'variantId': 'v-green'},
        {'serialNo': 'SN-B1', 'isSold': false, 'status': 'in_stock', 'variantId': 'v-black'},
        {'serialNo': 'SN-G3', 'isSold': true, 'status': 'sold', 'variantId': 'v-green'},
      ]);
      expect(item.serialsOf('v-green').map((s) => s.serialNo), ['SN-G1', 'SN-G2']);
      expect(item.serialsOf('v-black').map((s) => s.serialNo), ['SN-B1']);
      // Everything still sellable, when no combination is named.
      expect(item.serialsOf(null).length, 3);
    });

    test('survives a round trip through the on-device catalog', () {
      final cached = Item.fromJson(_phone().toCacheJson());
      expect(cached.variantFields, ['Color']);
      expect(cached.stockOf('v-black'), 3);
    });
  });

  group('the item form', () {
    test('starts counting by option by sharing the stock out', () {
      final draft = VariantStockDraft()..loadFrom(Item.fromJson({'id': 'i2', 'name': 'Shirt', 'currentStock': 10}));
      expect(draft.on, isFalse);
      expect(draft.payload(), isNull, reason: 'an item that never counted by option sends nothing');

      draft.toggleField('Color');
      draft.toggleOption('Color', 'Green');
      draft.toggleOption('Color', 'Black');
      expect(draft.sharingOut, isTrue);
      expect(draft.combinations.length, 2);

      draft.stock[variantKeyOf(['Color'], {'Color': 'Green'})] = 6;
      draft.stock[variantKeyOf(['Color'], {'Color': 'Black'})] = 4;
      expect(draft.placed, 10);

      final payload = draft.payload()!;
      expect(payload['variantFields'], ['Color']);
      expect(payload['variants'], [
        {'options': {'Color': 'Green'}, 'stock': 6},
        {'options': {'Color': 'Black'}, 'stock': 4},
      ]);
    });

    test('an option dropped again takes its stock with it', () {
      final draft = VariantStockDraft();
      draft.toggleField('Color');
      draft.toggleOption('Color', 'Green');
      draft.stock[variantKeyOf(['Color'], {'Color': 'Green'})] = 6;
      draft.toggleOption('Color', 'Green');
      expect(draft.combinations, isEmpty);
      expect(draft.placed, 0);
    });

    test('an item already counted by option leaves its stock to documents', () {
      final draft = VariantStockDraft()..loadFrom(_phone());
      expect(draft.on, isTrue);
      expect(draft.wasOn, isTrue);
      expect(draft.sharingOut, isFalse, reason: 'the fields did not change, so nothing is shared out again');
      expect(draft.stockFor(variantKeyOf(['Color'], {'Color': 'Green'})), 5);

      // Adding a second field re-cuts the stock, so it is shared out again.
      draft.toggleField('Size');
      expect(draft.sharingOut, isTrue);
    });

    test('stopping sends an empty field list, so the server archives them', () {
      final draft = VariantStockDraft()..loadFrom(_phone());
      draft.toggleField('Color');
      expect(draft.on, isFalse);
      expect(draft.payload(), {'variantFields': <String>[]});
    });

    test('every unit says which combination it is', () {
      final draft = VariantStockDraft()
        ..loadFrom(_phone(serials: true, serialRows: [
          {'serialNo': 'SN-G1', 'isSold': false, 'status': 'in_stock', 'variantId': 'v-green'},
        ]));
      expect(draft.serialsWithout(['SN-G1']), isEmpty);
      expect(draft.serialsWithout(['SN-G1', 'SN-NEW']), ['SN-NEW']);

      draft.serialKeys['sn-new'] = variantKeyOf(['Color'], {'Color': 'Black'});
      expect(draft.serialsWithout(['SN-G1', 'SN-NEW']), isEmpty);
      expect(draft.serialPayload(['SN-G1', 'SN-NEW']), [
        {'serialNo': 'SN-G1', 'options': {'Color': 'Green'}},
        {'serialNo': 'SN-NEW', 'options': {'Color': 'Black'}},
      ]);
    });

    test('the options come from the store, in the order the settings offer them', () {
      final item = _phone();
      expect(item.optionsFor('Color', storeOptions: _color.options), ['Green', 'Black']);
      expect(_size.options, ['M', 'L'], reason: 'a second field is offered the same way');
    });
  });

  group('a bill line', () {
    test('sends the combination it sells, and prints its options', () {
      final item = _phone();
      final line = CartLine(item: item, unitPrice: 24500, variantId: 'v-green');
      expect(line.needsVariant, isFalse);
      expect(line.variant?.label, 'Green');
      expect(line.stockOnHand, 5);

      final payload = line.toPayload();
      expect(payload['variantId'], 'v-green');
      expect(payload['customFields'], {'Color': 'Green'});
    });

    test('will not check out until it says which combination', () {
      final line = CartLine(item: _phone(), unitPrice: 24500);
      expect(line.needsVariant, isTrue);
      expect(line.stockOnHand, 0);
      expect(line.toPayload().containsKey('variantId'), isFalse);
    });

    test('an item with one stock count is untouched by any of this', () {
      final plain = Item.fromJson({'id': 'i3', 'name': 'Fan', 'currentStock': 4, 'stockManagement': true});
      final line = CartLine(item: plain, unitPrice: 1200);
      expect(plain.countsByOption, isFalse);
      expect(line.needsVariant, isFalse);
      expect(line.stockOnHand, 4);
      expect(line.toPayload().containsKey('variantId'), isFalse);
    });
  });

  testWidgets('the item form turns counting on and shares the stock out', (tester) async {
    tester.view.physicalSize = const Size(412, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Object? posted;
    final base = demoStore();
    final store = StoreContext(
      id: base.id,
      name: base.name,
      role: base.role,
      memberId: base.memberId,
      permissions: base.permissions,
      viewPurchasePrice: base.viewPurchasePrice,
      manageAllSales: base.manageAllSales,
      itemSettings: const ItemSettings(customFields: [_color]),
    );
    final overrides = await baseOverrides({
      ...routes(),
      '/items': (RequestOptions options) {
        posted = options.data;
        return {
          'data': {'id': 'i99', 'name': 'Tee shirt', 'type': 'product', 'salePrice': 450},
        };
      },
    }, store: store);
    final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const ItemFormScreen(initialName: 'Tee shirt'))]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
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
    ));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Sale price'), '450');
    // Everything past the first fields is under "More details".
    await tester.ensureVisible(find.text('More details'));
    await tester.tap(find.text('More details'));
    await tester.pumpAndSettle();

    // Count by Color, in Green and Black.
    Future<void> tapChip(String label) async {
      final chip = find.widgetWithText(FilterChip, label);
      await tester.scrollUntilVisible(chip, 300, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }

    await tapChip('Color');
    await tapChip('Green');
    await tapChip('Black');

    // The combinations follow, each with its own stock.
    expect(find.text('2 combinations'), findsOne);
    await tester.enterText(fieldWithLabel('Stock').at(0), '6');
    await tester.enterText(fieldWithLabel('Stock').at(1), '4');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Create item'));
    await tester.pumpAndSettle();

    final body = posted as Map;
    expect(body['variantFields'], ['Color']);
    expect(body['variants'], [
      {'options': {'Color': 'Green'}, 'stock': 6},
      {'options': {'Color': 'Black'}, 'stock': 4},
    ]);
    // Stock lives in the combinations now, so no opening-stock number goes
    // with it.
    expect(body.containsKey('openingStock'), isFalse);
  });
}
