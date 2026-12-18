import 'package:flutter/widgets.dart';

import '../core/models/models.dart';
import '../core/party_labels.dart';
import '../core/setting_help.dart';
import '../core/shop_types.dart';
import '../core/utils/search_text.dart';
import '../features/notifications/notification_settings_screen.dart' show notificationKindLabel;
import '../features/sales/installment_settings_screen.dart';
import '../l10n/l10n.dart';
import 'features.dart';
import 'theme.dart';

/// Every single setting, down to one switch, with the page it is on
/// (NEXT_TASKS ২৮): what the search in More finds beside the features.
///
/// Each is named exactly as its page names it: opening one goes to that name
/// on the page (`SettingFinder`). One this member cannot change is left out.
/// [bluetooth]: this phone can print to a Bluetooth printer.
List<AppFeature> appSettings(AppLocalizations l10n, StoreContext store, {bool bluetooth = true}) {
  final owner = store.can('organization', 'update');
  final emi = store.isOn('emi');

  List<AppFeature> on(String page, String route, IconData icon, List<(String, String)> settings) => [
        for (final (title, words) in settings)
          AppFeature(title, settingHelp(l10n, title) ?? '', icon, FeatureGroup.shop, Uri(path: route, queryParameters: {'at': title}).toString(), words: words, page: page),
      ];

  return [
    ...on(l10n.appSettings, '/settings', AppIcons.settings, [
      (l10n.appLock, 'lock pin fingerprint password লক পিন আঙুলের ছাপ'),
      if (store.viewPurchasePrice) (l10n.hideCost, 'cost price hide purchase দাম গোপন'),
      (l10n.appearance, 'theme dark light mode থিম ডার্ক লাইট কালো সাদা রং'),
      (l10n.language, 'bangla english ভাষা বাংলা ইংরেজি'),
      (l10n.invoiceFormat, 'a4 a5 receipt paper size কাগজ সাইজ'),
      (l10n.beepOnScan, 'sound beep barcode শব্দ স্ক্যান'),
      (l10n.vibrateOnScan, 'vibrate barcode কাঁপুনি স্ক্যান'),
      (l10n.autoZoomOnScan, 'zoom camera barcode জুম স্ক্যান'),
      (l10n.voiceInputSetting, 'voice mic speak ভয়েস মাইক কথা'),
      (l10n.syncCatalogNow, 'sync refresh reload সিঙ্ক'),
      (l10n.updateCheck, 'update version আপডেট ভার্সন নতুন'),
    ]),
    AppFeature(l10n.homeTilesTitle, '', AppIcons.homeTab, FeatureGroup.shop, '/home-tiles', words: 'home button shortcut order arrange হোম শর্টকাট বোতাম', page: l10n.appSettings),
    if (bluetooth) ...on(l10n.printer, '/settings/printer', AppIcons.print, [
      (l10n.printerAutoPrint, 'auto print memo ছাপা প্রিন্ট'),
      (l10n.printerPaper, 'paper roll 58 80 mm কাগজ রোল'),
    ]),
    ...on(l10n.account, '/account', AppIcons.person, [
      (l10n.name, 'my name নাম'),
      (l10n.mobileNumber, 'phone number ফোন নম্বর'),
      (l10n.passwordLabel, 'password পাসওয়ার্ড'),
      (l10n.signedInDevices, 'device phone logout ডিভাইস ফোন'),
    ]),
    if (owner) ...[
      if (store.billParties != null && !store.isGodown)
        ...on(l10n.storeSettings, '/store-settings', AppIcons.store, [
          (l10n.billPartiesTitle, 'customer supplier switch party sale purchase কাস্টমার মহাজন সুইচ বিক্রি কেনা'),
        ]),
      if (store.partySettings != null)
        ...on(l10n.partySettingsTitle, '/party-settings', AppIcons.badge, [
          for (final key in PartyField.builtIn) (partyFieldLabel(l10n, PartyFieldSetting(key: key)), 'customer form field কাস্টমার ফর্ম'),
          if (store.partySettings!.emailOf != null) (l10n.email, 'customer form field কাস্টমার ফর্ম'),
        ]),
      if (InstallmentSettingsScreen.availableIn(store))
        ...on(l10n.installmentSettingsTitle, '/installment-settings', AppIcons.calendar, [
          (l10n.installmentHowOften, 'installment emi daily weekly monthly দৈনিক সাপ্তাহিক মাসিক'),
          (l10n.installmentOver, 'installment emi months year মাস বছর মেয়াদ'),
        ]),
    ],
    if (store.can('items', 'update'))
      ...on(l10n.itemSettings, '/item-settings', AppIcons.filter, [
        (l10n.serialNumberTracking, 'serial imei সিরিয়াল'),
        (l10n.mrp, 'mrp price গায়ের দাম'),
        (l10n.wholesalePrice, 'wholesale পাইকারি'),
        (l10n.taxRate, 'tax vat ভ্যাট ট্যাক্স'),
        (l10n.description, 'item details বিবরণ'),
        (l10n.category, 'category group ক্যাটাগরি'),
        (l10n.enableWarranty, 'warranty guarantee ওয়ারেন্টি গ্যারান্টি'),
        if (store.itemSettings.warrantyEnabled) (l10n.printWarrantyOnInvoice, 'warranty memo print ওয়ারেন্টি মেমো'),
      ]),
    if (owner)
      ...on(l10n.invoiceSettingsTitle, '/invoice-settings', AppIcons.receipt, [
        (l10n.memoDesign, 'memo template design মেমো ডিজাইন'),
        (l10n.memoInk, 'memo color colour রং কালি'),
        (l10n.memoLanguage, 'memo language bangla english ভাষা'),
        (l10n.invoicePaper, 'paper size a4 a5 কাগজ'),
        (l10n.invoiceDocumentName, 'title heading শিরোনাম'),
        (l10n.memoShowLogo, 'logo লোগো'),
        (l10n.memoHeadFirst, 'memo heading address line order মেমো ঠিকানা লাইন উপরে'),
        (l10n.memoGoods, 'memo heading product picture icon photo মেমো ছবি আইকন পণ্য'),
        (l10n.showContactIconsLabel, 'memo phone icon মেমো'),
        (l10n.showCustomerPhoneLabel, 'memo phone মেমো ফোন'),
        (l10n.showCustomerAddressLabel, 'memo address মেমো ঠিকানা'),
        (l10n.showInvoiceBarcode, 'memo barcode মেমো বারকোড'),
        (l10n.showVerifyQrLabel, 'memo qr code মেমো কিউআর'),
        (l10n.showAmountInWordsLabel, 'memo total words মেমো কথায়'),
        (l10n.showPaidStamp, 'memo paid due stamp seal মেমো সিল'),
        (l10n.showSignatureLines, 'memo signature মেমো সই স্বাক্ষর'),
        (l10n.showTotalQuantityLabel, 'memo quantity মেমো পরিমাণ'),
        (l10n.invoiceTermsLabel, 'memo terms conditions মেমো শর্ত'),
        (l10n.invoiceFooterLabel, 'memo footer thanks মেমো ধন্যবাদ'),
      ]),
    if (owner && store.can('parties', 'update'))
      ...on(l10n.smsSettingsTitle, '/sms-settings', AppIcons.sms, [
        (l10n.smsEnabledLabel, 'sms message send এসএমএস মেসেজ'),
        (l10n.smsDefaultLanguage, 'sms language bangla english এসএমএস ভাষা'),
        (l10n.smsEventDueReminder, 'sms due reminder baki এসএমএস বাকি তাগাদা'),
        (l10n.smsEventSaleDue, 'sms sale due baki এসএমএস বাকি বিক্রি'),
        (l10n.smsEventSalePaid, 'sms sale paid এসএমএস নগদ'),
        (l10n.smsEventDueToday, 'sms promised date এসএমএস তারিখ'),
        (l10n.smsEventPayment, 'sms payment received এসএমএস জমা'),
        if (emi) (l10n.smsEventInstallment, 'sms installment emi এসএমএস কিস্তি'),
        if (store.itemSettings.warrantyEnabled) (l10n.smsEventWarrantyReady, 'sms warranty ready এসএমএস ওয়ারেন্টি'),
      ]),
    ...on(l10n.notificationSettingsTitle, '/notification-settings', AppIcons.bell, [
      (l10n.notificationsPushToggle, 'notification push alert নোটিফিকেশন'),
      for (final kind in const ['payment_reminder', 'payment_received', 'low_stock', 'daily_report', 'weekly_report', 'monthly_report'])
        (notificationKindLabel(l10n, kind), 'notification alert নোটিফিকেশন'),
      if (store.itemSettings.warrantyEnabled) (notificationKindLabel(l10n, 'warranty'), 'notification alert নোটিফিকেশন'),
      if (owner) (l10n.lowStockDelayTitle, 'low stock wait minutes notification স্টক নোটিফিকেশন'),
      (l10n.notificationsQuietToggle, 'quiet night silent mute রাত চুপ নীরব'),
    ]),
    // A module's switch; only the owner's to turn.
    if (owner && store.shopProfile != null)
      for (final module in ShopCatalog.modules)
        AppFeature(
          module.name(l10n),
          module.description(l10n),
          module.icon,
          FeatureGroup.shop,
          Uri(path: '/more-features', queryParameters: {'find': module.name(l10n)}).toString(),
          words: 'feature switch on off চালু বন্ধ',
          page: l10n.moreFeatures,
        ),
  ];
}

/// What More's search shows for [query]: features and single settings. First
/// what is called that, letter for letter, by name or by another name people
/// use; then what only sounds like it ("sms" and "সমস্যা") or mentions it. A
/// feature that is off is there as its switch.
List<AppFeature> searchApp(AppLocalizations l10n, StoreContext store, String query, {bool bluetooth = true}) {
  final found = [
    for (final entry in [...appFeatures(l10n, store).where((f) => !f.off), ...appSettings(l10n, store, bluetooth: bluetooth)])
      if (entry.matches(query)) entry,
  ];
  final typed = searchWords(normalizeSearch(query));
  bool named(AppFeature entry) {
    final names = normalizeSearch('${entry.title} ${entry.words}');
    return typed.every(names.contains);
  }

  return [...found.where(named), ...found.where((entry) => !named(entry))];
}
