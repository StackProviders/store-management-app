import '../installment_terms.dart';
import '../shop_types.dart';
import '../utils/json.dart';
import '../utils/money.dart';
import 'billing.dart';
import 'memo_template.dart';
import 'party_fields.dart';

export 'billing.dart';
export 'memo_template.dart';
export 'party_fields.dart';

/// Page of a list endpoint: `{ data: [...], meta: { total, limit, offset, hasMore } }`.
class PageResult<T> {
  const PageResult({required this.items, required this.total, required this.hasMore});

  final List<T> items;
  final int total;
  final bool hasMore;

  static PageResult<T> fromJson<T>(Json json, T Function(Json) parse) {
    final meta = json.obj('meta');
    final items = json.objList('data').map(parse).toList();
    return PageResult(
      items: items,
      total: meta.integer('total', items.length),
      hasMore: meta.boolean('hasMore'),
    );
  }
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.image,
    this.emailVerified = false,
    this.platformAdmin = false,
    this.phoneNumber,
    this.needsName = false,
    this.knowsPhone = false,
    this.hasPassword,
  });

  final String id;
  final String name;

  /// Empty for an account made from a mobile number (plan step 3): it has no
  /// address of its own.
  final String email;
  final String? image;
  final bool emailVerified;

  /// The verified login number, `8801XXXXXXXXX`, or null.
  final String? phoneNumber;

  /// The name is still the number it signed up with: asked once.
  final bool needsName;

  /// The server sent [phoneNumber] at all (step 3 or later). An older server
  /// can't add a number, so the app never asks for one there.
  final bool knowsPhone;

  /// The account has a password (round ত). Null from a server before it,
  /// which can neither sign in with one nor set one.
  final bool? hasPassword;

  /// The number as a shopkeeper writes it: `01712345678`.
  String? get localPhone => phoneNumber == null ? null : (phoneNumber!.startsWith('88') ? phoneNumber!.substring(2) : phoneNumber);

  /// What identifies this person under their name: email, else the number.
  String get contact => email.isNotEmpty ? email : (localPhone ?? '');

  /// Runs the service itself, not just a shop: the admin console appears in
  /// App settings (`user.platformAdmin`, API_CONTRACT 16). The server decides
  /// this and re-checks it on every `/admin` call, so the flag only ever
  /// controls what is shown.
  final bool platformAdmin;

  factory AppUser.fromJson(Json json) => AppUser(
        id: json.str('id'),
        name: json.str('name'),
        email: json.str('email'),
        image: json.strOrNull('image'),
        emailVerified: json.boolean('emailVerified'),
        platformAdmin: json.boolean('platformAdmin'),
        phoneNumber: json.strOrNull('phoneNumber'),
        needsName: json.boolean('needsName'),
        knowsPhone: json.containsKey('phoneNumber'),
        hasPassword: json.containsKey('hasPassword') ? json.boolean('hasPassword') : null,
      );

  Json toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'image': image,
        'emailVerified': emailVerified,
        'platformAdmin': platformAdmin,
        if (knowsPhone) 'phoneNumber': phoneNumber,
        'needsName': needsName,
        if (hasPassword != null) 'hasPassword': hasPassword,
      };

  String get initials {
    final parts = (name.isEmpty ? email : name).trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }
}

/// A shop that let this person in as its supplier (NEXT_TASKS ২০): not a
/// store they work in. They see how much of their products it has and answer
/// what it asks for, nothing else.
class SupplierShop {
  const SupplierShop({required this.id, required this.name, this.logo, this.openRequests = 0, this.paused = false});

  final String id;
  final String name;
  final String? logo;

  /// Requests waiting for an answer (`GET /supplier/shops` only).
  final int openRequests;

  /// The shop shares nothing for now: its plan ended, or it closed.
  final bool paused;

  factory SupplierShop.fromJson(Json json) => SupplierShop(
        id: json.str('id'),
        name: json.str('name'),
        logo: json.strOrNull('logo'),
        openRequests: json.integer('openRequests'),
        paused: json.boolean('paused'),
      );

  Json toJson() => {'id': id, 'name': name, 'logo': logo};
}

class StoreSummary {
  const StoreSummary({
    required this.id,
    required this.name,
    this.slug,
    this.logo,
    required this.role,
    this.viaAdmin = false,
    this.headOfficeId,
    this.code,
  });

  final String id;
  final String name;
  final String? slug;
  final String? logo;
  final String role;

  /// Opened from the admin console, not a membership (API_CONTRACT 16.1). The
  /// store picker and the shell label it, and `/me` never returns it: the app
  /// keeps it alongside the real stores until the admin leaves.
  final bool viaAdmin;

  /// Set on a branch: its main store's id (API_CONTRACT 3.2). The store
  /// switcher lists a main store and its branches together.
  final String? headOfficeId;

  /// The shop's short code in its group of branches ("MIR"), if it has one.
  final String? code;

  bool get isBranch => headOfficeId != null;

  factory StoreSummary.fromJson(Json json) => StoreSummary(
        id: json.str('id'),
        name: json.str('name'),
        slug: json.strOrNull('slug'),
        logo: json.strOrNull('logo'),
        role: json.str('role', 'viewer'),
        viaAdmin: json.boolean('viaAdmin'),
        headOfficeId: json.strOrNull('headOfficeId'),
        code: json.strOrNull('code'),
      );

  Json toJson() => {
        'id': id,
        'name': name,
        'slug': slug,
        'logo': logo,
        'role': role,
        'viaAdmin': viaAdmin,
        'headOfficeId': headOfficeId,
        'code': code,
      };
}

/// The shops of one owner's business as the store switcher lists them: a
/// main store with its branches under it, or a store on its own.
class StoreGroupView {
  const StoreGroupView({required this.main, this.branches = const []});

  /// The group's main store, or the only store. Null when the user works only
  /// in branches of a main store they are not a member of: the group is then
  /// headed by [mainStoreId] alone.
  final StoreSummary? main;
  final List<StoreSummary> branches;

  String get mainStoreId => main?.id ?? branches.first.headOfficeId!;
  bool get hasBranches => branches.isNotEmpty;
}

/// [stores] in groups, in the order the server lists them (oldest first): a
/// branch goes under its main store, wherever each appears; a branch whose main
/// store the user can't open still groups with its sister branches.
List<StoreGroupView> groupStores(List<StoreSummary> stores) {
  final ids = {for (final store in stores) store.id};
  final branchesOf = <String, List<StoreSummary>>{};
  for (final store in stores) {
    if (store.headOfficeId != null) (branchesOf[store.headOfficeId!] ??= []).add(store);
  }
  final groups = <StoreGroupView>[];
  final placed = <String>{};
  for (final store in stores) {
    if (placed.contains(store.id)) continue;
    final headOffice = store.headOfficeId;
    if (headOffice != null && ids.contains(headOffice)) continue; // listed under its main store
    final mainId = headOffice ?? store.id;
    final main = headOffice == null ? store : null;
    final branches = branchesOf[mainId] ?? const <StoreSummary>[];
    groups.add(StoreGroupView(main: main, branches: branches));
    placed
      ..add(store.id)
      ..addAll(branches.map((branch) => branch.id));
  }
  return groups;
}

/// Where the store in use sits in a group of branches (`GET /stores/current`
/// → `branch`, API_CONTRACT 3.2).
class StoreBranchInfo {
  const StoreBranchInfo({
    required this.mainStoreId,
    required this.mainStoreName,
    this.code,
    this.isMain = false,
    this.isBranch = false,
    this.isGodown = false,
    this.isClosed = false,
    this.branchCount = 0,
    this.seesAllShops = false,
  });

  /// A closed branch (plan step 5ঘ, ট৭): only the main store's owner gets
  /// in, to look.
  final bool isClosed;

  final String mainStoreId;
  final String mainStoreName;
  final String? code;

  /// A main store with at least one branch.
  final bool isMain;

  /// A branch: its plan and SMS come from its main store.
  final bool isBranch;

  /// A branch kept as a godown: it buys, stores and sends goods, and sells
  /// nothing (plan step 5খ, answers ঝ১২–ঝ১৩).
  final bool isGodown;
  final int branchCount;

  /// The signed-in person owns the main store, so Home shows the all-branch
  /// card in every shop of the group (plan step 5ক, answer জ৯).
  final bool seesAllShops;

  factory StoreBranchInfo.fromJson(Json json) => StoreBranchInfo(
        mainStoreId: json.str('mainStoreId'),
        mainStoreName: json.str('mainStoreName'),
        code: json.strOrNull('code'),
        isMain: json.boolean('isMain'),
        isBranch: json.boolean('isBranch'),
        isGodown: json.boolean('isGodown'),
        isClosed: json.boolean('isClosed'),
        branchCount: json.integer('branchCount'),
        seesAllShops: json.boolean('seesAllShops'),
      );
}

/// One shop of a group in `GET /branches` (API_CONTRACT 3.2).
class BranchStore {
  const BranchStore({
    required this.id,
    required this.name,
    this.slug,
    this.logo,
    this.code,
    this.isMain = false,
    this.isGodown = false,
    this.isClosed = false,
    this.phone,
    this.address,
    this.role,
    this.shareCustomers,
    this.shareSuppliers,
  });

  /// Who a branch shares its customers and suppliers with: `all`, `main` or
  /// `off` (round ত২). Null for the main store, or from an older server.
  final String? shareCustomers;
  final String? shareSuppliers;

  /// Closed for good (plan step 5ঘ, ট৬): kept, and can be opened again.
  final bool isClosed;

  final String id;
  final String name;
  final String? slug;
  final String? logo;
  final String? code;
  final bool isMain;

  /// A branch kept as a godown (plan step 5খ, ঝ১২).
  final bool isGodown;

  /// From the shop's invoice settings: what its own invoices print.
  final String? phone;
  final String? address;

  /// The signed-in user's role there; null when they aren't a member.
  final String? role;

  bool get isMember => role != null;

  factory BranchStore.fromJson(Json json) => BranchStore(
        id: json.str('id'),
        name: json.str('name'),
        slug: json.strOrNull('slug'),
        logo: json.strOrNull('logo'),
        code: json.strOrNull('code'),
        isMain: json.boolean('isMain'),
        isGodown: json.boolean('isGodown'),
        isClosed: json.boolean('isClosed'),
        phone: json.strOrNull('phone'),
        address: json.strOrNull('address'),
        role: json.strOrNull('role'),
        shareCustomers: json.objOrNull('partyShare')?.strOrNull('customer'),
        shareSuppliers: json.objOrNull('partyShare')?.strOrNull('supplier'),
      );
}

/// `GET /branches`: the current store's group of shops.
class BranchGroup {
  const BranchGroup({
    required this.currentStoreId,
    required this.main,
    this.branches = const [],
    this.canManage = false,
    this.maxBranches,
    this.usedBranches = 0,
  });

  final String currentStoreId;
  final BranchStore main;

  /// The main store's owner sees every branch; anyone else the ones they work in.
  final List<BranchStore> branches;

  /// May add, edit and unlink branches (the main store's owner).
  final bool canManage;

  /// How many branches the plan allows; null = no limit.
  final int? maxBranches;
  final int usedBranches;

  bool get atLimit => maxBranches != null && usedBranches >= maxBranches!;
  List<BranchStore> get stores => [main, ...branches];

  factory BranchGroup.fromJson(Json json) {
    final limit = json.obj('limit');
    return BranchGroup(
      currentStoreId: json.str('currentStoreId'),
      main: BranchStore.fromJson(json.obj('main')),
      branches: json.objList('branches').map(BranchStore.fromJson).toList(),
      canManage: json.boolean('canManage'),
      maxBranches: limit.intOrNull('max'),
      usedBranches: limit.integer('used'),
    );
  }
}

class WarrantyPeriod {
  const WarrantyPeriod({required this.id, required this.label, required this.days});
  final String id;
  final String label;
  final int days;
}

/// Mirrors PRESET_WARRANTY_PERIODS in lib/zod-schema/item-settings-schema.ts.
const presetWarrantyPeriods = <WarrantyPeriod>[
  WarrantyPeriod(id: 'no_warranty', label: 'No warranty', days: 0),
  WarrantyPeriod(id: '1_day', label: '1 Day', days: 1),
  WarrantyPeriod(id: '3_days', label: '3 Days', days: 3),
  WarrantyPeriod(id: '7_days', label: '7 Days', days: 7),
  WarrantyPeriod(id: '15_days', label: '15 Days', days: 15),
  WarrantyPeriod(id: '30_days', label: '1 Month', days: 30),
  WarrantyPeriod(id: '3_months', label: '3 Months', days: 90),
  WarrantyPeriod(id: '6_months', label: '6 Months', days: 180),
  WarrantyPeriod(id: '1_year', label: '1 Year', days: 365),
  WarrantyPeriod(id: '2_years', label: '2 Years', days: 730),
];

/// How a custom field's value is typed (`itemSettings.customFields[].type`).
/// A field saved before types existed is text.
enum CustomFieldType {
  text,
  number,
  option;

  static CustomFieldType parse(String value) => values.where((t) => t.name == value).firstOrNull ?? text;
}

class CustomFieldSetting {
  const CustomFieldSetting({required this.name, this.printInInvoice = false, this.type = CustomFieldType.text, this.options = const []});
  final String name;
  final bool printInInvoice;
  final CustomFieldType type;

  /// The choices of an option field, in the order they are offered.
  final List<String> options;

  bool get isOption => type == CustomFieldType.option;

  /// [value] as one of [options], spelled as the setting spells it; null
  /// when it is none of them.
  String? optionFor(String value) {
    final wanted = value.trim().toLowerCase();
    return options.where((o) => o.toLowerCase() == wanted).firstOrNull;
  }

  CustomFieldSetting copyWith({String? name, bool? printInInvoice, CustomFieldType? type, List<String>? options}) => CustomFieldSetting(
        name: name ?? this.name,
        printInInvoice: printInInvoice ?? this.printInInvoice,
        type: type ?? this.type,
        options: options ?? this.options,
      );

  factory CustomFieldSetting.fromJson(Json json) => CustomFieldSetting(
        name: json.str('name'),
        printInInvoice: json.boolean('printInInvoice'),
        type: CustomFieldType.parse(json.str('type')),
        options: json.strList('options'),
      );
  Json toJson() => {
        'name': name,
        'printInInvoice': printInInvoice,
        'type': type.name,
        'options': isOption ? options : const <String>[],
      };
}

/// Store-wide item form settings (organization metadata.itemSettings).
class ItemSettings {
  const ItemSettings({
    this.serialNoTracking = true,
    this.mrpPrice = false,
    this.wholesalePrice = false,
    this.taxRate = true,
    this.description = true,
    this.category = true,
    this.warrantyEnabled = false,
    this.warrantyPrintInInvoice = false,
    this.warrantyPeriodIds = const [],
    this.customWarrantyPeriods = const [],
    this.customFields = const [],
    this.raw = const {},
  });

  /// The record as the server sent it. Saving lays the fields above over it,
  /// so settings this class does not model (the warranty claim rules the
  /// web and the claims screens use) survive a save from the app.
  final Json raw;

  final bool serialNoTracking;
  final bool mrpPrice;
  final bool wholesalePrice;
  final bool taxRate;
  final bool description;
  final bool category;
  final bool warrantyEnabled;
  final bool warrantyPrintInInvoice;
  final List<String> warrantyPeriodIds;
  final List<WarrantyPeriod> customWarrantyPeriods;
  final List<CustomFieldSetting> customFields;

  factory ItemSettings.fromJson(Json json) {
    final warranty = json.obj('warranty');
    return ItemSettings(
      serialNoTracking: json.boolean('serialNoTracking', true),
      mrpPrice: json.boolean('mrpPrice'),
      wholesalePrice: json.boolean('wholesalePrice'),
      taxRate: json.boolean('taxRate', true),
      description: json.boolean('description', true),
      category: json.boolean('category', true),
      warrantyEnabled: warranty.boolean('enabled'),
      warrantyPrintInInvoice: warranty.boolean('printInInvoice'),
      warrantyPeriodIds: warranty.containsKey('periodIds')
          ? warranty.strList('periodIds')
          : presetWarrantyPeriods.map((p) => p.id).toList(),
      customWarrantyPeriods: warranty
          .objList('customPeriods')
          .map((p) => WarrantyPeriod(id: 'custom_${p.str('label')}', label: p.str('label'), days: p.integer('days')))
          .toList(),
      customFields: json.objList('customFields').map(CustomFieldSetting.fromJson).toList(),
      raw: json,
    );
  }

  Json toJson() => {
        ...raw,
        'serialNoTracking': serialNoTracking,
        'mrpPrice': mrpPrice,
        'wholesalePrice': wholesalePrice,
        'taxRate': taxRate,
        'description': description,
        'category': category,
        'warranty': {
          ...raw.obj('warranty'),
          'enabled': warrantyEnabled,
          'printInInvoice': warrantyPrintInInvoice,
          'periodIds': warrantyPeriodIds,
          'customPeriods': customWarrantyPeriods.map((p) => {'label': p.label, 'days': p.days}).toList(),
        },
        'customFields': customFields.map((f) => f.toJson()).toList(),
      };

  /// Presets enabled in settings followed by custom periods.
  List<WarrantyPeriod> get warrantyOptions => [
        ...presetWarrantyPeriods.where((p) => warrantyPeriodIds.contains(p.id)),
        ...customWarrantyPeriods,
      ];

  ItemSettings copyWith({
    bool? serialNoTracking,
    bool? mrpPrice,
    bool? wholesalePrice,
    bool? taxRate,
    bool? description,
    bool? category,
    bool? warrantyEnabled,
    bool? warrantyPrintInInvoice,
    List<String>? warrantyPeriodIds,
    List<WarrantyPeriod>? customWarrantyPeriods,
    List<CustomFieldSetting>? customFields,
  }) =>
      ItemSettings(
        serialNoTracking: serialNoTracking ?? this.serialNoTracking,
        mrpPrice: mrpPrice ?? this.mrpPrice,
        wholesalePrice: wholesalePrice ?? this.wholesalePrice,
        taxRate: taxRate ?? this.taxRate,
        description: description ?? this.description,
        category: category ?? this.category,
        warrantyEnabled: warrantyEnabled ?? this.warrantyEnabled,
        warrantyPrintInInvoice: warrantyPrintInInvoice ?? this.warrantyPrintInInvoice,
        warrantyPeriodIds: warrantyPeriodIds ?? this.warrantyPeriodIds,
        customWarrantyPeriods: customWarrantyPeriods ?? this.customWarrantyPeriods,
        customFields: customFields ?? this.customFields,
        raw: raw,
      );
}

/// Paper an invoice prints on. A5 is the "medium" size most counters use;
/// the rolls are thermal receipt printers.
enum InvoicePaper { a4, a5, roll80, roll58 }

/// What the document calls itself.
enum InvoiceDocumentTitle { invoice, cashMemo, both }

/// The layout from before templates, drawn from the app's own code.
/// The stored [InvoiceSettings.template] of a store that never chose one.
/// The classic layout it named is gone (NEXT_TASKS §৬, the owner,
/// 2026-12-15): the server sends such a store its kind of shop's default.
const classicTemplate = 'classic';

/// One number on the memo and the services it takes, shown as logos beside it.
class InvoicePhone {
  const InvoicePhone(this.number, {this.whatsapp = false, this.bkash = false, this.nagad = false});

  final String number;
  final bool whatsapp;
  final bool bkash;
  final bool nagad;

  factory InvoicePhone.fromJson(Json json) => InvoicePhone(
        json.str('number', ''),
        whatsapp: json.boolean('whatsapp', false),
        bkash: json.boolean('bkash', false),
        nagad: json.boolean('nagad', false),
      );

  Json toJson() => {'number': number, 'whatsapp': whatsapp, 'bkash': bkash, 'nagad': nagad};
}

/// One picture of what the shop sells, under the memo's heading (NEXT_TASKS
/// ৫৫): [icon] is a `MemoGood` key, [name] the shop's own word for it.
class InvoiceGood {
  const InvoiceGood(this.icon, this.name);

  final String icon;
  final String name;

  /// As many as fit in one row of an A5 memo, and the longest name (the
  /// server refuses more).
  static const max = 8;
  static const maxName = 40;

  factory InvoiceGood.fromJson(Json json) => InvoiceGood(json.str('icon', ''), json.str('name', ''));

  Json toJson() => {'icon': icon, 'name': name};
}

/// How this store's invoices are laid out, shared by the web and the app so
/// one sale prints the same from either (`organization.metadata
/// .invoiceSettings`, docs/INVOICE_PLAN.md §2).
///
/// Every default is what the invoice printed before this setting existed, so
/// a store that has never opened the settings sees no change — except the
/// paper, which the shop asked to be the medium size.
class InvoiceSettings {
  const InvoiceSettings({
    this.paper = InvoicePaper.a5,
    this.documentTitle = InvoiceDocumentTitle.invoice,
    this.storePhone = '',
    this.storeAddress = '',
    this.showLogo = true,
    this.logoPosition = MemoLogoPosition.left,
    this.showCustomerPhone = true,
    this.showCustomerAddress = true,
    this.showBarcode = true,
    this.showAmountInWords = true,
    this.showPaymentStatusStamp = true,
    this.showSignatures = true,
    this.showTotalQuantity = true,
    this.footerNote = '',
    this.termsNote = '',
    this.template = classicTemplate,
    this.language = MemoLanguage.app,
    this.accentColor = '',
    this.phones = const [],
    this.topLine = '',
    this.proprietor = '',
    this.tagline = '',
    this.addressFirst = false,
    this.goods = const [],
    this.website = '',
    this.facebook = '',
    this.showContactIcons = true,
    this.showVerifyQr = false,
    this.madeWith,
  });

  final InvoicePaper paper;
  final InvoiceDocumentTitle documentTitle;
  /// The store's own contact line under its name; empty prints nothing.
  final String storePhone;
  final String storeAddress;

  final bool showLogo;

  /// Where the logo sits in the heading: left of the name, above it, or right.
  final MemoLogoPosition logoPosition;
  final bool showCustomerPhone;
  final bool showCustomerAddress;
  final bool showBarcode;
  final bool showAmountInWords;

  /// The PAID / PARTIAL / UNPAID rubber stamp; a watermark in the templates.
  final bool showPaymentStatusStamp;
  final bool showSignatures;
  final bool showTotalQuantity;

  /// Free text under the totals ("Goods once sold are not returnable").
  final String footerNote;
  final String termsNote;

  /// The memo template's key (a built-in or one uploaded from the console);
  /// its design is [StoreContext.invoiceTemplate].
  final String template;

  /// The memo's own words in the phone's language, or always one.
  final MemoLanguage language;

  /// The template's one ink colour, `#rrggbb`; empty keeps its own.
  final String accentColor;

  /// The numbers the templates print, in order; empty falls back to
  /// [storePhone]. Saving them also writes the first to [storePhone], for
  /// the roll receipt and older apps.
  final List<InvoicePhone> phones;

  /// A line above the name (বিসমিল্লাহির রাহমানির রাহিম).
  final String topLine;

  /// প্রোঃ ... under the name.
  final String proprietor;

  /// What the shop sells, under the header. Like [storeAddress] it prints on
  /// its own lines, broken where the owner broke them.
  final String tagline;

  /// The address above the [tagline] instead of under it (`headFirst`).
  final bool addressFirst;

  /// What the shop sells in pictures, one row under the heading.
  final List<InvoiceGood> goods;
  final String website;

  /// A page name or link; printed without the facebook.com part.
  final String facebook;

  /// WhatsApp, bKash and Nagad logos beside the numbers.
  final bool showContactIcons;

  /// A QR that opens the public memo check page (the invoice's `checkUrl`).
  final bool showVerifyQr;

  /// Our line at the memo's foot, as the server words it for the store's
  /// plan; empty prints none. Null from a server before the plan split.
  /// Only on the settings a memo prints with, never sent back.
  final String? madeWith;

  static const defaults = InvoiceSettings();

  factory InvoiceSettings.fromJson(Json json) => InvoiceSettings(
        paper: switch (json.str('paper', 'a5')) {
          'a4' => InvoicePaper.a4,
          'roll80' => InvoicePaper.roll80,
          'roll58' => InvoicePaper.roll58,
          _ => InvoicePaper.a5,
        },
        documentTitle: switch (json.str('documentTitle', 'invoice')) {
          'cash_memo' => InvoiceDocumentTitle.cashMemo,
          'both' => InvoiceDocumentTitle.both,
          _ => InvoiceDocumentTitle.invoice,
        },
        storePhone: json.str('storePhone', ''),
        storeAddress: json.str('storeAddress', ''),
        showLogo: json.boolean('showLogo', true),
        logoPosition: MemoLogoPosition.parse(json.strOrNull('logoPosition')),
        showCustomerPhone: json.boolean('showCustomerPhone', true),
        showCustomerAddress: json.boolean('showCustomerAddress', true),
        showBarcode: json.boolean('showBarcode', true),
        showAmountInWords: json.boolean('showAmountInWords', true),
        showPaymentStatusStamp: json.boolean('showPaymentStatusStamp', true),
        showSignatures: json.boolean('showSignatures', true),
        showTotalQuantity: json.boolean('showTotalQuantity', true),
        footerNote: json.str('footerNote', ''),
        termsNote: json.str('termsNote', ''),
        template: json.str('template', classicTemplate),
        language: MemoLanguage.parse(json.strOrNull('language')),
        accentColor: json.str('accentColor', ''),
        phones: [
          for (final phone in json.objList('phones').map(InvoicePhone.fromJson))
            if (phone.number.trim().isNotEmpty) phone,
        ],
        topLine: json.str('topLine', ''),
        proprietor: json.str('proprietor', ''),
        tagline: json.str('tagline', ''),
        addressFirst: json.strOrNull('headFirst') == 'address',
        goods: [
          for (final good in json.objList('goods').map(InvoiceGood.fromJson))
            if (good.name.trim().isNotEmpty) good,
        ],
        website: json.str('website', ''),
        facebook: json.str('facebook', ''),
        showContactIcons: json.boolean('showContactIcons', true),
        showVerifyQr: json.boolean('showVerifyQr', false),
        madeWith: json['madeWith'] is String ? json['madeWith'] as String : null,
      );

  Json toJson() => {
        'paper': switch (paper) {
          InvoicePaper.a4 => 'a4',
          InvoicePaper.a5 => 'a5',
          InvoicePaper.roll80 => 'roll80',
          InvoicePaper.roll58 => 'roll58',
        },
        'documentTitle': switch (documentTitle) {
          InvoiceDocumentTitle.invoice => 'invoice',
          InvoiceDocumentTitle.cashMemo => 'cash_memo',
          InvoiceDocumentTitle.both => 'both',
        },
        'storePhone': storePhone,
        'storeAddress': storeAddress,
        'showLogo': showLogo,
        'logoPosition': logoPosition.wire,
        'showCustomerPhone': showCustomerPhone,
        'showCustomerAddress': showCustomerAddress,
        'showBarcode': showBarcode,
        'showAmountInWords': showAmountInWords,
        'showPaymentStatusStamp': showPaymentStatusStamp,
        'showSignatures': showSignatures,
        'showTotalQuantity': showTotalQuantity,
        'footerNote': footerNote,
        'termsNote': termsNote,
        'template': template,
        'language': language.wire,
        'accentColor': accentColor,
        'phones': [for (final phone in phones) phone.toJson()],
        'topLine': topLine,
        'proprietor': proprietor,
        'tagline': tagline,
        'headFirst': addressFirst ? 'address' : 'tagline',
        'goods': [for (final good in goods) good.toJson()],
        'website': website,
        'facebook': facebook,
        'showContactIcons': showContactIcons,
        'showVerifyQr': showVerifyQr,
      };

  InvoiceSettings copyWith({
    InvoicePaper? paper,
    InvoiceDocumentTitle? documentTitle,
    String? storePhone,
    String? storeAddress,
    bool? showLogo,
    MemoLogoPosition? logoPosition,
    bool? showCustomerPhone,
    bool? showCustomerAddress,
    bool? showBarcode,
    bool? showAmountInWords,
    bool? showPaymentStatusStamp,
    bool? showSignatures,
    bool? showTotalQuantity,
    String? footerNote,
    String? termsNote,
    String? template,
    MemoLanguage? language,
    String? accentColor,
    List<InvoicePhone>? phones,
    String? topLine,
    String? proprietor,
    String? tagline,
    bool? addressFirst,
    List<InvoiceGood>? goods,
    String? website,
    String? facebook,
    bool? showContactIcons,
    bool? showVerifyQr,
    String? madeWith,
  }) =>
      InvoiceSettings(
        paper: paper ?? this.paper,
        documentTitle: documentTitle ?? this.documentTitle,
        storePhone: storePhone ?? this.storePhone,
        storeAddress: storeAddress ?? this.storeAddress,
        showLogo: showLogo ?? this.showLogo,
        logoPosition: logoPosition ?? this.logoPosition,
        showCustomerPhone: showCustomerPhone ?? this.showCustomerPhone,
        showCustomerAddress: showCustomerAddress ?? this.showCustomerAddress,
        showBarcode: showBarcode ?? this.showBarcode,
        showAmountInWords: showAmountInWords ?? this.showAmountInWords,
        showPaymentStatusStamp: showPaymentStatusStamp ?? this.showPaymentStatusStamp,
        showSignatures: showSignatures ?? this.showSignatures,
        showTotalQuantity: showTotalQuantity ?? this.showTotalQuantity,
        footerNote: footerNote ?? this.footerNote,
        termsNote: termsNote ?? this.termsNote,
        template: template ?? this.template,
        language: language ?? this.language,
        accentColor: accentColor ?? this.accentColor,
        phones: phones ?? this.phones,
        topLine: topLine ?? this.topLine,
        proprietor: proprietor ?? this.proprietor,
        tagline: tagline ?? this.tagline,
        addressFirst: addressFirst ?? this.addressFirst,
        goods: goods ?? this.goods,
        website: website ?? this.website,
        facebook: facebook ?? this.facebook,
        showContactIcons: showContactIcons ?? this.showContactIcons,
        showVerifyQr: showVerifyQr ?? this.showVerifyQr,
        madeWith: madeWith ?? this.madeWith,
      );
}

/// GET /stores/current — everything permission-aware UI needs.
class StoreContext {
  const StoreContext({
    required this.id,
    required this.name,
    this.slug,
    this.logo,
    required this.role,
    required this.memberId,
    required this.permissions,
    this.scopes = const {},
    required this.viewPurchasePrice,
    required this.manageAllSales,
    required this.itemSettings,
    this.invoiceSettings = InvoiceSettings.defaults,
    this.invoiceTemplate,
    this.adminAccess = false,
    this.billing = StoreBilling.unrestricted,
    this.branch,
    this.shopProfile,
    this.modules,
    this.partySettings,
    this.billParties,
    this.installmentSettings,
    this.paddyMaundKg,
  });

  final String id;
  final String name;

  /// A paddy and rice shop (docs/SHOP_TYPES.md): its products are priced by
  /// the maund and counted in kilos, and it buys first ([buysFirst]).
  bool get isPaddy => shopProfile?.type == ShopTypeId.paddy;

  /// Buying is this shop's everyday work: Purchases has the tab Sales has
  /// elsewhere, and the big button buys (NEXT_TASKS ২৯).
  bool get buysFirst => isPaddy && can('purchase', 'read');

  /// Kilos in this paddy shop's maund (API_CONTRACT 3.7); null in any other
  /// shop. Read it through [maundKg].
  final double? paddyMaundKg;
  double get maundKg => paddyMaundKg ?? 40;

  /// The fields customers and suppliers carry beyond name and phone
  /// (API_CONTRACT 3.4). Null from a server that predates them, where the
  /// party form and page show none.
  final PartySettings? partySettings;

  /// Whose list a new sale and a new purchase open on (API_CONTRACT 3.8),
  /// `customer` or `supplier`. Null from a server that predates it, which
  /// still takes either kind of party on either bill.
  final ({String sale, String purchase})? billParties;

  /// Whose list a new sale opens on.
  String get saleParty => billParties?.sale ?? 'customer';

  /// Whose list a new purchase opens on. A godown has no customers.
  String get purchaseParty => isGodown ? 'supplier' : billParties?.purchase ?? 'supplier';

  /// The installments the till offers (API_CONTRACT 3.5). Null from a server
  /// that predates them, which takes only daily, weekly and monthly.
  final InstallmentSettings? installmentSettings;

  /// The kind of shop. Null until the owner picks one (a store from before
  /// types: API_CONTRACT 3.3), which Home asks once.
  final ShopProfile? shopProfile;

  /// The modules that are on (API_CONTRACT 3.3). Null from a server that
  /// predates them, where everything shows as it always did.
  final Set<String>? modules;

  /// [module] is switched on in this store. The plan still decides whether
  /// its pages can be used ([has]).
  bool isOn(String module) => modules?.contains(module) ?? true;

  /// The owner (or whoever may change the store) has a type to pick.
  bool get needsShopType => modules != null && shopProfile == null && can('organization', 'update');
  final String? slug;
  final String? logo;
  final String role;
  final String memberId;
  final Map<String, List<String>> permissions;

  /// Where this store sits in a group of branches. Null from a server that
  /// predates branches (API_CONTRACT 3.2).
  final StoreBranchInfo? branch;

  /// A branch: its plan comes from its main store, so it buys none itself.
  bool get isBranch => branch?.isBranch ?? false;

  /// The owner of the group's main store: Home shows the all-branch card
  /// (plan step 5ক).
  bool get seesAllShops => branch?.seesAllShops ?? false;

  /// One of a group of shops, so goods can move between them (plan step 5খ).
  bool get inGroup => (branch?.isMain ?? false) || (branch?.isBranch ?? false);

  /// A godown (plan step 5খ, ঝ১৩): no selling, so no memos, counter, cash
  /// close, sales returns or online orders, and no customers ([can]).
  bool get isGodown => branch?.isGodown ?? false;

  /// What a godown never does, whatever the role may (ঝ১৩). The server
  /// refuses a sale there too (`409 GODOWN_NO_SALES`).
  static const _godownOff = {'sales', 'onlineOrders'};

  /// How far each action reaches in this store: `all` records, only the
  /// member's `own`, or `none` (API_CONTRACT 3.1). Only the features a store
  /// may change per role; empty from a server that predates them.
  final Map<String, Map<String, String>> scopes;
  final bool viewPurchasePrice;

  /// Editing and deleting sales reach every member's invoices: owner and
  /// manager unless the store's owner changed the role (Roles & permissions).
  /// Without it this member manages only the invoices they created, so UI
  /// over rows that may belong to someone else
  /// (a party's timeline, a sales return) asks for this instead of
  /// `can('sales', 'delete')`.
  final bool manageAllSales;
  final ItemSettings itemSettings;

  /// How this store's invoices print. Absent until the server starts sending
  /// it, in which case the defaults apply (docs/INVOICE_PLAN.md §3 step 1).
  final InvoiceSettings invoiceSettings;

  /// The design [InvoiceSettings.template] names, sent with the context so a
  /// memo prints offline. Null prints the memo pad ([fallbackMemoTemplate]):
  /// an older server, or a file this app can't draw.
  final MemoTemplate? invoiceTemplate;

  /// This is somebody else's shop, opened from the admin console: the server
  /// granted owner permissions without a membership (API_CONTRACT 16.1). The
  /// shell keeps a banner up for as long as it is true, so nothing is edited
  /// here in the belief that it belongs to the signed-in user.
  final bool adminAccess;

  /// The store's plan (API_CONTRACT 17.1). A server without billing sends
  /// none, and nothing is locked.
  final StoreBilling billing;

  factory StoreContext.fromJson(Json json) {
    final store = json.obj('store');
    final rawPermissions = json.obj('permissions');
    final rawScopes = json.obj('scopes');
    return StoreContext(
      id: store.str('id'),
      name: store.str('name'),
      slug: store.strOrNull('slug'),
      logo: store.strOrNull('logo'),
      role: json.str('role', 'viewer'),
      memberId: json.str('memberId'),
      permissions: {
        for (final entry in rawPermissions.entries)
          entry.key: (entry.value is List) ? (entry.value as List).map((e) => e.toString()).toList() : <String>[],
      },
      scopes: {
        for (final entry in rawScopes.entries)
          if (entry.value is Map)
            entry.key: {for (final action in (entry.value as Map).entries) action.key.toString(): action.value.toString()},
      },
      viewPurchasePrice: json.obj('criteria').boolean('viewPurchasePrice'),
      manageAllSales: json.obj('criteria').boolean('manageAllSales'),
      itemSettings: ItemSettings.fromJson(json.obj('itemSettings')),
      invoiceSettings: InvoiceSettings.fromJson(json.obj('invoiceSettings')),
      invoiceTemplate: json.obj('invoiceTemplate').str('key', '') == json.obj('invoiceSettings').str('template', classicTemplate)
          ? MemoTemplate.tryParse(json.obj('invoiceTemplate')['spec'])
          : null,
      adminAccess: json.boolean('adminAccess'),
      billing: json.objOrNull('billing') == null ? StoreBilling.unrestricted : StoreBilling.fromJson(json.obj('billing')),
      branch: json.objOrNull('branch') == null ? null : StoreBranchInfo.fromJson(json.obj('branch')),
      shopProfile: ShopProfile.fromJson(json['shopProfile']),
      modules: json['modules'] is List ? {for (final m in json['modules'] as List) m.toString()} : null,
      partySettings: json.objOrNull('partySettings') == null ? null : PartySettings.fromJson(json.obj('partySettings')),
      billParties: json.objOrNull('billParties') == null
          ? null
          : (sale: json.obj('billParties').str('sale', 'customer'), purchase: json.obj('billParties').str('purchase', 'supplier')),
      installmentSettings: json.objOrNull('installmentSettings') == null ? null : InstallmentSettings.fromJson(json.obj('installmentSettings')),
      paddyMaundKg: json.objOrNull('paddy') == null ? null : json.obj('paddy').qty('maundKg', 40),
    );
  }

  /// The fields that are on for a [type] of party, in the owner's order.
  List<PartyFieldSetting> partyFields(String type) => [...?partySettings?.forType(type).where((f) => f.on)];

  /// Only the owner sees a whole NID number, opens papers and changes a
  /// saved NID (API_CONTRACT 3.4). Not a platform admin working in the store.
  bool get ownsPartyPapers => isOwner && !adminAccess;

  /// The only way UI decides what to show. Never compare role names in widgets.
  bool can(String resource, String action) =>
      !(isGodown && _godownOff.contains(resource)) && (permissions[resource]?.contains(action) ?? false);

  /// The store's plan includes [feature] (`PlanFeature`). The server refuses
  /// the write anyway; this lets the app offer the upgrade first.
  bool has(String feature) =>
      billing.has(feature) || (invoiceSettings.madeWith == null && PlanFeature.sinceSplit.contains(feature));

  /// [saved] as this store's plan prints it: what `GET /stores/current` does
  /// on the server, for the memo settings' preview of what is not saved yet.
  InvoiceSettings printed(InvoiceSettings saved) {
    const plain = InvoiceSettings.defaults;
    final own = has(PlanFeature.memoDesign);
    return saved.copyWith(
      showLogo: saved.showLogo && has(PlanFeature.customBranding),
      template: has(PlanFeature.memoTemplates) ? null : invoiceSettings.template,
      accentColor: own ? null : plain.accentColor,
      logoPosition: own ? null : plain.logoPosition,
      language: own ? null : plain.language,
      madeWith: invoiceSettings.madeWith,
    );
  }

  /// This member may see and change the store's plan and payments.
  bool get canManageBilling => can('organization', 'update');

  /// The server has plans and billing (it sent `billing`, enforced or not).
  /// An older server sends none and has no `/billing` to open, so the app
  /// hides "Plan & billing" rather than offer a page that can only fail.
  /// [StoreBilling.unrestricted] is a const, so `identical` tells "none sent"
  /// apart from a plan the server sent.
  bool get billingAvailable => !identical(billing, StoreBilling.unrestricted);

  /// `all`, `own` or `none` for [action] on [resource]. Features the store
  /// can't change per role (and an older server) answer from [can].
  String scope(String resource, String action) =>
      scopes[resource]?[action] ?? (can(resource, action) ? 'all' : 'none');

  /// The member holds [action] on [resource] only for records they created,
  /// so lists show just those and someone else's record is refused.
  bool ownOnly(String resource, [String action = 'read']) => scope(resource, action) == 'own';

  bool get isOwner => role == 'owner';
  bool get isManagerOrOwner => role == 'owner' || role == 'manager';
}

class Unit {
  const Unit({required this.id, required this.fullName, required this.shortName, this.itemCount = 0});
  final String id;
  final String fullName;
  final String shortName;
  final int itemCount;

  factory Unit.fromJson(Json json) => Unit(
        id: json.str('id'),
        fullName: json.str('fullName'),
        shortName: json.str('shortName'),
        itemCount: json.integer('itemCount'),
      );
  Json toJson() => {'id': id, 'fullName': fullName, 'shortName': shortName, 'itemCount': itemCount};
}

class Category {
  const Category({required this.id, required this.name, this.sortOrder = 0, this.itemCount = 0});
  final String id;
  final String name;
  final int sortOrder;
  final int itemCount;

  factory Category.fromJson(Json json) => Category(
        id: json.str('id'),
        name: json.str('name'),
        sortOrder: json.integer('sortOrder'),
        itemCount: json.integer('itemCount'),
      );
  Json toJson() => {'id': id, 'name': name, 'sortOrder': sortOrder, 'itemCount': itemCount};
}

/// One combination of an item's option fields with its own stock count
/// ("Green / M"), for an item whose stock is counted by option
/// (docs/VARIANT_STOCK_PLAN.md). The item's `currentStock` is always the sum
/// of its active combinations, so every list and report keeps reading one
/// number.
class ItemVariant {
  const ItemVariant({
    required this.id,
    required this.options,
    required this.label,
    this.code,
    this.stock = 0,
    this.status = 'active',
    this.unassigned = false,
  });

  final String id;

  /// Its own barcode (NEXT_TASKS ৫৮), so a scan picks this one; null until
  /// its first label.
  final String? code;

  /// Field name to the option chosen, e.g. `{'Color': 'Green'}`.
  final Map<String, String> options;

  /// "Green / M", in the order of the item's fields.
  final String label;
  final Qty stock;

  /// `active | archived`. An archived combination is no longer offered, but
  /// documents that named it still read back.
  final String status;

  /// The bucket that takes stock put back by a document recorded before the
  /// item was counted by option. A shop clears it with a stock adjustment; it
  /// is never offered as something to sell or buy.
  final bool unassigned;

  bool get isActive => status == 'active';

  /// Whether this combination can be sold or bought right now.
  bool get isSellable => isActive && !unassigned;

  bool get isOutOfStock => stock <= 0;

  /// The option this combination has for [field], or null when it has none.
  String? option(String field) {
    final wanted = field.trim().toLowerCase();
    for (final entry in options.entries) {
      if (entry.key.trim().toLowerCase() == wanted) return entry.value;
    }
    return null;
  }

  factory ItemVariant.fromJson(Json json) => ItemVariant(
        id: json.str('id'),
        options: {
          for (final entry in json.obj('options').entries) entry.key: (entry.value ?? '').toString(),
        },
        label: json.str('label'),
        code: json.strOrNull('code'),
        stock: json.qty('stock'),
        status: json.str('status', 'active'),
        unassigned: json.boolean('unassigned'),
      );

  Json toJson() => {
        'id': id,
        'options': options,
        'label': label,
        'code': ?code,
        'stock': stock,
        'status': status,
        'unassigned': unassigned,
      };
}

class SerialNumberInfo {
  const SerialNumberInfo({
    required this.serialNo,
    required this.isSold,
    this.status = 'in_stock',
    this.soldAt,
    this.salePrice,
    this.purchasePrice,
    this.variantId,
  });
  final String serialNo;
  final bool isSold;

  /// The combination this unit is, for an item counted by option. Scanning it
  /// at the till picks the combination.
  final String? variantId;

  /// `in_stock | sold | defective | with_supplier | scrapped | replaced`.
  /// Units written before the field existed read back as `in_stock`, which is
  /// right for them: `isSold` is the older source of truth, so trust it first.
  final String status;
  final DateTime? soldAt;
  final Money? salePrice;
  final Money? purchasePrice;

  /// The state to show. Never calls an old sold unit "in stock".
  String get state => isSold && status == 'in_stock' ? 'sold' : status;

  /// Whether this unit can still be sold or handed out.
  bool get isAvailable => state == 'in_stock';

  factory SerialNumberInfo.fromJson(Json json) => SerialNumberInfo(
        serialNo: json.str('serialNo'),
        isSold: json.boolean('isSold'),
        status: json.str('status', 'in_stock'),
        soldAt: json.date('soldAt'),
        salePrice: json.moneyOrNull('salePrice'),
        purchasePrice: json.moneyOrNull('purchasePrice'),
        variantId: json.strOrNull('variantId'),
      );
}

/// Item summary (list rows, POS, local cache) plus optional detail fields.
class Item {
  const Item({
    required this.id,
    required this.name,
    this.itemCode,
    this.type = 'product',
    this.status = 'active',
    this.salePrice = 0,
    this.wholesalePrice = 0,
    this.minWholesaleQty = 0,
    this.mrp = 0,
    this.maxSalePrice = 0,
    this.purchasePrice,
    this.maxPurchasePrice,
    this.currentStock = 0,
    this.minStockAlert = 0,
    this.stockManagement = true,
    this.serialNoTracking = false,
    this.taxRate = 0,
    this.unitId,
    this.secondaryUnitId,
    this.unit,
    this.secondaryUnit,
    this.conversionRate,
    this.categoryIds = const [],
    this.image,
    this.publishOnline = false,
    this.availableSerialCount,
    this.updatedAt,
    this.createdAt,
    this.images = const [],
    this.description,
    this.genericName,
    this.shelf,
    this.emiAllowed = false,
    this.customFields,
    this.openingStock = 0,
    this.categories = const [],
    this.serialNumbers = const [],
    this.reservedStock = 0,
    this.openClaims = 0,
    this.taughtLooks = 0,
    this.variantFields = const [],
    this.variants = const [],
  });

  final String id;
  final String name;
  final String? itemCode;
  final String type;
  final String status;
  final Money salePrice;
  final Money wholesalePrice;
  final Qty minWholesaleQty;
  final Money mrp;
  final Money maxSalePrice;
  final Money? purchasePrice;
  final Money? maxPurchasePrice;
  final Qty currentStock;
  final Qty minStockAlert;
  final bool stockManagement;
  final bool serialNoTracking;
  final int taxRate;
  final String? unitId;
  final String? secondaryUnitId;
  final Unit? unit;
  final Unit? secondaryUnit;
  final Qty? conversionRate;
  final List<String> categoryIds;
  final String? image;
  final bool publishOnline;
  final int? availableSerialCount;
  final DateTime? updatedAt;

  /// When the item was added. The item detail sends it; the catalog sync does
  /// not, so a cached item reads it from its id ([objectIdTime]). Null only
  /// for an id that is not an ObjectId.
  final DateTime? createdAt;
  // Detail
  final List<String> images;
  final String? description;

  /// A medicine's generic name (plan step 5, ঠ৩): searched with the name.
  final String? genericName;

  /// Where it sits, "A-3" (ঠ৪): shown beside the name.
  final String? shelf;

  /// Sold on installments too (NEXT_TASKS ১৮): the till offers them when the
  /// bill has one.
  final bool emiAllowed;
  final Json? customFields;
  final Qty openingStock;
  final List<Category> categories;
  final List<SerialNumberInfo> serialNumbers;

  /// Units on hand promised to warranty claims ready for handover (detail only).
  final Qty reservedStock;

  /// Warranty claims still open on this item, claimed or owed (detail only).
  final int openClaims;

  /// Views of it people taught the live camera (detail only, NEXT_TASKS ২২).
  final int taughtLooks;

  /// The option custom fields this item's stock is counted by, in order
  /// (`['Color', 'Size']`). Empty: one stock count, as for every other item
  /// (docs/VARIANT_STOCK_PLAN.md).
  final List<String> variantFields;

  /// Every combination on record, archived ones too (old documents name them).
  final List<ItemVariant> variants;

  bool get isService => type == 'service';
  bool get tracksStock => !isService && stockManagement;

  /// True when this item's stock is counted per combination of its option
  /// fields, so every movement of it must say which combination.
  bool get countsByOption => variantFields.isNotEmpty;

  /// The combinations to offer when selling, buying or adjusting: active, and
  /// never the Unassigned bucket.
  List<ItemVariant> get sellableVariants => variants.where((v) => v.isSellable).toList();

  /// Those with something on the shelf, for picking at the till.
  List<ItemVariant> get inStockVariants => sellableVariants.where((v) => v.stock > 0).toList();

  /// The Unassigned bucket, when stock has landed in it: units put back by a
  /// document recorded before the item was counted by option.
  ItemVariant? get unassignedVariant =>
      variants.where((v) => v.unassigned && v.stock != 0).firstOrNull;

  ItemVariant? variantById(String? id) =>
      id == null ? null : variants.where((v) => v.id == id).firstOrNull;

  /// What [variantId] holds, or the item's own stock when it is not counted by
  /// option. This is the number to check before selling a line.
  Qty stockOf(String? variantId) {
    if (!countsByOption) return currentStock;
    return variantById(variantId)?.stock ?? 0.0;
  }

  /// Serials of one combination that can still be sold.
  List<SerialNumberInfo> serialsOf(String? variantId) => serialNumbers
      .where((s) => s.isAvailable && (!countsByOption || variantId == null || s.variantId == variantId))
      .toList();
  bool get isLowStock => tracksStock && minStockAlert > 0 && currentStock <= minStockAlert && currentStock > 0;
  bool get isOutOfStock => tracksStock && currentStock <= 0;

  /// True when the item is kept in two units, priced per the primary one
  /// (1 Box = 305 meter).
  bool get hasSecondaryUnit => secondaryUnit != null && (conversionRate ?? 0) > 0;

  /// The unit stock is counted in. The server keeps `currentStock`,
  /// `openingStock`, `minStockAlert` and every adjustment in the smallest
  /// unit, which a conversion makes the secondary one: 121 against
  /// "1 Box = 305 meter" is 121 meter, not 121 boxes. Prices stay per
  /// primary unit, so they keep using [unit].
  Unit? get stockUnit => hasSecondaryUnit ? secondaryUnit : unit;

  /// What [quantity] comes to in the unit the shop buys and prices in, or
  /// null when the item is kept in one unit: 498 against "1 Box = 305 meter"
  /// is 1.63 Box. A fraction, because a shelf rarely holds whole boxes.
  double? inPrimaryUnits(num quantity) => hasSecondaryUnit ? quantity / conversionRate! : null;

  /// Sale price for one secondary unit — what POS charges once a line is
  /// switched to it: the price the shop set itself, else the primary price
  /// split by the conversion.
  ///
  /// To the paisa: ৳120 a kilo is ৳0.12 a gram, which whole taka used to
  /// round away to nothing.
  Money? get secondaryUnitPrice {
    if (!hasSecondaryUnit) return null;
    final custom = customFields?['secondarySalePrice'];
    if (custom is num && custom >= 0) return roundMoney(custom);
    return roundMoney(salePrice / conversionRate!);
  }

  /// Default warranty stored in customFields.warranty by the item form.
  ({String label, int days})? get defaultWarranty {
    final warranty = customFields?['warranty'];
    if (warranty is Map && warranty['label'] is String && warranty['days'] is num) {
      return (label: warranty['label'] as String, days: (warranty['days'] as num).toInt());
    }
    return null;
  }

  /// Custom field values stored as customFields.customFieldValues [{name, value}].
  Map<String, String> get customFieldValues {
    final values = <String, String>{};
    final list = customFields?['customFieldValues'];
    if (list is List) {
      for (final entry in list) {
        if (entry is Map && entry['name'] != null) {
          values[entry['name'].toString()] = (entry['value'] ?? '').toString();
        }
      }
    }
    return values;
  }

  /// Serials that can still be sold — not sold, defective, at a supplier or
  /// written off.
  List<String> get availableSerials =>
      serialNumbers.where((s) => s.isAvailable).map((s) => s.serialNo).toList();

  /// Lowercased text used by on-device search (name, code, unit).
  String get searchText => '${name.toLowerCase()} ${(itemCode ?? '').toLowerCase()} ${(genericName ?? '').toLowerCase()}';

  /// "Napa 500 · A-3": the name with its shelf (ঠ৪).
  String get nameWithShelf => shelf == null || shelf!.isEmpty ? name : '$name · $shelf';

  factory Item.fromJson(Json json) {
    final unitJson = json.objOrNull('unit');
    final secondaryJson = json.objOrNull('secondaryUnit');
    // A service is counted in no unit ("৳10 per strip" of a repair) and
    // nothing is bought for it. The server still has what an old one was
    // given; the app does not show or send it.
    final service = json.str('type') == 'service';
    return Item(
      id: json.str('id'),
      name: json.str('name'),
      itemCode: json.strOrNull('itemCode'),
      type: json.str('type', 'product'),
      status: json.str('status', 'active'),
      salePrice: json.money('salePrice'),
      wholesalePrice: json.money('wholesalePrice'),
      minWholesaleQty: json.qty('minWholesaleQty'),
      mrp: json.money('mrp'),
      maxSalePrice: json.money('maxSalePrice'),
      // No cost, rather than "cost ৳0".
      purchasePrice: service && json.money('purchasePrice') == 0 ? null : json.moneyOrNull('purchasePrice'),
      maxPurchasePrice: json.moneyOrNull('maxPurchasePrice'),
      currentStock: json.qty('currentStock'),
      minStockAlert: json.qty('minStockAlert'),
      stockManagement: json.boolean('stockManagement', true),
      serialNoTracking: json.boolean('serialNoTracking'),
      taxRate: json.integer('taxRate'),
      unitId: service ? null : json.strOrNull('unitId'),
      secondaryUnitId: service ? null : json.strOrNull('secondaryUnitId'),
      unit: service || unitJson == null ? null : Unit.fromJson(unitJson),
      secondaryUnit: service || secondaryJson == null ? null : Unit.fromJson(secondaryJson),
      conversionRate: service ? null : json.qtyOrNull('conversionRate'),
      categoryIds: json.strList('categoryIds'),
      image: json.strOrNull('image'),
      publishOnline: json.boolean('publishOnline'),
      availableSerialCount: json.intOrNull('availableSerialCount'),
      updatedAt: json.date('updatedAt'),
      createdAt: json.date('createdAt') ?? objectIdTime(json.str('id')),
      images: json.strList('images'),
      description: json.strOrNull('description'),
      genericName: json.strOrNull('genericName'),
      shelf: json.strOrNull('shelf'),
      emiAllowed: json.boolean('emiAllowed'),
      customFields: json.objOrNull('customFields'),
      openingStock: json.qty('openingStock'),
      categories: json.objList('categories').map(Category.fromJson).toList(),
      serialNumbers: json.objList('serialNumbers').map(SerialNumberInfo.fromJson).toList(),
      reservedStock: json.qty('reservedStock'),
      openClaims: json.integer('openClaims'),
      taughtLooks: json.integer('taughtLooks'),
      variantFields: json.strList('variantFields'),
      variants: json.objList('variants').map(ItemVariant.fromJson).toList(),
    );
  }

  Json toCacheJson() => {
        'id': id,
        'name': name,
        'itemCode': itemCode,
        'type': type,
        'status': status,
        'salePrice': salePrice,
        'wholesalePrice': wholesalePrice,
        'minWholesaleQty': minWholesaleQty,
        'mrp': mrp,
        'maxSalePrice': maxSalePrice,
        'purchasePrice': purchasePrice,
        'maxPurchasePrice': maxPurchasePrice,
        'currentStock': currentStock,
        'minStockAlert': minStockAlert,
        'stockManagement': stockManagement,
        'serialNoTracking': serialNoTracking,
        'taxRate': taxRate,
        'unitId': unitId,
        'secondaryUnitId': secondaryUnitId,
        'unit': unit?.toJson(),
        'secondaryUnit': secondaryUnit?.toJson(),
        'conversionRate': conversionRate,
        'categoryIds': categoryIds,
        'image': image,
        'publishOnline': publishOnline,
        'updatedAt': updatedAt?.toUtc().toIso8601String(),
        'description': description,
        'genericName': genericName,
        'shelf': shelf,
        'emiAllowed': emiAllowed,
        'customFields': customFields,
        'variantFields': variantFields,
        'variants': variants.map((v) => v.toJson()).toList(),
      };
}

class Party {
  const Party({
    required this.id,
    required this.type,
    required this.name,
    this.image,
    this.status = 'active',
    this.balance = 0,
    this.phone,
    this.email,
    this.address,
    this.updatedAt,
    this.extra = PartyExtra.empty,
    this.originStoreId,
    this.bothWays = false,
  });

  final String id;
  final String type;
  final String name;
  final String? image;
  final String status;
  final Money balance;
  final String? phone;
  final String? email;
  final String? address;
  final DateTime? updatedAt;

  /// Father's name, NID, guarantor, the owner's own fields and papers
  /// (API_CONTRACT 3.4). Empty from a server that predates them.
  final PartyExtra extra;

  /// The shop that first added them, for a copy shared from another shop of
  /// the group (round ত); null for the shop's own.
  final String? originStoreId;

  bool get isShared => originStoreId != null;

  bool get isCustomer => type == 'customer';

  /// A customer the shop also buys from, or a supplier it also sells to
  /// (API_CONTRACT 3.8). One [balance] holds both.
  final bool bothWays;

  /// The next money between them comes to the shop: the usual way for a
  /// customer. With someone on both sides the balance says which.
  bool get paysShop => bothWays && balance != 0 ? balance > 0 : isCustomer;

  /// What is outstanding the usual way round: what a customer owes the shop,
  /// or what the shop owes a supplier. Below zero it is an advance (the
  /// customer paid ahead, or the shop paid the supplier ahead).
  ///
  /// [balance] is stored with one sign for everyone, the shop's: above zero
  /// is owed *to* the shop, below zero is owed *by* it. A sale on credit
  /// raises a customer's balance, and a purchase on credit lowers a
  /// supplier's ("payable is stored negative", `queries/purchase-returns.ts`;
  /// the web draws below zero in red). Reading a supplier's positive balance
  /// as "to pay" showed every payable as an advance.
  Money get due => isCustomer ? balance : -balance;

  /// Something is owed the usual way round (to collect, or to pay).
  bool get hasDue => due >= 0.005;

  /// Paid ahead: the party has money with the shop, or the shop with them.
  bool get inAdvance => due <= -0.005;

  factory Party.fromJson(Json json) {
    final contact = json.obj('contactInfo');
    return Party(
      id: json.str('id'),
      type: json.str('type', 'customer'),
      name: json.str('name'),
      image: json.strOrNull('image'),
      status: json.str('status', 'active'),
      balance: json.money('balance'),
      phone: contact.strOrNull('phone'),
      email: contact.strOrNull('email'),
      address: contact.strOrNull('address'),
      updatedAt: json.date('updatedAt'),
      extra: json.objOrNull('extra') == null ? PartyExtra.empty : PartyExtra.fromJson(json.obj('extra')),
      originStoreId: json.strOrNull('originStoreId'),
      bothWays: json.boolean('bothWays'),
    );
  }

  /// Same shape the API returns (used for local drafts).
  Json toJson() => {
        'id': id,
        'type': type,
        'name': name,
        'image': image,
        'status': status,
        'balance': balance,
        'contactInfo': {'phone': phone, 'email': email, 'address': address},
        'originStoreId': ?originStoreId,
        if (bothWays) 'bothWays': true,
      };
}

class SaleLine {
  const SaleLine({
    required this.id,
    this.itemId,
    required this.itemName,
    required this.quantity,
    required this.price,
    required this.total,
    this.serialNo,
    this.variantId,
    this.variantLabel,
    this.warrantyLabel,
    this.warrantyDays,
    this.warrantyDaysLeft,
    this.unit,
    this.useSecondaryUnit = false,
    this.conversionRate,
    this.primaryUnit,
    this.secondaryUnit,
    this.primaryUnitPrice,
    this.secondaryUnitPrice,
    this.customFields = const {},
    this.itemCode,
    this.image,
    this.serialNoTracking = false,
  });

  final String id;
  final String? itemId;
  final String itemName;
  final Qty quantity;
  final Money price;
  final Money total;
  final String? serialNo;
  /// The combination this line sold or bought, and its label as it read then
  /// ("Green / M"), for an item counted by option.
  final String? variantId;
  final String? variantLabel;
  final String? warrantyLabel;
  final int? warrantyDays;

  /// Days of warranty left today as the server counts them, negative once it
  /// has ended (sale detail only; null from a server that does not send it).
  final int? warrantyDaysLeft;
  final String? unit;
  final bool useSecondaryUnit;
  final Qty? conversionRate;
  final String? primaryUnit;
  final String? secondaryUnit;
  final Money? primaryUnitPrice;
  final Money? secondaryUnitPrice;
  final Map<String, String> customFields;
  final String? itemCode;
  final String? image;
  final bool serialNoTracking;

  List<String> get serials =>
      (serialNo ?? '').split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  factory SaleLine.fromJson(Json json) {
    final custom = json.objOrNull('customFields') ?? const <String, dynamic>{};
    return SaleLine(
      id: json.str('id'),
      itemId: json.strOrNull('itemId'),
      itemName: json.str('itemName', 'Item'),
      quantity: json.qty('quantity', 1),
      price: json.money('price'),
      total: json.money('total'),
      serialNo: json.strOrNull('serialNo'),
      variantId: json.strOrNull('variantId'),
      variantLabel: json.strOrNull('variantLabel'),
      warrantyLabel: json.strOrNull('warrantyLabel'),
      warrantyDays: json.intOrNull('warrantyDays'),
      warrantyDaysLeft: json.objOrNull('warranty')?.intOrNull('daysRemaining'),
      unit: json.strOrNull('unit'),
      useSecondaryUnit: json.boolean('useSecondaryUnit'),
      conversionRate: json.qtyOrNull('conversionRate'),
      primaryUnit: json.strOrNull('primaryUnit'),
      secondaryUnit: json.strOrNull('secondaryUnit'),
      primaryUnitPrice: json.moneyOrNull('primaryUnitPrice'),
      secondaryUnitPrice: json.moneyOrNull('secondaryUnitPrice'),
      customFields: {for (final e in custom.entries) e.key: e.value?.toString() ?? ''},
      itemCode: json.strOrNull('itemCode'),
      image: json.strOrNull('image'),
      serialNoTracking: json.boolean('serialNoTracking'),
    );
  }
}

class Sale {
  const Sale({
    required this.id,
    required this.invoiceNumber,
    this.invoiceDate,
    this.dueDate,
    this.createdAt,
    this.partyId,
    required this.partyName,
    this.customerPhone,
    required this.total,
    required this.receivedAmount,
    required this.due,
    required this.status,
    required this.paymentStatus,
    this.paymentMethod,
    this.itemCount = 0,
    this.firstItemName,
    this.billingName,
    this.billingAddress,
    this.subtotal = 0,
    this.discount = 0,
    this.tax = 0,
    this.notes,
    this.imageUrl,
    this.documentUrl,
    this.lines = const [],
    this.payments = const [],
    this.returns = const [],
    this.claims = const [],
    this.kind = 'regular',
    this.returnStatus,
    this.returnedAmount = 0,
    this.profit,
    this.history = const [],
    this.cancelRefund,
    this.cancelRefundMethod,
    this.cancelAdvance,
    this.paidFromAdvance = 0,
    this.knowsSite = false,
    this.siteId,
    this.siteName,
  });

  final String id;
  final String invoiceNumber;
  final DateTime? invoiceDate;

  /// When the customer promised to settle the balance, if a promise was
  /// taken. UTC; read and shown in the store's timezone
  /// (`core/utils/dates.dart`).
  final DateTime? dueDate;
  final DateTime? createdAt;
  final String? partyId;
  final String partyName;
  final String? customerPhone;
  final Money total;
  final Money receivedAmount;
  final Money due;
  final String status;
  final String paymentStatus;
  final String? paymentMethod;
  final int itemCount;
  final String? firstItemName;
  final String? billingName;
  final String? billingAddress;
  final Money subtotal;
  final Money discount;
  final Money tax;
  final String? notes;
  final String? imageUrl;
  final String? documentUrl;
  final List<SaleLine> lines;

  /// Payments collected on it after the sale (detail only), newest first.
  final List<InvoicePayment> payments;

  /// Returns and exchanges booked against this invoice (detail only).
  final List<SaleReturnRef> returns;

  /// Warranty claims opened on its lines (detail only).
  final List<SaleClaimRef> claims;

  /// regular | exchange (the goods side of an exchange return).
  final String kind;

  /// What returns did to it, decided by the server: returned | partly_returned
  /// | exchanged | partly_exchanged, or null when nothing came back.
  final String? returnStatus;

  /// Refunded or credited back across its returns.
  final Money returnedAmount;

  /// What the invoice earned: its total less tax, less what the goods cost,
  /// worked out by the server. null when the signed-in role may not see cost,
  /// which a screen shows differently from a zero margin.
  final Money? profit;

  /// Who made the memo, every fix and the cancel, oldest first (detail only;
  /// plan step 4 ঘ৮).
  final List<SaleHistoryEntry> history;

  /// A cancelled memo's money (plan step 4গ): what was paid back and how, or
  /// what the customer left with the shop as an advance. Null otherwise.
  final Money? cancelRefund;
  final String? cancelRefundMethod;
  final Money? cancelAdvance;

  /// How much of it the customer's advance paid (the memo's own page only;
  /// 0 on a list row). A cancel gives that back to their advance.
  final Money paidFromAdvance;

  /// The customer's site it was for; null when none was chosen. [knowsSite] is
  /// false on a list row and from a server that does not say (before 2026-12-16).
  final bool knowsSite;
  final String? siteId;
  final String? siteName;

  DateTime? get date => invoiceDate ?? createdAt;

  /// Sold to a walk-in customer: booked to the store's shared "Cash Sale"
  /// customer (or, on old memos, to none), so there is no account of theirs
  /// to keep money on.
  bool get isWalkIn => partyId == null || partyName.trim().toLowerCase() == 'cash sale';

  /// Money taken on it that cancelling must account for (plan step 4গ).
  Money get takenOnCancel => status == 'completed' ? receivedAmount : 0;
  bool get isDraft => status == 'draft';

  /// Cancelled memos stay listed with a red mark and are never changed again
  /// (plan answer ঘ৮). Their stock and due were undone when they were cancelled.
  bool get isCancelled => status == 'cancelled';
  bool get isExchange => kind == 'exchange';

  /// Every unit sold came back (refunded or exchanged).
  bool get fullyReturned => returnStatus == 'returned' || returnStatus == 'exchanged';

  /// What was received when the sale was made (the rest came in later).
  Money get receivedAtSale =>
      roundMoney((receivedAmount - payments.fold<double>(0, (sum, p) => sum + p.amount)).clamp(0, receivedAmount));

  factory Sale.fromJson(Json json) => Sale(
        id: json.str('id'),
        invoiceNumber: json.str('invoiceNumber'),
        invoiceDate: json.date('invoiceDate'),
        dueDate: json.date('dueDate'),
        createdAt: json.date('createdAt'),
        partyId: json.strOrNull('partyId'),
        partyName: json.str('partyName', 'Cash Customer'),
        customerPhone: json.strOrNull('customerPhone'),
        total: json.money('total'),
        receivedAmount: json.money('receivedAmount'),
        due: json.money('due'),
        status: json.str('status', 'completed'),
        paymentStatus: json.str('paymentStatus', 'paid'),
        paymentMethod: json.strOrNull('paymentMethod'),
        itemCount: json.integer('itemCount'),
        firstItemName: json.strOrNull('firstItemName'),
        billingName: json.strOrNull('billingName'),
        billingAddress: json.strOrNull('billingAddress'),
        subtotal: json.money('subtotal'),
        discount: json.money('discount'),
        tax: json.money('tax'),
        notes: json.strOrNull('notes'),
        imageUrl: json.strOrNull('imageUrl'),
        documentUrl: json.strOrNull('documentUrl'),
        lines: json.objList('items').map(SaleLine.fromJson).toList(),
        payments: json.objList('payments').map(InvoicePayment.fromJson).toList(),
        returns: json.objList('returns').map(SaleReturnRef.fromJson).toList(),
        claims: json.objList('claims').map(SaleClaimRef.fromJson).toList(),
        kind: json.str('kind', 'regular'),
        returnStatus: json.strOrNull('returnStatus'),
        returnedAmount: json.money('returnedAmount'),
        profit: json.moneyOrNull('profit'),
        history: json.objList('history').map(SaleHistoryEntry.fromJson).toList(),
        cancelRefund: json.moneyOrNull('cancelRefund'),
        cancelRefundMethod: json.strOrNull('cancelRefundMethod'),
        cancelAdvance: json.moneyOrNull('cancelAdvance'),
        paidFromAdvance: json.money('paidFromAdvance'),
        knowsSite: json.containsKey('site'),
        siteId: json.objOrNull('site')?.strOrNull('id'),
        siteName: json.objOrNull('site')?.strOrNull('name'),
      );
}

/// One line of a memo's history: made, fixed (with what changed) or
/// cancelled (API_CONTRACT 7.3).
class SaleHistoryEntry {
  const SaleHistoryEntry({required this.action, this.userName, this.at, this.changes = const [], this.reason});

  /// created | edited | cancelled
  final String action;
  final String? userName;
  final DateTime? at;

  /// For `edited`: `{ field, from, to }`, and `name` on an `item` change.
  final List<Json> changes;
  final String? reason;

  factory SaleHistoryEntry.fromJson(Json json) => SaleHistoryEntry(
        action: json.str('action'),
        userName: json.strOrNull('userName'),
        at: json.date('at'),
        changes: json.objList('changes'),
        reason: json.strOrNull('reason'),
      );
}

/// A return or exchange booked against an invoice (sale detail only).
class SaleReturnRef {
  const SaleReturnRef({
    required this.id,
    required this.type,
    required this.refundMode,
    required this.refund,
    this.date,
    this.exchangeSaleId,
    this.exchangeInvoiceNumber,
    this.exchangeDifference = 0,
    this.claimId,
    this.itemCount = 0,
  });

  final String id;

  /// refund | exchange | warranty
  final String type;

  /// credit | cash | goods
  final String refundMode;
  final Money refund;
  final DateTime? date;
  final String? exchangeSaleId;
  final String? exchangeInvoiceNumber;

  /// Positive: the customer paid the difference. Negative: the store owed it.
  final Money exchangeDifference;
  final String? claimId;
  final int itemCount;

  factory SaleReturnRef.fromJson(Json json) => SaleReturnRef(
        id: json.str('id'),
        type: json.str('type', 'refund'),
        refundMode: json.str('refundMode', 'credit'),
        refund: json.money('totalRefundAmount'),
        date: json.date('returnDate'),
        exchangeSaleId: json.strOrNull('exchangeSaleId'),
        exchangeInvoiceNumber: json.strOrNull('exchangeInvoiceNumber'),
        exchangeDifference: json.money('exchangeDifference'),
        claimId: json.strOrNull('claimId'),
        itemCount: json.integer('itemCount'),
      );
}

/// A warranty claim opened on one line of an invoice (sale detail only).
class SaleClaimRef {
  const SaleClaimRef({
    required this.id,
    required this.claimNumber,
    required this.status,
    required this.saleItemId,
    required this.itemName,
    this.resolution,
    this.serialNo,
    this.supplierState = 'none',
    this.createdAt,
  });

  final String id;
  final String claimNumber;
  final String status;
  final String saleItemId;
  final String itemName;
  final String? resolution;
  final String? serialNo;

  /// `none | to_send | with_supplier | received` — where the claim's unit
  /// stands with the supplier.
  final String supplierState;
  final DateTime? createdAt;

  /// Whether the unit has gone to a supplier, so deleting the invoice will not
  /// put it back on the shelf: the server counts the supplier's replacement
  /// instead, and that arrives on its own purchase.
  bool get unitLeftTheShop => supplierState == 'with_supplier' || supplierState == 'received';

  factory SaleClaimRef.fromJson(Json json) => SaleClaimRef(
        id: json.str('id'),
        claimNumber: json.str('claimNumber'),
        status: json.str('status', 'open'),
        saleItemId: json.str('saleItemId'),
        itemName: json.str('itemName'),
        resolution: json.strOrNull('resolution'),
        serialNo: json.strOrNull('serialNo'),
        supplierState: json.str('supplierState', 'none'),
        createdAt: json.date('createdAt'),
      );
}

class PurchaseLine {
  const PurchaseLine({
    required this.id,
    required this.itemId,
    required this.itemName,
    required this.quantity,
    required this.costPrice,
    required this.total,
    this.serialNo,
    this.variantId,
    this.variantLabel,
    this.useSecondaryUnit = false,
    this.conversionRate,
    this.unit,
    this.secondaryUnit,
    this.image,
    this.serialNoTracking = false,
    this.paddy,
    this.warrantyReturnId,
    this.warrantyClaimId,
  });

  /// The faulty unit this one came for: the return it went out on, and the
  /// customer's claim behind it. Both null on goods bought.
  final String? warrantyReturnId;
  final String? warrantyClaimId;

  /// A supplier's replacement, on the memo but not bought.
  bool get isWarranty => warrantyReturnId != null || warrantyClaimId != null;

  /// A paddy shop's weighing of this line as the server worked it out
  /// (API_CONTRACT 3.7): gross weight, cuts, net weight, rate. Null on every
  /// other line.
  final Json? paddy;

  final String id;
  final String itemId;
  final String itemName;
  final Qty quantity;
  final Money costPrice;
  final Money total;
  final String? serialNo;
  /// The combination this line sold or bought, and its label as it read then
  /// ("Green / M"), for an item counted by option.
  final String? variantId;
  final String? variantLabel;
  final bool useSecondaryUnit;
  final Qty? conversionRate;
  final Unit? unit;
  final Unit? secondaryUnit;
  final String? image;
  final bool serialNoTracking;

  List<String> get serials =>
      (serialNo ?? '').split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  factory PurchaseLine.fromJson(Json json) {
    final unitJson = json.objOrNull('unit');
    final secondaryJson = json.objOrNull('secondaryUnit');
    return PurchaseLine(
      id: json.str('id'),
      itemId: json.str('itemId'),
      itemName: json.str('itemName', 'Item'),
      quantity: json.qty('quantity', 1),
      costPrice: json.money('costPrice'),
      total: json.money('total'),
      serialNo: json.strOrNull('serialNo'),
      variantId: json.strOrNull('variantId'),
      variantLabel: json.strOrNull('variantLabel'),
      useSecondaryUnit: json.boolean('useSecondaryUnit'),
      conversionRate: json.qtyOrNull('conversionRate'),
      unit: unitJson == null ? null : Unit.fromJson(unitJson),
      secondaryUnit: secondaryJson == null ? null : Unit.fromJson(secondaryJson),
      image: json.strOrNull('image'),
      serialNoTracking: json.boolean('serialNoTracking'),
      paddy: json.objOrNull('paddy'),
      warrantyReturnId: json.strOrNull('warrantyReturnId'),
      warrantyClaimId: json.strOrNull('warrantyClaimId'),
    );
  }
}

class Purchase {
  const Purchase({
    required this.id,
    this.referenceNumber,
    this.invoiceDate,
    this.createdAt,
    this.partyId,
    required this.partyName,
    required this.total,
    required this.paidAmount,
    this.paymentMethod,
    required this.due,
    required this.status,
    required this.paymentStatus,
    this.kind = 'regular',
    this.replacementForReturnId,
    this.itemCount = 0,
    this.firstItemName,
    this.subtotal = 0,
    this.discount = 0,
    this.notes,
    this.lines = const [],
    this.payments = const [],
    this.paidFromAdvance = 0,
  });

  /// How much of it the advance already given to the supplier paid (the
  /// purchase's own page only). Deleting it gives that back to the advance.
  final Money paidFromAdvance;

  final String id;
  final String? referenceNumber;
  final DateTime? invoiceDate;
  final DateTime? createdAt;
  final String? partyId;
  final String partyName;
  final Money total;
  final Money paidAmount;

  /// How [paidAmount] was paid when the purchase was recorded (`cash`,
  /// `bkash`…), or null on a purchase saved before the server kept it.
  final String? paymentMethod;
  final Money due;
  final String status;
  final String paymentStatus;

  /// `regular | warranty_replacement | exchange`. A warranty replacement is
  /// free goods a supplier sent to settle a claim, not a bill to pay.
  final String kind;

  /// The replacement purchase return this purchase closed, if any.
  final String? replacementForReturnId;
  final int itemCount;
  final String? firstItemName;
  final Money subtotal;
  final Money discount;
  final String? notes;
  final List<PurchaseLine> lines;

  /// Payments made on it after it was recorded (detail only), newest first.
  final List<InvoicePayment> payments;

  DateTime? get date => invoiceDate ?? createdAt;
  bool get isDraft => status == 'draft';

  /// Goods a supplier sent back to settle a warranty claim, not a bill to pay.
  bool get isWarrantyReplacement => kind == 'warranty_replacement';

  /// What was paid when the purchase was recorded (the rest went later).
  Money get paidAtPurchase =>
      roundMoney((paidAmount - payments.fold<double>(0, (sum, p) => sum + p.amount)).clamp(0, paidAmount));

  factory Purchase.fromJson(Json json) => Purchase(
        id: json.str('id'),
        referenceNumber: json.strOrNull('referenceNumber'),
        invoiceDate: json.date('invoiceDate'),
        createdAt: json.date('createdAt'),
        partyId: json.strOrNull('partyId'),
        partyName: json.str('partyName', 'Supplier'),
        total: json.money('total'),
        paidAmount: json.money('paidAmount'),
        paymentMethod: json.strOrNull('paymentMethod'),
        due: json.money('due'),
        status: json.str('status', 'received'),
        paymentStatus: json.str('paymentStatus', 'unpaid'),
        kind: json.str('kind', 'regular'),
        replacementForReturnId: json.strOrNull('replacementForReturnId'),
        itemCount: json.integer('itemCount'),
        firstItemName: json.strOrNull('firstItemName'),
        subtotal: json.money('subtotal'),
        discount: json.money('discount'),
        notes: json.strOrNull('notes'),
        lines: json.objList('items').map(PurchaseLine.fromJson).toList(),
        payments: json.objList('payments').map(InvoicePayment.fromJson).toList(),
        paidFromAdvance: json.money('paidFromAdvance'),
      );
}

/// One payment's share of a sale or purchase, for that invoice's history.
class InvoicePayment {
  const InvoicePayment({
    required this.id,
    required this.amount,
    required this.paymentAmount,
    this.paymentMethod,
    this.paymentDate,
    this.receiptNo,
    this.referenceNumber,
  });

  final String id;

  /// The part of the payment that went to this invoice.
  final Money amount;

  /// The whole payment (it may have covered other invoices too).
  final Money paymentAmount;
  final String? paymentMethod;
  final DateTime? paymentDate;
  final String? receiptNo;
  final String? referenceNumber;

  factory InvoicePayment.fromJson(Json json) => InvoicePayment(
        id: json.str('id'),
        amount: json.money('amount'),
        paymentAmount: json.money('paymentAmount'),
        paymentMethod: json.strOrNull('paymentMethod'),
        paymentDate: json.date('paymentDate'),
        receiptNo: json.strOrNull('receiptNo'),
        referenceNumber: json.strOrNull('referenceNumber'),
      );
}

/// A sale (IN) or purchase (OUT) a payment settled, and how much went to it.
class PaymentAllocation {
  const PaymentAllocation({required this.invoiceId, this.invoiceNumber, required this.amount});

  final String invoiceId;
  final String? invoiceNumber;
  final Money amount;

  factory PaymentAllocation.fromJson(Json json) => PaymentAllocation(
        invoiceId: json.str('invoiceId'),
        invoiceNumber: json.strOrNull('invoiceNumber'),
        amount: json.money('amount'),
      );
}

class Payment {
  const Payment({
    required this.id,
    required this.type,
    required this.partyId,
    this.partyName,
    this.partyPhone,
    required this.amount,
    this.paymentMethod,
    this.referenceNumber,
    this.receiptNo,
    this.description,
    this.paymentDate,
    this.imageUrl,
    this.allocations = const [],
    this.unallocated = 0,
  });

  final String id;
  final String type;
  final String partyId;
  final String? partyName;
  final String? partyPhone;
  final Money amount;
  final String? paymentMethod;
  final String? referenceNumber;
  final String? receiptNo;
  final String? description;
  final DateTime? paymentDate;
  final String? imageUrl;

  /// The invoices it settled; [unallocated] is what stayed as an advance.
  final List<PaymentAllocation> allocations;
  final Money unallocated;

  bool get isIn => type == 'IN';

  factory Payment.fromJson(Json json) {
    final party = json.obj('party');
    return Payment(
      id: json.str('id'),
      type: json.str('type', 'IN'),
      partyId: json.str('partyId'),
      partyName: party.strOrNull('name'),
      partyPhone: party.strOrNull('phone'),
      amount: json.money('amount'),
      paymentMethod: json.strOrNull('paymentMethod'),
      referenceNumber: json.strOrNull('referenceNumber'),
      receiptNo: json.strOrNull('receiptNo'),
      description: json.strOrNull('description'),
      paymentDate: json.date('paymentDate'),
      imageUrl: json.strOrNull('imageUrl'),
      allocations: json.objList('allocations').map(PaymentAllocation.fromJson).toList(),
      unallocated: json.money('unallocated'),
    );
  }
}

class Expense {
  const Expense({
    required this.id,
    required this.category,
    required this.amount,
    this.description,
    this.expenseDate,
    this.paymentMethod,
    this.referenceNumber,
    this.vendorName,
    this.partyId,
    this.partyName,
    this.attachments = const [],
    this.notes,
    this.personal = false,
    this.linked = false,
  });

  final String id;
  final String category;
  final Money amount;
  final String? description;
  final DateTime? expenseDate;
  final String? paymentMethod;
  final String? referenceNumber;
  final String? vendorName;
  final String? partyId;
  final String? partyName;
  final List<String> attachments;
  final String? notes;

  /// The owner's own spending: it leaves the drawer, not the shop's profit.
  final bool personal;
  final bool linked;

  factory Expense.fromJson(Json json) => Expense(
        id: json.str('id'),
        category: json.str('category', 'other'),
        amount: json.money('amount'),
        description: json.strOrNull('description'),
        expenseDate: json.date('expenseDate'),
        paymentMethod: json.strOrNull('paymentMethod'),
        referenceNumber: json.strOrNull('referenceNumber'),
        vendorName: json.strOrNull('vendorName'),
        partyId: json.strOrNull('partyId'),
        partyName: json.obj('party').strOrNull('name'),
        attachments: json.strList('attachments'),
        notes: json.strOrNull('notes'),
        personal: json.boolean('personal'),
        linked: json.boolean('linked'),
      );
}

class Installment {
  const Installment({
    required this.id,
    required this.sequence,
    required this.dueDate,
    required this.amount,
    required this.status,
    this.paidDate,
  });

  final String id;
  final int sequence;
  final DateTime? dueDate;
  final Money amount;
  final String status;
  final DateTime? paidDate;

  bool get isPaid => status == 'paid';
  bool get isOverdue {
    if (isPaid || dueDate == null) return false;
    final now = DateTime.now();
    return dueDate!.isBefore(DateTime(now.year, now.month, now.day));
  }

  factory Installment.fromJson(Json json) => Installment(
        id: json.str('id'),
        sequence: json.integer('sequence'),
        dueDate: json.date('dueDate'),
        amount: json.money('amount'),
        status: json.str('status', 'pending'),
        paidDate: json.date('paidDate'),
      );
}

class Loan {
  const Loan({
    required this.id,
    required this.title,
    required this.type,
    required this.totalAmount,
    this.principalAmount,
    required this.frequency,
    required this.installmentCount,
    this.startDate,
    required this.status,
    this.notes,
    this.interestType,
    this.interestValue = 0,
    this.principalPaid = false,
    this.principalPaidDate,
    this.attachments = const [],
    this.installments = const [],
    this.createdAt,
  });

  final String id;
  final String title;
  final String type;
  final Money totalAmount;
  final Money? principalAmount;
  final String frequency;
  final int installmentCount;
  final DateTime? startDate;
  final String status;
  final String? notes;
  final String? interestType;
  final double interestValue;
  final bool principalPaid;
  final DateTime? principalPaidDate;
  final List<String> attachments;
  final List<Installment> installments;
  final DateTime? createdAt;

  bool get isInterestOnly => type == 'cot' || type == 'bank';
  bool get isCompleted => status == 'completed';
  Money get paidAmount => roundMoney(installments.where((i) => i.isPaid).fold<double>(0, (sum, i) => sum + i.amount));
  Money get remainingAmount => roundMoney(installments.where((i) => !i.isPaid).fold<double>(0, (sum, i) => sum + i.amount));
  int get paidCount => installments.where((i) => i.isPaid).length;
  Installment? get nextDue {
    for (final installment in installments) {
      if (!installment.isPaid) return installment;
    }
    return null;
  }

  factory Loan.fromJson(Json json) => Loan(
        id: json.str('id'),
        title: json.str('title'),
        type: json.str('type', 'installment'),
        totalAmount: json.money('totalAmount'),
        principalAmount: json.moneyOrNull('principalAmount'),
        frequency: json.str('frequency', 'monthly'),
        installmentCount: json.integer('installmentCount'),
        startDate: json.date('startDate'),
        status: json.str('status', 'active'),
        notes: json.strOrNull('notes'),
        interestType: json.strOrNull('interestType'),
        interestValue: json.dbl('interestValue'),
        principalPaid: json.boolean('principalPaid'),
        principalPaidDate: json.date('principalPaidDate'),
        attachments: json.strList('attachments'),
        installments: json.objList('installments').map(Installment.fromJson).toList()
          ..sort((a, b) => a.sequence.compareTo(b.sequence)),
        createdAt: json.date('createdAt'),
      );
}

class StaffMember {
  const StaffMember({
    required this.id,
    required this.userId,
    required this.name,
    required this.email,
    this.image,
    this.designation,
    this.phone,
    this.salaryAmount = 0,
    this.salaryType = 'monthly',
    this.joinDate,
    this.status = 'active',
    this.address,
    this.notes,
    this.paymentCount = 0,
    this.leaveCount = 0,
    this.payments = const [],
    this.leaves = const [],
  });

  final String id;
  final String userId;
  final String name;
  final String email;
  final String? image;
  final String? designation;
  final String? phone;
  final Money salaryAmount;
  final String salaryType;
  final DateTime? joinDate;
  final String status;
  final String? address;
  final String? notes;
  final int paymentCount;
  final int leaveCount;
  final List<SalaryPayment> payments;
  final List<StaffLeave> leaves;

  bool get isActive => status == 'active';

  factory StaffMember.fromJson(Json json) {
    final user = json.obj('user');
    final counts = json.obj('_count');
    return StaffMember(
      id: json.str('id'),
      userId: json.str('userId'),
      name: user.str('name', 'Staff'),
      email: user.str('email'),
      image: user.strOrNull('image'),
      designation: json.strOrNull('designation'),
      phone: json.strOrNull('phone'),
      salaryAmount: json.money('salaryAmount'),
      salaryType: json.str('salaryType', 'monthly'),
      joinDate: json.date('joinDate'),
      status: json.str('status', 'active'),
      address: json.strOrNull('address'),
      notes: json.strOrNull('notes'),
      paymentCount: counts.integer('payments'),
      leaveCount: counts.integer('leaves'),
      payments: json.objList('payments').map(SalaryPayment.fromJson).toList(),
      leaves: json.objList('leaves').map(StaffLeave.fromJson).toList(),
    );
  }
}

class SalaryPayment {
  const SalaryPayment({
    required this.id,
    required this.amount,
    this.periodLabel,
    this.paymentDate,
    this.paymentMethod,
    this.notes,
  });

  final String id;
  final Money amount;
  final String? periodLabel;
  final DateTime? paymentDate;
  final String? paymentMethod;
  final String? notes;

  factory SalaryPayment.fromJson(Json json) => SalaryPayment(
        id: json.str('id'),
        amount: json.money('amount'),
        periodLabel: json.strOrNull('periodLabel'),
        paymentDate: json.date('paymentDate'),
        paymentMethod: json.strOrNull('paymentMethod'),
        notes: json.strOrNull('notes'),
      );
}

class StaffLeave {
  const StaffLeave({
    required this.id,
    required this.staffId,
    this.staffName,
    required this.type,
    this.startDate,
    this.endDate,
    required this.days,
    required this.paid,
    required this.status,
    this.reason,
  });

  final String id;
  final String staffId;
  final String? staffName;
  final String type;
  final DateTime? startDate;
  final DateTime? endDate;
  final int days;
  final bool paid;
  final String status;
  final String? reason;

  factory StaffLeave.fromJson(Json json) => StaffLeave(
        id: json.str('id'),
        staffId: json.str('staffId'),
        staffName: json.obj('staff').obj('user').strOrNull('name'),
        type: json.str('type', 'casual'),
        startDate: json.date('startDate'),
        endDate: json.date('endDate'),
        days: json.integer('days', 1),
        paid: json.boolean('paid', true),
        status: json.str('status', 'approved'),
        reason: json.strOrNull('reason'),
      );
}

class OnlineOrderLine {
  const OnlineOrderLine({required this.name, this.image, required this.price, required this.quantity, required this.total, this.itemId});
  final String name;
  final String? image;
  final Money price;
  final int quantity;
  final Money total;
  final String? itemId;

  factory OnlineOrderLine.fromJson(Json json) => OnlineOrderLine(
        name: json.str('name'),
        image: json.strOrNull('image'),
        price: json.money('price'),
        quantity: json.integer('quantity', 1),
        total: json.money('total'),
        itemId: json.strOrNull('itemId'),
      );
}

class OnlineOrder {
  const OnlineOrder({
    required this.id,
    required this.orderNumber,
    required this.customerName,
    required this.customerPhone,
    this.customerEmail,
    required this.address,
    this.city,
    this.note,
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    required this.status,
    required this.paymentStatus,
    this.createdAt,
    this.items = const [],
  });

  final String id;
  final String orderNumber;
  final String customerName;
  final String customerPhone;
  final String? customerEmail;
  final String address;
  final String? city;
  final String? note;
  final Money subtotal;
  final Money deliveryFee;
  final Money total;
  final String status;
  final String paymentStatus;
  final DateTime? createdAt;
  final List<OnlineOrderLine> items;

  factory OnlineOrder.fromJson(Json json) => OnlineOrder(
        id: json.str('id'),
        orderNumber: json.str('orderNumber'),
        customerName: json.str('customerName'),
        customerPhone: json.str('customerPhone'),
        customerEmail: json.strOrNull('customerEmail'),
        address: json.str('address'),
        city: json.strOrNull('city'),
        note: json.strOrNull('note'),
        subtotal: json.money('subtotal'),
        deliveryFee: json.money('deliveryFee'),
        total: json.money('total'),
        status: json.str('status', 'pending'),
        paymentStatus: json.str('paymentStatus', 'unpaid'),
        createdAt: json.date('createdAt'),
        items: json.objList('items').map(OnlineOrderLine.fromJson).toList(),
      );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.isRead,
    this.link,
    this.createdAt,
    this.kind = 'custom',
    this.data = const {},
  });

  final String id;
  final String title;
  final String message;
  final String type;
  final bool isRead;
  final String? link;
  final DateTime? createdAt;

  /// Which business event it is about (`payment_reminder`, `low_stock`, …).
  final String kind;

  /// The server's small payload for the app, all strings (it travels through
  /// FCM): a promised payment carries `saleId` and `canText`.
  final Map<String, String> data;

  /// The day a customer promised to pay, with the store willing to text them:
  /// the notice offers "Send SMS" (plan answer ঘ১০).
  bool get offersDueSms => kind == 'payment_reminder' && data['canText'] == 'true';

  /// A promised payment that came due, or the later "did they pay?": the
  /// notice offers its three answers — got it, got part, a new date
  /// (NEXT_TASKS ১০).
  bool get asksAboutPayment => kind == 'payment_reminder' && data['ask'] == 'true';

  /// The customer's text did not go because the month's SMS are used up.
  bool get offersBuySms => kind == 'payment_reminder' && data['buySms'] == 'true';

  factory AppNotification.fromJson(Json json) => AppNotification(
        id: json.str('id'),
        title: json.str('title'),
        message: json.str('message'),
        type: json.str('type', 'info'),
        isRead: json.boolean('isRead'),
        link: json.strOrNull('link'),
        createdAt: json.date('createdAt'),
        kind: json.str('kind', 'custom'),
        data: {
          for (final entry in (json.objOrNull('data') ?? const <String, dynamic>{}).entries)
            if (entry.value != null) entry.key: entry.value.toString(),
        },
      );

  AppNotification markRead() => AppNotification(
        id: id,
        title: title,
        message: message,
        type: type,
        isRead: true,
        link: link,
        createdAt: createdAt,
        kind: kind,
        data: data,
      );
}

class AppDevice {
  const AppDevice({
    required this.id,
    this.name,
    required this.platform,
    this.osVersion,
    this.appVersion,
    this.lastUsedAt,
    this.current = false,
  });

  final String id;
  final String? name;
  final String platform;
  final String? osVersion;
  final String? appVersion;
  final DateTime? lastUsedAt;
  final bool current;

  factory AppDevice.fromJson(Json json) => AppDevice(
        id: json.str('id'),
        name: json.strOrNull('name'),
        platform: json.str('platform'),
        osVersion: json.strOrNull('osVersion'),
        appVersion: json.strOrNull('appVersion'),
        lastUsedAt: json.date('lastUsedAt'),
        current: json.boolean('current'),
      );
}

class StoreMember {
  const StoreMember({required this.id, required this.role, required this.userId, required this.name, required this.email, this.image, this.phone});
  final String id;
  final String role;
  final String userId;
  final String name;

  /// Empty for someone who logs in by mobile number only.
  final String email;
  final String? image;

  /// Their login number, `01712345678` (plan step 3).
  final String? phone;

  String get contact => email.isNotEmpty ? email : (phone ?? '');

  factory StoreMember.fromJson(Json json) {
    final user = json.obj('user');
    return StoreMember(
      id: json.str('id'),
      role: json.str('role', 'viewer'),
      userId: user.str('id'),
      name: user.str('name'),
      email: user.str('email'),
      image: user.strOrNull('image'),
      phone: user.strOrNull('phone'),
    );
  }
}

/// Which customer SMS this store sends, and how each is worded
/// (`GET /sms/settings`, API_CONTRACT §15). The server holds the same record
/// in `organization.metadata.smsSettings`; keep the two in step.
///
/// Two levels of switch: [enabled] is the store's master, and [events] turns
/// each message on or off under it. The settings screen shows the per-message
/// switches as disabled while the master is off, so "on" never quietly means
/// "on, but nothing happens".
class SmsSettings {
  const SmsSettings({
    this.enabled = true,
    this.defaultLanguage = 'bn',
    this.events = const {},
    this.templates = const {},
    this.configured = false,
    this.placeholders = const {},
    this.kinds = smsKinds,
    this.templateMaxLength = 480,
  });

  /// The master switch. Off means this store sends no customer SMS at all.
  final bool enabled;

  /// `en` or `bn`: which template is used, and which the confirm sheet opens on.
  final String defaultLanguage;

  /// Event name (`dueReminder`, `saleDue`, `salePaid`, `paymentReceived`) → on.
  final Map<String, bool> events;

  /// Template field (`saleDueBn`) → its text.
  final Map<String, String> templates;

  /// Read-only: whether the server has gateway credentials at all. False
  /// means nobody can send until the API key is set in the server env.
  final bool configured;

  /// Message kind → the placeholders the server can fill for it. A sale
  /// message can name the bill total; a due reminder cannot.
  final Map<String, List<String>> placeholders;

  /// The message kinds the server knows, in the order to show them.
  final List<String> kinds;
  final int templateMaxLength;

  /// The kinds this app knows about, if the server sends none.
  static const smsKinds = [
    'due_reminder',
    'sale_due',
    'sale_due_dated',
    'sale_paid',
    'payment_due_today',
    'payment_received',
  ];

  /// `sale_due_dated` → `saleDueDated`, the key its templates live under.
  static String base(String kind) => switch (kind) {
        'sale_due' => 'saleDue',
        'sale_due_dated' => 'saleDueDated',
        'sale_installment' => 'saleInstallment',
        'sale_paid' => 'salePaid',
        'payment_due_today' => 'dueToday',
        'payment_received' => 'paymentReceived',
        'installment_due' => 'installmentDue',
        'warranty_ready' => 'warrantyReady',
        _ => 'dueReminder',
      };

  /// The switch a kind answers to.
  ///
  /// A sale left unpaid has three wordings (with or without a promised
  /// payment date, or on installments) but it is one moment in the shop's day, so it has one
  /// switch (server: `eventKey` in `lib/zod-schema/sms-settings-schema.ts`).
  static String eventOf(String kind) => switch (kind) {
        'sale_due' || 'sale_due_dated' || 'sale_installment' => 'saleDue',
        'sale_paid' => 'salePaid',
        'payment_due_today' => 'dueToday',
        'payment_received' => 'paymentReceived',
        'installment_due' => 'installmentDue',
        'warranty_ready' => 'warrantyReady',
        _ => 'dueReminder',
      };

  /// The kinds the server knows, grouped by the switch that governs them, in
  /// the order the server listed them.
  List<(String event, List<String> kinds)> get eventGroups {
    final groups = <String, List<String>>{};
    for (final kind in kinds) {
      (groups[eventOf(kind)] ??= []).add(kind);
    }
    return [for (final entry in groups.entries) (entry.key, entry.value)];
  }

  static String templateField(String kind, String language) => '${base(kind)}${language == 'bn' ? 'Bn' : 'En'}';

  String template(String kind, String language) => templates[templateField(kind, language)] ?? '';

  /// Whether this one message is switched on, ignoring the master.
  bool eventOn(String kind) => events[eventOf(kind)] ?? false;

  /// Whether [kind] can actually be sent: the server is set up, the master is
  /// on, and this message is on.
  bool canSend(String kind) => enabled && configured && eventOn(kind);

  /// Whether anything at all can be sent (the SMS card and menu entries).
  bool get anyEnabled => enabled && configured && events.values.any((on) => on);

  List<String> placeholdersFor(String kind) => placeholders[kind] ?? const [];

  factory SmsSettings.fromJson(Json json) {
    final rawEvents = json.obj('events');
    final rawTemplates = json.obj('templates');
    final rawPlaceholders = json.obj('placeholders');
    final kinds = json.strList('kinds');
    return SmsSettings(
      enabled: json.boolean('enabled', true),
      defaultLanguage: json.str('defaultLanguage', 'bn') == 'en' ? 'en' : 'bn',
      events: {for (final e in rawEvents.entries) e.key: e.value == true},
      templates: {for (final e in rawTemplates.entries) e.key: e.value?.toString() ?? ''},
      configured: json.boolean('configured'),
      placeholders: {for (final e in rawPlaceholders.entries) e.key: rawPlaceholders.strList(e.key)},
      kinds: [
        ...(kinds.isEmpty ? smsKinds : kinds),
        // Left out of `kinds` for the apps that did not know them (API_CONTRACT §15).
        for (final kind in const ['sale_installment', 'installment_due', 'warranty_ready'])
          if (rawPlaceholders.containsKey(kind) && !kinds.contains(kind)) kind,
      ],
      templateMaxLength: json.integer('templateMaxLength', 480),
    );
  }

  /// The whole record, as `PUT /sms/settings` expects it. The read-only
  /// fields the server adds (`configured`, `placeholders`) are left out.
  Json toJson() => {
        'enabled': enabled,
        'defaultLanguage': defaultLanguage,
        'events': events,
        'templates': templates,
      };

  SmsSettings copyWith({
    bool? enabled,
    String? defaultLanguage,
    Map<String, bool>? events,
    Map<String, String>? templates,
  }) =>
      SmsSettings(
        enabled: enabled ?? this.enabled,
        defaultLanguage: defaultLanguage ?? this.defaultLanguage,
        events: events ?? this.events,
        templates: templates ?? this.templates,
        configured: configured,
        placeholders: placeholders,
        kinds: kinds,
        templateMaxLength: templateMaxLength,
      );

  SmsSettings withEvent(String kind, bool on) => copyWith(events: {...events, eventOf(kind): on});

  SmsSettings withTemplate(String kind, String language, String text) =>
      copyWith(templates: {...templates, templateField(kind, language): text});
}

/// Exactly what the server would send about one party, sale or payment
/// (`GET /sms/…/preview`): the resolved text, the number it goes to, and what
/// it will cost in parts. The app shows this before sending and never renders
/// the message itself.
class SmsPreview {
  const SmsPreview({
    required this.kind,
    required this.partyId,
    required this.partyName,
    required this.due,
    required this.language,
    required this.body,
    required this.to,
    required this.toDisplay,
    required this.encoding,
    required this.segments,
    required this.canSend,
    this.reason,
    this.unicodeTrigger,
    this.alreadySentAt,
  });

  /// `due_reminder` · `sale_due` · `sale_paid` · `payment_received`.
  final String kind;
  final String partyId;
  final String partyName;

  /// What `{due}` meant for this message, BDT major units.
  final Money due;
  final String language;
  final String body;

  /// Normalised recipient; null when the saved number is unusable.
  final String? to;
  final String? toDisplay;
  final String encoding;
  final int segments;
  final bool canSend;

  /// `disabled` · `event_off` · `not_configured` · `not_customer` ·
  /// `no_due` · `phone_missing` · `phone_invalid`.
  final String? reason;

  /// The character that forced unicode, when one did.
  final String? unicodeTrigger;

  /// When this sale or payment was already texted about, if it was.
  final DateTime? alreadySentAt;

  factory SmsPreview.fromJson(Json json) {
    final party = json.obj('party');
    return SmsPreview(
      kind: json.str('kind', 'due_reminder'),
      partyId: party.str('id'),
      partyName: party.str('name'),
      due: party.money('due'),
      language: json.str('language', 'bn'),
      body: json.str('body'),
      to: json.strOrNull('to'),
      toDisplay: json.strOrNull('toDisplay'),
      encoding: json.str('encoding', 'gsm7'),
      segments: json.integer('segments', 1),
      canSend: json.boolean('canSend'),
      reason: json.strOrNull('reason'),
      unicodeTrigger: json.strOrNull('unicodeTrigger'),
      alreadySentAt: json.date('alreadySentAt'),
    );
  }
}


/// One SMS this store sent, as the server recorded it
/// (`GET /sms/parties/:id/messages`). The audit trail behind the "last sent"
/// line on a party.
class SmsMessageLog {
  const SmsMessageLog({
    required this.id,
    required this.kind,
    required this.language,
    required this.toDisplay,
    required this.body,
    required this.segments,
    required this.status,
    this.dueAmount = 0,
    this.encoding = 'gsm7',
    this.errorMessage,
    this.sentByName,
    this.createdAt,
  });

  final String id;

  /// Which message this was: `due_reminder` · `sale_due` · `sale_paid` ·
  /// `payment_received`.
  final String kind;
  final String language;
  final String toDisplay;
  final String body;
  final int segments;

  /// `sent` · `simulated` (the server's dry-run mode) · `failed`.
  final String status;
  final Money dueAmount;
  final String encoding;
  final String? errorMessage;
  final String? sentByName;
  final DateTime? createdAt;

  bool get delivered => status == 'sent' || status == 'simulated';

  factory SmsMessageLog.fromJson(Json json) => SmsMessageLog(
        id: json.str('id'),
        kind: json.str('kind', 'due_reminder'),
        language: json.str('language', 'bn'),
        toDisplay: json.str('toDisplay', json.str('to')),
        body: json.str('body'),
        segments: json.integer('segments', 1),
        status: json.str('status', 'sent'),
        dueAmount: json.money('dueAmount'),
        encoding: json.str('encoding', 'gsm7'),
        errorMessage: json.strOrNull('errorMessage'),
        sentByName: json.objOrNull('sentBy')?.strOrNull('name'),
        createdAt: json.date('createdAt'),
      );
}

/// What this member wants to be told about in this store, and when
/// (docs/NOTIFICATIONS.md). Mirrors the server's
/// `lib/notifications/preferences.ts`; keep the two in step.
class NotificationPrefs {
  const NotificationPrefs({
    this.push = true,
    this.inApp = true,
    this.kinds = const {},
    this.quietHoursEnabled = false,
    this.quietStart = '22:00',
    this.quietEnd = '07:00',
    this.timezone = 'Asia/Dhaka',
    this.language = 'bn',
  });

  /// The transport master. Off: nothing is pushed, and everything still
  /// reaches the bell — that is the shop's record of what it was told.
  final bool push;
  final bool inApp;

  /// Notification kind (`payment_reminder`, `low_stock`, …) → on.
  final Map<String, bool> kinds;

  /// Hours in which push waits instead of buzzing. Money arriving and a
  /// failing job come through anyway (the server decides, per kind).
  final bool quietHoursEnabled;
  final String quietStart;
  final String quietEnd;

  /// The zone quiet hours are read in.
  final String timezone;

  /// `en` or `bn`: which language the server writes these in.
  final String language;

  bool wants(String kind) => kinds[kind] ?? true;

  factory NotificationPrefs.fromJson(Json json) {
    final quiet = json.obj('quietHours');
    return NotificationPrefs(
      push: json.boolean('push', true),
      inApp: json.boolean('inapp', true),
      kinds: {
        for (final entry in json.obj('kinds').entries)
          if (entry.value is bool) entry.key: entry.value as bool,
      },
      quietHoursEnabled: quiet.boolean('enabled'),
      quietStart: quiet.str('start', '22:00'),
      quietEnd: quiet.str('end', '07:00'),
      timezone: json.str('timezone', 'Asia/Dhaka'),
      language: json.str('language', 'bn'),
    );
  }

  Json toJson() => {
        'push': push,
        'inapp': inApp,
        'kinds': kinds,
        'quietHours': {'enabled': quietHoursEnabled, 'start': quietStart, 'end': quietEnd},
        'timezone': timezone,
        'language': language,
      };

  NotificationPrefs copyWith({
    bool? push,
    bool? inApp,
    Map<String, bool>? kinds,
    bool? quietHoursEnabled,
    String? quietStart,
    String? quietEnd,
    String? timezone,
    String? language,
  }) =>
      NotificationPrefs(
        push: push ?? this.push,
        inApp: inApp ?? this.inApp,
        kinds: kinds ?? this.kinds,
        quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
        quietStart: quietStart ?? this.quietStart,
        quietEnd: quietEnd ?? this.quietEnd,
        timezone: timezone ?? this.timezone,
        language: language ?? this.language,
      );
}

/// `GET /notifications/preferences`: the member's own switches, the store's
/// switches above them, and what this server can actually do.
class NotificationPrefsView {
  const NotificationPrefsView({
    required this.preferences,
    this.storeEnabled = true,
    this.storeKinds = const {},
    this.customerSms = false,
    this.lowStockDelayMinutes = 15,
    this.kinds = defaultKinds,
    this.pushAvailable = false,
    this.schedulesAvailable = false,
  });

  final NotificationPrefs preferences;

  /// The owner's master switch. Off: nothing leaves this store at all.
  final bool storeEnabled;

  /// Kind → whether the store allows it. A kind the owner turned off is shown
  /// as unavailable rather than as the member's own choice.
  final Map<String, bool> storeKinds;
  final bool customerSms;

  /// The owner's wait before a low-stock alert: 15, 20 or 30 minutes (NEXT_TASKS ৯).
  final int lowStockDelayMinutes;

  /// The kinds the server knows, in the order to show them.
  final List<String> kinds;

  /// Whether the server has Firebase credentials at all.
  final bool pushAvailable;

  /// Whether the server has a scheduler (Inngest) for reminders and reports.
  final bool schedulesAvailable;

  static const defaultKinds = [
    'payment_reminder',
    'payment_received',
    'order_status',
    'low_stock',
    'subscription_expiry',
    'daily_report',
    'weekly_report',
    'monthly_report',
    'warranty',
    'broadcast',
    'custom',
    'system',
  ];

  bool storeAllows(String kind) => storeEnabled && (storeKinds[kind] ?? true);

  factory NotificationPrefsView.fromJson(Json json) {
    final store = json.obj('store');
    final capabilities = json.obj('capabilities');
    final kinds = json.strList('kinds');
    return NotificationPrefsView(
      preferences: NotificationPrefs.fromJson(json.obj('preferences')),
      storeEnabled: store.boolean('enabled', true),
      storeKinds: {
        for (final entry in store.obj('kinds').entries)
          if (entry.value is bool) entry.key: entry.value as bool,
      },
      customerSms: store.boolean('customerSms'),
      lowStockDelayMinutes: store.integer('lowStockDelayMinutes', 15),
      kinds: kinds.isEmpty ? defaultKinds : kinds,
      pushAvailable: capabilities.boolean('push'),
      schedulesAvailable: capabilities.boolean('schedules'),
    );
  }
}

// -- Platform administration (API_CONTRACT 16) -------------------------------

/// `GET /admin/overview`: how much of the service is in use.
class AdminOverview {
  const AdminOverview({
    required this.stores,
    required this.newStores,
    required this.users,
    required this.newUsers,
    required this.bannedUsers,
    required this.devices,
    required this.activeDevices,
    required this.items,
    required this.pendingInvitations,
    required this.salesTodayCount,
    required this.salesTodayTotal,
    required this.salesMonthCount,
    required this.salesMonthTotal,
  });

  final int stores;
  final int newStores;
  final int users;
  final int newUsers;
  final int bannedUsers;
  final int devices;
  final int activeDevices;
  final int items;
  final int pendingInvitations;
  final int salesTodayCount;

  /// BDT, whole taka, like every other money value in the app.
  final Money salesTodayTotal;
  final int salesMonthCount;
  final Money salesMonthTotal;

  factory AdminOverview.fromJson(Json json) {
    final stores = json.obj('stores');
    final users = json.obj('users');
    final devices = json.obj('devices');
    final sales = json.obj('sales');
    final today = sales.obj('today');
    final month = sales.obj('last30Days');
    return AdminOverview(
      stores: stores.integer('total'),
      newStores: stores.integer('newThisWeek'),
      users: users.integer('total'),
      newUsers: users.integer('newThisWeek'),
      bannedUsers: users.integer('banned'),
      devices: devices.integer('total'),
      activeDevices: devices.integer('activeToday'),
      items: json.integer('items'),
      pendingInvitations: json.integer('pendingInvitations'),
      salesTodayCount: today.integer('count'),
      salesTodayTotal: today.money('total'),
      salesMonthCount: month.integer('count'),
      salesMonthTotal: month.money('total'),
    );
  }
}

/// One store as the console lists it, owner included.
class AdminStore {
  const AdminStore({
    required this.id,
    required this.name,
    this.slug,
    this.logo,
    this.createdAt,
    this.memberCount = 0,
    this.itemCount = 0,
    this.salesCount = 0,
    this.owner,
    this.billing,
  });

  final String id;
  final String name;
  final String? slug;
  final String? logo;
  final DateTime? createdAt;
  final int memberCount;
  final int itemCount;
  final int salesCount;

  /// The first owner on the member list; null for a store that has none.
  final AppUser? owner;

  /// Its plan badge; null for a store not opened since billing started.
  final BillingBadge? billing;

  factory AdminStore.fromJson(Json json) => AdminStore(
        id: json.str('id'),
        name: json.str('name'),
        slug: json.strOrNull('slug'),
        logo: json.strOrNull('logo'),
        createdAt: json.date('createdAt'),
        memberCount: json.integer('memberCount'),
        itemCount: json.integer('itemCount'),
        salesCount: json.integer('salesCount'),
        owner: json.objOrNull('owner') == null ? null : AppUser.fromJson(json.obj('owner')),
        billing: BillingBadge.fromJson(json.objOrNull('billing')),
      );
}

class AdminStoreStats {
  const AdminStoreStats({
    this.memberCount = 0,
    this.itemCount = 0,
    this.partyCount = 0,
    this.salesCount = 0,
    this.salesTotal = 0,
    this.pendingInvitations = 0,
    this.apiKeyCount = 0,
    this.lastSaleAt,
  });

  final int memberCount;
  final int itemCount;
  final int partyCount;
  final int salesCount;
  final Money salesTotal;
  final int pendingInvitations;
  final int apiKeyCount;
  final DateTime? lastSaleAt;

  factory AdminStoreStats.fromJson(Json json) => AdminStoreStats(
        memberCount: json.integer('memberCount'),
        itemCount: json.integer('itemCount'),
        partyCount: json.integer('partyCount'),
        salesCount: json.integer('salesCount'),
        salesTotal: json.money('salesTotal'),
        pendingInvitations: json.integer('pendingInvitations'),
        apiKeyCount: json.integer('apiKeyCount'),
        lastSaleAt: json.date('lastSaleAt'),
      );
}

/// A member of a store, as the console shows them: store role plus whatever
/// the account itself is (platform admin, banned).
class AdminMember {
  const AdminMember({
    required this.id,
    required this.role,
    required this.user,
    this.joinedAt,
    this.platformAdmin = false,
    this.banned = false,
  });

  final String id;
  final String role;
  final AppUser user;
  final DateTime? joinedAt;
  final bool platformAdmin;
  final bool banned;

  factory AdminMember.fromJson(Json json) => AdminMember(
        id: json.str('id'),
        role: json.str('role', 'viewer'),
        user: AppUser.fromJson(json.obj('user')),
        joinedAt: json.date('createdAt'),
        platformAdmin: json.boolean('platformAdmin'),
        banned: json.boolean('banned'),
      );
}

class AdminStoreDetail {
  const AdminStoreDetail({required this.store, required this.stats, required this.members});

  final AdminStore store;
  final AdminStoreStats stats;
  final List<AdminMember> members;

  factory AdminStoreDetail.fromJson(Json json) => AdminStoreDetail(
        store: AdminStore.fromJson(json.obj('store')),
        stats: AdminStoreStats.fromJson(json.obj('stats')),
        members: json.objList('members').map(AdminMember.fromJson).toList(),
      );

  /// The store to switch into, for "Open this store"
  /// (`POST /admin/stores/:id/access`).
  StoreSummary asAdminStore() => StoreSummary(
        id: store.id,
        name: store.name,
        slug: store.slug,
        logo: store.logo,
        role: 'owner',
        viaAdmin: true,
      );
}

/// An account on the platform. [role] is the better-auth platform role
/// (`admin` or `CLIENT`), never a store role.
class AdminUser {
  const AdminUser({
    required this.id,
    required this.name,
    required this.email,
    this.image,
    this.role,
    this.platformAdmin = false,
    this.banned = false,
    this.banReason,
    this.banExpires,
    this.emailVerified = false,
    this.createdAt,
    this.storeCount = 0,
    this.phoneNumber,
  });

  final String id;
  final String name;

  /// Empty for an account made from a mobile number; [phoneNumber] is set.
  final String email;

  /// `8801XXXXXXXXX`, sent for an account made from a mobile number.
  final String? phoneNumber;

  /// Email, else the number as a shopkeeper writes it.
  String get contact {
    if (email.isNotEmpty) return email;
    final number = phoneNumber;
    if (number == null) return '';
    return number.startsWith('88') ? number.substring(2) : number;
  }

  final String? image;
  final String? role;
  final bool platformAdmin;
  final bool banned;
  final String? banReason;

  /// When a temporary ban lifts; null on a ban that never expires.
  final DateTime? banExpires;
  final bool emailVerified;
  final DateTime? createdAt;
  final int storeCount;

  factory AdminUser.fromJson(Json json) => AdminUser(
        id: json.str('id'),
        name: json.str('name'),
        email: json.str('email'),
        image: json.strOrNull('image'),
        role: json.strOrNull('role'),
        platformAdmin: json.boolean('platformAdmin'),
        banned: json.boolean('banned'),
        banReason: json.strOrNull('banReason'),
        banExpires: json.date('banExpires'),
        emailVerified: json.boolean('emailVerified'),
        createdAt: json.date('createdAt'),
        storeCount: json.integer('storeCount'),
        phoneNumber: json.strOrNull('phoneNumber'),
      );
}

/// One of a user's memberships, as `GET /admin/users/:id` returns it.
class AdminUserStore {
  const AdminUserStore({
    required this.id,
    required this.name,
    required this.role,
    required this.memberId,
    this.slug,
    this.logo,
    this.joinedAt,
  });

  final String id;
  final String name;
  final String role;
  final String memberId;
  final String? slug;
  final String? logo;
  final DateTime? joinedAt;

  factory AdminUserStore.fromJson(Json json) => AdminUserStore(
        id: json.str('id'),
        name: json.str('name'),
        role: json.str('role', 'viewer'),
        memberId: json.str('memberId'),
        slug: json.strOrNull('slug'),
        logo: json.strOrNull('logo'),
        joinedAt: json.date('joinedAt'),
      );
}

class AdminUserDetail {
  const AdminUserDetail({required this.user, required this.stores, required this.devices, this.sessionCount = 0});

  final AdminUser user;
  final List<AdminUserStore> stores;
  final List<AppDevice> devices;
  final int sessionCount;

  factory AdminUserDetail.fromJson(Json json) => AdminUserDetail(
        user: AdminUser.fromJson(json.obj('user')),
        stores: json.objList('stores').map(AdminUserStore.fromJson).toList(),
        devices: json.objList('devices').map(AppDevice.fromJson).toList(),
        sessionCount: json.integer('sessionCount'),
      );
}

/// A row of `GET /admin/audit`: a server-side `SecurityEvent`, with whoever
/// caused it.
class AdminAuditEvent {
  const AdminAuditEvent({
    required this.id,
    required this.type,
    this.createdAt,
    this.ip,
    this.metadata = const {},
    this.actor,
  });

  final String id;
  final String type;
  final DateTime? createdAt;
  final String? ip;

  /// Written by the server (action, storeId, targetUserId, via and so on) and
  /// shown as a plain list of values.
  final Json metadata;
  final AppUser? actor;

  factory AdminAuditEvent.fromJson(Json json) => AdminAuditEvent(
        id: json.str('id'),
        type: json.str('type'),
        createdAt: json.date('createdAt'),
        ip: json.strOrNull('ip'),
        metadata: json.obj('metadata'),
        actor: json.objOrNull('actor') == null ? null : AppUser.fromJson(json.obj('actor')),
      );

  /// What the row is about: the action for an admin event, else the raw type.
  String get action => metadata.strOrNull('action') ?? type;
}
