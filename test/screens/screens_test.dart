@Tags(['screenshots'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:store_management_app/app/shell.dart';
import 'package:store_management_app/core/catalog.dart';
import 'package:store_management_app/core/providers.dart';
import 'package:store_management_app/features/account/account_screens.dart';
import 'package:store_management_app/features/auth/lock_screen.dart';
import 'package:store_management_app/features/auth/otp_screen.dart';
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
import 'package:store_management_app/features/sales/pos_screen.dart';
import 'package:store_management_app/features/sales/sale_detail_screen.dart';
import 'package:store_management_app/features/sales/sales_list_screen.dart';

import 'fixtures.dart';
import 'harness.dart';

void main() {
  setUpAll(() async {
    await loadAppFonts();
    demoCatalogItems = items();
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

  testWidgets('home scrolled', (tester) async {
    await shoot(tester, 'home_scrolled', const HomeScreen(), overrides: await baseOverrides(routes()), interact: (tester) async {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    });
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

  testWidgets('sales list', (tester) async {
    await shoot(tester, 'sales_list', const SalesListScreen(), overrides: await baseOverrides(routes()));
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
