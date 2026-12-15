import 'package:flutter/widgets.dart';

import '../app/icons.dart';
import '../l10n/app_localizations.dart';
import 'models/billing.dart';

// Shop types and modules (../store-management/docs/mobile-api/API_CONTRACT.md
// §3.3, docs/SHOP_TYPES.md).
//
// The server decides what is on: `GET /stores/current` sends `modules`, the
// type's preset plus what the owner switched on, minus what they switched
// off. This file only says how each type and module looks, and which modules
// the app has pages for yet. Everything here was approved by the product
// owner; do not add a type, module or home tile without their yes.

/// The seven kinds of shop. The enum name is the server's id.
enum ShopTypeId { electronics, grocery, pharmacy, construction, clothing, paddy, other }

/// One kind of shop, as the setup cards and More features show it.
@immutable
class ShopTypeDef {
  const ShopTypeDef(this.id, this.icon, this.tint, {required this.homeTiles});

  final ShopTypeId id;
  final IconData icon;
  final Color tint;

  /// The type's own two home tiles, after the three every shop has. A tile
  /// whose page isn't built yet is skipped ([HomeTile.forStore]).
  final List<String> homeTiles;

  String name(AppLocalizations l10n) => switch (id) {
        ShopTypeId.electronics => l10n.shopTypeElectronics,
        ShopTypeId.grocery => l10n.shopTypeGrocery,
        ShopTypeId.pharmacy => l10n.shopTypePharmacy,
        ShopTypeId.construction => l10n.shopTypeConstruction,
        ShopTypeId.clothing => l10n.shopTypeClothing,
        ShopTypeId.paddy => l10n.shopTypePaddy,
        ShopTypeId.other => l10n.shopTypeOther,
      };

  /// What such a shop sells, under the name.
  String examples(AppLocalizations l10n) => switch (id) {
        ShopTypeId.electronics => l10n.shopTypeElectronicsExamples,
        ShopTypeId.grocery => l10n.shopTypeGroceryExamples,
        ShopTypeId.pharmacy => l10n.shopTypePharmacyExamples,
        ShopTypeId.construction => l10n.shopTypeConstructionExamples,
        ShopTypeId.clothing => l10n.shopTypeClothingExamples,
        ShopTypeId.paddy => l10n.shopTypePaddyExamples,
        ShopTypeId.other => l10n.shopTypeOtherExamples,
      };
}

/// A switchable feature block the app has pages for. The server knows more
/// (the ones approved for later steps); the app lists only these.
@immutable
class ModuleDef {
  const ModuleDef(this.id, this.icon, this.group, {this.planFeature, this.onlyFor});

  final String id;
  final IconData icon;

  /// The one kind of shop this module is for: no other shop is offered it.
  /// Null for a module any shop may switch on.
  final ShopTypeId? onlyFor;

  /// The plan feature it needs, when the plan decides it (API_CONTRACT §17).
  final String? planFeature;
  final ModuleGroup group;

  String name(AppLocalizations l10n) => switch (id) {
        'serial' => l10n.moduleSerial,
        'warranty' => l10n.moduleWarranty,
        'mrp' => l10n.moduleMrp,
        'wholesale' => l10n.moduleWholesale,
        'variants' => l10n.moduleVariants,
        'photoSearch' => l10n.modulePhotoSearch,
        'dualUnit' => l10n.moduleDualUnit,
        'shopLoan' => l10n.moduleShopLoan,
        'salary' => l10n.moduleSalary,
        'onlineStore' => l10n.moduleOnlineStore,
        'apiKeys' => l10n.moduleApiKeys,
        'customRoles' => l10n.moduleCustomRoles,
        'batch' => l10n.moduleBatch,
        'expiry' => l10n.moduleExpiry,
        'generic' => l10n.moduleGeneric,
        'shelf' => l10n.moduleShelf,
        'loose' => l10n.moduleLoose,
        'quickSale' => l10n.moduleQuickSale,
        'dailyPrice' => l10n.moduleDailyPrice,
        'challan' => l10n.moduleChallan,
        'siteDue' => l10n.moduleSiteDue,
        'emi' => l10n.moduleEmi,
        'barcodeLabel' => l10n.moduleBarcodeLabel,
        'paddyRice' => l10n.modulePaddyRice,
        'paddyCommission' => l10n.modulePaddyCommission,
        'paddyPercent' => l10n.modulePaddyPercent,
        _ => id,
      };

  String description(AppLocalizations l10n) => switch (id) {
        'serial' => l10n.moduleSerialDesc,
        'warranty' => l10n.moduleWarrantyDesc,
        'mrp' => l10n.moduleMrpDesc,
        'wholesale' => l10n.moduleWholesaleDesc,
        'variants' => l10n.moduleVariantsDesc,
        'photoSearch' => l10n.modulePhotoSearchDesc,
        'dualUnit' => l10n.moduleDualUnitDesc,
        'shopLoan' => l10n.moduleShopLoanDesc,
        'salary' => l10n.moduleSalaryDesc,
        'onlineStore' => l10n.moduleOnlineStoreDesc,
        'apiKeys' => l10n.moduleApiKeysDesc,
        'customRoles' => l10n.moduleCustomRolesDesc,
        'batch' => l10n.moduleBatchDesc,
        'expiry' => l10n.moduleExpiryDesc,
        'generic' => l10n.moduleGenericDesc,
        'shelf' => l10n.moduleShelfDesc,
        'loose' => l10n.moduleLooseDesc,
        'quickSale' => l10n.moduleQuickSaleDesc,
        'dailyPrice' => l10n.moduleDailyPriceDesc,
        'challan' => l10n.moduleChallanDesc,
        'siteDue' => l10n.moduleSiteDueDesc,
        'emi' => l10n.moduleEmiDesc,
        'barcodeLabel' => l10n.moduleBarcodeLabelDesc,
        'paddyRice' => l10n.modulePaddyRiceDesc,
        'paddyCommission' => l10n.modulePaddyCommissionDesc,
        'paddyPercent' => l10n.modulePaddyPercentDesc,
        _ => '',
      };
}

/// Where More features lists a module: by the work it is for (NEXT_TASKS ২১).
enum ModuleGroup {
  sales,
  items,
  money,
  team;

  String label(AppLocalizations l10n) => switch (this) {
        sales => l10n.sales,
        items => l10n.moduleGroupItems,
        money => l10n.moduleGroupMoney,
        team => l10n.moduleGroupTeam,
      };
}

abstract final class ShopCatalog {
  static const types = <ShopTypeDef>[
    ShopTypeDef(ShopTypeId.electronics, AppIcons.phoneAndroid, Color(0xFF2F5BD3), homeTiles: ['serial', 'warranty']),
    ShopTypeDef(ShopTypeId.grocery, AppIcons.basket, Color(0xFF2E7D4F), homeTiles: ['quickSale', 'loose']),
    ShopTypeDef(ShopTypeId.pharmacy, AppIcons.pill, Color(0xFF0F7C82), homeTiles: ['expiry', 'generic']),
    ShopTypeDef(ShopTypeId.construction, AppIcons.bricks, Color(0xFF7A5A3A), homeTiles: ['dailyPrice', 'challan']),
    ShopTypeDef(ShopTypeId.clothing, AppIcons.shirt, Color(0xFF8E3B78), homeTiles: ['variants', 'returns']),
    // Paddy and rice trading (NEXT_TASKS ১৭): sells by the truck, at the day's rate.
    ShopTypeDef(ShopTypeId.paddy, AppIcons.grains, Color(0xFF8A6D1B), homeTiles: ['paddyTruck', 'dailyPrice']),
    ShopTypeDef(ShopTypeId.other, AppIcons.store, Color(0xFFB07A00), homeTiles: ['expense', 'report']),
  ];

  /// Modules with pages in the app, in the order More features lists them:
  /// group by group, what most shops use first.
  static const modules = <ModuleDef>[
    ModuleDef('quickSale', AppIcons.bolt, ModuleGroup.sales),
    ModuleDef('emi', AppIcons.calendar, ModuleGroup.sales),
    ModuleDef('loose', AppIcons.scales, ModuleGroup.sales),
    ModuleDef('warranty', AppIcons.warranty, ModuleGroup.sales, planFeature: PlanFeature.warranty),
    ModuleDef('challan', AppIcons.transport, ModuleGroup.sales),
    ModuleDef('siteDue', AppIcons.place, ModuleGroup.sales),
    ModuleDef('onlineStore', AppIcons.orders, ModuleGroup.sales, planFeature: PlanFeature.onlineStore),
    ModuleDef('dualUnit', AppIcons.units, ModuleGroup.items),
    ModuleDef('expiry', AppIcons.timer, ModuleGroup.items),
    ModuleDef('batch', AppIcons.layers, ModuleGroup.items),
    ModuleDef('generic', AppIcons.pill, ModuleGroup.items),
    ModuleDef('shelf', AppIcons.place, ModuleGroup.items),
    ModuleDef('mrp', AppIcons.priceTag, ModuleGroup.items, planFeature: PlanFeature.advancedPricing),
    ModuleDef('wholesale', AppIcons.storefrontDuo, ModuleGroup.items, planFeature: PlanFeature.advancedPricing),
    ModuleDef('dailyPrice', AppIcons.priceTag, ModuleGroup.items),
    ModuleDef('variants', AppIcons.layers, ModuleGroup.items, planFeature: PlanFeature.variants),
    ModuleDef('serial', AppIcons.barcode, ModuleGroup.items, planFeature: PlanFeature.serials),
    ModuleDef('barcodeLabel', AppIcons.barcode, ModuleGroup.items),
    ModuleDef('photoSearch', AppIcons.photoSearch, ModuleGroup.items, planFeature: PlanFeature.visualSearch),
    // The paddy shop's extras (NEXT_TASKS ১৭): off until its owner switches one on.
    ModuleDef('paddyRice', AppIcons.grains, ModuleGroup.items, onlyFor: ShopTypeId.paddy),
    ModuleDef('paddyPercent', AppIcons.scales, ModuleGroup.items, onlyFor: ShopTypeId.paddy),
    ModuleDef('paddyCommission', AppIcons.cash, ModuleGroup.money, onlyFor: ShopTypeId.paddy),
    ModuleDef('shopLoan', AppIcons.bank, ModuleGroup.money, planFeature: PlanFeature.loans),
    ModuleDef('salary', AppIcons.badge, ModuleGroup.team, planFeature: PlanFeature.staff),
    ModuleDef('customRoles', AppIcons.shield, ModuleGroup.team, planFeature: PlanFeature.customRoles),
    ModuleDef('apiKeys', AppIcons.key, ModuleGroup.team, planFeature: PlanFeature.apiKeys),
  ];

  /// The modules a shop of [type] is offered, in More features' order.
  static List<ModuleDef> modulesFor(ShopTypeId? type) => [for (final m in modules) if (m.onlyFor == null || m.onlyFor == type) m];

  static ShopTypeDef type(ShopTypeId id) => types.firstWhere((t) => t.id == id);

  static ModuleDef? module(String id) {
    for (final m in modules) {
      if (m.id == id) return m;
    }
    return null;
  }
}

/// What the store is and has on, from `GET /stores/current`.
@immutable
class ShopProfile {
  const ShopProfile({required this.type, this.extraOn = const {}, this.presetOff = const {}});

  final ShopTypeId type;
  final Set<String> extraOn;
  final Set<String> presetOff;

  ShopTypeDef get def => ShopCatalog.type(type);

  /// Null for anything that isn't a profile this app knows.
  static ShopProfile? fromJson(Object? json) {
    if (json is! Map) return null;
    final type = ShopTypeId.values.asNameMap()[json['type']];
    if (type == null) return null;
    Set<String> ids(Object? v) => v is List ? {for (final e in v) e.toString()} : const <String>{};
    return ShopProfile(type: type, extraOn: ids(json['extraOn']), presetOff: ids(json['presetOff']));
  }
}

/// The two numbers a BD mobile can be typed as, cleaned to 01XXXXXXXXX;
/// null when it isn't one.
String? normalizeBdMobile(String input) {
  // A Bangla keyboard types ০১৭…; the server wants 017….
  const bangla = '০১২৩৪৫৬৭৮৯';
  final ascii = input.split('').map((c) {
    final i = bangla.indexOf(c);
    return i < 0 ? c : '$i';
  }).join();
  var digits = ascii.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('8801')) digits = digits.substring(2);
  return RegExp(r'^01[3-9][0-9]{8}$').hasMatch(digits) ? digits : null;
}
