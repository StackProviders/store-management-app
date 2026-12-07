// Custom fields typed as text, a number or one of a list of options
// (itemSettings.customFields[].type), in item settings, the item form and
// the till's line sheet.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/widgets/custom_field_input.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/features/catalog/custom_field_sheet.dart';
import 'package:store_management_app/features/items/item_form_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'finders.dart';
import 'screens/fixtures.dart';
import 'screens/harness.dart';

const _color = CustomFieldSetting(name: 'Color', type: CustomFieldType.option, options: ['Green', 'Red', 'White', 'Black']);

Widget _app(Widget home) => MaterialApp(
      theme: buildTheme(Brightness.light),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        setCurrentL10n(context.l10n);
        return child!;
      },
      home: home,
    );

void main() {
  group('a custom field setting', () {
    test('saved before types existed reads as text', () {
      final field = CustomFieldSetting.fromJson(const {'name': 'Colors', 'printInInvoice': true});
      expect(field.type, CustomFieldType.text);
      expect(field.options, isEmpty);
    });

    test('round-trips an option field', () {
      final field = CustomFieldSetting.fromJson(_color.toJson());
      expect(field.type, CustomFieldType.option);
      expect(field.options, ['Green', 'Red', 'White', 'Black']);
      expect(field.optionFor(' green '), 'Green');
      expect(field.optionFor('Blue'), isNull);
    });

    test('item settings saved from the app keep what the app does not model', () {
      // The warranty claim rules are edited on the web and by the claims screens.
      final settings = ItemSettings.fromJson(const {
        'customFields': [
          {'name': 'Colors'},
        ],
        'warranty': {'enabled': true, 'claimsEnabled': false, 'defaultPromiseDays': 14, 'requireManagerForOverride': false},
        'somethingNew': 1,
      });
      final saved = settings.copyWith(customFields: [...settings.customFields, _color]).toJson();
      expect(saved['somethingNew'], 1);
      final warranty = saved['warranty'] as Map;
      expect(warranty['claimsEnabled'], isFalse);
      expect(warranty['defaultPromiseDays'], 14);
      expect(warranty['requireManagerForOverride'], isFalse);
      expect((saved['customFields'] as List).last, {'name': 'Color', 'printInInvoice': false, 'type': 'option', 'options': ['Green', 'Red', 'White', 'Black']});
    });
  });

  group('what is saved for a value', () {
    test('an option is spelled as the setting spells it, or dropped', () {
      expect(customFieldValue(_color, 'red'), 'Red');
      expect(customFieldValue(_color, 'Blue'), '');
    });

    test('a number reads Bangla digits', () {
      expect(customFieldValue(const CustomFieldSetting(name: 'Wattage', type: CustomFieldType.number), ' ১২ '), '12');
    });
  });

  group('the custom field editor', () {
    Future<CustomFieldSetting?> open(WidgetTester tester, {CustomFieldSetting? field}) async {
      CustomFieldSetting? result;
      await tester.pumpWidget(_app(Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => result = await editCustomField(context, field: field, taken: const ['Model']),
              child: const Text('open'),
            ),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('makes an option field with its choices', (tester) async {
      CustomFieldSetting? result;
      await tester.pumpWidget(_app(Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => result = await editCustomField(context, taken: const ['Model']),
              child: const Text('open'),
            ),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.enterText(fieldWithLabel('Field name'), 'Color');
      await tester.tap(find.text('Option'));
      await tester.pumpAndSettle();
      // An option field cannot be saved without a choice.
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
      expect(find.text('Add at least one option'), findsOneWidget);

      final optionBox = find.descendant(of: find.ancestor(of: find.text('Options'), matching: find.byType(LabeledField)), matching: find.byType(TextField));
      await tester.enterText(optionBox, 'Green, Red,green');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(InputChip, 'Green'), findsOneWidget);
      expect(find.widgetWithText(InputChip, 'Red'), findsOneWidget, reason: 'and "green" again is not added twice');

      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
      expect(result?.name, 'Color');
      expect(result?.type, CustomFieldType.option);
      expect(result?.options, ['Green', 'Red']);
    });

    testWidgets('refuses a name another field has', (tester) async {
      await open(tester);
      await tester.enterText(fieldWithLabel('Field name'), 'model');
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await tester.pumpAndSettle();
      expect(find.text('Field names must be unique'), findsOneWidget);
    });
  });

  group('the typed input', () {
    testWidgets('names a value that is not one of the options', (tester) async {
      final controller = TextEditingController(text: 'Blu');
      await tester.pumpWidget(_app(Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: CustomFieldInput(field: _color, controller: controller)))));
      expect(find.text('Was "Blu", which is not one of the options'), findsOneWidget);

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Red').last);
      await tester.pumpAndSettle();
      expect(controller.text, 'Red');
      expect(find.textContaining('not one of the options'), findsNothing);
    });
  });

  testWidgets('the item form saves the picked option', (tester) async {
    tester.view.physicalSize = const Size(412, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    demoCatalogItems = items();
    addTearDown(() => demoCatalogItems = const []);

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
          'data': {'id': 'i99', 'name': 'Table fan', 'type': 'product', 'salePrice': 1200},
        };
      },
    }, store: store);
    final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const ItemFormScreen(initialName: 'Table fan'))]);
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

    await tester.enterText(fieldWithLabel('Sale price'), '1200');
    // Everything past the first fields is under "More details".
    await tester.ensureVisible(find.text('More details'));
    await tester.tap(find.text('More details'));
    await tester.pumpAndSettle();
    // The custom fields sit below the stock section, past the first screen.
    await tester.scrollUntilVisible(
      find.byType(DropdownButtonFormField<String>),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final color = find.byType(DropdownButtonFormField<String>).last;
    await tester.ensureVisible(color);
    await tester.pumpAndSettle();
    await tester.tap(color);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Green').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Create item'));
    await tester.pumpAndSettle();

    final customFields = (posted as Map)['customFields'] as Map;
    expect(customFields['customFieldValues'], [
      {'name': 'Color', 'value': 'Green'},
    ]);
  });
}
