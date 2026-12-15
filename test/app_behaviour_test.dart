import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/router.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/app_gate.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/network/api_client.dart';
import 'package:store_management_app/core/pdf/documents_pdf.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/utils/money.dart';
import 'package:store_management_app/core/utils/version.dart';
import 'package:store_management_app/core/widgets/filters.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/core/widgets/form_guard.dart';
import 'package:store_management_app/core/widgets/hardware_scanner.dart';
import 'package:store_management_app/core/widgets/qty_stepper.dart';
import 'package:store_management_app/features/notifications/notifications_screen.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/features/sales/sales_list_screen.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'screens/fixtures.dart';
import 'screens/harness.dart';

void main() {
  group('versions', () {
    test('compare numerically and ignore build numbers, like the server', () {
      expect(compareVersions('1.10.0', '1.9.9'), 1);
      expect(compareVersions('1.0.0+27', '1.0.0'), 0);
      expect(compareVersions('1.0', '1.0.1'), -1);
      expect(compareVersions('2.0.0-beta', '2.0.0'), 0);
    });
  });

  group('app gate from /config', () {
    Map<String, dynamic> config({bool maintenance = false, String min = '1.0.0', String latest = '1.0.0'}) => {
          'minSupportedVersion': min,
          'latestVersion': latest,
          'maintenance': maintenance,
          'storeUrls': {'android': 'https://play.example/app', 'ios': null},
        };

    test('maintenance blocks', () {
      final gate = AppGateController.gateFromConfig(config(maintenance: true), '1.0.0+1', isIOS: false);
      expect(gate.reason, GateReason.maintenance);
    });

    test('below the minimum version needs an update, with the store link', () {
      final gate = AppGateController.gateFromConfig(config(min: '1.2.0'), '1.1.9+5', isIOS: false);
      expect(gate.reason, GateReason.upgradeRequired);
      expect(gate.storeUrl, 'https://play.example/app');
    });

    test('a newer optional version only prompts', () {
      final gate = AppGateController.gateFromConfig(config(latest: '1.3.0'), '1.2.0', isIOS: true);
      expect(gate.blocked, isFalse);
      expect(gate.updateAvailable, isTrue);
      expect(gate.storeUrl, isNull);
    });

    test('the browser build gets no store link and no update prompt', () {
      final newer = AppGateController.gateFromConfig(config(latest: '1.3.0'), '1.2.0', isIOS: false, isWeb: true);
      expect(newer.updateAvailable, isFalse);
      expect(newer.storeUrl, isNull);
      // Below the minimum still blocks: the server refuses old versions.
      final old = AppGateController.gateFromConfig(config(min: '1.2.0'), '1.1.9', isIOS: false, isWeb: true);
      expect(old.reason, GateReason.upgradeRequired);
      expect(old.storeUrl, isNull);
    });

    test('Windows "Update now" downloads the latest installer, not the Play listing', () {
      final gate = AppGateController.gateFromConfig(config(min: '1.2.0'), '1.1.9', isIOS: false, isWindows: true);
      expect(gate.reason, GateReason.upgradeRequired);
      expect(gate.storeUrl, endsWith('/app/releases/latest/download?platform=windows'));
    });

    test('a ban stays until acknowledged', () {
      const banned = AppGateState(reason: GateReason.banned, message: 'Fraud');
      final gate = AppGateController.gateFromConfig(config(), '1.0.0', isIOS: false, current: banned);
      expect(gate.reason, GateReason.banned);
    });
  });

  group('router redirect', () {
    test('blocked beats everything', () {
      expect(appRedirect(location: '/home', session: SessionStatus.ready, locked: false, blocked: true), '/blocked');
      expect(appRedirect(location: '/blocked', session: SessionStatus.ready, locked: false, blocked: true), isNull);
    });

    test('leaving the blocked screen once cleared', () {
      expect(appRedirect(location: '/blocked', session: SessionStatus.ready, locked: false, blocked: false), '/home');
      expect(appRedirect(location: '/blocked', session: SessionStatus.signedOut, locked: false, blocked: false), '/welcome');
    });

    test('signed out, locked, and store selection', () {
      expect(appRedirect(location: '/sales', session: SessionStatus.signedOut, locked: false, blocked: false), '/welcome');
      expect(appRedirect(location: '/sales', session: SessionStatus.ready, locked: true, blocked: false), '/lock');
      expect(appRedirect(location: '/sales', session: SessionStatus.needsStore, locked: false, blocked: false), '/stores');
      // An invitation link can be opened before the user has any store.
      expect(appRedirect(location: '/invitations/abc', session: SessionStatus.needsStore, locked: false, blocked: false), isNull);
      expect(appRedirect(location: '/sales/1', session: SessionStatus.ready, locked: false, blocked: false), isNull);
    });
  });

  group('idempotency keys', () {
    test('the same body reuses the key; an edited body gets a new one', () {
      final key = IdempotencyKey();
      final first = key.forBody({'amount': 100});
      expect(key.forBody({'amount': 100}), first);
      final second = key.forBody({'amount': 150});
      expect(second, isNot(first));
      key.reset();
      expect(key.forBody({'amount': 150}), isNot(second));
    });
  });

  group('hardware scanner bursts', () {
    Duration ms(int v) => Duration(milliseconds: v);

    test('fast keys ending in Enter make a code', () {
      final detector = ScanBurstDetector();
      String? code;
      var t = 0;
      for (final c in '8901234'.split('')) {
        code = detector.add(c, isEnter: false, at: ms(t += 10));
      }
      code = detector.add(null, isEnter: true, at: ms(t += 10));
      expect(code, '8901234');
    });

    test('slow typing is not a scan', () {
      final detector = ScanBurstDetector();
      var t = 0;
      for (final c in 'abcd'.split('')) {
        detector.add(c, isEnter: false, at: ms(t += 300));
      }
      expect(detector.add(null, isEnter: true, at: ms(t += 300)), isNull);
    });

    test('too short bursts are ignored', () {
      final detector = ScanBurstDetector();
      detector.add('1', isEnter: false, at: ms(0));
      expect(detector.add(null, isEnter: true, at: ms(10)), isNull);
    });
  });

  group('POS draft', () {
    test('round-trips the cart through JSON', () {
      const unit = Unit(id: 'u1', fullName: 'Piece', shortName: 'pcs');
      final draft = PosDraft(
        lines: [
          CartLine(
            item: const Item(id: 'i1', name: 'Redmi Note 13', salePrice: 24500, unit: unit, serialNoTracking: true),
            quantity: 2,
            unitPrice: 24000,
            serials: ['IMEI1', 'IMEI2'],
            warrantyLabel: '1 Year',
            warrantyDays: 365,
            customFields: {'Color': 'Blue'},
          ),
        ],
        party: const Party(id: 'p1', type: 'customer', name: 'Rahim', phone: '01700000000', balance: 500),
        walkInAddress: 'Dhaka',
        discount: 500,
      );
      final restored = PosDraft.fromJson(draft.toJson());
      final line = restored.lines.single;
      expect(line.item.name, 'Redmi Note 13');
      expect(line.item.unit?.shortName, 'pcs');
      expect(line.quantity, 2);
      expect(line.unitPrice, 24000);
      expect(line.serials, ['IMEI1', 'IMEI2']);
      expect(line.warrantyDays, 365);
      expect(line.customFields['Color'], 'Blue');
      expect(restored.party?.phone, '01700000000');
      expect(restored.party?.balance, 500);
      expect(restored.walkInAddress, 'Dhaka');
      expect(restored.discount, 500);
      expect(restored.discountPercent, isNull);
    });

    test('keeps a discount typed in %', () {
      final restored = PosDraft.fromJson(const PosDraft(lines: [], discountPercent: 15).toJson());
      expect(restored.discountPercent, 15);
    });
  });

  test('a percentage of an amount stays in whole taka', () {
    expect(percentOf(50650, 10), 5065);
    expect(percentOf(7600, 50), 3800);
    expect(percentOf(105, 10), 11, reason: '10.5 rounds up');
    expect(percentOf(104, 10), 10);
    expect(percentOf(999, 0), 0);
  });

  group('documents', () {
    test('statement rows read the transactions timeline', () {
      final row = StatementRow.fromJson({'date': '2026-10-01T10:00:00Z', 'type': 'sale', 'reference': 'INV-12', 'amount': 1500, 'status': 'partial'});
      expect(row.typeLabel, 'Sale');
      expect(row.amount, 1500);
      expect(row.reference, 'INV-12');
    });

    test('file names are safe', () {
      expect(pdfFileSlug('Rahim & Sons Ltd.'), 'rahim-sons-ltd');
      expect(pdfFileSlug('রহিম'), 'document');
    });
  });

  test('invitation and payment links map to app routes', () {
    expect(appRouteForWebLink('/accept-invitation/abc123'), '/invitations/abc123');
    expect(appRouteForWebLink('/payment/in/0123456789abcdef01234567'), '/payments/0123456789abcdef01234567');
    expect(appRouteForWebLink('/expenses/loans/0123456789abcdef01234567'), '/loans/0123456789abcdef01234567');
  });

  test('a "warranty replacement ready" notification opens its claim', () {
    expect(appRouteForWebLink('/warranty/claims/0123456789abcdef01234567'), '/warranty/claims/0123456789abcdef01234567');
    expect(appRouteForWebLink('/warranty/claims'), '/warranty/claims');
  });

  testWidgets('leaving an edited form asks before discarding', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const _GuardedForm())),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Untouched: back leaves immediately.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'changed');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a form that stays open after saving still sees the next change', (tester) async {
    // Invoice, SMS and notification settings save and stay on the screen.
    await tester.pumpWidget(const MaterialApp(home: _GuardedForm()));
    final form = tester.state<_GuardedFormState>(find.byType(_GuardedForm));
    await tester.enterText(find.byType(TextField), 'first');
    expect(form.hasUnsavedChanges, isTrue);

    form
      ..markSaved()
      ..rememberPristine();
    expect(form.hasUnsavedChanges, isFalse);

    await tester.enterText(find.byType(TextField), 'second');
    expect(form.hasUnsavedChanges, isTrue);
  });

  group('sales search looks beyond the default period', () {
    /// Settle the tree, then drain the bare timers flutter_animate uses for
    /// entrance delays — they outlive pumpAndSettle and fail the test's
    /// "no pending timers" check.
    Future<void> settle(WidgetTester tester) async {
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }

    /// The `/sales` query of every page the list asked for.
    Future<List<Map<String, dynamic>>> run(WidgetTester tester, {required bool pickRangeFirst}) async {
      final asked = <Map<String, dynamic>>[];
      final overrides = await baseOverrides({
        ...routes(),
        '/sales': (options) {
          asked.add(Map.of(options.queryParameters));
          return page(sales());
        },
      });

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
            home: const SalesListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      if (pickRangeFirst) {
        // Touch the period, as someone browsing would: one control, the chip
        // (NEXT_TASKS ২১).
        for (final (from, to) in [('Last 30 days', 'All time'), ('All time', 'Last 30 days')]) {
          await tester.tap(find.widgetWithText(DateRangeChip, from));
          await tester.pumpAndSettle();
          await tester.tap(find.text(to).last);
          await tester.pumpAndSettle();
        }
      }
      asked.clear();

      await tester.enterText(find.byType(TextField).first, 'SE1772199450858');
      // Past the search box's debounce.
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      return asked;
    }

    testWidgets('a search drops the default 30-day window', (tester) async {
      final asked = await run(tester, pickRangeFirst: false);
      expect(asked, isNotEmpty, reason: 'the list should have reloaded for the search');
      expect(asked.last['search'], 'SE1772199450858');
      expect(asked.last.containsKey('from'), isFalse, reason: 'a search covers all time');
    });

    testWidgets('a period the user tapped does not narrow the search either', (tester) async {
      final asked = await run(tester, pickRangeFirst: true);
      expect(asked.last['search'], 'SE1772199450858');
      expect(asked.last.containsKey('from'), isFalse, reason: 'every search covers all time');
    });

    testWidgets('the period comes back, unchanged, when the search is cleared', (tester) async {
      final asked = await run(tester, pickRangeFirst: true);
      expect(find.text('Last 30 days'), findsNothing, reason: 'the period does not apply while searching');

      await tester.enterText(find.byType(TextField).first, '');
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);

      expect(find.text('Last 30 days'), findsWidgets);
      expect(asked.last.containsKey('from'), isTrue, reason: 'browsing is back in its period');
    });
  });

  // Memos are cancelled, never deleted (plan answer ঘ৮).
  group('cancelling a sale from the list', () {
    /// Long-presses the first sale row as [role] and returns the requests the
    /// fake server saw, so the test can tell a real cancel from a no-op.
    Future<List<String>> openRowActions(WidgetTester tester, {required StoreContext store}) async {
      // A phone, as in test/screens: the sheet's rows need the height.
      tester.view.physicalSize = phoneSize * 2.5;
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);

      final seen = <String>[];
      final overrides = await baseOverrides(
        {
          ...routes(),
          '/sales/sa1/cancel': (o) {
            seen.add('${o.method} /sales/sa1/cancel');
            return saleDetail();
          },
        },
        store: store,
      );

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
            home: const SalesListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Karim Traders').first);
      await tester.pumpAndSettle();
      return seen;
    }

    testWidgets('an owner is offered it and the server is asked to cancel', (tester) async {
      final seen = await openRowActions(tester, store: demoStore());
      expect(find.text('Cancel memo'), findsOneWidget);

      await tester.tap(find.text('Cancel memo'));
      await tester.pumpAndSettle();
      // The confirm step stands between the sheet and the reversal.
      expect(find.textContaining('The memo stays in the list'), findsOneWidget);
      expect(seen, isEmpty, reason: 'nothing leaves until it is confirmed');

      // Money was taken on it, so what became of it is asked first (plan
      // step 4গ).
      await tester.tap(find.text('Yes, paid back'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel memo').last);
      await tester.pumpAndSettle();
      expect(seen, ['POST /sales/sa1/cancel']);
    });

    testWidgets('a seller is not: fixing and cancelling memos belong to the owner', (tester) async {
      await openRowActions(tester, store: demoStore(role: 'seller'));
      expect(find.text('Cancel memo'), findsNothing);
      expect(find.text('Edit'), findsNothing);
    });

    testWidgets('a role without sales:delete is not', (tester) async {
      await openRowActions(
        tester,
        store: StoreContext(
          id: 's1',
          name: 'Shakib Electronics',
          role: 'viewer',
          memberId: 'm1',
          permissions: const {'sales': ['read']},
          viewPurchasePrice: false,
          manageAllSales: false,
          itemSettings: ItemSettings.fromJson(const {}),
        ),
      );
      expect(find.text('Cancel memo'), findsNothing);
    });
  });

  group('cost on a till line follows the role, not the screen', () {
    /// Opens the POS with a saved cart and taps the Samsung line.
    Future<void> openLine(WidgetTester tester, {required String role}) async {
      final overrides = await baseOverrides(
        routes(),
        prefs: posDraftPrefs(),
        store: demoStore(role: role),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) {
              setCurrentL10n(context.l10n);
              return child!;
            },
            home: const PosScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Samsung Galaxy A35'));
      await tester.pumpAndSettle();
    }

    testWidgets('an owner sees what it cost and what the price earns', (tester) async {
      await openLine(tester, role: 'owner');
      expect(find.text('Purchase price'), findsOneWidget);
      expect(find.text('Profit'), findsOneWidget);
      expect(find.textContaining('on cost'), findsOneWidget);
    });

    testWidgets('a manager sees it too', (tester) async {
      await openLine(tester, role: 'manager');
      expect(find.text('Purchase price'), findsOneWidget);
      expect(find.text('Profit'), findsOneWidget);
    });

    testWidgets('a seller never does', (tester) async {
      await openLine(tester, role: 'seller');
      // Apply only exists on the sheet, so the gate is what hid the cost —
      // not a sheet that failed to open.
      expect(find.text('Apply'), findsOneWidget, reason: 'the sheet still opened');
      expect(find.text('Purchase price'), findsNothing);
      expect(find.text('Profit'), findsNothing);
      expect(find.textContaining('on cost'), findsNothing);
    });
  });

  testWidgets('on a computer, Collect takes the money for a cart that came back, and never empties it', (tester) async {
    demoCatalogItems = items();
    final router = await pumpRoutedApp(tester, routes: routes(), prefs: posDraftPrefs(), size: const Size(1280, 900));
    router.go('/pos');
    await settleApp(tester);
    // "Cart restored · Start over" is still up.
    expect(find.byType(SnackBarAction), findsOneWidget);
    await tester.tap(find.text('Collect'));
    await settleApp(tester);
    expect(find.byType(CheckoutSheet), findsOneWidget);
    expect(find.text('Cart is empty'), findsNothing);
  });

  group('the till discount is typed in place', () {
    // The saved cart: 38,900 + 2 × 5,200 + 3 × 450, with ৳300 off.
    const subtotal = 50650;

    Future<void> openTill(WidgetTester tester) async {
      final overrides = await baseOverrides(routes(), prefs: posDraftPrefs(), store: demoStore());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [...overrides, catalogProvider.overrideWith(FakeCatalog.new)].cast(),
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) {
              setCurrentL10n(context.l10n);
              return child!;
            },
            home: const PosScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(find.byType(DiscountField), find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
    }

    Finder field() => find.descendant(of: find.byType(DiscountField), matching: find.byType(TextField));
    String typed(WidgetTester tester) => tester.widget<TextField>(field()).controller!.text;

    testWidgets('the saved discount sits in the field and no sheet opens', (tester) async {
      await openTill(tester);
      expect(typed(tester), '300');
      expect(find.text(formatMoney(subtotal - 300)), findsOneWidget);

      await tester.tap(field());
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('typing updates the total as you go', (tester) async {
      await openTill(tester);
      await tester.enterText(field(), '650');
      await tester.pumpAndSettle();
      expect(find.text(formatMoney(50000)), findsOneWidget);
    });

    testWidgets('quick picks show while it has focus, and a percentage switches to %', (tester) async {
      await openTill(tester);
      expect(find.text('10%'), findsNothing);

      await tester.tap(field());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('10%'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10%'));
      await tester.pumpAndSettle();

      expect(typed(tester), '10');
      expect(find.text('−${formatMoney(5065)}'), findsOneWidget, reason: 'what 10% comes to, under the label');
      expect(find.text(formatMoney(subtotal - 5065)), findsOneWidget);
    });

    Future<void> switchTo(WidgetTester tester, String mode) async {
      await tester.tap(find.byTooltip(mode));
      await tester.pumpAndSettle();
    }

    testWidgets('in % the number typed is a percentage', (tester) async {
      await openTill(tester);
      await switchTo(tester, 'Discount in percent');
      // ৳300 is no whole percentage of ৳50,650, so the field starts empty.
      expect(typed(tester), '');
      expect(find.text(formatMoney(subtotal)), findsWidgets);

      await tester.enterText(field(), '50');
      await tester.pumpAndSettle();
      expect(find.text(formatMoney(25325)), findsOneWidget, reason: 'half of ৳50,650 off');
    });

    testWidgets('a percentage stops at 100', (tester) async {
      await openTill(tester);
      await switchTo(tester, 'Discount in percent');
      await tester.enterText(field(), '150');
      await tester.pumpAndSettle();
      expect(typed(tester), '100');
      expect(find.text(formatMoney(0)), findsOneWidget);
    });

    testWidgets('switching keeps a discount that converts exactly', (tester) async {
      await openTill(tester);
      await tester.enterText(field(), '5065');
      await tester.pumpAndSettle();

      await switchTo(tester, 'Discount in percent');
      expect(typed(tester), '10');
      await switchTo(tester, 'Discount in taka');
      expect(typed(tester), '5065');
      expect(find.text(formatMoney(subtotal - 5065)), findsOneWidget);
    });

    testWidgets('a percentage follows the cart', (tester) async {
      await openTill(tester);
      await switchTo(tester, 'Discount in percent');
      await tester.enterText(field(), '10');
      await tester.pumpAndSettle();

      // One more ৳450 cable: 10% of ৳51,100.
      final more = find.descendant(of: find.byType(QtyStepper), matching: find.byIcon(AppIcons.add)).last;
      await tester.ensureVisible(more);
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.text('−${formatMoney(5110)}'), findsOneWidget);
      expect(find.text(formatMoney(51100 - 5110)), findsOneWidget);
    });

    testWidgets('more than the subtotal snaps back to it', (tester) async {
      await openTill(tester);
      await tester.enterText(field(), '99999999');
      await tester.pumpAndSettle();
      expect(typed(tester), '$subtotal');
      expect(find.text(formatMoney(0)), findsOneWidget);
    });
  });
}

class _GuardedForm extends StatefulWidget {
  const _GuardedForm();

  @override
  State<_GuardedForm> createState() => _GuardedFormState();
}

class _GuardedFormState extends State<_GuardedForm> with UnsavedChangesGuard {
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    rememberPristine();
  }

  @override
  Object? formFingerprint() => _name.text;

  @override
  Widget build(BuildContext context) => guardPop(
        child: Scaffold(appBar: AppBar(title: const Text('Form')), body: TextField(controller: _name)),
      );
}
