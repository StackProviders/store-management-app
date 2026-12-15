// Home's buttons, arranged by whoever uses the phone (NEXT_TASKS ৩১).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/widgets/tile_grid.dart';
import 'package:store_management_app/features/home/home_tiles.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

void main() {
  List<String> ids(StoreContext store, [List<String>? chosen]) => [for (final t in HomeTile.forStore(store, chosen: chosen)) t.id];

  test('the ones picked, in their order; the shop\'s own when none can be shown', () {
    final store = demoStore();
    expect(ids(store, ['report', 'khata']), ['report', 'khata']);
    // A tile whose feature was switched off since, or that is gone, is skipped.
    expect(ids(store, ['report', 'paddyTruck']), ['report']);
    expect(ids(store, ['paddyTruck']), ids(store));
    expect(ids(store, const []), ids(store));
  });

  testWidgets('holding a button opens the page; a change shows on Home, and Reset undoes it', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes());
    List<String> shown() => [for (final tile in tester.widgetList<MenuTile>(find.byType(MenuTile))) tile.label];
    final before = shown();
    await tester.longPress(find.byType(MenuTile).first);
    await settleApp(tester);
    expect(find.text("Arrange Home's buttons"), findsOneWidget);
    expect(find.text('Reset'), findsNothing);

    // Take the first away, then add it back: it goes to the end.
    await tester.tap(find.byTooltip('Remove').first);
    await settleApp(tester);
    expect(find.text('Reset'), findsOneWidget);
    router.pop();
    await settleApp(tester);
    expect(shown(), before.skip(1));

    unawaited(router.push('/home-tiles'));
    await settleApp(tester);
    await tester.ensureVisible(find.text(before.first));
    await tester.tap(find.text(before.first));
    await settleApp(tester);
    router.pop();
    await settleApp(tester);
    expect(shown(), [...before.skip(1).take(before.length - 2), before.first, before.last]);

    unawaited(router.push('/home-tiles'));
    await settleApp(tester);
    await tester.tap(find.text('Reset'));
    await settleApp(tester);
    router.pop();
    await settleApp(tester);
    expect(shown(), before);
  });

  testWidgets('a button is dragged to another place', (tester) async {
    final router = await pumpRoutedApp(tester, routes: routes());
    unawaited(router.push('/home-tiles'));
    await settleApp(tester);
    List<String> order() => [
          for (final tile in tester.widgetList<ListTile>(find.descendant(of: find.byType(ReorderableListView), matching: find.byType(ListTile))))
            (tile.title! as Text).data!,
        ];
    final before = order();
    final handles = find.byType(ReorderableDragStartListener);
    final step = tester.getCenter(handles.at(1)).dy - tester.getCenter(handles.at(0)).dy;
    await tester.timedDrag(handles.first, Offset(0, step * 1.3), const Duration(milliseconds: 600));
    await settleApp(tester);
    expect(order().take(2), [before[1], before[0]]);
  });
}
