// Layout safety net: every main screen rendered at the text sizes and phone
// widths real customers use, failing on any layout exception (an overflowed
// row, a clipped column).
//
//   flutter test test/screens/layout_test.dart
//
// It runs in the normal suite (unlike the screenshots in this folder, which
// are a review tool and are tagged out). docs/UI_UX.md §7 promises text
// scaling to 200% without clipping, and docs/UI_REDESIGN.md §1.1 lists the
// nine defects this caught the first time it ran. Add a screen here when you
// add one to the app.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:store_management_app/app/app_frame.dart';
import 'package:store_management_app/app/router.dart';
import 'package:store_management_app/app/system_ui.dart';
import 'package:store_management_app/app/theme.dart';
import 'package:store_management_app/app/window_bar.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/models/models.dart';
import 'package:store_management_app/core/print/bluetooth_printer.dart';
import 'package:store_management_app/core/update/app_updater.dart';
import 'package:store_management_app/core/widgets/premium.dart';
import 'package:store_management_app/features/account/account_screens.dart';
import 'package:store_management_app/features/admin/admin_billing_screens.dart';
import 'package:store_management_app/features/admin/admin_screens.dart';
import 'package:store_management_app/features/auth/otp_screen.dart';
import 'package:store_management_app/features/auth/password_screens.dart';
import 'package:store_management_app/features/auth/phone_prompts.dart';
import 'package:store_management_app/features/auth/welcome_screen.dart';
import 'package:store_management_app/features/billing/billing_screen.dart';
import 'package:store_management_app/features/home/home_screen.dart';
import 'package:store_management_app/features/items/item_detail_screen.dart';
import 'package:store_management_app/features/items/item_form_screen.dart';
import 'package:store_management_app/features/items/items_screen.dart';
import 'package:store_management_app/features/more/more_screen.dart';
import 'package:store_management_app/features/notifications/notification_detail_screen.dart';
import 'package:store_management_app/features/parties/party_screens.dart';
import 'package:store_management_app/features/payments/payment_screens.dart';
import 'package:store_management_app/features/printer/printer_screens.dart';
import 'package:store_management_app/features/purchases/purchase_screens.dart';
import 'package:store_management_app/features/reports/report_breakdown_screen.dart';
import 'package:store_management_app/features/reports/reports_screen.dart';
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/features/sales/sale_detail_screen.dart';
import 'package:store_management_app/features/sales/sales_list_screen.dart';
import 'package:store_management_app/features/search/search_screen.dart';
import 'package:store_management_app/features/sms/send_sms_sheet.dart';
import 'package:store_management_app/features/sms/sms_providers.dart';
import 'package:store_management_app/features/sms/sms_settings_screen.dart';
import 'package:store_management_app/features/update/update_sheet.dart';
import 'package:store_management_app/l10n/l10n.dart';

import 'fixtures.dart';
import 'harness.dart';

/// The updater held at one step, for the update sheet's layout.
/// A phone with Bluetooth on and two devices paired, or still to allow
/// "Nearby devices".
class _LayoutPrinterChannel implements PrinterChannel {
  const _LayoutPrinterChannel({this.permitted = true});
  final bool permitted;

  @override
  Future<BluetoothStatus> status() async => BluetoothStatus(available: true, enabled: true, permitted: permitted);
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<List<PairedPrinter>> paired() async => const [
        PairedPrinter(name: 'MTP-II Thermal Printer 58mm', address: '66:22:01:AA:BB:CC', isPrinter: true),
        PairedPrinter(name: 'Rahim Buds Pro', address: '11:22:33:44:55:66'),
      ];
  @override
  Future<void> send(String address, Uint8List bytes) async {}
  @override
  Future<void> openBluetoothSettings() async {}
}

const _printerPrefs = <String, Object>{'printer.address': '66:22:01:AA:BB:CC', 'printer.name': 'MTP-II Thermal Printer 58mm', 'printer.autoPrint': true};

class _HeldUpdate extends AppUpdateController {
  _HeldUpdate(this.held);
  final UpdateState held;
  @override
  UpdateState build() => held;
}

const _release = AppRelease(
  version: '2.13.0',
  buildNumber: 30,
  title: 'My Store 2.13.0',
  notes: '''**What's new in 2.13.0**

- Low-stock alerts open the items running short, with what is left and where each alert is set.

**২.১৩.০-তে নতুন**

- স্টক কমের নোটিফিকেশনে চাপলে যেসব পণ্যের স্টক কম, সেগুলোর তালিকা খোলে।''',
  apks: [ReleaseApk(id: 1, abi: 'arm64-v8a', fileName: 'my-store.apk', size: 26 * 1024 * 1024)],
);

/// Renders [screen] and fails with every layout exception it threw.
Future<void> expectNoOverflow(
  WidgetTester tester,
  String name,
  Widget screen, {
  required List<Object> overrides,
  double scale = 1.0,
  Size size = const Size(412, 892),
  Locale locale = const Locale('en'),
}) async {
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = details.toString(minLevel: DiagnosticLevel.debug);
    if (!errors.contains(text)) errors.add(text);
  };
  tester.view.physicalSize = size * 2.5;
  tester.view.devicePixelRatio = 2.5;
  tester.view.padding = const FakeViewPadding(top: 40 * 2.5, bottom: 20 * 2.5);
  tester.view.viewPadding = const FakeViewPadding(top: 40 * 2.5, bottom: 20 * 2.5);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          setCurrentL10n(context.l10n);
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: AppSystemUi(child: child!),
          );
        },
        home: screen,
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 250));
  }
  FlutterError.onError = previous;

  expect(
    errors,
    isEmpty,
    reason: '$name at text ${scale}x on ${size.width.toInt()}x${size.height.toInt()} '
        '(${locale.languageCode}) laid out badly:\n${errors.join('\n')}',
  );
}

/// Renders the whole app at [location] — router, tab bar (with Sell) or
/// desktop sidebar — and fails with every layout exception it threw.
Future<void> expectAppLaysOut(
  WidgetTester tester,
  String location, {
  required List<Object> overrides,
  double scale = 1.0,
  Size size = const Size(412, 892),
  Locale locale = const Locale('en'),
}) async {
  final errors = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = details.toString(minLevel: DiagnosticLevel.debug);
    if (!errors.contains(text)) errors.add(text);
  };
  final desktop = size.width >= 1024;
  final ratio = desktop ? 1.0 : 2.5;
  tester.view.physicalSize = size * ratio;
  tester.view.devicePixelRatio = ratio;
  if (!desktop) {
    tester.view.padding = const FakeViewPadding(top: 40 * 2.5, bottom: 20 * 2.5);
    tester.view.viewPadding = const FakeViewPadding(top: 40 * 2.5, bottom: 20 * 2.5);
  }
  addTearDown(tester.view.reset);

  late GoRouter router;
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides.cast(),
      child: Consumer(builder: (context, ref, _) {
        router = ref.watch(routerProvider);
        return MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
          builder: (context, child) {
            setCurrentL10n(context.l10n);
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: AppSystemUi(child: WindowBar(router: router, child: AppFrame(child: child!))),
            );
          },
        );
      }),
    ),
  );
  router.go(location);
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 250));
  }
  FlutterError.onError = previous;

  expect(
    errors,
    isEmpty,
    reason: '$location at text ${scale}x on ${size.width.toInt()}x${size.height.toInt()} '
        '(${locale.languageCode}) laid out badly:\n${errors.join('\n')}',
  );
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    demoCatalogItems = items();
    demoCategories = categories();
  });

  // Navigation itself: the phone's five tabs and the "+" over them at the
  // smallest phone and largest text, in Bangla, and the desktop sidebar at
  // the narrowest window that has one.
  group('whole app', () {
    Future<List<Object>> overrides() async => [
          ...await baseOverrides(routes(), prefs: posDraftPrefs()),
          catalogProvider.overrideWith(FakeCatalog.new),
        ];
    for (final location in ['/home', '/sales', '/parties', '/items', '/more']) {
      testWidgets('$location, 320 wide at 2x', (tester) async {
        await expectAppLaysOut(tester, location, overrides: await overrides(), size: const Size(320, 568), scale: 2.0);
      });
      testWidgets('$location, bangla at 1.6x', (tester) async {
        await expectAppLaysOut(tester, location, overrides: await overrides(), scale: 1.6, locale: const Locale('bn'));
      });
    }
    for (final size in [const Size(1024, 700), const Size(1280, 800)]) {
      for (final location in ['/home', '/sales', '/parties', '/items', '/pos', '/purchases', '/payments', '/expenses', '/more']) {
        testWidgets('$location, desktop ${size.width.toInt()}', (tester) async {
          await expectAppLaysOut(tester, location, overrides: await overrides(), size: size);
        });
      }
    }
    for (final location in ['/sales', '/items', '/parties', '/purchases', '/payments', '/expenses']) {
      testWidgets('$location, desktop in bangla at 1.3x', (tester) async {
        await expectAppLaysOut(tester, location, overrides: await overrides(), size: const Size(1280, 800), scale: 1.3, locale: const Locale('bn'));
      });
    }
  });

  /// Every screen under test, by name, with the overrides it needs.
  Future<Map<String, (Widget, List<Object>)>> screens() async => {
        'home': (const HomeScreen(), await baseOverrides(routes())),
        'sales': (const SalesListScreen(), await baseOverrides(routes())),
        'purchases': (const PurchasesListScreen(), await baseOverrides(routes())),
        'payments': (const PaymentsScreen(initialType: 'IN'), await baseOverrides(routes())),
        'more': (const MoreScreen(), await baseOverrides(routes())),
        'settings': (const AppSettingsScreen(), await baseOverrides(routes())),
        'settings with a printer': (
          const AppSettingsScreen(),
          [...await baseOverrides(routes(), prefs: _printerPrefs), bluetoothPrintingSupportedProvider.overrideWithValue(true)],
        ),
        'printer': (
          const PrinterSettingsScreen(),
          [...await baseOverrides(routes(), prefs: _printerPrefs), printerChannelProvider.overrideWithValue(const _LayoutPrinterChannel())],
        ),
        'printer asking': (
          const PrinterSettingsScreen(),
          [...await baseOverrides(routes()), printerChannelProvider.overrideWithValue(const _LayoutPrinterChannel(permitted: false))],
        ),
        'admin console': (const AdminHomeScreen(), await baseOverrides(adminRoutes())),
        'admin stores': (const AdminStoresScreen(), await baseOverrides(adminRoutes())),
        'admin store': (const AdminStoreDetailScreen(id: 's9'), await baseOverrides(adminRoutes())),
        'admin billing': (const AdminBillingScreen(), await baseOverrides(adminBillingRoutes())),
        'admin billing payments': (const AdminBillingPaymentsScreen(), await baseOverrides(adminBillingRoutes())),
        'admin store billing': (const AdminStoreBillingScreen(storeId: 's9'), await baseOverrides(adminBillingRoutes())),
        'billing': (const BillingScreen(), await baseOverrides(billingRoutes())),
        // Home for an owner whose trial is running out: the plan banner on top.
        'home trial': (
          const HomeScreen(),
          await baseOverrides(routes(), store: demoStore(billing: StoreBilling.fromJson({...trialSubscription(), 'daysLeft': 2}))),
        ),
        // A page the plan doesn't include, standing in for the page.
        'plan gate': (
          const PlanGate(feature: PlanFeature.loans, child: SizedBox.shrink()),
          await baseOverrides(routes(), store: demoStore(billing: StoreBilling.fromJson({...trialSubscription(), 'features': const ['returns']}))),
        ),
        'reports': (const ReportsScreen(), await baseOverrides(routes())),
        'report breakdown': (
          const ReportBreakdownScreen(query: 'from=2026-11-01&to=2026-11-18&groupBy=day'),
          await baseOverrides(routes()),
        ),
        'sale detail': (const SaleDetailScreen(id: 'sa3'), await baseOverrides(routes())),
        'party detail': (const PartyDetailScreen(id: 'p3'), await baseOverrides(routes())),
        'items': (const ItemsScreen(), [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]),
        // What "See all" and a low-stock notification open: two filters set,
        // and every row naming its alert level.
        'stock list': (
          const ItemsScreen(initialStock: StockFilter.restock, initialStatus: 'active'),
          [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)],
        ),
        'parties': (const PartiesScreen(), await baseOverrides(routes())),
        'stock notification': (
          const NotificationDetailScreen(id: 'n7'),
          [
            ...await baseOverrides({
              ...routes(),
              '/notifications': (_) => {
                'data': {
                  'metadata': {'total': 1, 'limit': 50, 'offset': 0, 'hasMore': false},
                  'data': [
                    {
                      'id': 'n7',
                      'title': 'স্টক কমে এসেছে',
                      'message': '২টি পণ্যের স্টক রিঅর্ডার লেভেলে নেমে এসেছে।',
                      'type': 'warning',
                      'isRead': false,
                      'link': '/items/products',
                      'createdAt': DateTime.now().toIso8601String(),
                    },
                  ],
                },
              },
            }),
            catalogProvider.overrideWith(FakeCatalog.new),
          ],
        ),
        'item detail': (const ItemDetailScreen(id: 'i3'), [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]),
        'item form': (const ItemFormScreen(initialType: 'product'), [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]),
        'search': (const GlobalSearchScreen(), [...await baseOverrides(routes()), catalogProvider.overrideWith(FakeCatalog.new)]),
        'sms settings': (const SmsSettingsScreen(), await baseOverrides(routes())),
        'notification detail': (
          const NotificationDetailScreen(id: 'n1'),
          await baseOverrides({
            ...routes(),
            '/notifications': (_) => {
              'data': {
                'metadata': {'total': 1, 'limit': 50, 'offset': 0, 'hasMore': false},
                'data': [
                  {
                    'id': 'n1',
                    'title': 'পেমেন্টের তারিখ দেওয়া হয়েছে',
                    'message': 'Nusrat Jahan ১২ নভেম্বর ২০২৬, দুপুর ১২:০০-এর মধ্যে ৳৫,৮০০ দেবেন বলেছেন। ইনভয়েস INV-1043 · 01819-556677',
                    'type': 'info',
                    'isRead': false,
                    'link': '/sales/64b0000000000000000000a3',
                    'createdAt': DateTime.now().toIso8601String(),
                  },
                ],
              },
            },
            '/sales/64b0000000000000000000a3': (_) => saleDetail(),
          }),
        ),
        // The counter's own sheet, with an unpaid bill so the promised date
        // and the message switch are both on screen.
        'checkout': (
          const Scaffold(
            body: CheckoutSheet(
              total: 3000,
              initialReceived: 500,
              initialMethod: 'cash',
              initialNotes: '',
              hasParty: true,
              smsOffered: true,
            ),
          ),
          await baseOverrides(routes()),
        ),
        // The wording editor, which the settings screen keeps collapsed: its
        // chips, example and counter have to survive big text on their own.
        'sms template': (
          Scaffold(
            body: SingleChildScrollView(
              child: SmsTemplateEditor(
                language: 'bn',
                title: 'বাংলা message',
                controller: TextEditingController(text: '{store}: বিল {total}, জমা {received}, বাকি {due}। ধন্যবাদ।'),
                placeholders: const ['store', 'name', 'total', 'received', 'due', 'invoice', 'date', 'storePhone'],
                maxLength: 480,
                enabled: true,
                storeName: 'Shakib Electronics',
                storePhone: '01712345678',
                onChanged: () {},
              ),
            ),
          ),
          await baseOverrides(routes()),
        ),
        // The sheet's own scroll view, as showAppSheet gives it.
        'sms sheet': (
          Scaffold(
            body: SingleChildScrollView(
              child: SendSmsSheetBody(
                target: SmsTarget.dueReminder(partyId: 'p3', partyName: 'Dhaka Gadget House'),
              ),
            ),
          ),
          await baseOverrides(routes()),
        ),
        'update sheet': (
          Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(24), child: UpdatePanel(onLater: () {}))),
          [
            ...await baseOverrides(routes()),
            appUpdateProvider.overrideWith(
              () => _HeldUpdate(UpdateState(phase: UpdatePhase.downloading, release: _release, apk: _release.apks.first, received: 9 * 1024 * 1024)),
            ),
          ],
        ),
        'pos': (
          const PosScreen(),
          [...await baseOverrides(routes(), prefs: posDraftPrefs()), catalogProvider.overrideWith(FakeCatalog.new)],
        ),
      };

  // Text sizes: the default, and the ones the OS offers up to 200%.
  for (final scale in [1.0, 1.3, 1.6, 2.0]) {
    group('text ${scale}x', () {
      for (final name in [
        'home',
        'sales',
        'purchases',
        'payments',
        'more',
        'settings',
        'sale detail',
        'party detail',
        'items',
        'stock list',
        'parties',
        'stock notification',
        'report breakdown',
        'item detail',
        'item form',
        'search',
        'pos',
        'sms settings',
        'sms sheet',
        'sms template',
        'checkout',
        'notification detail',
        'update sheet',
        'admin console',
        'admin stores',
        'admin store',
        'admin billing',
        'admin billing payments',
        'admin store billing',
        'billing',
        'home trial',
        'plan gate',
        'settings with a printer',
        'printer',
        'printer asking',
      ]) {
        testWidgets(name, (tester) async {
          final (screen, overrides) = (await screens())[name]!;
          await expectNoOverflow(tester, name, screen, overrides: overrides, scale: scale);
        });
      }
    });
  }

  // Small phones: a 360x640 Android is still common, and 320 wide is the floor.
  for (final size in [const Size(360, 640), const Size(320, 568)]) {
    group('${size.width.toInt()} wide', () {
      for (final name in ['home', 'update sheet', 'sales', 'items', 'stock list', 'parties', 'payments', 'stock notification', 'sale detail', 'party detail', 'more', 'pos', 'sms settings', 'sms sheet', 'sms template', 'checkout', 'notification detail', 'reports', 'report breakdown', 'admin console', 'admin store', 'admin billing', 'admin billing payments', 'admin store billing', 'billing', 'home trial', 'plan gate', 'settings with a printer', 'printer', 'printer asking']) {
        testWidgets(name, (tester) async {
          final (screen, overrides) = (await screens())[name]!;
          await expectNoOverflow(tester, name, screen, overrides: overrides, size: size);
        });
      }
    });
  }

  // Bangla is the longer language; check it at the size that hurts most.
  group('bangla, text 1.6x', () {
    for (final name in ['home', 'update sheet', 'more', 'pos', 'sales', 'stock list', 'parties', 'payments', 'stock notification', 'settings', 'sms settings', 'sms sheet', 'sms template', 'checkout', 'notification detail', 'reports', 'report breakdown', 'admin console', 'admin store', 'admin billing', 'admin billing payments', 'admin store billing', 'billing', 'home trial', 'plan gate', 'settings with a printer', 'printer', 'printer asking']) {
      testWidgets(name, (tester) async {
        final (screen, overrides) = (await screens())[name]!;
        await expectNoOverflow(tester, name, screen, overrides: overrides, scale: 1.6, locale: const Locale('bn'));
      });
    }
  });

  // The sign-in pages share one layout (features/auth/auth_page.dart): the
  // smallest phone at large Bangla text, the largest text, a desktop window
  // (a phone-wide column in the middle), and a phone with the keyboard up.
  group('sign in', () {
    const pages = <String, Widget>{
      'welcome': WelcomeScreen(),
      'otp': OtpScreen(phone: '01712345678'),
      'otp by email': OtpScreen(email: 'a-long-address.for-the-shop@example.com'),
      'password': PasswordSignInScreen(phone: '01712345678'),
      'reset password': ResetPasswordScreen(phone: '01712345678'),
      'set password': SetPasswordScreen(),
      'your name': YourNameScreen(),
      'add phone': AddPhoneScreen(),
    };
    for (final MapEntry(key: name, value: screen) in pages.entries) {
      testWidgets('$name, 320 wide in bangla at 1.6x', (tester) async {
        await expectNoOverflow(tester, name, screen, overrides: await baseOverrides(routes()), size: const Size(320, 568), scale: 1.6, locale: const Locale('bn'));
      });
      testWidgets('$name at 2x', (tester) async {
        await expectNoOverflow(tester, name, screen, overrides: await baseOverrides(routes()), scale: 2.0);
      });
      testWidgets('$name, desktop', (tester) async {
        await expectNoOverflow(tester, name, screen, overrides: await baseOverrides(routes()), size: const Size(1280, 800));
        final card = tester.getRect(find.byType(AppCard).first);
        expect(card.width, lessThanOrEqualTo(440));
        expect(card.center.dx, 640);
      });
    }

    testWidgets('the mark sits in the middle, above the form', (tester) async {
      await expectNoOverflow(tester, 'welcome', const WelcomeScreen(), overrides: await baseOverrides(routes()), locale: const Locale('bn'));
      final mark = tester.getRect(find.byType(Image));
      expect(mark.center.dx, 206);
      expect(mark.bottom, lessThan(tester.getRect(find.byType(AppCard)).top));
    });

    for (final MapEntry(key: name, value: screen) in {'welcome': pages['welcome']!, 'password': pages['password']!}.entries) {
      testWidgets('$name with the keyboard up: the button scrolls into reach', (tester) async {
        tester.view.viewInsets = const FakeViewPadding(bottom: 280 * 2.5);
        await expectNoOverflow(tester, name, screen, overrides: await baseOverrides(routes()), size: const Size(360, 640), scale: 1.3, locale: const Locale('bn'));
        await tester.ensureVisible(find.byType(GradientButton));
        await tester.pump();
        expect(tester.getRect(find.byType(GradientButton)).bottom, lessThanOrEqualTo(640 - 280));
      });
    }
  });
}
