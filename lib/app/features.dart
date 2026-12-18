import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/models/models.dart';
import '../core/providers.dart';
import '../core/shop_types.dart';
import '../core/utils/search_text.dart';
import '../l10n/l10n.dart';
import 'shell.dart' show partiesShowDueProvider, partiesTabTypeProvider;
import 'theme.dart';

/// Everything the app can do, one line each (NEXT_TASKS ২১): what the search
/// finds beside items and memos, and what the "What you can do" page lists.
/// A shop's modules ([ShopCatalog]) are in it with the pages every shop has,
/// so a new module needs only its page in [_modulePages].
class AppFeature {
  const AppFeature(this.title, this.line, this.icon, this.group, this.route, {this.id = '', this.words = '', this.off = false, this.page});

  /// Its name for Home's buttons, kept on the phone: never changed once
  /// given. A module's is the module's own. A setting has none.
  final String id;

  final String title;

  /// What it does, in one line.
  final String line;
  final IconData icon;
  final FeatureGroup group;
  final String route;

  /// Other names people type for it.
  final String words;

  /// Switched off in More features: [route] is then its switch.
  final bool off;

  /// For a setting (`lib/app/settings_index.dart`), the page it is on; null
  /// for a feature.
  final String? page;

  bool get isSetting => page != null;

  /// False for a switch that only adds to another page (a second unit, a
  /// batch number): there is nothing of its own to open.
  bool get hasOwnPage => !_partOfAPage.contains(id);

  bool matches(String query) => matchesText(query, '$title $line ${page ?? ''} $words');
}

enum FeatureGroup {
  sales,
  items,
  money,
  parties,
  shop;

  String label(AppLocalizations l10n) => switch (this) {
        sales => l10n.sales,
        items => l10n.moduleGroupItems,
        money => l10n.moduleGroupMoney,
        parties => l10n.navParties,
        shop => l10n.groupSettings,
      };
}

/// Where each module is used: the page, what its role must be allowed, and the
/// other names people type for it, in either language.
const _modulePages = <String, (String route, String resource, String action, String words)>{
  'quickSale': ('/pos', 'sales', 'create', 'quick sale fast দ্রুত'),
  'emi': ('/installments', 'sales', 'read', 'emi kisti installment কিস্তি'),
  'loose': ('/pos', 'sales', 'create', 'loose khola gram খোলা গ্রাম'),
  'warranty': ('/warranty', 'warranty', 'read', 'warranty claim ওয়ারেন্টি'),
  'challan': ('/sales', 'sales', 'read', 'challan delivery চালান ডেলিভারি'),
  'siteDue': ('/sites', 'parties', 'read', 'site sites project সাইট প্রজেক্ট'),
  'onlineStore': ('/online-orders', 'onlineOrders', 'read', 'online order website অনলাইন'),
  'dualUnit': ('/items/new', 'items', 'create', 'second secondary unit box piece দ্বিতীয় একক বক্স পাতা'),
  'expiry': ('/items/expiring', 'items', 'read', 'expiry date meyad মেয়াদ তারিখ'),
  'batch': ('/purchases/new', 'purchase', 'create', 'batch lot ব্যাচ লট'),
  'generic': ('/items', 'items', 'read', 'generic medicine জেনেরিক ওষুধ'),
  'shelf': ('/items', 'items', 'read', 'shelf rack তাক'),
  'mrp': ('/items/new', 'items', 'create', 'mrp price গায়ের দাম'),
  'wholesale': ('/items/new', 'items', 'create', 'wholesale paikari পাইকারি'),
  'dailyPrice': ('/items/daily-price', 'items', 'update', 'daily price today dor আজকের দর'),
  'variants': ('/items/new', 'items', 'create', 'size color variant সাইজ রং'),
  'serial': ('/pos?scan=1', 'sales', 'create', 'serial imei barcode সিরিয়াল'),
  'barcodeLabel': ('/labels', 'items', 'read', 'barcode label sticker generator print বারকোড লেবেল স্টিকার জেনারেটর ছাপা'),
  'photoSearch': ('/items', 'items', 'read', 'photo image camera search ছবি ক্যামেরা'),
  'shopLoan': ('/loans', 'expenses', 'update', 'loan rin ঋণ লোন'),
  'salary': ('/staff', 'staff', 'read', 'salary beton staff বেতন হাজিরা'),
  'customRoles': ('/roles', 'roles', 'read', 'role permission অনুমতি'),
  'apiKeys': ('/api-keys', 'organization', 'update', 'api key developer'),
};

/// Modules seen only as a field or a button on another page.
const _partOfAPage = {'dualUnit', 'batch', 'shelf', 'mrp', 'wholesale', 'variants', 'photoSearch'};

/// What [store]'s member may open, group by group. A module that is off is
/// listed for whoever may switch it on, and for no one else.
List<AppFeature> appFeatures(AppLocalizations l10n, StoreContext store) {
  final owner = store.can('organization', 'update');
  return [
    if (store.can('sales', 'create')) AppFeature(l10n.newSale, l10n.featNewSale, AppIcons.pos, FeatureGroup.sales, '/pos', id: 'newSale', words: 'sell bill bikri বিল বেচা'),
    if (store.can('sales', 'read')) ...[
      AppFeature(l10n.tileMemo, l10n.featMemos, AppIcons.receipt, FeatureGroup.sales, '/sales', id: 'memo', words: 'invoice memo challan ইনভয়েস বিক্রি'),
      AppFeature(l10n.salesReturns, l10n.featSalesReturns, AppIcons.returns, FeatureGroup.sales, '/sales-returns', id: 'returns', words: 'return refund exchange ferot বদল'),
    ],
    if (store.can('items', 'read')) AppFeature(l10n.priceChecker, l10n.featPriceChecker, AppIcons.priceTag, FeatureGroup.sales, '/price-checker', id: 'priceChecker', words: 'price dam দাম'),
    if (store.can('items', 'create')) ...[
      AppFeature(l10n.newProduct, l10n.featNewItem, AppIcons.addItem, FeatureGroup.items, '/items/new', id: 'newItem', words: 'add item product ponno যোগ মাল'),
      if (store.shopProfile != null) AppFeature(l10n.presetTitle, l10n.featPresets, AppIcons.checkCircle, FeatureGroup.items, '/items/presets', id: 'presets', words: 'ready list'),
    ],
    if (store.can('items', 'read')) ...[
      AppFeature(l10n.tileStock, l10n.featStock, AppIcons.items, FeatureGroup.items, '/items', id: 'stock', words: 'inventory ponno পণ্য মাল stock value স্টক ভ্যালু দাম'),
      AppFeature(l10n.featRestockTitle, l10n.featRestock, AppIcons.stockBox, FeatureGroup.items, '/items/stock/restock', id: 'restock', words: 'low stock alert কম স্টক শেষ'),
    ],
    if (store.can('purchase', 'read')) ...[
      AppFeature(l10n.tilePurchase, l10n.featPurchase, AppIcons.purchase, FeatureGroup.items, '/purchases', id: 'purchase', words: 'purchase buy kena mohajon ক্রয় কেনা মহাজন'),
      if (store.has(PlanFeature.supplierLogin))
        AppFeature(l10n.goodsRequests, l10n.goodsRequestsHint, AppIcons.basket, FeatureGroup.items, '/supplier-requests', id: 'goodsRequests', words: 'supplier dealer login order request mohajon মহাজন ডিলার সাপ্লায়ার লগইন মাল চাই অর্ডার'),
      AppFeature(l10n.purchaseReturns, l10n.featPurchaseReturns, AppIcons.returnIn, FeatureGroup.items, '/purchase-returns', id: 'purchaseReturns', words: 'return supplier'),
    ],
    if (store.inGroup && store.can('items', 'read')) AppFeature(l10n.transfers, l10n.featTransfers, AppIcons.transport, FeatureGroup.items, '/transfers', id: 'transfers', words: 'transfer branch শাখা'),
    if (store.can('categories', 'read')) AppFeature(l10n.categories, l10n.featCategories, AppIcons.category, FeatureGroup.items, '/categories', id: 'categories', words: 'category'),
    if (store.can('units', 'read')) AppFeature(l10n.units, l10n.featUnits, AppIcons.units, FeatureGroup.items, '/units', id: 'units', words: 'unit box piece kg'),
    if (store.can('payment', 'read')) AppFeature(l10n.payments, l10n.featPayments, AppIcons.payments, FeatureGroup.money, '/payments', id: 'payment', words: 'payment taka joma টাকা জমা আদায়'),
    if (store.can('expenses', 'read')) AppFeature(l10n.expenses, l10n.featExpenses, AppIcons.expense, FeatureGroup.money, '/expenses', id: 'expense', words: 'expense khoroch cost'),
    if (store.can('sales', 'create')) AppFeature(l10n.cashClose, l10n.featCashClose, AppIcons.coins, FeatureGroup.money, '/cash-close', id: 'cashClose', words: 'cash drawer close ড্রয়ার'),
    if (store.can('report', 'read')) AppFeature(l10n.reports, l10n.featReports, AppIcons.chart, FeatureGroup.money, '/reports', id: 'report', words: 'report profit labh লাভ হিসাব'),
    if (store.seesAllShops) AppFeature(l10n.allShops, l10n.featAllShops, AppIcons.branches, FeatureGroup.money, '/branches/all', id: 'allShops', words: 'branch total'),
    if (store.installmentSettings != null && store.isOn('emi') && owner)
      AppFeature(l10n.installmentSettingsTitle, l10n.installmentSettingsHint, AppIcons.calendar, FeatureGroup.money, '/installment-settings', id: 'installmentSettings', words: 'installment emi kisti days কিস্তি দিন পর পর মেয়াদ'),
    if (store.can('parties', 'read')) AppFeature(l10n.tileKhata, l10n.featKhata, AppIcons.khata, FeatureGroup.parties, '/parties', id: 'khata', words: 'due baki khata customer supplier dena paona বাকি দেনা পাওনা কাস্টমার মহাজন'),
    if (store.can('parties', 'update')) AppFeature(l10n.smsSettingsTitle, l10n.featSms, AppIcons.sms, FeatureGroup.parties, '/sms-settings', id: 'smsSettings', words: 'sms message reminder মেসেজ রিমাইন্ডার'),
    if (owner && store.partySettings != null) AppFeature(l10n.partySettingsTitle, l10n.partySettingsHint, AppIcons.badge, FeatureGroup.parties, '/party-settings', id: 'partySettings', words: 'nid field'),
    if (store.can('staff', 'read') && store.isOn('salary')) AppFeature(l10n.leaves, l10n.featLeaves, AppIcons.leave, FeatureGroup.shop, '/leaves', id: 'leaves', words: 'leave holiday chuti absent কর্মী কর্মচারী'),
    AppFeature(l10n.invoiceSettingsTitle, l10n.featMemoSettings, AppIcons.receipt, FeatureGroup.shop, '/invoice-settings', id: 'memoSettings', words: 'invoice template logo design লোগো ডিজাইন ছাপা'),
    AppFeature(l10n.printer, l10n.featPrinter, AppIcons.print, FeatureGroup.shop, '/settings/printer', id: 'printer', words: 'printer bluetooth print receipt ছাপা'),
    AppFeature(l10n.notificationSettingsTitle, l10n.notificationSettingsHint, AppIcons.bell, FeatureGroup.shop, '/notification-settings', id: 'notificationSettings', words: 'notification alert সতর্কতা জানানো'),
    AppFeature(l10n.membersAndInvitations, l10n.featMembers, AppIcons.group, FeatureGroup.shop, '/members', id: 'members', words: 'staff employee member seller কর্মচারী স্টাফ'),
    if (store.can('branches', 'read')) AppFeature(l10n.branches, l10n.branchesHint, AppIcons.branches, FeatureGroup.shop, '/branches', id: 'branches', words: 'branch shop দোকান'),
    AppFeature(l10n.storeSettings, l10n.storeSettingsHint, AppIcons.store, FeatureGroup.shop, '/store-settings', id: 'storeSettings', words: 'shop setting address ঠিকানা'),
    AppFeature(l10n.moreFeatures, l10n.moreFeaturesHint, AppIcons.toggle, FeatureGroup.shop, '/more-features', id: 'moreFeatures', words: 'feature module switch সুইচ'),
    AppFeature(l10n.appSettings, l10n.appSettingsHint, AppIcons.settings, FeatureGroup.shop, '/settings', id: 'appSettings', words: 'theme dark light language lock pin থিম ভাষা লক পিন ডার্ক'),
    if (store.billingAvailable && owner) AppFeature(l10n.planAndBilling, l10n.featPlan, AppIcons.sparkle, FeatureGroup.shop, '/billing', id: 'plan', words: 'plan billing price প্যাকেজ দাম'),
    AppFeature(l10n.account, l10n.accountHint, AppIcons.person, FeatureGroup.shop, '/account', id: 'account', words: 'profile password পাসওয়ার্ড'),
    AppFeature(l10n.feedback, l10n.feedbackHint, AppIcons.feedback, FeatureGroup.shop, '/feedback', id: 'feedback', words: 'help problem support সাহায্য'),
    for (final module in ShopCatalog.modules)
      if (_modulePages[module.id] case (final route, final resource, final action, final words)? when store.can(resource, action))
        if (store.isOn(module.id))
          _moduleFeature(l10n, module, route, words)
        else if (owner && store.shopProfile != null)
          _moduleFeature(l10n, module, Uri(path: '/more-features', queryParameters: {'find': module.name(l10n)}).toString(), words, off: true),
  ];
}

AppFeature _moduleFeature(AppLocalizations l10n, ModuleDef module, String route, String words, {bool off = false}) => AppFeature(
      module.name(l10n),
      module.description(l10n),
      module.icon,
      switch (module.group) {
        ModuleGroup.sales => FeatureGroup.sales,
        ModuleGroup.items => FeatureGroup.items,
        ModuleGroup.money => FeatureGroup.money,
        ModuleGroup.team => FeatureGroup.shop,
      },
      route,
      id: module.id,
      words: words,
      off: off,
    );

/// Opens [feature]: a tab of the shell is switched to, a page pushed.
void openFeature(BuildContext context, WidgetRef ref, AppFeature feature) => openPage(context, ref, feature.route);

/// The Parties tab on Customers, only those who owe (Home's card, NEXT_TASKS ৫৬).
void openCustomerDues(BuildContext context, WidgetRef ref) {
  ref.read(partiesShowDueProvider.notifier).set(true);
  openPage(context, ref, '/parties');
}

/// Opens [route], switching to it where it is one of the shell's tabs and
/// pushing it as a page where it is not. A shop that buys first has Purchases
/// for a tab and Sales as a page; the desktop's menu holds both.
void openPage(BuildContext context, WidgetRef ref, String route) {
  // The dues book is the Parties tab on its Customers list: who owes.
  if (route == '/parties') ref.read(partiesTabTypeProvider.notifier).set('customer');
  final buysFirst = (ref.read(storeProvider)?.buysFirst ?? false) && !context.isExpanded;
  switch (route) {
    case '/purchases' when buysFirst:
      context.go('/buying');
    case '/sales' when buysFirst:
      context.push('/sales-list');
    case '/sales' || '/items' || '/parties':
      context.go(route);
    default:
      context.push(route);
  }
}
