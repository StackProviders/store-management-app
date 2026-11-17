import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/widgets/serial_sheet.dart';
import 'package:store_management_app/l10n/l10n.dart';

/// A purchase line can hold dozens of serials, each about fifteen characters.
/// Drawn as a chip apiece they pushed the cost field, the buttons and the line
/// total apart until one line filled the screen. The count stands in for them
/// and the list lives in a sheet.
void main() {
  /// Enough serials to have swamped the card.
  List<String> demo([int n = 6]) => [for (var i = 0; i < n; i++) 'SE17817972${(31671 + i * 7).toString().padLeft(5, '0')}'];

  Future<void> pump(
    WidgetTester tester, {
    required List<String> serials,
    VoidCallback? onChanged,
    Future<void> Function()? onScan,
    bool allowEdit = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: SerialSummaryRow(
                count: serials.length,
                onTap: () => showSerialSheet(
                  context,
                  title: 'i-power Mobile Charger',
                  serials: serials,
                  onChanged: onChanged,
                  onScan: onScan,
                  allowEdit: allowEdit,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the line shows how many, not every serial', (tester) async {
    final serials = demo();
    await pump(tester, serials: serials, onChanged: () {});

    expect(find.text('6 serials'), findsOneWidget);
    // The thing that broke the layout: not one of them is on the card.
    for (final serial in serials) {
      expect(find.text(serial), findsNothing);
    }
  });

  testWidgets('an empty line says so rather than showing a bare count', (tester) async {
    await pump(tester, serials: <String>[], onChanged: () {});
    expect(find.text('No serials yet'), findsOneWidget);
  });

  testWidgets('tapping the count opens the list', (tester) async {
    final serials = demo();
    await pump(tester, serials: serials, onChanged: () {});

    await tester.tap(find.text('6 serials'));
    await tester.pumpAndSettle();

    expect(find.text('Serial numbers'), findsOneWidget);
    expect(find.text('i-power Mobile Charger'), findsOneWidget);
    for (final serial in serials) {
      expect(find.text(serial), findsOneWidget);
    }
  });

  testWidgets('removing one takes it off the line and tells the form', (tester) async {
    final serials = demo();
    var told = 0;
    await pump(tester, serials: serials, onChanged: () => told++);

    await tester.tap(find.text('6 serials'));
    await tester.pumpAndSettle();
    final gone = serials.first;
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();

    expect(serials, hasLength(5));
    expect(serials, isNot(contains(gone)));
    // The form behind the sheet drives its quantity off this count, so it has
    // to hear about the change while the sheet is still open.
    expect(told, 1);
    expect(find.text(gone), findsNothing);
  });

  testWidgets('a serial can be corrected in place', (tester) async {
    final serials = demo();
    await pump(tester, serials: serials, onChanged: () {});

    await tester.tap(find.text('6 serials'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit').first);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'SE-CORRECTED-1');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(serials.first, 'SE-CORRECTED-1');
    expect(find.text('SE-CORRECTED-1'), findsOneWidget);
  });

  testWidgets('a correction that collides with another serial is refused', (tester) async {
    // Two identical serials on one line would be two units that are one unit.
    final serials = demo();
    final second = serials[1];
    await pump(tester, serials: serials, onChanged: () {});

    await tester.tap(find.text('6 serials'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit').first);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, second);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(serials.where((s) => s == second), hasLength(1));
    expect(serials, hasLength(6));
  });

  testWidgets('a saved purchase shows its serials without the controls', (tester) async {
    // No onChanged: nothing here is still being decided.
    await pump(tester, serials: demo());

    await tester.tap(find.text('6 serials'));
    await tester.pumpAndSettle();

    expect(find.text('Serial numbers'), findsOneWidget);
    expect(find.byTooltip('Delete'), findsNothing);
    expect(find.byTooltip('Edit'), findsNothing);
    expect(find.text('Scan'), findsNothing);
  });

  testWidgets('units leaving the shelf can be taken off the list but not retyped', (tester) async {
    // Stock adjustment picks from the serials the shop actually holds, so
    // typing over one would name a unit that is not on the shelf.
    final serials = demo();
    await pump(tester, serials: serials, onChanged: () {}, allowEdit: false);

    await tester.tap(find.text('6 serials'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Edit'), findsNothing);
    expect(find.byTooltip('Delete'), findsNWidgets(6));

    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    expect(serials, hasLength(5));
  });

  testWidgets('a long list gets a search box, a short one does not', (tester) async {
    await pump(tester, serials: demo(4), onChanged: () {});
    await tester.tap(find.text('4 serials'));
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    final many = demo(12);
    await pump(tester, serials: many, onChanged: () {});
    await tester.tap(find.text('12 serials'));
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, many.last);
    await tester.pumpAndSettle();
    // Counted by rows, not by text: the search box holds the typed text too.
    expect(find.byTooltip('Delete'), findsOneWidget);
    expect(find.text(many.first), findsNothing);
  });
}
