// What the whole stock cost, above the products on the Stock page (NEXT_TASKS
// ৪৬): for whoever may see cost and does not hide it on this device, and only
// over the whole list.
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/features/items/items_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

class _Catalog extends CatalogController {
  @override
  CatalogState build() => CatalogState(
        items: [
          for (final (id, name) in [('a', 'LED bulb'), ('b', 'Ceiling fan')])
            Item.fromJson({'id': id, 'name': name, 'type': 'product', 'status': 'active', 'salePrice': 120, 'purchasePrice': 90, 'currentStock': 4, 'stockManagement': true}),
        ],
        loaded: true,
        lastSyncedAt: DateTime.now(),
      );
}

Future<int Function()> _pump(
  WidgetTester tester,
  Widget screen, {
  String role = 'owner',
  Map<String, Object> prefs = const {},
  Object Function(RequestOptions)? answer,
  Size size = const Size(412, 900),
  Locale? locale,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  var asked = 0;
  final server = {
    ...routes(),
    '/items/stock-value': (RequestOptions options) {
      asked++;
      return answer?.call(options) ?? <String, Object>{'data': {'value': 1245600}};
    },
  };
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        ...await baseOverrides(server, prefs: prefs, store: demoStore(role: role)),
        catalogProvider.overrideWith(_Catalog.new),
      ].cast(),
      child: MaterialApp(
        theme: buildTheme(Brightness.light),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!);
        },
        home: screen,
      ),
    ),
  );
  await settleApp(tester);
  return () => asked;
}

void main() {
  testWidgets('the totals on Home and Sales are whole taka; a bill under them keeps its paisa', (tester) async {
    final summary = salesSummary()['data']! as Map;
    final sale = sales().first;
    final router = await pumpRoutedApp(tester, store: demoStore(), routes: {
      ...routes(),
      '/sales/summary': (_) => {
            'data': {...summary, 'totalSalesAmount': 9240.75, 'netSalesAmount': 9240.75, 'receivedAmount': 8000.3, 'balance': 1240.45, 'returnsAmount': 0},
          },
      '/sales': (_) => page([
            {...sale, 'total': 1350.5},
          ]),
    });
    expect(find.text('৳9,241'), findsOneWidget);
    expect(find.textContaining('৳8,000'), findsOneWidget);
    expect(find.textContaining('৳8,000.30'), findsNothing);

    router.go('/sales');
    await settleApp(tester);
    expect(find.text('৳9,241'), findsOneWidget);
    expect(find.text('৳1,240'), findsOneWidget);
    expect(find.text('৳1,350.50'), findsOneWidget);
  });

  testWidgets('and so is what the whole stock cost', (tester) async {
    await _pump(tester, const ItemsScreen(), answer: (_) => <String, Object>{'data': {'value': 1245600.4}});
    expect(find.text('৳12,45,600'), findsOneWidget);
  });

  testWidgets('the owner sees it above the products, and again after goods move', (tester) async {
    final asked = await _pump(tester, const ItemsScreen());
    expect(find.text('Total stock value'), findsOneWidget);
    expect(find.text('৳12,45,600'), findsOneWidget);
    expect(asked(), 1);

    final container = ProviderScope.containerOf(tester.element(find.byType(ItemsScreen)));
    container.read(changesProvider.notifier).bump(['purchases']);
    await settleApp(tester);
    expect(asked(), 2);
  });

  testWidgets('not over a list that shows only some products', (tester) async {
    await _pump(tester, const ItemsScreen());
    await tester.enterText(find.byType(TextField).first, 'bulb');
    await tester.pump(const Duration(milliseconds: 400));
    await settleApp(tester);
    expect(find.text('Total stock value'), findsNothing);
    await _pump(tester, const ItemsScreen(initialStock: StockFilter.restock, initialStatus: 'active'));
    expect(find.text('Total stock value'), findsNothing);
  });

  testWidgets('not for a role that does not see cost, nor where this device hides it', (tester) async {
    var asked = await _pump(tester, const ItemsScreen(), role: 'seller');
    expect(find.text('Total stock value'), findsNothing);
    expect(asked(), 0);
    asked = await _pump(tester, const ItemsScreen(), prefs: {'pref.hideCost': true});
    expect(find.text('Total stock value'), findsNothing);
    expect(asked(), 0);
  });

  testWidgets('an older server, or no internet: the page is as it was', (tester) async {
    await _pump(tester, const ItemsScreen(), answer: (_) => throw const FormatException('no such page'));
    expect(find.text('Total stock value'), findsNothing);
    expect(find.byType(ItemTile), findsWidgets);
  });

  testWidgets('a large sum fits a small phone at large text', (tester) async {
    await _pump(
      tester,
      const ItemsScreen(),
      answer: (_) => <String, Object>{'data': {'value': 1234567890.55}},
      size: const Size(320, 900),
      textScale: 1.6,
      locale: const Locale('bn'),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('মোট স্টক ভ্যালু'), findsOneWidget);
  });
}
