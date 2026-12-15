@Tags(['screenshots'])
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/shell.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/core/app_gate.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/core/update/app_updater.dart';
import 'package:store_management_app/core/widgets/common.dart';
import 'package:store_management_app/core/widgets/form_fields.dart';
import 'package:store_management_app/core/widgets/pickers.dart';
import 'package:store_management_app/core/widgets/serial_sheet.dart';
import 'package:store_management_app/features/account/account_screens.dart';
import 'package:store_management_app/features/auth/blocked_screen.dart';
import 'package:store_management_app/features/auth/lock_screen.dart';
import 'package:store_management_app/features/auth/otp_screen.dart';
import 'package:store_management_app/features/auth/password_screens.dart';
import 'package:store_management_app/features/auth/phone_prompts.dart';
import 'package:store_management_app/features/auth/store_picker_screen.dart';
import 'package:store_management_app/features/auth/welcome_screen.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/features/items/item_form_screen.dart';
import 'package:store_management_app/features/items/items_screen.dart';
import 'package:store_management_app/features/more/more_screen.dart';
import 'package:store_management_app/features/parties/party_screens.dart';
import 'package:store_management_app/features/payments/payment_screens.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/features/reports/report_breakdown_screen.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/features/sales/sale_detail_screen.dart';
import 'package:store_management_app/features/sales/sales_list_screen.dart';
import 'package:store_management_app/features/search/search_screen.dart';
import 'package:store_management_app/features/store/store_screens.dart';
import 'package:store_management_app/features/update/update_banner.dart';
import 'package:store_management_app/features/update/update_sheet.dart';

import '../finders.dart';
import 'fixtures.dart';
import 'harness.dart';

void main() {
  setUpAll(() async {
    await loadAppFonts();
    demoCatalogItems = items();
    demoCategories = categories();
  });

  testWidgets('home (owner, light)', (tester) async {
    await shoot(tester, 'home_light', const HomeScreen(), overrides: await baseOverrides(routes()));
  });

  testWidgets('home (owner, dark)', (tester) async {
    await shoot(tester, 'home_dark', const HomeScreen(), overrides: await baseOverrides(routes()), dark: true);
  });

  testWidgets('home (owner, bangla)', (tester) async {
    await shoot(tester, 'home_bn', const HomeScreen(), overrides: await baseOverrides(routes()), locale: const Locale('bn'));
  });

  // Quick actions at the sizes that squeeze them: a 360-wide phone (where
  // "New purchase" and "Purchases (month)" used to wrap), larger text on it,
  // the smallest phone, the largest text, and Bangla (the longer language)
  // at large text.
  testWidgets('home on a 360-wide phone', (tester) async {
    await shoot(tester, 'home_360', const HomeScreen(), overrides: await baseOverrides(routes()), size: const Size(360, 1300));
  });

  testWidgets('home on a 360-wide phone at 1.3x text', (tester) async {
    await shoot(tester, 'home_360_text13', const HomeScreen(), overrides: await baseOverrides(routes()), size: const Size(360, 1500), textScale: 1.3);
  });

  testWidgets('home on a 360-wide phone in Bangla', (tester) async {
    await shoot(tester, 'home_360_bn', const HomeScreen(), overrides: await baseOverrides(routes()), size: const Size(360, 1300), locale: const Locale('bn'));
  });

  testWidgets('home narrow (320)', (tester) async {
    await shoot(tester, 'home_narrow', const HomeScreen(), overrides: await baseOverrides(routes()), size: const Size(320, 1100), dark: true);
  });

  testWidgets('home large text (2x)', (tester) async {
    await shoot(tester, 'home_text2x', const HomeScreen(), overrides: await baseOverrides(routes()), size: const Size(360, 2000), textScale: 2.0);
  });

  testWidgets('home bangla large text (1.6x)', (tester) async {
    await shoot(tester, 'home_bn_text16', const HomeScreen(),
        overrides: await baseOverrides(routes()), size: const Size(360, 1800), textScale: 1.6, locale: const Locale('bn'), dark: true);
  });

  // Home while its figures load, each beside its loaded shot above: the same
  // header, tiles and rows, with a bar where each figure will be.
  Future<List<Object>> loading({StoreContextController Function()? storeContext}) async => [
        ...await baseOverrides(routes(), storeContext: storeContext),
        homeTodayProvider.overrideWith((ref) => Completer<Never>().future),
      ];

  testWidgets('home loading (light)', (tester) async {
    await shoot(tester, 'home_loading_light', const HomeScreen(), overrides: await loading());
  });

  testWidgets('home loading (dark)', (tester) async {
    await shoot(tester, 'home_loading_dark', const HomeScreen(), overrides: await loading(), dark: true);
  });

  testWidgets('home loading (bangla)', (tester) async {
    await shoot(tester, 'home_loading_bn', const HomeScreen(), overrides: await loading(), locale: const Locale('bn'));
  });

  testWidgets('home loading narrow (320)', (tester) async {
    await shoot(tester, 'home_loading_narrow', const HomeScreen(), overrides: await loading(), size: const Size(320, 1100), dark: true);
  });

  testWidgets('home loading large text (2x)', (tester) async {
    await shoot(tester, 'home_loading_text2x', const HomeScreen(), overrides: await loading(), size: const Size(360, 2000), textScale: 2.0);
  });

  testWidgets('home loading, store not known yet', (tester) async {
    await shoot(tester, 'home_loading_store', const HomeScreen(), overrides: await loading(storeContext: LoadingStoreContext.new));
  });

  testWidgets('home tablet', (tester) async {
    await shoot(tester, 'home_tablet', const HomeScreen(), overrides: await baseOverrides(routes()), size: const Size(800, 1000));
  });

  testWidgets('home scrolled', (tester) async {
    await shoot(tester, 'home_scrolled', const HomeScreen(), overrides: await baseOverrides(routes()), interact: (tester) async {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    });
  });

  testWidgets('report breakdown items', (tester) async {
    await shoot(tester, 'report_breakdown_items',
        const ReportBreakdownScreen(query: 'from=2026-11-01&to=2026-11-18&groupBy=day'),
        overrides: await baseOverrides(routes()));
  });

  testWidgets('report breakdown customers (bangla)', (tester) async {
    await shoot(tester, 'report_breakdown_customers_bn',
        const ReportBreakdownScreen(query: 'from=2026-11-01&to=2026-11-18&groupBy=day', initialTab: BreakdownTab.customers),
        overrides: await baseOverrides(routes()), locale: const Locale('bn'));
  });

  testWidgets('purchase serials sheet', (tester) async {
    // A purchase line's serials, where they used to be a chip each on the
    // form itself until one line filled the screen.
    final serials = [for (var i = 0; i < 7; i++) 'SE17817972${(31671 + i * 7).toString().padLeft(5, '0')}'];
    await shoot(
      tester,
      'purchase_serials_sheet',
      Scaffold(
        appBar: AppBar(title: const Text('Edit purchase')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Builder(
            builder: (context) => SerialSummaryRow(
              count: serials.length,
              onTap: () => showSerialSheet(
                context,
                title: 'i-power Mobile Charger',
                serials: serials,
                onChanged: () {},
                onScan: () async {},
                onType: () async {},
              ),
            ),
          ),
        ),
      ),
      overrides: await baseOverrides(routes()),
      interact: (tester) async {
        await tester.tap(find.text('7 serials'));
        await tester.pumpAndSettle();
      },
    );
  });

  // New purchase, one shot per state, for design review: a phone still
  // waiting for its serials, typing one, serials in, their list, choosing and
  // switching a colour, switching a wire from coils to metres, editing a
  // cost, the folded parts open, and paying the supplier. The first state
  // also in dark and in Bangla.
  group('purchase', () {
    setUp(() => demoCatalogItems = purchaseItems());
    tearDown(() => demoCatalogItems = items());

    final states = <(String, Future<void> Function(WidgetTester)?, {bool dark, Locale locale})>[
      ('purchase_01_empty', null, dark: false, locale: const Locale('en')),
      ('purchase_02_serials_needed', _fillPurchase, dark: false, locale: const Locale('en')),
      ('purchase_02_serials_needed_dark', _fillPurchase, dark: true, locale: const Locale('en')),
      ('purchase_02_serials_needed_bn', _fillPurchase, dark: false, locale: const Locale('bn')),
      (
        'purchase_03_type_serial',
        (tester) async {
          await _fillPurchase(tester);
          await _tapOn(tester, find.text('Type'));
          await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'SN86123405001');
        },
        dark: false,
        locale: const Locale('en'),
      ),
      (
        'purchase_04_serials_added',
        (tester) async {
          await _fillPurchase(tester);
          await _typeSerials(tester, 3);
        },
        dark: false,
        locale: const Locale('en'),
      ),
      (
        'purchase_05_serial_list',
        (tester) async {
          await _fillPurchase(tester);
          await _typeSerials(tester, 3);
          await _tapOn(tester, find.text('3 serials'));
        },
        dark: false,
        locale: const Locale('en'),
      ),
      (
        'purchase_06_choose_colour',
        (tester) async {
          await _pickPurchaseItem(tester, 'Galaxy', 'Samsung Galaxy A35');
          await _tapOn(tester, find.text('Black'));
        },
        dark: false,
        locale: const Locale('en'),
      ),
      ('purchase_07_colour_and_coil', _fillOptions, dark: false, locale: const Locale('en')),
      (
        'purchase_08_switched_to_metre',
        (tester) async {
          await _fillOptions(tester);
          await _tapOn(tester, find.widgetWithText(ActionChip, 'm'));
        },
        dark: false,
        locale: const Locale('en'),
      ),
      (
        'purchase_09_edit_cost',
        (tester) async {
          await _pickPurchaseItem(tester, 'Type-C', 'Type-C to Lightning cable');
          await _tapOn(tester, find.text('Type-C to Lightning cable'));
        },
        dark: false,
        locale: const Locale('en'),
      ),
      (
        'purchase_10_details_open',
        (tester) async {
          await _pickSupplier(tester);
          await _tapOn(tester, find.text('Add bill no.'));
          await tester.enterText(fieldWithLabel('Bill / reference no.'), 'STD-4471');
          await _pickPurchaseItem(tester, 'Type-C', 'Type-C to Lightning cable');
          await _tapOn(tester, find.byIcon(AppIcons.add));
          await _tapOn(tester, find.text('Discount and notes'));
          await tester.enterText(find.descendant(of: find.byType(DiscountField), matching: find.byType(EditableText)).first, '38');
          await tester.enterText(fieldWithLabel('Notes'), 'Delivered by Rafiq, invoice in the drawer');
          await tester.pumpAndSettle();
        },
        dark: false,
        locale: const Locale('en'),
      ),
      (
        'purchase_11_pay_supplier',
        (tester) async {
          await _pickSupplier(tester);
          await _fillPurchase(tester);
          await _typeSerials(tester, 3);
          await _tapOn(tester, find.widgetWithText(GradientButton, 'Receive stock'));
        },
        dark: false,
        locale: const Locale('en'),
      ),
    ];
    for (final (name, interact, :dark, :locale) in states) {
      testWidgets(name, (tester) async {
        await shoot(
          tester,
          name,
          const PurchaseFormScreen(),
          dark: dark,
          locale: locale,
          overrides: [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)],
          interact: interact,
        );
      });
    }
  });

  testWidgets('home (seller)', (tester) async {
    await shoot(tester, 'home_seller', const HomeScreen(), overrides: await baseOverrides(routes(), store: demoStore(owner: false)));
  });

  testWidgets('more', (tester) async {
    await shoot(tester, 'more', const MoreScreen(), overrides: await baseOverrides(routes()));
  });

  testWidgets('more (dark)', (tester) async {
    await shoot(tester, 'more_dark', const MoreScreen(), overrides: await baseOverrides(routes()), dark: true);
  });

  // The tiles' names at the widths phones have (360, 411) at normal and
  // larger text: one size for all, one line where they fit, the rest
  // wrapped inside a two-line area every tile keeps.
  for (final (width, scale, dark) in const [(360.0, 1.0, false), (360.0, 1.3, true), (411.0, 1.0, true), (411.0, 1.3, false)]) {
    final name = 'more_${width.round()}${scale == 1.0 ? '' : '_text13'}';
    testWidgets(name, (tester) async {
      await shoot(tester, name, const MoreScreen(), overrides: await baseOverrides(routes()), size: Size(width, 1100), textScale: scale, dark: dark);
    });
  }

  testWidgets('more bangla (360)', (tester) async {
    await shoot(tester, 'more_360_bn', const MoreScreen(), overrides: await baseOverrides(routes()), size: const Size(360, 1100), locale: const Locale('bn'), dark: true);
  });

  testWidgets('more narrow (320)', (tester) async {
    await shoot(tester, 'more_narrow', const MoreScreen(), overrides: await baseOverrides(routes()), size: const Size(320, 1000), dark: true);
  });

  testWidgets('more large text (2x)', (tester) async {
    await shoot(tester, 'more_text2x', const MoreScreen(), overrides: await baseOverrides(routes()), size: const Size(360, 2000), textScale: 2.0);
  });

  testWidgets('more bangla large text (1.6x)', (tester) async {
    await shoot(tester, 'more_bn_text16', const MoreScreen(), overrides: await baseOverrides(routes()), size: const Size(360, 1500), textScale: 1.6, locale: const Locale('bn'));
  });

  testWidgets('more (seller)', (tester) async {
    await shoot(tester, 'more_seller', const MoreScreen(), overrides: await baseOverrides(routes(), store: demoStore(owner: false)));
  });

  testWidgets('more tablet', (tester) async {
    await shoot(tester, 'more_tablet', const MoreScreen(), overrides: await baseOverrides(routes()), size: const Size(900, 1000));
  });

  testWidgets('store settings', (tester) async {
    await shoot(tester, 'store_settings', const StoreSettingsScreen(), overrides: await baseOverrides(routes()), size: const Size(412, 1200));
  });

  testWidgets('sales list', (tester) async {
    await shoot(tester, 'sales_list', const SalesListScreen(), overrides: await baseOverrides(routes()));
  });

  testWidgets('sales list: Due tapped', (tester) async {
    await shoot(tester, 'sales_list_due', const SalesListScreen(), overrides: await baseOverrides(routes()), interact: (tester) async {
      await tester.tap(find.text('Due').first);
    });
  });

  testWidgets('purchases list: Payable tapped (dark)', (tester) async {
    await shoot(tester, 'purchases_list_payable', const PurchasesListScreen(), dark: true, overrides: await baseOverrides(routes()), interact: (tester) async {
      await tester.tap(find.text('Payable').first);
    });
  });

  testWidgets('search: all', (tester) async {
    await shoot(
      tester,
      'search_all',
      const GlobalSearchScreen(),
      overrides: [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)],
      interact: (tester) async => tester.enterText(find.byType(TextField), 'smart'),
    );
  });

  testWidgets('search: sales tag (bangla)', (tester) async {
    await shoot(
      tester,
      'search_sales_bangla',
      const GlobalSearchScreen(),
      locale: const Locale('bn'),
      overrides: [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)],
      interact: (tester) async {
        await tester.enterText(find.byType(TextField), 'an');
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 300));
        }
        await tester.tap(find.text('বিক্রয়').first);
      },
    );
  });

  testWidgets('items list', (tester) async {
    await shoot(tester, 'items_list', const ItemsScreen(), overrides: [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]);
  });

  testWidgets('parties list', (tester) async {
    await shoot(tester, 'parties_list', const PartiesScreen(), overrides: await baseOverrides(routes()));
  });

  testWidgets('sale detail', (tester) async {
    await shoot(tester, 'sale_detail', const SaleDetailScreen(id: 'sa3'), overrides: await baseOverrides(routes()));
  });

  testWidgets('pos cart', (tester) async {
    await shoot(
      tester,
      'pos_cart',
      const PosScreen(),
      overrides: [...await baseOverrides(routes(), prefs: posDraftPrefs()), catalogProvider.overrideWith(FakeCatalog.new)],
    );
  });

  testWidgets('welcome', (tester) async {
    await shoot(tester, 'welcome', const WelcomeScreen(), overrides: await baseOverrides(routes()));
  });

  // The sign-in pages share one look (features/auth/auth_page.dart): the mark
  // in the middle, the form on a card. In Bangla, light and dark, then the
  // first page at the sizes that hurt.
  //   flutter test --tags screenshots --run-skipped --update-goldens test/screens/screens_test.dart --plain-name "sign in"
  group('sign in', () {
    const bn = Locale('bn');
    // Soft shadows as a phone draws them (a test paints them as hard slabs),
    // put back before the test ends, which checks it.
    Future<void> soft(WidgetTester tester, String name, Widget screen, {bool dark = false, Locale locale = bn, Size size = phoneSize, double textScale = 1.0, Future<void> Function(WidgetTester)? interact}) async {
      debugDisableShadows = false;
      try {
        await shoot(tester, name, screen, overrides: await baseOverrides(routes()), dark: dark, locale: locale, size: size, textScale: textScale, interact: interact);
      } finally {
        debugDisableShadows = true;
      }
    }

    for (final (name, screen) in const <(String, Widget)>[
      ('welcome', WelcomeScreen()),
      ('otp', OtpScreen(phone: '01712345678')),
      ('password', PasswordSignInScreen(phone: '01712345678')),
      ('reset_password', ResetPasswordScreen(phone: '01712345678')),
      ('set_password', SetPasswordScreen()),
      ('your_name', YourNameScreen()),
      ('add_phone', AddPhoneScreen()),
    ]) {
      for (final dark in [false, true]) {
        testWidgets('$name${dark ? ' dark' : ''}', (tester) async {
          await soft(tester, 'auth_$name${dark ? '_dark' : ''}', screen, dark: dark, interact: (tester) async {
            if (name == 'otp') await tester.enterText(find.byKey(const ValueKey('otp-field')), '482');
          });
        });
      }
    }
    testWidgets('welcome english', (tester) async {
      await soft(tester, 'auth_welcome_en', const WelcomeScreen(), locale: const Locale('en'));
    });
    testWidgets('welcome by email', (tester) async {
      await soft(tester, 'auth_welcome_email', const WelcomeScreen(), interact: (tester) async {
        await tester.tap(find.byKey(const ValueKey('sign-in-other-way')));
      });
    });
    testWidgets('welcome with a wrong number', (tester) async {
      await soft(tester, 'auth_welcome_error', const WelcomeScreen(), interact: (tester) async {
        await tester.enterText(find.byKey(const ValueKey('phone-field')), '0171');
        await tester.tap(find.byType(GradientButton));
      });
    });
    testWidgets('welcome narrow (320) at 1.6x', (tester) async {
      await soft(tester, 'auth_welcome_320_large', const WelcomeScreen(), size: const Size(320, 568), textScale: 1.6);
    });
    testWidgets('otp narrow (320) at 1.6x', (tester) async {
      await soft(tester, 'auth_otp_320_large', const OtpScreen(phone: '01712345678'), size: const Size(320, 568), textScale: 1.6);
    });
    testWidgets('welcome tablet', (tester) async {
      await soft(tester, 'auth_welcome_tablet', const WelcomeScreen(), size: const Size(800, 1000));
    });
    for (final dark in [false, true]) {
      testWidgets('welcome desktop${dark ? ' dark' : ''}', (tester) async {
        await soft(tester, 'auth_welcome_desktop${dark ? '_dark' : ''}', const WelcomeScreen(), dark: dark, size: desktopSize);
      });
    }
  });

  // The whole app, navigation included: the phone's five tabs with the "+"
  // for each tab's own thing, and the desktop sidebar around every page.
  group('app', () {
    Future<List<Object>> overrides({Map<String, Object> prefs = const {}}) async =>
        [...await baseOverrides(routes(), prefs: prefs), catalogProvider.overrideWith(FakeCatalog.new)];

    testWidgets('phone home', (tester) async {
      await shootApp(tester, 'app_phone_home', location: '/home', overrides: await overrides());
    });

    testWidgets('phone home (dark)', (tester) async {
      await shootApp(tester, 'app_phone_home_dark', location: '/home', overrides: await overrides(), dark: true);
    });

    testWidgets('desktop home (dark)', (tester) async {
      await shootApp(tester, 'app_desktop_home_dark', location: '/home', size: desktopSize, overrides: await overrides(), dark: true);
    });

    testWidgets('phone more', (tester) async {
      await shootApp(tester, 'app_phone_more', location: '/more', overrides: await overrides());
    });

    testWidgets('phone parties', (tester) async {
      await shootApp(tester, 'app_phone_parties', location: '/parties', overrides: await overrides());
    });

    testWidgets('phone parties, suppliers (dark)', (tester) async {
      await shootApp(
        tester,
        'app_phone_parties_suppliers_dark',
        location: '/parties',
        overrides: await overrides(),
        dark: true,
        interact: (tester) => tester.tap(find.text('Suppliers')),
      );
    });

    testWidgets('phone items', (tester) async {
      await shootApp(tester, 'app_phone_items', location: '/items', overrides: await overrides());
    });

    testWidgets('phone home, scrolled down', (tester) async {
      await shootApp(
        tester,
        'app_phone_home_scrolled',
        location: '/home',
        overrides: await overrides(),
        interact: (tester) => tester.drag(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first, const Offset(0, -400)),
      );
    });

    testWidgets('tablet parties', (tester) async {
      await shootApp(tester, 'app_tablet_parties', location: '/parties', size: const Size(800, 1100), overrides: await overrides());
    });

    testWidgets('desktop home', (tester) async {
      await shootApp(tester, 'app_desktop_home', location: '/home', size: desktopSize, overrides: await overrides());
    });

    testWidgets('desktop sales, one open', (tester) async {
      await shootApp(
        tester,
        'app_desktop_sales',
        location: '/sales',
        size: desktopSize,
        overrides: await overrides(),
        interact: (tester) async => tester.tap(find.text('Nusrat Jahan').first),
      );
    });

    testWidgets('desktop new sale', (tester) async {
      await shootApp(tester, 'app_desktop_pos', location: '/pos', size: desktopSize, overrides: await overrides(prefs: posDraftPrefs()));
    });

    testWidgets('desktop items', (tester) async {
      await shootApp(tester, 'app_desktop_items', location: '/items', size: desktopSize, overrides: await overrides());
    });

    testWidgets('desktop purchases', (tester) async {
      await shootApp(tester, 'app_desktop_purchases', location: '/purchases', size: desktopSize, overrides: await overrides());
    });
  });

  // The same screens in a laptop window (Windows and browser builds).
  group('desktop', () {
    testWidgets('home', (tester) async {
      await shoot(tester, 'desktop_home', const HomeScreen(), size: desktopSize, overrides: await baseOverrides(routes()));
    });

    testWidgets('sales list', (tester) async {
      await shoot(tester, 'desktop_sales_list', const SalesListScreen(), size: desktopSize, overrides: await baseOverrides(routes()));
    });

    testWidgets('items list', (tester) async {
      await shoot(tester, 'desktop_items_list', const ItemsScreen(), size: desktopSize, overrides: [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]);
    });

    testWidgets('pos cart', (tester) async {
      await shoot(
        tester,
        'desktop_pos_cart',
        const PosScreen(),
        size: desktopSize,
        overrides: [...await baseOverrides(routes(), prefs: posDraftPrefs()), catalogProvider.overrideWith(FakeCatalog.new)],
      );
    });

    testWidgets('sale detail', (tester) async {
      await shoot(tester, 'desktop_sale_detail', const SaleDetailScreen(id: 'sa3'), size: desktopSize, overrides: await baseOverrides(routes()));
    });
  });

  testWidgets('otp', (tester) async {
    await shoot(tester, 'otp', const OtpScreen(email: 'rahim@example.com'), overrides: await baseOverrides(routes()), interact: (tester) async {
      await tester.enterText(find.byType(TextField), '482');
    });
  });

  testWidgets('lock', (tester) async {
    await shoot(tester, 'lock', const LockScreen(), overrides: await baseOverrides(routes()));
  });

  testWidgets('party detail', (tester) async {
    await shoot(tester, 'party_detail', const PartyDetailScreen(id: 'p3'), overrides: await baseOverrides(routes()));
  });

  testWidgets('item detail', (tester) async {
    await shoot(tester, 'item_detail', const ItemDetailScreen(id: 'i3'), overrides: [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]);
  });

  testWidgets('purchases list', (tester) async {
    await shoot(tester, 'purchases_list', const PurchasesListScreen(), overrides: await baseOverrides(routes()));
  });

  testWidgets('payments list', (tester) async {
    await shoot(tester, 'payments_list', const PaymentsScreen(initialType: 'IN'), overrides: await baseOverrides(routes()));
  });

  testWidgets('item form', (tester) async {
    await shoot(tester, 'item_form', const ItemFormScreen(initialType: 'product'), overrides: [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]);
  });

  testWidgets('app settings', (tester) async {
    await shoot(tester, 'app_settings', const AppSettingsScreen(), overrides: await baseOverrides(routes()));
  });

  testWidgets('store picker', (tester) async {
    await shoot(tester, 'store_picker', const StorePickerScreen(switching: true), overrides: await baseOverrides(routes()));
  });

  testWidgets('quick create sheet', (tester) async {
    await shoot(tester, 'quick_create', const _QuickCreateLauncher(), overrides: await baseOverrides(routes()));
  });
  group('in-app update', () {
    Future<List<Object>> overrides(UpdateState update, {AppGateState gate = const AppGateState()}) async => [
          ...await baseOverrides(routes(), gate: () => _FixedGate(gate)),
          appUpdateProvider.overrideWith(() => _FixedUpdate(update)),
          apkInstallerProvider.overrideWithValue(_AndroidInstaller()),
        ];
    final apk = _demoRelease.apks.first;

    testWidgets('update sheet: available', (tester) async {
      await shoot(tester, 'update_available', const _UpdateSheetLauncher(),
          overrides: await overrides(UpdateState(phase: UpdatePhase.available, release: _demoRelease, apk: apk)));
    });

    testWidgets('update sheet: downloading (dark)', (tester) async {
      await shoot(tester, 'update_downloading', const _UpdateSheetLauncher(),
          dark: true, overrides: await overrides(UpdateState(phase: UpdatePhase.downloading, release: _demoRelease, apk: apk, received: 11 * 1024 * 1024)));
    });

    testWidgets('update sheet: permission (bangla)', (tester) async {
      await shoot(tester, 'update_permission_bn', const _UpdateSheetLauncher(),
          locale: const Locale('bn'), overrides: await overrides(UpdateState(phase: UpdatePhase.needsPermission, release: _demoRelease, apk: apk, received: apk.size)));
    });

    testWidgets('update sheet: failed', (tester) async {
      await shoot(tester, 'update_failed', const _UpdateSheetLauncher(),
          overrides: await overrides(UpdateState(phase: UpdatePhase.failed, release: _demoRelease, apk: apk, failure: UpdateFailure.untrusted)));
    });

    testWidgets('normal update: banner over home', (tester) async {
      await shoot(tester, 'update_banner', const UpdateBanner(child: HomeScreen()),
          overrides: await overrides(UpdateState(phase: UpdatePhase.available, release: _demoRelease, apk: apk),
              gate: const AppGateState(latestVersion: '1.0.1', updateAvailable: true)));
    });

    testWidgets('normal update: banner over home (bangla, dark)', (tester) async {
      await shoot(tester, 'update_banner_bn_dark', const UpdateBanner(child: HomeScreen()),
          dark: true,
          locale: const Locale('bn'),
          overrides: await overrides(UpdateState(phase: UpdatePhase.available, release: _demoRelease, apk: apk),
              gate: const AppGateState(latestVersion: '1.0.1', updateAvailable: true)));
    });

    testWidgets('update required screen', (tester) async {
      await shoot(tester, 'update_required', const BlockedScreen(),
          overrides: await overrides(UpdateState(phase: UpdatePhase.available, release: _demoRelease, apk: apk),
              gate: const AppGateState(reason: GateReason.upgradeRequired, latestVersion: '1.0.1')));
    });
  });
}

/// Home with the create sheet opened on the first frame.
class _QuickCreateLauncher extends ConsumerStatefulWidget {
  const _QuickCreateLauncher();

  @override
  ConsumerState<_QuickCreateLauncher> createState() => _QuickCreateLauncherState();
}

class _QuickCreateLauncherState extends ConsumerState<_QuickCreateLauncher> {
  var _shown = false;

  @override
  Widget build(BuildContext context) {
    // Open once the store (and so the permitted actions) has loaded, as the FAB does.
    ref.listen(storeProvider, (_, store) {
      if (store == null || _shown) return;
      _shown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => showQuickCreate(context, ref));
    });
    return const HomeScreen();
  }
}

const _demoRelease = AppRelease(
  version: '1.0.1',
  buildNumber: 2,
  title: 'My Store 1.0.1',
  notes: '## Improvements\n'
      '- **Update the app from inside the app**, no Play Store needed\n'
      '- Clear message when Google sign-in is not set up\n\n'
      '## Fixes\n'
      '- Faster catalog sync on slow connections',
  apks: [ReleaseApk(id: 1, abi: 'arm64-v8a', fileName: 'my-store-1.0.1+2-arm64-v8a.apk', size: 29 * 1024 * 1024 + 400 * 1024)],
);

class _FixedUpdate extends AppUpdateController {
  _FixedUpdate(this.fixed);
  final UpdateState fixed;
  @override
  UpdateState build() => fixed;
  @override
  Future<void> check() async {}
}

/// Screens render as on a sideloaded Android install (tests run on the host OS).
class _AndroidInstaller extends ApkInstaller {
  @override
  bool get supported => true;
}

class _FixedGate extends AppGateController {
  _FixedGate(this.fixed);
  final AppGateState fixed;
  @override
  AppGateState build() => fixed;
}

/// An empty page with the update sheet opened on the first frame.
class _UpdateSheetLauncher extends ConsumerStatefulWidget {
  const _UpdateSheetLauncher();

  @override
  ConsumerState<_UpdateSheetLauncher> createState() => _UpdateSheetLauncherState();
}

class _UpdateSheetLauncherState extends ConsumerState<_UpdateSheetLauncher> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => showUpdateSheet(context, ref));
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

Future<void> _tapOn(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.last);
  await tester.pumpAndSettle();
  await tester.tap(finder.last);
  await tester.pumpAndSettle();
}

/// Picks [name] through the purchase's own search. Goes by the search icon,
/// not its words, so the Bangla shot fills it the same way.
Future<void> _pickPurchaseItem(WidgetTester tester, String query, String name) async {
  await tester.tap(find.byIcon(AppIcons.search));
  await tester.pumpAndSettle();
  await tester.enterText(find.descendant(of: find.byType(ItemPickerPanel), matching: find.byType(TextField)), query);
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(of: find.byType(ItemPickerPanel), matching: find.text(name)).first);
  await tester.pumpAndSettle();
}

/// A phone still waiting for its serials, and two of a cable.
Future<void> _fillPurchase(WidgetTester tester) async {
  await _pickPurchaseItem(tester, 'Redmi', 'Redmi Note 13 (8/256)');
  // Picking a serial-tracked item opens its serial scanner; leave it for now.
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  await _pickPurchaseItem(tester, 'Type-C', 'Type-C to Lightning cable');
  await _pickPurchaseItem(tester, 'Type-C', 'Type-C to Lightning cable');
}

/// A Galaxy bought in Black, and a wire bought by the coil.
Future<void> _fillOptions(WidgetTester tester) async {
  await _pickPurchaseItem(tester, 'Galaxy', 'Samsung Galaxy A35');
  await _tapOn(tester, find.text('Black'));
  await _tapOn(tester, find.widgetWithText(FilledButton, 'Use Black'));
  await _pickPurchaseItem(tester, 'Copper', 'Copper wire 1.5mm');
}

/// Types [count] serials onto the phone's line: the first from the line's
/// Type chip, the rest from the serial list it then opens to.
Future<void> _typeSerials(WidgetTester tester, int count) async {
  for (var i = 1; i <= count; i++) {
    if (i == 2) await _tapOn(tester, find.text('1 serial'));
    await _tapOn(tester, find.text('Type'));
    await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'SN861234050${10 + i}');
    await _tapOn(tester, find.widgetWithText(FilledButton, 'Add'));
  }
  if (count > 1) {
    await tester.binding.handlePopRoute(); // the serial list
    await tester.pumpAndSettle();
  }
}

Future<void> _pickSupplier(WidgetTester tester) async {
  await _tapOn(tester, find.text('Choose supplier'));
  await _tapOn(tester, find.text('Smart Tech Distribution'));
}
