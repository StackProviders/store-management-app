// The report's small pictures: the dates under the sales graph, and the bars
// of the detailed list when it is put in order of something other than sales.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/l10n/app_localizations_en.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

StoreContext _shop() => StoreContext.fromJson({
      'store': {'id': 's1', 'name': 'Rahim Electronics'},
      'role': 'owner',
      'permissions': {
        for (final r in ['sales', 'items', 'report', 'expenses']) r: ['create', 'read', 'update'],
      },
      'criteria': {'viewPurchasePrice': true},
    });

void main() {
  final en = AppLocalizationsEn();

  Future<void> open(WidgetTester tester, String route, Map<String, Object?> changed) async {
    final router = await pumpRoutedApp(tester, store: _shop(), size: const Size(412, 1800), routes: {
      ...routes(),
      '/reports/sales': (_) => {
            'data': {...salesReport()['data']! as Map, ...changed},
          },
    });
    unawaited(router.push(route));
    await settleApp(tester);
  }

  testWidgets('the dates under the graph do not run into each other', (tester) async {
    await open(tester, '/reports', {
      'trend': [
        for (var day = 1; day <= 19; day++) {'key': '2026-12-${'$day'.padLeft(2, '0')}', 'label': 'Dec $day', 'revenue': 1000 * day, 'profit': 100 * day, 'orders': 1},
      ],
    });
    final dates = [for (final text in tester.widgetList<Text>(find.textContaining(RegExp(r'^\d+ Dec$')))) text.data];
    expect(dates, ['1 Dec', '5 Dec', '9 Dec', '13 Dec', '17 Dec']); // not the 19th, on top of the 17th
  });

  testWidgets('the bars are measured against the most sold, whatever the order', (tester) async {
    Map<String, Object?> sold(String name, num revenue, num profit) => {'itemId': name, 'name': name, 'quantity': 1, 'orders': 1, 'revenue': revenue, 'cost': revenue - profit, 'profit': profit, 'margin': 10, 'due': 0};
    await open(tester, '/reports/breakdown?tab=items', {
      'products': [sold('Phone', 400000, 20000), sold('Charger', 100000, 10000), sold('Glass', 40000, 30000)],
    });
    double bar(String name) => tester
        .widget<LinearProgressIndicator>(find.descendant(of: find.ancestor(of: find.text(name), matching: find.byType(Row)).first, matching: find.byType(LinearProgressIndicator)))
        .value!;
    expect([bar('Phone'), bar('Charger'), bar('Glass')], [1, 0.25, 0.1]);

    await tester.tap(find.text(en.revenue).last);
    await settleApp(tester);
    await tester.tap(find.text(en.profit).last);
    await settleApp(tester);
    expect(tester.getTopLeft(find.text('Glass')).dy, lessThan(tester.getTopLeft(find.text('Phone')).dy));
    expect([bar('Phone'), bar('Charger'), bar('Glass')], [1, 0.25, 0.1]);
  });
}
