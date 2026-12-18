import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/app_gate.dart';
import '../core/models/models.dart';
import '../core/providers.dart';
import '../core/utils/dates.dart';
import '../core/widgets/readable_width.dart';
import '../core/widgets/setting_finder.dart';
import '../features/account/account_screens.dart';
import '../features/admin/admin_billing_screens.dart';
import '../features/admin/admin_screens.dart';
import '../features/admin/admin_templates_screens.dart';
import '../features/auth/app_lock.dart';
import '../features/auth/blocked_screen.dart';
import '../features/auth/lock_screen.dart';
import '../features/auth/otp_screen.dart';
import '../features/auth/password_screens.dart';
import '../features/auth/phone_prompts.dart';
import '../features/auth/store_picker_screen.dart';
import '../features/auth/welcome_screen.dart';
import '../features/billing/billing_screen.dart';
import '../features/branches/all_shops.dart';
import '../features/branches/branch_catalog.dart';
import '../features/branches/branches_screen.dart';
import '../features/cash_close/cash_close_screens.dart';
import '../features/catalog/catalog_screens.dart';
import '../features/finance/expense_form.dart';
import '../features/finance/expense_screens.dart';
import '../features/finance/loan_screens.dart';
import '../features/home/getting_started.dart' show PresetItemsScreen;
import '../features/home/home_screen.dart';
import '../features/home/home_tiles_screen.dart';
import '../features/items/item_detail_screen.dart';
import '../features/items/item_form_screen.dart';
import '../features/items/items_screen.dart';
import '../features/items/serial_numbers_screen.dart';
import '../features/items/shop_modules.dart' show DailyPriceScreen, ExpiringScreen;
import '../features/labels/labels_screen.dart';
import '../features/more/feedback_screen.dart';
import '../features/more/more_screen.dart';
import '../features/more/what_you_can_do_screen.dart';
import '../features/notifications/notification_detail_screen.dart';
import '../features/notifications/notification_settings_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/online_orders/online_order_screens.dart';
import '../features/parties/party_screens.dart';
import '../features/parties/party_settings_screen.dart';
import '../features/payments/payment_screens.dart';
import '../features/printer/printer_screens.dart' show PrinterSettingsScreen;
import '../features/purchases/purchase_screens.dart';
import '../features/reports/report_breakdown_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/returns/returns_screens.dart';
import '../features/sales/installment_settings_screen.dart';
import '../features/sales/installments.dart' show InstallmentsScreen;
import '../features/sales/pos_screen.dart';
import '../features/sales/sale_detail_screen.dart';
import '../features/sales/sales_list_screen.dart';
import '../features/sales/sites_screen.dart';
import '../features/sales/unsent_screens.dart';
import '../features/search/search_screen.dart';
import '../features/shop/create_store_screen.dart';
import '../features/shop/more_features_screen.dart';
import '../features/sms/sms_settings_screen.dart';
import '../features/staff/staff_screens.dart';
import '../features/store/invoice_settings_screen.dart';
import '../features/store/roles_screen.dart';
import '../features/store/store_screens.dart';
import '../features/suppliers/shop_requests.dart';
import '../features/suppliers/supplier_access.dart' show SupplierItemsScreen;
import '../features/suppliers/supplier_home_screen.dart';
import '../features/tools/tools_screens.dart';
import '../features/transfers/new_transfer_screen.dart';
import '../features/transfers/transfer_screens.dart';
import '../features/warranty/claim_screens.dart';
import '../features/warranty/settle_units_screen.dart';
import '../features/warranty/take_in_screen.dart';
import '../features/warranty/warranty_gate.dart';
import '../features/warranty/warranty_home_screen.dart';
import '../features/warranty/warranty_stock_screens.dart';
import '../l10n/l10n.dart';
import 'shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Re-runs the router redirect when the session, lock or app gate changes.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(sessionProvider, (previous, next) {
      if (previous?.status != next.status ||
          previous?.activeStoreId != next.activeStoreId ||
          previous?.needsName != next.needsName ||
          previous?.askPassword != next.askPassword ||
          previous?.askPhone != next.askPhone ||
          previous?.supplierShops.isEmpty != next.supplierShops.isEmpty) {
        notifyListeners();
      }
    });
    ref.listen(appLockProvider.select((s) => s.locked), (_, _) => notifyListeners());
    ref.listen(appGateProvider.select((s) => s.reason), (_, _) => notifyListeners());
  }
}

/// Where the router sends a location given the app state
/// (docs/ARCHITECTURE.md §5). Pure so it can be unit tested.
String? appRedirect({
  required String location,
  required SessionStatus session,
  required bool locked,
  required bool blocked,
  bool needsName = false,
  bool askPassword = false,
  bool askPhone = false,
  bool supplier = false,
}) {
  if (blocked) return location == '/blocked' ? null : '/blocked';
  final onAuth = location == '/welcome' || location == '/otp' || location == '/password' || location == '/password-reset';
  if (session == SessionStatus.signedOut) return onAuth ? null : '/welcome';
  if (locked) return location == '/lock' ? null : '/lock';
  // Plan step 3: a new account by number gives its name first, then an
  // account without a number is asked for one once.
  if (needsName) return location == '/your-name' ? null : '/your-name';
  // Round ত৬: after a code sign-in, a password is offered ("পরে করব" skips it).
  if (askPassword) return location == '/set-password' ? null : '/set-password';
  final addingPhone = location.startsWith('/add-phone');
  if (askPhone) return addingPhone ? null : '/add-phone';
  if (session == SessionStatus.needsStore) {
    // The admin console is store-less by nature, and a platform admin may own
    // no shop at all: sending them to the store picker would leave them with
    // nowhere to go (API_CONTRACT 16).
    final allowed = location.startsWith('/stores') || location.startsWith('/invitations') || location.startsWith('/admin') || addingPhone;
    if (allowed) return null;
    // Someone who only supplies shops (NEXT_TASKS ২০) has their own pages, and
    // their account: no store is asked of them.
    if (!supplier) return '/stores';
    final theirs = location == '/supplier' || const ['/supplier/', '/account', '/devices', '/settings', '/delete-account'].any(location.startsWith);
    return theirs ? null : '/supplier';
  }
  if (onAuth || location == '/lock' || location == '/stores' || location == '/blocked' || location == '/your-name' || location == '/set-password') return '/home';
  return null;
}

/// The days a report notification (or the report's expense line) asked for,
/// when it carried any.
///
/// Both dates or neither: half a range is not a range, and the screen's own
/// default is a better answer than a window with one end missing.
DateRangeValue? _reportRange(GoRouterState state) {
  final from = DateTime.tryParse(state.uri.queryParameters['from'] ?? '');
  final to = DateTime.tryParse(state.uri.queryParameters['to'] ?? '');
  if (from == null || to == null) return null;
  // Named where the days have a name, so a daily summary opens on "Today"
  // (or "Yesterday", once the night has passed) rather than on its dates.
  return DateRangeValue.named(from, to);
}

/// The detailed breakdown, opened on the section that was pressed.
///
/// The link carries the report's own query plus `tab`, so the screen asks for
/// the identical report the screen behind it is showing — and a link followed
/// cold still lands on the right days rather than on this month.
ReportBreakdownScreen _breakdown(GoRouterState state) {
  final params = Map<String, String>.from(state.uri.queryParameters);
  final tab = params.remove('tab');
  return ReportBreakdownScreen(
    query: Uri(queryParameters: params).query,
    initialTab: BreakdownTab.values.firstWhere((t) => t.name == tab, orElse: () => BreakdownTab.items),
  );
}

/// A page over the tabs. On desktop it stays at a readable width
/// ([ReadableWidth]) unless it is built for the whole window ([wide]: the
/// two-pane New sale, reports and their charts).
GoRoute _page(String path, Widget Function(GoRouterState state) build, {List<RouteBase> routes = const [], bool wide = false}) => GoRoute(
      path: path,
      parentNavigatorKey: rootNavigatorKey,
      builder: (_, state) {
        // `?at=` names a setting on the page, from the search in More.
        final page = switch (state.uri.queryParameters['at']) {
          final title? when title.isNotEmpty => SettingFinder(title: title, child: build(state)),
          _ => build(state),
        };
        return wide ? page : ReadableWidth(child: page);
      },
      routes: routes,
    );

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      return appRedirect(
        location: state.matchedLocation,
        session: session.status,
        locked: ref.read(appLockProvider).locked,
        blocked: ref.read(appGateProvider).blocked,
        needsName: session.needsName,
        askPassword: session.askPassword,
        askPhone: session.askPhone,
        supplier: session.supplierShops.isNotEmpty,
      );
    },
    routes: [
      GoRoute(path: '/blocked', builder: (_, _) => const BlockedScreen()),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(
        path: '/password',
        builder: (_, state) => PasswordSignInScreen(email: state.uri.queryParameters['email'], phone: state.uri.queryParameters['phone']),
      ),
      GoRoute(
        path: '/password-reset',
        builder: (_, state) => ResetPasswordScreen(email: state.uri.queryParameters['email'], phone: state.uri.queryParameters['phone']),
      ),
      GoRoute(path: '/set-password', builder: (_, _) => const SetPasswordScreen()),
      GoRoute(
        path: '/otp',
        builder: (_, state) => OtpScreen(email: state.uri.queryParameters['email'] ?? '', phone: state.uri.queryParameters['phone'] ?? ''),
      ),
      GoRoute(path: '/your-name', builder: (_, _) => const YourNameScreen()),
      GoRoute(
        path: '/add-phone',
        builder: (_, _) => const AddPhoneScreen(),
        routes: [
          GoRoute(
            path: 'code',
            builder: (_, state) => OtpScreen(phone: state.uri.queryParameters['phone'] ?? '', addingPhone: true),
          ),
        ],
      ),
      // Deleting an account made from a number: confirmed by SMS code.
      GoRoute(
        path: '/delete-account/code',
        builder: (_, state) => OtpScreen(phone: state.uri.queryParameters['phone'] ?? '', deletingAccount: true),
      ),
      GoRoute(path: '/lock', builder: (_, _) => const LockScreen()),
      GoRoute(path: '/stores', builder: (_, _) => const StorePickerScreen()),
      _page('/stores/switch', (_) => const StorePickerScreen(switching: true)),
      GoRoute(path: '/stores/new', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const CreateStoreScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/items',
              builder: (_, _) => const ItemsScreen(),
              routes: [
                _page(
                  'new',
                  (s) => ItemFormScreen(
                    copyFromId: s.uri.queryParameters['copy'],
                    initialType: s.uri.queryParameters['type'] ?? 'product',
                    initialCode: s.uri.queryParameters['code'],
                    initialName: s.uri.queryParameters['name'],
                    initialSalePrice: double.tryParse(s.uri.queryParameters['price'] ?? ''),
                    returnCreated: s.uri.queryParameters['pick'] == '1',
                  ),
                ),
                // The Items list already filtered to what is running short
                // (home "See all", a low-stock notification). Before `:id`,
                // which would otherwise read "stock" as an item id.
                _page(
                  'stock/:filter',
                  (s) => ItemsScreen(
                    initialStock: StockFilter.parse(s.pathParameters['filter']) ?? StockFilter.restock,
                    initialStatus: 'active',
                  ),
                ),
                // Plan step 5 modules, before `:id`: expiry (ঠ২), today's price (ঠ৭).
                _page('expiring', (_) => const ExpiringScreen()),
                // The shop type's ready-made list (plan step 6, ড১).
                _page('presets', (_) => const PresetItemsScreen()),
                _page('daily-price', (_) => const DailyPriceScreen()),
                _page(':id', (s) => ItemDetailScreen(id: s.pathParameters['id']!)),
                _page(':id/serials', (s) => SerialNumbersScreen(itemId: s.pathParameters['id']!)),
                _page(':id/edit', (s) => ItemFormScreen(editId: s.pathParameters['id'])),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/sales',
              builder: (_, _) => const SalesListScreen(),
              routes: [
                // Memos on this phone not yet in the shop's account (plan
                // step 4খ); before ':id', which would take "unsent" for one.
                _page('unsent', (_) => const UnsentListScreen()),
                _page('unsent/:id', (s) => UnsentMemoScreen(id: s.pathParameters['id']!)),
                _page(':id', (s) => SaleDetailScreen(id: s.pathParameters['id']!)),
                _page(':id/edit', (s) => PosScreen(editId: s.pathParameters['id']), wide: true),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/parties',
              builder: (_, _) => const PartiesScreen(),
              routes: [
                _page('new', (s) => PartyFormScreen(initialType: s.uri.queryParameters['type'] ?? 'customer')),
                _page(':id', (s) => PartyDetailScreen(id: s.pathParameters['id']!)),
                _page(':id/edit', (s) => PartyFormScreen(editId: s.pathParameters['id'])),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [GoRoute(path: '/more', builder: (_, _) => const MoreScreen())]),
          // Purchases as a tab, in place of Sales, where the shop buys first
          // (StoreContext.buysFirst); everywhere else they are the page below.
          StatefulShellBranch(routes: [GoRoute(path: '/buying', builder: (_, _) => const PurchasesListScreen(tab: true))]),
        ],
      ),
      // Full-screen pages pushed over the tabs.
      _page('/pos', (s) => PosScreen(startWithScan: s.uri.queryParameters['scan'] == '1', itemId: s.uri.queryParameters['item']), wide: true),
      _page('/sales-returns', (_) => const ReturnsListScreen(kind: ReturnKind.sales), routes: [
        _page('new', (s) => PlanGate(feature: PlanFeature.returns, child: NewReturnScreen(kind: ReturnKind.sales, initialQuery: s.uri.queryParameters['q']))),
        _page(':id', (s) => ReturnDetailScreen(kind: ReturnKind.sales, id: s.pathParameters['id']!)),
      ]),
      // Sales as a page, where Purchases has their tab.
      _page('/sales-list', (_) => const SalesListScreen(tab: false)),
      // The lists that open a record beside them have the whole window.
      _page('/purchases', (_) => const PurchasesListScreen(), wide: true, routes: [
        _page('new', (s) => PurchaseFormScreen(itemIds: s.uri.queryParameters['items']?.split(',') ?? const [], requestId: s.uri.queryParameters['request'])),
        _page(':id', (s) => PurchaseDetailScreen(id: s.pathParameters['id']!)),
        _page(':id/edit', (s) => PurchaseFormScreen(editId: s.pathParameters['id'])),
      ]),
      // Goods asked of a supplier who has their own login, and what they see
      // (NEXT_TASKS ২০); `new` before `:id`.
      _page('/supplier-requests', (s) => ShopRequestsScreen(partyId: s.uri.queryParameters['party']), routes: [
        _page('new', (s) => PlanGate(feature: PlanFeature.supplierLogin, child: NewRequestScreen(partyId: s.uri.queryParameters['party'] ?? ''))),
        _page(':id', (s) => ShopRequestScreen(id: s.pathParameters['id']!)),
      ]),
      _page('/supplier-access/:partyId/items', (s) => SupplierItemsScreen(partyId: s.pathParameters['partyId']!)),
      // The supplier's own side: no store is open here.
      _page('/supplier', (_) => const SupplierHomeScreen(), routes: [
        _page('shops/:id', (s) => SupplierShopScreen(id: s.pathParameters['id']!)),
        _page('requests/:id', (s) => SupplierAnswerScreen(id: s.pathParameters['id']!)),
      ]),
      _page('/purchase-returns', (_) => const ReturnsListScreen(kind: ReturnKind.purchase), routes: [
        _page(
          'new',
          (s) => PlanGate(
            feature: PlanFeature.returns,
            child: NewReturnScreen(
              kind: ReturnKind.purchase,
              initialQuery: s.uri.queryParameters['q'],
              initialType: s.uri.queryParameters['type'],
            ),
          ),
        ),
        _page(':id', (s) => ReturnDetailScreen(kind: ReturnKind.purchase, id: s.pathParameters['id']!)),
      ]),
      _page('/payments', (s) => PaymentsScreen(initialType: s.uri.queryParameters['type'] ?? 'IN'), wide: true, routes: [
        _page(
          'new',
          (s) => PaymentFormScreen(
            type: s.uri.queryParameters['type'] ?? 'IN',
            partyId: s.uri.queryParameters['partyId'],
            focusSaleId: s.uri.queryParameters['saleId'],
            partOfSale: s.uri.queryParameters['part'] == '1',
          ),
        ),
        _page(':id', (s) => PaymentDetailScreen(id: s.pathParameters['id']!)),
        _page(':id/edit', (s) => PaymentFormScreen(editId: s.pathParameters['id'])),
      ]),
      _page('/expenses', (state) => ExpensesScreen(initialRange: _reportRange(state)), wide: true, routes: [
        _page('new', (s) => ExpenseFormScreen(personal: s.uri.queryParameters['personal'] == '1')),
        _page(':id', (s) => ExpenseDetailScreen(id: s.pathParameters['id']!)),
        _page(':id/edit', (s) => ExpenseFormScreen(editId: s.pathParameters['id'])),
      ]),
      // Cash close (plan step 4গ): history and count before `:id`.
      _page('/cash-close', (_) => const CashCloseScreen(), routes: [
        _page('count', (_) => const CashCountScreen()),
        _page('history', (s) => CashHistoryScreen(userId: s.uri.queryParameters['userId'], name: s.uri.queryParameters['name'])),
        _page(':id', (s) => CashCloseDetailScreen(id: s.pathParameters['id']!, fresh: s.uri.queryParameters['fresh'] == '1')),
      ]),
      _page('/loans', (_) => const LoansScreen(), routes: [
        _page('new', (_) => const PlanGate(feature: PlanFeature.loans, child: LoanFormScreen())),
        _page(':id', (s) => LoanDetailScreen(id: s.pathParameters['id']!)),
      ]),
      _page('/staff', (_) => const StaffScreen(), routes: [
        _page('new', (_) => const PlanGate(feature: PlanFeature.staff, child: StaffFormScreen())),
        _page(':id', (s) => StaffDetailScreen(id: s.pathParameters['id']!)),
        _page(':id/edit', (s) => PlanGate(feature: PlanFeature.staff, child: StaffFormScreen(editId: s.pathParameters['id']))),
      ]),
      _page('/leaves', (s) => LeavesScreen(initialStatus: s.uri.queryParameters['status'])),
      _page('/online-orders', (_) => const OnlineOrdersScreen(), routes: [
        _page(':id', (s) => OnlineOrderDetailScreen(id: s.pathParameters['id']!)),
      ]),
      _page('/reports', (state) => ReportsScreen(initialRange: _reportRange(state)), wide: true, routes: [
        _page('breakdown', _breakdown, wide: true),
      ]),
      _page('/price-checker', (_) => const PriceCheckerScreen()),
      // Warranty's pages, each behind the store's Enable warranty switch.
      _page('/warranty', (s) => WarrantyGate(child: WarrantyHomeScreen(initialPile: s.uri.queryParameters['pile']))),
      _page('/warranty/stock', (s) => WarrantyGate(child: WarrantyStockScreen(initialStatus: s.uri.queryParameters['status']))),
      _page(
        '/warranty/received',
        (s) => WarrantyGate(
          child: SettleUnitsScreen(supplierId: s.uri.queryParameters['supplier'], unitId: s.uri.queryParameters['unit']),
        ),
      ),
      _page('/warranty/claims', (_) => const WarrantyGate(child: ClaimsListScreen()), routes: [
        _page(
          'new',
          (s) => WarrantyGate(
            child: TakeInScreen(
              initialQuery: s.uri.queryParameters['q'],
              saleId: s.uri.queryParameters['saleId'],
              saleItemId: s.uri.queryParameters['line'],
            ),
          ),
        ),
        _page(':id', (s) => WarrantyGate(child: ClaimDetailScreen(id: s.pathParameters['id']!))),
      ]),
      _page('/notifications', (_) => const NotificationsScreen(), routes: [
        // `extra` carries the row that was tapped, so the page draws at once;
        // opened cold from a deep link it loads the notification itself.
        _page(
          ':id',
          (s) => NotificationDetailScreen(
            id: s.pathParameters['id']!,
            initial: s.extra is AppNotification ? s.extra! as AppNotification : null,
          ),
        ),
      ]),
      _page('/search', (_) => const GlobalSearchScreen()),
      _page('/invitations/:id', (s) => InvitationScreen(id: s.pathParameters['id']!)),
      _page('/categories', (_) => const CategoriesScreen()),
      _page('/units', (_) => const UnitsScreen()),
      _page('/item-settings', (_) => const ItemSettingsScreen()),
      _page('/invoice-settings', (_) => const InvoiceSettingsScreen()),
      _page('/party-settings', (_) => const PartySettingsScreen()),
      _page('/sms-settings', (_) => const SmsSettingsScreen()),
      _page('/notification-settings', (_) => const NotificationSettingsScreen()),
      _page('/store-settings', (_) => const StoreSettingsScreen()),
      _page('/members', (_) => const MembersScreen()),
      _page('/roles', (_) => const RolesScreen()),
      _page('/branches', (_) => const BranchesScreen()),
      // Every shop of the group on one page, for the main store's owner (plan step 5ক).
      _page('/branches/all', (_) => const AllShopsScreen()),
      // The main store's products and people in its branches (plan step 5গ).
      _page('/branches/prices', (_) => const PriceSyncScreen()),
      _page('/branches/own-items', (_) => const OwnItemsScreen()),
      // Plan step 5: a customer site's statement (ঠ৯), installments (ঠ১০).
      _page('/sites', (_) => const SitesScreen()),
      // Barcode labels waiting to be printed (NEXT_TASKS ৫৮).
      _page('/labels', (_) => const LabelsScreen(), wide: true),
      _page('/sites/:id', (s) => SiteStatementScreen(id: s.pathParameters['id']!)),
      _page('/installments', (_) => const InstallmentsScreen()),
      _page('/home-tiles', (_) => const HomeTilesScreen(), wide: true),
      _page('/installment-settings', (_) => const InstallmentSettingsScreen()),
      _page('/branches/people', (_) => const BranchPeopleScreen()),
      // Goods between the shops (plan step 5খ): `new` before `:id`.
      _page('/transfers', (_) => const TransfersScreen(), routes: [
        _page('new', (s) => NewTransferScreen(itemId: s.uri.queryParameters['itemId'])),
        _page(':id', (s) => TransferDetailScreen(id: s.pathParameters['id']!)),
        _page(':id/receive', (s) => ReceiveTransferScreen(id: s.pathParameters['id']!)),
      ]),
      _page('/more-features', (s) => MoreFeaturesScreen(find: s.uri.queryParameters['find'] ?? '')),
      _page('/what-you-can-do', (_) => const WhatYouCanDoScreen()),
      _page('/roles/:role', (s) => PlanGate(feature: PlanFeature.customRoles, child: RoleEditorScreen(role: s.pathParameters['role']!))),
      _page('/api-keys', (_) => const PlanGate(feature: PlanFeature.apiKeys, child: ApiKeysScreen())),
      _page('/billing', (_) => const BillingScreen()),
      _page('/account', (_) => const AccountScreen()),
      _page('/account/password', (_) => const SetPasswordScreen(fromAccount: true)),
      _page('/devices', (_) => const DevicesScreen()),
      _page('/settings', (_) => const AppSettingsScreen()),
      _page('/feedback', (_) => const FeedbackScreen()),
      _page('/settings/printer', (_) => const PrinterSettingsScreen()),
      // Platform console. Reachable only from App settings, and only for a
      // platform admin; the server answers everyone else with a 404.
      _page('/admin', (_) => const AdminHomeScreen(), routes: [
        _page('stores', (_) => const AdminStoresScreen(), routes: [
          _page(':id', (s) => AdminStoreDetailScreen(id: s.pathParameters['id']!), routes: [
            _page('billing', (s) => AdminStoreBillingScreen(storeId: s.pathParameters['id']!)),
          ]),
        ]),
        _page('billing', (_) => const AdminBillingScreen(), routes: [
          _page('payments', (s) => AdminBillingPaymentsScreen(initialStatus: s.uri.queryParameters['status'])),
        ]),
        _page('users', (_) => const AdminUsersScreen(), routes: [
          _page(':id', (s) => AdminUserDetailScreen(id: s.pathParameters['id']!)),
        ]),
        _page('audit', (_) => const AdminAuditScreen()),
        _page('templates', (_) => const AdminTemplatesScreen(), routes: [
          _page('upload', (s) => AdminTemplateUploadScreen(replace: s.uri.queryParameters['replace'])),
          _page(':key', (s) => AdminTemplateDetailScreen(templateKey: s.pathParameters['key']!)),
        ]),
      ]),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(),
      body: Center(child: Text('${context.l10n.pageNotFound}: ${state.uri}')),
    ),
  );
  // For problem reports: where the user had been (feedback_screen.dart).
  router.routerDelegate.addListener(() => notePage(router.routerDelegate.currentConfiguration.uri.path));
  return router;
});
