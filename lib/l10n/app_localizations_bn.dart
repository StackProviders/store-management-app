// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Bengali Bangla (`bn`).
class AppLocalizationsBn extends AppLocalizations {
  AppLocalizationsBn([String locale = 'bn']) : super(locale);

  @override
  String get appTitle => 'My Store';

  @override
  String get ok => 'ঠিক আছে';

  @override
  String get cancel => 'বাতিল';

  @override
  String get confirm => 'নিশ্চিত করুন';

  @override
  String get save => 'সেভ করুন';

  @override
  String get saveChanges => 'পরিবর্তন সেভ করুন';

  @override
  String get delete => 'মুছুন';

  @override
  String get edit => 'এডিট';

  @override
  String get retry => 'আবার চেষ্টা';

  @override
  String get tryAgain => 'আবার চেষ্টা করুন';

  @override
  String get discard => 'বাদ দিন';

  @override
  String get done => 'সম্পন্ন';

  @override
  String get add => 'যোগ করুন';

  @override
  String get apply => 'প্রয়োগ করুন';

  @override
  String get search => 'খুঁজুন';

  @override
  String get clear => 'মুছে ফেলুন';

  @override
  String get scan => 'স্ক্যান';

  @override
  String get share => 'শেয়ার';

  @override
  String get print => 'প্রিন্ট';

  @override
  String get call => 'কল';

  @override
  String get later => 'পরে';

  @override
  String get update => 'আপডেট';

  @override
  String get signOut => 'সাইন আউট';

  @override
  String get any => 'যেকোনো';

  @override
  String get all => 'সব';

  @override
  String get view => 'দেখুন';

  @override
  String get details => 'বিস্তারিত';

  @override
  String get sell => 'বিক্রি করুন';

  @override
  String get fabHoldForMore => 'যা যা যোগ করা যায়, দেখতে ধরে রাখুন';

  @override
  String get errorCantConnect => 'সংযোগ করা যাচ্ছে না';

  @override
  String get errorNoAccess => 'অনুমতি নেই';

  @override
  String get errorNotFound => 'পাওয়া যায়নি';

  @override
  String get errorGeneric => 'কিছু একটা সমস্যা হয়েছে';

  @override
  String get nothingHereYet => 'এখানে এখনো কিছু নেই';

  @override
  String get discardChangesTitle => 'পরিবর্তন বাদ দেবেন?';

  @override
  String get discardChangesMessage => 'আপনার পরিবর্তনগুলো সেভ করা হয়নি।';

  @override
  String get offlineBanner => 'আপনি অফলাইনে আছেন · সেভ করা তথ্য দেখানো হচ্ছে';

  @override
  String get findByPhoto => 'ছবি দিয়ে খুঁজুন';

  @override
  String get takePhoto => 'ছবি তুলুন';

  @override
  String get chooseFromGallery => 'গ্যালারি থেকে বেছে নিন';

  @override
  String get similarItems => 'একই রকম পণ্য';

  @override
  String get noSimilarItems =>
      'একই রকম কোনো পণ্য পাওয়া যায়নি। অন্য দিক থেকে বা ভালো আলোতে চেষ্টা করুন।';

  @override
  String percentMatch(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% মিল';
  }

  @override
  String get dateRange => 'তারিখের সীমা';

  @override
  String get customRange => 'নিজে বেছে নিন…';

  @override
  String get rangeAllTime => 'সব সময়';

  @override
  String get rangeToday => 'আজ';

  @override
  String get rangeYesterday => 'গতকাল';

  @override
  String get rangeLast7Days => 'গত ৭ দিন';

  @override
  String get rangeLast30Days => 'গত ৩০ দিন';

  @override
  String get rangeThisMonth => 'এই মাস';

  @override
  String get rangeLastMonth => 'গত মাস';

  @override
  String get rangeThisYear => 'এই বছর';

  @override
  String get statusPaid => 'পরিশোধিত';

  @override
  String get statusPartial => 'আংশিক';

  @override
  String get statusUnpaid => 'অপরিশোধিত';

  @override
  String get statusDraft => 'খসড়া';

  @override
  String get statusCompleted => 'সম্পন্ন';

  @override
  String get statusCancelled => 'বাতিল';

  @override
  String get statusPending => 'অপেক্ষমাণ';

  @override
  String get statusConfirmed => 'নিশ্চিত';

  @override
  String get statusProcessing => 'প্রক্রিয়াধীন';

  @override
  String get statusShipped => 'পাঠানো হয়েছে';

  @override
  String get statusDelivered => 'ডেলিভারি হয়েছে';

  @override
  String get statusActive => 'সক্রিয়';

  @override
  String get statusInactive => 'নিষ্ক্রিয়';

  @override
  String get statusApproved => 'অনুমোদিত';

  @override
  String get statusRejected => 'প্রত্যাখ্যাত';

  @override
  String get statusReceived => 'গৃহীত';

  @override
  String get statusOverdue => 'মেয়াদোত্তীর্ণ';

  @override
  String get statusExpired => 'মেয়াদ শেষ';

  @override
  String get statusExpiringSoon => 'শীঘ্রই মেয়াদ শেষ';

  @override
  String get statusResellable => 'আবার বিক্রিযোগ্য';

  @override
  String get statusDamaged => 'ক্ষতিগ্রস্ত';

  @override
  String get statusDefective => 'ত্রুটিপূর্ণ';

  @override
  String get statusLow => 'কম';

  @override
  String get statusOut => 'শেষ';

  @override
  String get outOfStock => 'স্টক শেষ';

  @override
  String get methodCash => 'ক্যাশ';

  @override
  String get methodBkash => 'বিকাশ';

  @override
  String get methodNagad => 'নগদ';

  @override
  String get methodCard => 'কার্ড';

  @override
  String get methodBank => 'ব্যাংক / কার্ড';

  @override
  String get methodRocket => 'রকেট';

  @override
  String get methodOther => 'অন্যান্য';

  @override
  String get navHome => 'হোম';

  @override
  String get navSales => 'বিক্রি';

  @override
  String get navItems => 'পণ্য';

  @override
  String get navParties => 'খাতা';

  @override
  String get navMore => 'আরও';

  @override
  String get create => 'নতুন তৈরি';

  @override
  String get notifications => 'নোটিফিকেশন';

  @override
  String get account => 'অ্যাকাউন্ট';

  @override
  String get qaNewSale => 'নতুন বিক্রি';

  @override
  String get qaScanSell => 'স্ক্যান করে বিক্রি';

  @override
  String get qaPaymentIn => 'টাকা গ্রহণ';

  @override
  String get qaPaymentOut => 'টাকা প্রদান';

  @override
  String get qaAddExpense => 'খরচ যোগ';

  @override
  String get qaNewPurchase => 'মাল কেনা';

  @override
  String get qaAddItem => 'পণ্য যোগ';

  @override
  String get qaAddParty => 'পার্টি যোগ';

  @override
  String get qaPriceCheck => 'দাম যাচাই';

  @override
  String get groupTransactions => 'লেনদেন';

  @override
  String get groupTools => 'টুলস';

  @override
  String get groupOnlineStore => 'অনলাইন দোকান';

  @override
  String get groupWorkspace => 'কর্মক্ষেত্র';

  @override
  String get groupStore => 'দোকান';

  @override
  String get groupYou => 'আপনি';

  @override
  String get groupBusiness => 'ব্যবসা';

  @override
  String get groupToolsTeam => 'টুলস ও টিম';

  @override
  String get groupSettings => 'সেটিংস';

  @override
  String get storeSettingsHint => 'প্রোফাইল, সদস্য, মেমো, এসএমএস';

  @override
  String get appSettingsHint => 'লক, থিম, ভাষা, নোটিফিকেশন';

  @override
  String get accountHint => 'নাম, ইমেইল, সাইন-ইন, ডিভাইস';

  @override
  String get themeSystemShort => 'সিস্টেম';

  @override
  String get editStoreProfile => 'দোকান প্রোফাইল এডিট করুন';

  @override
  String get storeTeam => 'টিম';

  @override
  String get invoicesAndMessages => 'মেমো ও মেসেজ';

  @override
  String get notificationSettingsHint => 'কী জানাবে, বিরতির সময়';

  @override
  String get purchases => 'মাল কেনা';

  @override
  String get salesReturns => 'বিক্রি ফেরত';

  @override
  String get purchaseReturns => 'কেনা ফেরত';

  @override
  String get paymentsIn => 'টাকা গ্রহণ';

  @override
  String get paymentsOut => 'টাকা প্রদান';

  @override
  String get expenses => 'খরচ';

  @override
  String get loans => 'ঋণ';

  @override
  String get priceChecker => 'দাম যাচাই';

  @override
  String get warrantyChecker => 'ওয়ারেন্টি যাচাই';

  @override
  String get onlineOrders => 'অনলাইন অর্ডার';

  @override
  String get staff => 'কর্মী';

  @override
  String get leaves => 'ছুটি';

  @override
  String get reports => 'রিপোর্ট';

  @override
  String get storeSettings => 'দোকান সেটিংস';

  @override
  String get members => 'সদস্য';

  @override
  String get categories => 'ক্যাটাগরি';

  @override
  String get units => 'একক';

  @override
  String get itemSettings => 'পণ্যের সেটিংস';

  @override
  String get signedInDevices => 'সাইন-ইন করা ডিভাইস';

  @override
  String get appSettings => 'অ্যাপ সেটিংস';

  @override
  String get switchStore => 'বদলান';

  @override
  String get welcomeTitle => 'স্বাগতম\nMy Store-এ';

  @override
  String get welcomeSubtitle =>
      'ফোন থেকেই দোকানের বিক্রি, স্টক আর হিসাব রাখুন। একবার সাইন ইন করলেই চলবে।';

  @override
  String get email => 'ইমেইল';

  @override
  String get enterYourEmail => 'আপনার ইমেইল লিখুন';

  @override
  String get invalidEmail => 'সঠিক ইমেইল লিখুন';

  @override
  String get sendSignInCode => 'ইমেইলে সাইন-ইন কোড পাঠান';

  @override
  String get or => 'অথবা';

  @override
  String get continueWithGoogle => 'Google দিয়ে চালিয়ে যান';

  @override
  String get termsNote =>
      'চালিয়ে গেলে আপনি দোকান মালিকের ব্যবহারের শর্তে সম্মত হচ্ছেন।';

  @override
  String get checkYourEmail => 'আপনার ইমেইল দেখুন';

  @override
  String get codeSentTo => '৬ সংখ্যার কোড পাঠানো হয়েছে: ';

  @override
  String get enterSixDigitCode => '৬ সংখ্যার কোডটি লিখুন';

  @override
  String get verifyAndSignIn => 'যাচাই করে সাইন ইন';

  @override
  String resendCodeIn(int seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return '$secondsString সেকেন্ড পর আবার কোড পাঠান';
  }

  @override
  String get resendCode => 'আবার কোড পাঠান';

  @override
  String get newCodeSent => 'নতুন কোড পাঠানো হয়েছে';

  @override
  String get appLocked => 'My Store লক করা আছে';

  @override
  String get wrongPin => 'ভুল পিন';

  @override
  String get forgotPinSignOut => 'পিন ভুলে গেছেন? সাইন আউট করুন';

  @override
  String get signOutQuestion => 'সাইন আউট করবেন?';

  @override
  String get tooManyPinAttempts =>
      'অনেকবার ভুল হয়েছে। সাইন আউট করে ইমেইল দিয়ে আবার সাইন ইন করুন।';

  @override
  String get signInAgainNote => 'ইমেইল দিয়ে আবার সাইন ইন করতে হবে।';

  @override
  String get setAppPin => 'অ্যাপ পিন সেট করুন';

  @override
  String get setAppPinHelp => 'আঙুলের ছাপ বা ফেস আনলক না থাকলে এটি লাগবে।';

  @override
  String get fourDigitPin => '৪ সংখ্যার পিন';

  @override
  String get repeatPin => 'পিন আবার লিখুন';

  @override
  String get enterFourDigits => '৪টি সংখ্যা লিখুন';

  @override
  String get pinsDontMatch => 'পিন মেলেনি';

  @override
  String get savePin => 'পিন সেভ করুন';

  @override
  String get unlockReason => 'My Store আনলক করুন';

  @override
  String get chooseStore => 'একটি দোকান বেছে নিন';

  @override
  String get switchStoreTitle => 'দোকান বদলান';

  @override
  String signedInAs(String email) {
    return 'সাইন ইন করা আছে: $email';
  }

  @override
  String get noStoresTitle => 'এখনো কোনো দোকান নেই';

  @override
  String get noStoresMessage =>
      'প্রথম দোকান তৈরি করুন, অথবা দোকান মালিককে আপনার ইমেইলে আমন্ত্রণ পাঠাতে বলুন।';

  @override
  String get noStoresMessagePhone =>
      'প্রথম দোকান তৈরি করুন, অথবা দোকান মালিককে আপনার মোবাইল নম্বরে আমন্ত্রণ দিতে বলুন।';

  @override
  String get createNewStore => 'নতুন দোকান তৈরি করুন';

  @override
  String get invitations => 'আমন্ত্রণ';

  @override
  String invitationFrom(String role, String name) {
    return '$role · $name পাঠিয়েছেন';
  }

  @override
  String get join => 'যোগ দিন';

  @override
  String get decline => 'প্রত্যাখ্যান';

  @override
  String joinedStore(String store) {
    return '$store-এ যোগ দিয়েছেন';
  }

  @override
  String get invitationDeclined => 'আমন্ত্রণ প্রত্যাখ্যান করা হয়েছে';

  @override
  String get invitation => 'আমন্ত্রণ';

  @override
  String get invitedToJoin =>
      'আপনাকে একটি দোকানে যোগ দেওয়ার আমন্ত্রণ জানানো হয়েছে।';

  @override
  String get invitationNotFound => 'আমন্ত্রণ পাওয়া যায়নি';

  @override
  String get invitationNotFoundMessage =>
      'এটি হয়তো গ্রহণ, প্রত্যাখ্যান বা বাতিল করা হয়েছে, অথবা অন্য ইমেইলে পাঠানো হয়েছে।';

  @override
  String get yourStores => 'আপনার দোকান';

  @override
  String get newStore => 'নতুন দোকান';

  @override
  String get storeName => 'দোকানের নাম';

  @override
  String get storeUrlName => 'দোকানের URL নাম';

  @override
  String get storeUrlHelp => 'ছোট হাতের ইংরেজি অক্ষর, সংখ্যা ও ড্যাশ';

  @override
  String get atLeastTwoChars => 'অন্তত ২টি অক্ষর লিখুন';

  @override
  String get createStore => 'দোকান তৈরি করুন';

  @override
  String get storeCreated => 'দোকান তৈরি হয়েছে';

  @override
  String get updateRequired => 'আপডেট প্রয়োজন';

  @override
  String get updateRequiredBody =>
      'My Store-এর এই সংস্করণ আর সমর্থিত নয়। বিক্রি চালিয়ে যেতে আপডেট করুন — আপনার তথ্য সার্ভারে নিরাপদ আছে।';

  @override
  String get backSoon => 'শীঘ্রই ফিরছি';

  @override
  String get maintenanceBody =>
      'রক্ষণাবেক্ষণের কাজ চলছে। কয়েক মিনিট পর আবার চেষ্টা করুন।';

  @override
  String get accountSuspended => 'অ্যাকাউন্ট স্থগিত';

  @override
  String get accountSuspendedBody =>
      'এই অ্যাকাউন্টটি স্থগিত করা হয়েছে। ভুল মনে হলে সাপোর্টে যোগাযোগ করুন।';

  @override
  String installedVersion(String installed) {
    return 'ইনস্টল করা সংস্করণ $installed';
  }

  @override
  String needsVersion(String version) {
    return 'প্রয়োজন $version';
  }

  @override
  String get updateNow => 'এখনই আপডেট করুন';

  @override
  String get updateFromStore => 'অ্যাপ স্টোর থেকে আপডেট করুন';

  @override
  String updateBannerTitle(String version) {
    return 'My Store $version এসে গেছে';
  }

  @override
  String get updateBannerBody => 'কী নতুন দেখতে চাপুন';

  @override
  String get goodMorning => 'শুভ সকাল';

  @override
  String get goodAfternoon => 'শুভ বিকেল';

  @override
  String get goodEvening => 'শুভ সন্ধ্যা';

  @override
  String greetingWithName(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String get kpiToday => 'আজ';

  @override
  String get kpiThisMonth => 'এই মাস';

  @override
  String get homeOverview => 'সারসংক্ষেপ';

  @override
  String get salesMonth => 'বিক্রি (মাস)';

  @override
  String get vsLastMonthPlain => 'গত মাসের তুলনায়';

  @override
  String profitAmount(String amount) {
    return 'লাভ $amount';
  }

  @override
  String vsLastMonth(String percent) {
    return 'গত মাসের তুলনায় $percent';
  }

  @override
  String get cashInHand => 'হাতে ক্যাশ';

  @override
  String get customersOwe => 'কাস্টমারের বাকি';

  @override
  String get expensesMonth => 'খরচ (মাস)';

  @override
  String get purchasesMonth => 'কেনা (মাস)';

  @override
  String get profitMonth => 'লাভ (মাস)';

  @override
  String get stockValue => 'স্টকের মূল্য';

  @override
  String get salesLast30Days => 'বিক্রি — গত ৩০ দিন';

  @override
  String get salesPurchasesExpenses => 'বিক্রি · কেনা · খরচ';

  @override
  String get revenueByPaymentStatus => 'পেমেন্টের অবস্থা অনুযায়ী আয়';

  @override
  String get lowStock => 'স্টক কম';

  @override
  String get stockLowOrOut => 'স্টক কম বা শেষ';

  @override
  String stockLowOrOutCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি পণ্যের স্টক কম বা শেষ';
  }

  @override
  String stockOutCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটির স্টক শেষ';
  }

  @override
  String stockLowCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটির স্টক কম';
  }

  @override
  String get stockFullList => 'পুরো তালিকা দেখুন';

  @override
  String get allItems => 'সব পণ্য';

  @override
  String get stockLooksGood => 'স্টক ঠিক আছে';

  @override
  String get recentSales => 'সাম্প্রতিক বিক্রি';

  @override
  String get allSales => 'সব বিক্রি';

  @override
  String get noSalesYet => 'এখনো কোনো বিক্রি নেই';

  @override
  String get noSalesLast30Days => 'গত ৩০ দিনে কোনো বিক্রি নেই';

  @override
  String dueAmount(String amount) {
    return 'বাকি $amount';
  }

  @override
  String leftInStock(String count) {
    return '$count বাকি';
  }

  @override
  String get mySalesToday => 'আজ আমার বিক্রি';

  @override
  String invoicesReceived(int count, String amount) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি মেমো · $amount গৃহীত';
  }

  @override
  String get myRecentSales => 'আমার সাম্প্রতিক বিক্রি';

  @override
  String get noSalesToday => 'আজ এখনো কোনো বিক্রি নেই';

  @override
  String get legendSales => 'বিক্রি';

  @override
  String get legendPurchases => 'কেনা';

  @override
  String get legendExpenses => 'খরচ';

  @override
  String get searchHint => 'পণ্য, কাস্টমার, মেমো, ফিচার…';

  @override
  String get searchEverything => 'সবকিছু খুঁজুন';

  @override
  String get searchEverythingHelp =>
      'নাম বা বারকোড দিয়ে পণ্য; কাস্টমার ও মহাজন; মেমো নম্বর, পণ্য বা সিরিয়াল দিয়ে বিক্রি। \"কিস্তি\" বা \"মেমো সেটিংস\" লিখলে সেই পাতাও খুলবে।';

  @override
  String nothingMatches(String query) {
    return '\"$query\"-এর সাথে কিছু মেলেনি';
  }

  @override
  String searchShowingFirst(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'মোট $totalStringটির মধ্যে প্রথম $shownStringটি দেখানো হচ্ছে। আরও লিখে খোঁজ ছোট করুন।';
  }

  @override
  String get scanToSearch => 'স্ক্যান করে খুঁজুন';

  @override
  String get security => 'নিরাপত্তা';

  @override
  String get appLock => 'অ্যাপ লক';

  @override
  String get appLockBiometric => 'অ্যাপ খুলতে আঙুলের ছাপ / ফেস বা পিন';

  @override
  String get appLockPin => 'অ্যাপ খুলতে পিন';

  @override
  String get lockAfter => 'লক হবে';

  @override
  String get lockImmediately => 'সাথে সাথে';

  @override
  String lockAfterMinutes(int minutes) {
    final intl.NumberFormat minutesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return 'ব্যাকগ্রাউন্ডে $minutesString মিনিট পর';
  }

  @override
  String minutesCount(int minutes) {
    final intl.NumberFormat minutesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return '$minutesString মিনিট';
  }

  @override
  String get changePin => 'পিন বদলান';

  @override
  String get pinChanged => 'পিন বদলানো হয়েছে';

  @override
  String get appearance => 'চেহারা';

  @override
  String get themeSystem => 'সিস্টেমের সেটিং অনুযায়ী';

  @override
  String get themeLight => 'লাইট';

  @override
  String get themeDark => 'ডার্ক';

  @override
  String get language => 'ভাষা';

  @override
  String get usePhoneLanguage => 'ফোনের ভাষা অনুযায়ী';

  @override
  String get invoicesAndScanning => 'মেমো ও স্ক্যানিং';

  @override
  String get invoiceFormat => 'মেমোর ধরন';

  @override
  String get invoiceFormatTitle => 'মেমো শেয়ার ও প্রিন্ট হবে';

  @override
  String get askEveryTime => 'প্রতিবার জিজ্ঞেস করুন';

  @override
  String get a4Invoice => 'A4 মেমো';

  @override
  String get a5Invoice => 'A5 মেমো (মাঝারি)';

  @override
  String get receipt80mm => '৮০ মিমি রসিদ';

  @override
  String get receipt80mmPrinter => '৮০ মিমি রসিদ (থার্মাল প্রিন্টার)';

  @override
  String get receipt58mm => '৫৮ মিমি রসিদ';

  @override
  String get receipt58mmPrinter => '৫৮ মিমি রসিদ (থার্মাল প্রিন্টার)';

  @override
  String get beepOnScan => 'স্ক্যানে বিপ শব্দ';

  @override
  String get vibrateOnScan => 'স্ক্যানে ভাইব্রেশন';

  @override
  String get autoZoomOnScan => 'স্ক্যানে অটো জুম';

  @override
  String get autoZoomOnScanHint =>
      'কোড না পড়া পর্যন্ত নিজে থেকেই জুম কমায়-বাড়ায়। ছোট বা দূরের লেবেলের জন্য কাজে লাগে।';

  @override
  String get data => 'ডেটা';

  @override
  String get syncCatalogNow => 'এখনই ক্যাটালগ সিঙ্ক করুন';

  @override
  String itemsSavedOnDevice(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'এই ডিভাইসে $countStringটি পণ্য সেভ আছে';
  }

  @override
  String get about => 'সম্পর্কে';

  @override
  String get version => 'সংস্করণ';

  @override
  String get server => 'সার্ভার';

  @override
  String get newSale => 'নতুন বিক্রি';

  @override
  String editSaleTitle(String invoice) {
    return '$invoice এডিট';
  }

  @override
  String get saveDraft => 'খসড়া সেভ';

  @override
  String get searchOrAddItem => 'পণ্য খুঁজুন বা যোগ করুন';

  @override
  String get cartEmpty => 'কার্ট খালি';

  @override
  String get cartEmptyHelp =>
      'পণ্য যোগ করতে খুঁজুন, বারকোড স্ক্যান করুন বা ছবি তুলুন।';

  @override
  String get cartEmptyHelpNoScan => 'পণ্য যোগ করতে খুঁজুন বা ছবি তুলুন।';

  @override
  String get subtotal => 'উপমোট';

  @override
  String get discount => 'ছাড়';

  @override
  String get discountInTaka => 'টাকায় ছাড়';

  @override
  String get discountInPercent => 'শতাংশে ছাড়';

  @override
  String get total => 'মোট';

  @override
  String itemCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি পণ্য';
  }

  @override
  String get collect => 'টাকা নিন';

  @override
  String get walkInCustomer => 'সাধারণ কাস্টমার';

  @override
  String get tapToChooseCustomer => 'কাস্টমার বেছে নিতে ট্যাপ করুন';

  @override
  String get customer => 'কাস্টমার';

  @override
  String get customerName => 'কাস্টমারের নাম';

  @override
  String get phone => 'ফোন';

  @override
  String get address => 'ঠিকানা';

  @override
  String get removeCustomer => 'কাস্টমার সরান';

  @override
  String get walkInDetails => 'কাস্টমারের তথ্য';

  @override
  String get pickSerial => 'সিরিয়াল বেছে নিন';

  @override
  String serialCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি সিরিয়াল';
  }

  @override
  String onlyInStock(String count) {
    return 'স্টকে মাত্র $count';
  }

  @override
  String warrantyWithLabel(String label) {
    return 'ওয়ারেন্টি $label';
  }

  @override
  String pricePer(String unit) {
    return 'প্রতি $unit দাম';
  }

  @override
  String maxPrice(String amount) {
    return 'সর্বোচ্চ $amount';
  }

  @override
  String priceAboveMax(String amount) {
    return 'দাম $amount-এর বেশি হতে পারবে না';
  }

  @override
  String get warranty => 'ওয়ারেন্টি';

  @override
  String get quantity => 'পরিমাণ';

  @override
  String get unit => 'একক';

  @override
  String get collectPayment => 'টাকা গ্রহণ';

  @override
  String get amountReceived => 'কত টাকা পেলেন';

  @override
  String get exact => 'ঠিক যত';

  @override
  String giveChange(String amount) {
    return 'ফেরত দিন $amount';
  }

  @override
  String willBeDue(String amount) {
    return '$amount বাকি থাকবে';
  }

  @override
  String addCustomerToTrackDue(String amount) {
    return '$amount বাকি থাকবে (হিসাব রাখতে কাস্টমার যোগ করুন)';
  }

  @override
  String get noteOptional => 'নোট (ঐচ্ছিক)';

  @override
  String get attachPhotoOptional => 'ছবি যুক্ত করুন (ঐচ্ছিক)';

  @override
  String get noteAndPhotoOptional => 'নোট ও ছবি (ঐচ্ছিক)';

  @override
  String get completeSale => 'বিক্রি সম্পন্ন করুন';

  @override
  String get saleCompleted => 'বিক্রি সম্পন্ন হয়েছে';

  @override
  String get draftSaved => 'খসড়া সেভ হয়েছে';

  @override
  String get shareInvoice => 'মেমো শেয়ার';

  @override
  String get viewSale => 'বিক্রি দেখুন';

  @override
  String get restoredCart => 'সেভ না করা কার্ট ফিরিয়ে আনা হয়েছে';

  @override
  String get startOver => 'নতুন করে শুরু';

  @override
  String get leaveSaleTitle => 'এই বিক্রি ছেড়ে যাবেন?';

  @override
  String get leaveSaleBody =>
      'কার্টটি এই ফোনে সেভ আছে। চালিয়ে যেতে আবার নতুন বিক্রি খুলুন।';

  @override
  String get keepCartForLater => 'কার্ট পরে জন্য রাখুন';

  @override
  String get discardSale => 'বিক্রি বাদ দিন';

  @override
  String get stay => 'থাকুন';

  @override
  String noItemForCode(String code) {
    return '$code কোডের কোনো পণ্য পাওয়া যায়নি';
  }

  @override
  String get createItem => 'পণ্য তৈরি করুন';

  @override
  String get addAtLeastOneItem => 'অন্তত একটি পণ্য যোগ করুন';

  @override
  String pickSerialsFor(int count, String name) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$name-এর জন্য $countStringটি সিরিয়াল নম্বর বেছে নিন';
  }

  @override
  String serialAlreadySold(String serial) {
    return 'সিরিয়াল $serial আগেই বিক্রি হয়েছে';
  }

  @override
  String get roundDown => 'রাউন্ড করুন';

  @override
  String get discountAmount => 'ছাড়ের পরিমাণ';

  @override
  String removedItem(String name) {
    return '$name সরানো হয়েছে';
  }

  @override
  String get undo => 'আগের মতো';

  @override
  String get saleUpdated => 'বিক্রি আপডেট হয়েছে';

  @override
  String get noAccessSales => 'আপনার ভূমিকায় বিক্রি তৈরি করা যায় না।';

  @override
  String get editSale => 'বিক্রি এডিট';

  @override
  String get discardSaleChanges => 'এই বিক্রির পরিবর্তনগুলো সেভ হবে না।';

  @override
  String serialNumbersFor(String name) {
    return 'সিরিয়াল নম্বর · $name';
  }

  @override
  String get filter => 'ফিল্টার';

  @override
  String get noSerialsInStock => 'স্টকে কোনো সিরিয়াল নেই';

  @override
  String get receiveSerialsFirst => 'আগে সিরিয়াল নম্বরসহ স্টক গ্রহণ করুন।';

  @override
  String useSerials(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি সিরিয়াল ব্যবহার করুন';
  }

  @override
  String get scanItems => 'পণ্য স্ক্যান করুন';

  @override
  String get scanItemsHint => 'বারকোড বা সিরিয়াল নম্বর স্ক্যান করুন';

  @override
  String get scanSerials => 'সিরিয়াল স্ক্যান করুন';

  @override
  String get removeLine => 'সরান';

  @override
  String get sales => 'বিক্রি';

  @override
  String get searchSalesHint => 'মেমো, কাস্টমার, পণ্য বা সিরিয়াল';

  @override
  String get payment => 'পেমেন্ট';

  @override
  String get status => 'অবস্থা';

  @override
  String get totalSales => 'মোট বিক্রি';

  @override
  String get received => 'পেয়েছি';

  @override
  String get due => 'বাকি';

  @override
  String get profit => 'লাভ';

  @override
  String invoicesCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি মেমো';
  }

  @override
  String get noSalesMatch => 'কোনো বিক্রি মেলেনি';

  @override
  String get firstSaleHint => 'প্রথম বিক্রি করতে + চাপুন।';

  @override
  String collectAmount(String amount) {
    return '$amount নিন';
  }

  @override
  String get returnItems => 'পণ্য ফেরত';

  @override
  String get callCustomer => 'কাস্টমারকে কল';

  @override
  String deleteSaleTitle(String invoice) {
    return '$invoice মুছবেন?';
  }

  @override
  String get deleteSaleBody =>
      'স্টক ও সিরিয়াল নম্বর ফিরিয়ে আনা হবে এবং কাস্টমারের ব্যালান্স ঠিক করা হবে। এটি আর ফেরানো যাবে না।';

  @override
  String get deleteSale => 'বিক্রি মুছুন';

  @override
  String get saleDeleted => 'বিক্রি মুছে ফেলা হয়েছে';

  @override
  String get method => 'মাধ্যম';

  @override
  String get notes => 'নোট';

  @override
  String get attachment => 'সংযুক্তি';

  @override
  String addressLine(String address) {
    return 'ঠিকানা: $address';
  }

  @override
  String get printAs => 'যেভাবে প্রিন্ট হবে';

  @override
  String get shareAs => 'যেভাবে শেয়ার হবে';

  @override
  String get sale => 'বিক্রি';

  @override
  String noItemWithCode(String code) {
    return '$code কোডের কোনো পণ্য নেই';
  }

  @override
  String get products => 'পণ্য';

  @override
  String get services => 'সার্ভিস';

  @override
  String get searchNameOrCode => 'নাম বা কোড দিয়ে খুঁজুন';

  @override
  String get findItem => 'পণ্য খুঁজুন';

  @override
  String get stock => 'স্টক';

  @override
  String get category => 'ক্যাটাগরি';

  @override
  String get inStock => 'স্টকে আছে';

  @override
  String showingSavedItems(String error) {
    return 'সেভ করা পণ্য দেখানো হচ্ছে। $error';
  }

  @override
  String get noProductsYet => 'এখনো কোনো পণ্য নেই';

  @override
  String get noServicesYet => 'এখনো কোনো সার্ভিস নেই';

  @override
  String get noMatch => 'কিছু মেলেনি';

  @override
  String get addFirstProduct => 'প্রথম পণ্য যোগ করতে + চাপুন।';

  @override
  String get addFirstService => 'প্রথম সার্ভিস যোগ করতে + চাপুন।';

  @override
  String productsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি পণ্য';
  }

  @override
  String servicesCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি সার্ভিস';
  }

  @override
  String syncedAgo(String ago) {
    return 'সিঙ্ক $ago';
  }

  @override
  String quantityInStock(String quantity) {
    return 'স্টকে $quantity';
  }

  @override
  String costAmount(String amount) {
    return 'কেনা দাম $amount';
  }

  @override
  String get item => 'পণ্য';

  @override
  String deleteItemTitle(String name) {
    return '$name মুছবেন?';
  }

  @override
  String get deleteItemBody =>
      'বিক্রি বা কেনায় ব্যবহৃত পণ্য মোছা যায় না — বরং নিষ্ক্রিয় করুন।';

  @override
  String get itemDeleted => 'পণ্য মুছে ফেলা হয়েছে';

  @override
  String get adjustStock => 'স্টক সমন্বয়';

  @override
  String codeLabel(String code) {
    return 'কোড $code';
  }

  @override
  String get salePrice => 'বিক্রির দাম';

  @override
  String pricePerUnit(String price, String unit) {
    return 'প্রতি $unit $price';
  }

  @override
  String perUnit(String unit) {
    return 'প্রতি $unit';
  }

  @override
  String alertAt(String count) {
    return '$count-এ সতর্কতা';
  }

  @override
  String get pricing => 'দাম';

  @override
  String get purchasePrice => 'কেনা দাম';

  @override
  String get belowCost => 'এই দাম কেনা দামের চেয়ে কম';

  @override
  String stockOnHand(String count) {
    return '$count স্টকে আছে';
  }

  @override
  String profitOnCost(String percent) {
    return 'কেনা দামের $percent';
  }

  @override
  String get mrp => 'এমআরপি';

  @override
  String get wholesale => 'পাইকারি';

  @override
  String wholesaleWithMin(String price, num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$price (কমপক্ষে $countString)';
  }

  @override
  String get maxSalePrice => 'সর্বোচ্চ বিক্রির দাম';

  @override
  String get tax => 'ট্যাক্স';

  @override
  String get showInOnlineStore => 'অনলাইন দোকানে দেখান';

  @override
  String get publishesToStorefront =>
      'পণ্যটি আপনার স্টোরফ্রন্ট API-তে প্রকাশ করে';

  @override
  String get publishedOnline => 'অনলাইনে প্রকাশিত';

  @override
  String get removedFromOnlineStore => 'অনলাইন দোকান থেকে সরানো হয়েছে';

  @override
  String serialNumbersInStock(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'সিরিয়াল নম্বর (স্টকে $countStringটি)';
  }

  @override
  String get noSerialNumbersYet => 'এখনো কোনো সিরিয়াল নম্বর নেই';

  @override
  String get description => 'বিবরণ';

  @override
  String get stockHistory => 'স্টকের ইতিহাস';

  @override
  String get noMovementsYet => 'এখনো কোনো আনা-নেওয়া নেই';

  @override
  String nowInStock(String name, String count) {
    return '$name · এখন $count';
  }

  @override
  String get addStock => 'যোগ';

  @override
  String get reduceStock => 'কমান';

  @override
  String get scanNewSerials => 'নতুন সিরিয়াল স্ক্যান';

  @override
  String get scanSerialsToRemove => 'বাদ দেওয়ার সিরিয়াল স্ক্যান';

  @override
  String serialsEqualQuantity(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি সিরিয়াল = পরিমাণ';
  }

  @override
  String get serialsToRemove => 'যে সিরিয়ালগুলো বাদ যাবে';

  @override
  String get chooseSerials => 'সিরিয়াল বাছুন';

  @override
  String chooseFromStock(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'স্টকের $countStringটি থেকে বাছুন';
  }

  @override
  String removeSerialsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countStringটি সিরিয়াল বাদ দিন',
      zero: 'সিরিয়াল বাদ দিন',
    );
    return '$_temp0';
  }

  @override
  String serialsSelectedOf(int selected, int total) {
    final intl.NumberFormat selectedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String selectedString = selectedNumberFormat.format(selected);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalStringটির মধ্যে $selectedStringটি বাছা হয়েছে';
  }

  @override
  String selectAllCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'সব বাছুন ($countString)';
  }

  @override
  String get pickUnitsLeavingShelf =>
      'স্টক থেকে যে ইউনিটগুলো যাবে সেগুলো বাছুন।';

  @override
  String get pickSerialsToAdjust => 'অন্তত একটি সিরিয়াল বাছুন';

  @override
  String allCount(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'সব ($countString)';
  }

  @override
  String get tracking => 'ট্র্যাকিং';

  @override
  String get serialTracked => 'সিরিয়াল নম্বর';

  @override
  String get quantityTracked => 'শুধু পরিমাণ';

  @override
  String get serialTag => 'সিরিয়াল';

  @override
  String get costPerUnit => 'প্রতি এককের খরচ';

  @override
  String get reason => 'কারণ';

  @override
  String get addStockReasonHint => 'যেমন: শুরুর স্টক, পাওয়া গেছে';

  @override
  String get reduceStockReasonHint => 'যেমন: নষ্ট, হারানো';

  @override
  String get enterQuantity => 'পরিমাণ লিখুন';

  @override
  String get stockUpdated => 'স্টক আপডেট হয়েছে';

  @override
  String get addStockAction => 'স্টক যোগ করুন';

  @override
  String get reduceStockAction => 'স্টক কমান';

  @override
  String get flash => 'ফ্ল্যাশ';

  @override
  String get switchCamera => 'ক্যামেরা বদলান';

  @override
  String get pointCameraHint => 'ক্যামেরা বারকোড বা QR কোডের দিকে ধরুন';

  @override
  String get scanNotFound => 'খুঁজে পাওয়া যায়নি';

  @override
  String get scanAlreadySold => 'ইতিমধ্যে বিক্রি হয়েছে';

  @override
  String get scanAlreadyAdded => 'আগেই যোগ করা হয়েছে';

  @override
  String get scanNotForThisItem => 'এই পণ্যের সিরিয়াল নয়';

  @override
  String get scanLookupFailed => 'এই কোডটি যাচাই করা গেল না';

  @override
  String serialAlreadyAdded(String serial) {
    return 'সিরিয়াল $serial আগেই তালিকায় আছে';
  }

  @override
  String serialNotForThisItem(String serial) {
    return 'সিরিয়াল $serial এই পণ্যের নয়';
  }

  @override
  String get scannedItemsAppearHere => 'স্ক্যান করা পণ্য এখানে দেখাবে';

  @override
  String lastScanned(String code) {
    return 'শেষ: $code';
  }

  @override
  String get required => 'আবশ্যক';

  @override
  String get selectDate => 'তারিখ বেছে নিন';

  @override
  String get photos => 'ছবি';

  @override
  String get addPhoto => 'ছবি যোগ করুন';

  @override
  String get cover => 'প্রধান';

  @override
  String get customers => 'কাস্টমার';

  @override
  String get suppliers => 'মহাজন';

  @override
  String get supplier => 'মহাজন';

  @override
  String get party => 'পার্টি';

  @override
  String get searchByName => 'নাম দিয়ে খুঁজুন';

  @override
  String get searchNameOrPhone => 'নাম, ফোন বা এলাকা দিয়ে খুঁজুন';

  @override
  String get partyFilterToCollect => 'পাবেন';

  @override
  String get partyFilterToPay => 'দেবেন';

  @override
  String get partyFilterAdvance => 'অগ্রিম';

  @override
  String get partySortNewest => 'নতুন আগে';

  @override
  String get partySortName => 'নাম অনুযায়ী';

  @override
  String get partySortBalance => 'বেশি বাকি আগে';

  @override
  String get partyTotalToCollect => 'মোট পাবেন';

  @override
  String get partyTotalToPay => 'মোট দেবেন';

  @override
  String get partyTotalAdvance => 'অগ্রিম জমা';

  @override
  String get partyNobodyOwes => 'কারও কাছে বাকি নেই';

  @override
  String get partyOweNobody => 'কোনো মহাজনকে দেওয়ার কিছু নেই';

  @override
  String partyCustomersCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString জন কাস্টমার';
  }

  @override
  String partySuppliersCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString জন মহাজন';
  }

  @override
  String get noCustomersYet => 'এখনো কোনো কাস্টমার নেই';

  @override
  String get noSuppliersYet => 'এখনো কোনো মহাজন নেই';

  @override
  String get addCustomer => 'কাস্টমার যোগ করুন';

  @override
  String get addSupplier => 'মহাজন যোগ করুন';

  @override
  String get whatsapp => 'হোয়াটসঅ্যাপ';

  @override
  String callNumber(String phone) {
    return '$phone-এ কল';
  }

  @override
  String get makePayment => 'টাকা দিন';

  @override
  String get pay => 'দিন';

  @override
  String get toCollect => 'পাবেন';

  @override
  String get toPay => 'দেবেন';

  @override
  String get advance => 'অগ্রিম';

  @override
  String get shareStatement => 'হিসাব বিবরণী শেয়ার';

  @override
  String get deletePartyBody =>
      'বিক্রি, কেনা বা পেমেন্ট আছে এমন পার্টি মোছা যায় না।';

  @override
  String get partyDeleted => 'পার্টি মুছে ফেলা হয়েছে';

  @override
  String get allSettled => 'সব পরিশোধিত';

  @override
  String get youWillCollect => 'আপনি পাবেন';

  @override
  String get youWillPay => 'আপনি দেবেন';

  @override
  String get advanceBalance => 'অগ্রিম ব্যালান্স';

  @override
  String dueReminder(String name, String amount) {
    return 'আসসালামু আলাইকুম $name, আপনার বাকি $amount। ধন্যবাদ!';
  }

  @override
  String get contact => 'যোগাযোগ';

  @override
  String get activity => 'লেনদেন';

  @override
  String get noTransactionsYet => 'এখনো কোনো লেনদেন নেই';

  @override
  String get purchase => 'কেনা';

  @override
  String get expense => 'খরচ';

  @override
  String get saved => 'সেভ হয়েছে';

  @override
  String partyAdded(String name) {
    return '$name যোগ হয়েছে';
  }

  @override
  String get editParty => 'পার্টি এডিট';

  @override
  String get newParty => 'নতুন পার্টি';

  @override
  String get photo => 'ছবি';

  @override
  String get name => 'নাম';

  @override
  String get nameRequired => 'নাম আবশ্যক';

  @override
  String get balance => 'ব্যালান্স';

  @override
  String get openingBalance => 'শুরুর ব্যালান্স';

  @override
  String get customerBalanceHelp => 'ধনাত্মক = কাস্টমার আপনার কাছে বাকি';

  @override
  String get supplierBalanceHelp => 'ধনাত্মক = আপনি মহাজনের কাছে বাকি';

  @override
  String get wholeNumber => 'পূর্ণ সংখ্যা';

  @override
  String get addParty => 'পার্টি যোগ করুন';

  @override
  String get payments => 'পেমেন্ট';

  @override
  String get paidOut => 'দিয়েছি';

  @override
  String get noPaymentsYet => 'এখনো কোনো পেমেন্ট নেই';

  @override
  String get totalReceived => 'মোট পেয়েছি';

  @override
  String get totalPaid => 'মোট দিয়েছি';

  @override
  String paymentsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি পেমেন্ট';
  }

  @override
  String get shareReceipt => 'রসিদ শেয়ার';

  @override
  String get deletePaymentTitle => 'এই পেমেন্ট মুছবেন?';

  @override
  String get deletePaymentBody => 'পার্টির ব্যালান্স আগের মতো হবে।';

  @override
  String get paymentDeleted => 'পেমেন্ট মুছে ফেলা হয়েছে';

  @override
  String receivedFrom(String name) {
    return '$name-এর কাছ থেকে পেয়েছি';
  }

  @override
  String paidTo(String name) {
    return '$name-কে দিয়েছি';
  }

  @override
  String get date => 'তারিখ';

  @override
  String get receiptNo => 'রসিদ নং';

  @override
  String get reference => 'রেফারেন্স';

  @override
  String get note => 'নোট';

  @override
  String get openParty => 'পার্টি দেখুন';

  @override
  String get chooseParty => 'একটি পার্টি বেছে নিন';

  @override
  String get enterAmount => 'টাকার পরিমাণ লিখুন';

  @override
  String get paymentReceived => 'টাকা পাওয়া গেছে';

  @override
  String get paymentRecorded => 'পেমেন্ট সেভ হয়েছে';

  @override
  String get editPayment => 'পেমেন্ট এডিট';

  @override
  String get chooseCustomer => 'কাস্টমার বেছে নিন';

  @override
  String get chooseSupplier => 'মহাজন বেছে নিন';

  @override
  String get noBalance => 'কোনো ব্যালান্স নেই';

  @override
  String balanceAmount(String amount) {
    return 'ব্যালান্স $amount';
  }

  @override
  String get amount => 'টাকার পরিমাণ';

  @override
  String fullBalance(String amount) {
    return 'পুরো ব্যালান্স $amount';
  }

  @override
  String get applyToInvoices => 'মেমোতে সমন্বয়';

  @override
  String get auto => 'স্বয়ংক্রিয়';

  @override
  String invoiceDue(String invoice, String amount) {
    return '$invoice · বাকি $amount';
  }

  @override
  String applying(String amount) {
    return '$amount সমন্বয়';
  }

  @override
  String get allocatedTooMuch => 'টাকার চেয়ে বেশি সমন্বয় করা হয়েছে';

  @override
  String get detailsSection => 'বিস্তারিত';

  @override
  String get referenceTrxId => 'রেফারেন্স / TrxID';

  @override
  String get receiptPhoto => 'রসিদের ছবি';

  @override
  String saveAmount(String amount) {
    return '$amount সেভ করুন';
  }

  @override
  String get savePayment => 'পেমেন্ট সেভ করুন';

  @override
  String get catRent => 'দোকান ভাড়া';

  @override
  String get catUtilities => 'বিদ্যুৎ, পানি, গ্যাস';

  @override
  String get catSalaries => 'বেতন';

  @override
  String get catTransportation => 'যাতায়াত';

  @override
  String get catSupplies => 'দোকানের জিনিস';

  @override
  String get catMarketing => 'প্রচার';

  @override
  String get catMaintenance => 'মেরামত';

  @override
  String get catInsurance => 'বীমা';

  @override
  String get catTaxes => 'কর, লাইসেন্স';

  @override
  String get catTeaCigarette => 'চা-নাস্তা';

  @override
  String get catInstallment => 'ঋণের কিস্তি';

  @override
  String get catOther => 'অন্যান্য';

  @override
  String get noExpensesInPeriod => 'এই সময়ে কোনো খরচ নেই';

  @override
  String get firstPageTotal => 'প্রথম পাতার মোট';

  @override
  String totalForRange(String range) {
    return 'মোট ($range)';
  }

  @override
  String get deleteExpenseTitle => 'এই খরচ মুছবেন?';

  @override
  String get expenseDeleted => 'খরচ মুছে ফেলা হয়েছে';

  @override
  String get paidToLabel => 'যাকে দেওয়া';

  @override
  String get expenseSaved => 'খরচ সেভ হয়েছে';

  @override
  String get editExpense => 'খরচ এডিট';

  @override
  String get whatWasItFor => 'কিসের জন্য?';

  @override
  String get paidWith => 'যেভাবে দেওয়া';

  @override
  String get paidToOptional => 'যাকে দেওয়া (ঐচ্ছিক)';

  @override
  String get linkPartyOptional => 'পার্টি যুক্ত করুন (ঐচ্ছিক)';

  @override
  String get referenceBillOptional => 'রেফারেন্স / বিল নং (ঐচ্ছিক)';

  @override
  String get receipts => 'রসিদ';

  @override
  String get saveExpense => 'সেভ করুন';

  @override
  String get newLoan => 'নতুন ঋণ';

  @override
  String get noLoans => 'কোনো ঋণ নেই';

  @override
  String get noLoansMessage =>
      'কিস্তি, কট ও ব্যাংক ঋণের হিসাব রাখুন, কোনো কিস্তি বাদ যাবে না।';

  @override
  String get outstanding => 'বাকি';

  @override
  String get activeLoans => 'সক্রিয় ঋণ';

  @override
  String get loanInstallment => 'কিস্তি';

  @override
  String get loanCot => 'কট';

  @override
  String get loanBank => 'ব্যাংক';

  @override
  String get freqDaily => 'দৈনিক';

  @override
  String get freqWeekly => 'সাপ্তাহিক';

  @override
  String get freqMonthly => 'মাসিক';

  @override
  String get freqYearly => 'বাৎসরিক';

  @override
  String paidOfTotal(int paid, int total) {
    final intl.NumberFormat paidNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String paidString = paidNumberFormat.format(paid);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalStringটির মধ্যে $paidStringটি পরিশোধিত';
  }

  @override
  String nextDue(String amount, String date) {
    return 'পরবর্তী $amount · $date';
  }

  @override
  String overdueDue(String amount, String date) {
    return 'মেয়াদোত্তীর্ণ $amount · $date';
  }

  @override
  String get installmentPaid => 'কিস্তি পরিশোধিত — খরচে যোগ হয়েছে';

  @override
  String get deleteLoanTitle => 'এই ঋণ মুছবেন?';

  @override
  String get deleteLoanBody => 'এর কিস্তি ও সেগুলো থেকে তৈরি খরচ মুছে যাবে।';

  @override
  String get loanDeleted => 'ঋণ মুছে ফেলা হয়েছে';

  @override
  String get principal => 'আসল';

  @override
  String get interestPaid => 'পরিশোধিত সুদ';

  @override
  String get remaining => 'বাকি';

  @override
  String get principalRepaid => 'আসল পরিশোধিত';

  @override
  String get principalOutstanding => 'আসল বাকি';

  @override
  String repaidOn(String date) {
    return '$date পরিশোধিত';
  }

  @override
  String get repayingClosesLoan => 'আসল পরিশোধ করলে ঋণ বন্ধ হবে';

  @override
  String get undoPrincipalTitle => 'আসল পরিশোধ বাতিল করবেন?';

  @override
  String repayPrincipalTitle(String amount) {
    return '$amount আসল পরিশোধ করবেন?';
  }

  @override
  String get repayPrincipalBody => 'একটি খরচ সেভ হবে এবং ঋণ বন্ধ হবে।';

  @override
  String get repay => 'পরিশোধ';

  @override
  String get schedule => 'কিস্তির তালিকা';

  @override
  String paidOn(String date) {
    return '$date পরিশোধিত';
  }

  @override
  String dueOn(String date) {
    return '$date পরিশোধযোগ্য';
  }

  @override
  String get calendar => 'ক্যালেন্ডার';

  @override
  String get documents => 'ডকুমেন্ট';

  @override
  String get previousMonth => 'আগের মাস';

  @override
  String get nextMonth => 'পরের মাস';

  @override
  String get upcoming => 'আসন্ন';

  @override
  String get loanFormMissing => 'শিরোনাম, পরিমাণ ও কিস্তির সংখ্যা লিখুন';

  @override
  String get loanAdded => 'ঋণ যোগ হয়েছে';

  @override
  String get title => 'শিরোনাম';

  @override
  String get loanTitleHint => 'যেমন: ব্যাংক ঋণ — DBBL';

  @override
  String get type => 'ধরন';

  @override
  String get interestOnlyHelp =>
      'শুধু সুদ: প্রতি মেয়াদে সুদ দিন, বন্ধ করতে আসল পরিশোধ করুন।';

  @override
  String get scheduledHelp => 'নির্ধারিত কিস্তিতে টাকা পরিশোধ করুন।';

  @override
  String get loanAmount => 'ঋণের পরিমাণ';

  @override
  String get numberOfPayments => 'কিস্তির সংখ্যা';

  @override
  String get every => 'প্রতি';

  @override
  String get interestPerPeriod => 'প্রতি মেয়াদে সুদ';

  @override
  String get fixedPaymentOptional => 'প্রতি মেয়াদে নির্দিষ্ট কিস্তি (ঐচ্ছিক)';

  @override
  String get splitEquallyHelp => 'খালি রাখলে সমান ভাগে ভাগ হবে';

  @override
  String get firstPaymentDate => 'প্রথম কিস্তির তারিখ';

  @override
  String schedulePreview(String amount) {
    return 'কিস্তির খসড়া · মোট $amount';
  }

  @override
  String andMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '…আরও $countStringটি';
  }

  @override
  String get addLoan => 'ঋণ যোগ করুন';

  @override
  String get markAllRead => 'সব পড়া হয়েছে';

  @override
  String get allCaughtUp => 'নতুন কিছু নেই';

  @override
  String get notificationsEmptyHelp =>
      'স্টক, ঋণ ও অর্ডারের সতর্কবার্তা এখানে দেখাবে।';

  @override
  String get priceCheck => 'দাম যাচাই';

  @override
  String get scanBarcodeOrSerial => 'বারকোড বা সিরিয়াল স্ক্যান করুন';

  @override
  String noExactMatch(String code) {
    return '$code-এর সাথে হুবহু মিল নেই';
  }

  @override
  String get searchItem => 'পণ্য খুঁজুন';

  @override
  String get scanToCheckPrice => 'দাম দেখতে স্ক্যান করুন';

  @override
  String get worksOffline => 'সেভ করা ক্যাটালগ থেকে অফলাইনেও চলে।';

  @override
  String get cost => 'কেনা দাম';

  @override
  String get warrantySearchHint => 'সিরিয়াল, মেমো, ফোন বা নাম';

  @override
  String get scanSerialImei => 'সিরিয়াল / IMEI স্ক্যান';

  @override
  String get noWarrantyFound => 'কোনো ওয়ারেন্টি পাওয়া যায়নি';

  @override
  String get checkSerialOrInvoice => 'সিরিয়াল বা মেমো নম্বর যাচাই করুন।';

  @override
  String serialNo(String serial) {
    return 'সিরিয়াল $serial';
  }

  @override
  String get invoice => 'মেমো';

  @override
  String get sold => 'বিক্রি';

  @override
  String get expires => 'মেয়াদ শেষ';

  @override
  String daysCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString দিন';
  }

  @override
  String daysLeft(String date, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$date ($countString দিন বাকি)';
  }

  @override
  String get openInvoice => 'মেমো দেখুন';

  @override
  String get orderSearchHint => 'অর্ডার নং, নাম বা ফোন';

  @override
  String get noOrdersHere => 'এখানে কোনো অর্ডার নেই';

  @override
  String get ordersEmptyHelp => 'আপনার স্টোরফ্রন্টের অর্ডার এখানে দেখাবে।';

  @override
  String get orderUpdated => 'অর্ডার আপডেট হয়েছে';

  @override
  String get deleteOrderTitle => 'এই অর্ডার মুছবেন?';

  @override
  String get orderDeleted => 'অর্ডার মুছে ফেলা হয়েছে';

  @override
  String noteLine(String note) {
    return 'নোট: $note';
  }

  @override
  String orderWhatsapp(String name, String order) {
    return 'আসসালামু আলাইকুম $name, আপনার অর্ডার $order সম্পর্কে…';
  }

  @override
  String get map => 'ম্যাপ';

  @override
  String get delivery => 'ডেলিভারি';

  @override
  String get updateStatus => 'অবস্থা আপডেট';

  @override
  String get markedAsPaid => 'পরিশোধিত হিসেবে চিহ্নিত';

  @override
  String get order => 'অর্ডার';

  @override
  String get referenceOrSupplier => 'রেফারেন্স বা মহাজন';

  @override
  String get searchPurchasesHint => 'রেফারেন্স, মহাজন, পণ্য বা সিরিয়াল';

  @override
  String get noPurchasesYet => 'এখনো কোনো কেনা নেই';

  @override
  String get noPurchasesMatch => 'কোনো কেনা মেলেনি';

  @override
  String get purchased => 'কেনা';

  @override
  String billsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি বিল';
  }

  @override
  String get payable => 'দেনা';

  @override
  String get deletePurchaseTitle => 'এই কেনা মুছবেন?';

  @override
  String get deletePurchaseBody =>
      'গৃহীত স্টক সরানো হবে এবং মহাজনের ব্যালান্স ঠিক করা হবে।';

  @override
  String get purchaseDeleted => 'কেনা মুছে ফেলা হয়েছে';

  @override
  String payAmount(String amount) {
    return '$amount দিন';
  }

  @override
  String receiveSerialsFor(String name) {
    return 'সিরিয়াল গ্রহণ · $name';
  }

  @override
  String get scanEachUnitSerial => 'প্রতিটি এককের সিরিয়াল / IMEI স্ক্যান করুন';

  @override
  String serialAlreadyExists(String serial) {
    return 'সিরিয়াল $serial আগে থেকেই আছে';
  }

  @override
  String get addSerialNumber => 'সিরিয়াল নম্বর যোগ';

  @override
  String get serialImei => 'সিরিয়াল / IMEI';

  @override
  String get addItemsWithQuantity =>
      'পরিমাণসহ পণ্য যোগ করুন (সিরিয়ালযুক্ত পণ্যের সিরিয়াল স্ক্যান করুন)';

  @override
  String get purchaseUpdated => 'কেনা আপডেট হয়েছে';

  @override
  String get purchaseSaved => 'কেনা সেভ হয়েছে';

  @override
  String get editPurchase => 'কেনা এডিট';

  @override
  String get billReferenceNo => 'বিল / রেফারেন্স নং';

  @override
  String get addItem => 'পণ্য যোগ করুন';

  @override
  String costPer(String unit) {
    return 'কেনা দাম / $unit';
  }

  @override
  String get typeIn => 'লিখুন';

  @override
  String lineTotal(String amount) {
    return 'লাইনের মোট $amount';
  }

  @override
  String get paidNow => 'এখন পরিশোধ';

  @override
  String get paidInFull => 'পুরো পরিশোধ';

  @override
  String get receiveStock => 'স্টক গ্রহণ';

  @override
  String get paySupplier => 'মহাজনকে পরিশোধ';

  @override
  String owedToSupplier(String amount) {
    return 'মহাজনের $amount পাওনা থাকবে';
  }

  @override
  String addSupplierToTrackDue(String amount) {
    return '$amount বাকি থাকবে (হিসাব রাখতে মহাজন যোগ করুন)';
  }

  @override
  String changeBackFromSupplier(String amount) {
    return 'মহাজন $amount ফেরত দেবেন';
  }

  @override
  String get newReturn => 'নতুন ফেরত';

  @override
  String get invoiceOrCustomer => 'মেমো বা কাস্টমার';

  @override
  String get noReturnsYet => 'এখনো কোনো ফেরত নেই';

  @override
  String get refunded => 'ফেরত দেওয়া';

  @override
  String get returnsLabel => 'ফেরত';

  @override
  String get returnTitle => 'ফেরত';

  @override
  String get deleteReturnTitle => 'এই ফেরত মুছবেন?';

  @override
  String get deleteReturnBody =>
      'এই ফেরতে বদলানো স্টক ও ব্যালান্স আগের মতো হবে।';

  @override
  String get returnDeleted => 'ফেরত মুছে ফেলা হয়েছে';

  @override
  String get refundedLower => 'ফেরত দেওয়া হয়েছে';

  @override
  String reasonLine(String reason) {
    return 'কারণ: $reason';
  }

  @override
  String get chooseItemToReturn => 'ফেরতের জন্য অন্তত একটি পণ্য বেছে নিন';

  @override
  String get returnRecorded => 'ফেরত সেভ হয়েছে';

  @override
  String get newSalesReturn => 'নতুন বিক্রি ফেরত';

  @override
  String get newPurchaseReturn => 'নতুন কেনা ফেরত';

  @override
  String get invoiceNumberOrSerial => 'মেমো নম্বর বা সিরিয়াল';

  @override
  String get referenceNumberOrSerial => 'রেফারেন্স নম্বর বা সিরিয়াল';

  @override
  String get scanInvoiceOrSerial => 'মেমো বা সিরিয়াল স্ক্যান';

  @override
  String get find => 'খুঁজুন';

  @override
  String get itemsToReturn => 'ফেরতের পণ্য';

  @override
  String get reasonOptional => 'কারণ (ঐচ্ছিক)';

  @override
  String get refund => 'ফেরত';

  @override
  String get recordReturn => 'ফেরত সেভ করুন';

  @override
  String get alreadyFullyReturned => 'পুরোটা আগেই ফেরত হয়েছে';

  @override
  String canReturnOf(String quantity, num total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalStringটির মধ্যে $quantity ফেরত দেওয়া যাবে';
  }

  @override
  String get addStaff => 'কর্মী যোগ করুন';

  @override
  String get activeStaff => 'সক্রিয় কর্মী';

  @override
  String get monthlySalary => 'মাসিক বেতন';

  @override
  String get paidThisMonth => 'এই মাসে পরিশোধিত';

  @override
  String get onLeaveToday => 'আজ ছুটিতে';

  @override
  String get pendingLeaves => 'অপেক্ষমাণ ছুটি';

  @override
  String get noStaffYet => 'এখনো কোনো কর্মী নেই';

  @override
  String get noStaffHelp =>
      'আগে দোকানে সদস্য আমন্ত্রণ করুন, তারপর তাদের কর্মী হিসেবে যোগ করুন।';

  @override
  String get removeStaffTitle => 'কর্মীর রেকর্ড সরাবেন?';

  @override
  String get removeStaffBody =>
      'এই ব্যক্তির বেতন ও ছুটির ইতিহাস মুছে যাবে। দোকানের সদস্যপদ থাকবে।';

  @override
  String get remove => 'সরান';

  @override
  String get staffRemoved => 'কর্মী সরানো হয়েছে';

  @override
  String get salary => 'বেতন';

  @override
  String get joined => 'যোগদান';

  @override
  String get salaryPayments => 'বেতন প্রদান';

  @override
  String get paySalary => 'বেতন দিন';

  @override
  String get noSalaryPaymentsYet => 'এখনো কোনো বেতন দেওয়া হয়নি';

  @override
  String get deleteSalaryPaymentBody => 'সংযুক্ত খরচও মুছে যাবে।';

  @override
  String get addLeave => 'ছুটি যোগ করুন';

  @override
  String get noLeavesRecorded => 'কোনো ছুটি নেই';

  @override
  String paySalaryFor(String name) {
    return 'বেতন দিন · $name';
  }

  @override
  String get forPeriod => 'যে সময়ের জন্য';

  @override
  String get salaryPaid => 'বেতন দেওয়া হয়েছে — খরচে যোগ হয়েছে';

  @override
  String get recordPayment => 'পেমেন্ট সেভ করুন';

  @override
  String leaveDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString দিন';
  }

  @override
  String get paidLower => 'বেতনসহ';

  @override
  String get unpaidLower => 'বেতন ছাড়া';

  @override
  String get reject => 'প্রত্যাখ্যান';

  @override
  String get approve => 'অনুমোদন';

  @override
  String get deleteLeaveTitle => 'এই ছুটি মুছবেন?';

  @override
  String get leaveApproved => 'ছুটি অনুমোদিত';

  @override
  String get leaveRejected => 'ছুটি প্রত্যাখ্যাত';

  @override
  String get staffMember => 'কর্মী';

  @override
  String get leaveCasual => 'নৈমিত্তিক';

  @override
  String get leaveSick => 'অসুস্থতা';

  @override
  String get leaveAnnual => 'বার্ষিক';

  @override
  String get leaveUnpaid => 'বেতন ছাড়া';

  @override
  String get leaveOther => 'অন্যান্য';

  @override
  String get from => 'শুরু';

  @override
  String get to => 'শেষ';

  @override
  String get paidLeave => 'বেতনসহ ছুটি';

  @override
  String get leaveAdded => 'ছুটি যোগ হয়েছে';

  @override
  String get saveLeave => 'ছুটি সেভ করুন';

  @override
  String get noLeaves => 'কোনো ছুটি নেই';

  @override
  String get chooseStoreMember => 'দোকানের একজন সদস্য বেছে নিন';

  @override
  String editName(String name) {
    return '$name এডিট';
  }

  @override
  String get everyMemberHasStaff =>
      'সব সদস্যের কর্মী রেকর্ড আছে। দোকান সেটিংস → সদস্য থেকে নতুন সদস্য আমন্ত্রণ করুন।';

  @override
  String get storeMember => 'দোকানের সদস্য';

  @override
  String get designation => 'পদবি';

  @override
  String get designationHint => 'ক্যাশিয়ার, ম্যানেজার…';

  @override
  String get per => 'প্রতি';

  @override
  String get joinDate => 'যোগদানের তারিখ';

  @override
  String get exportCsv => 'CSV এক্সপোর্ট';

  @override
  String get group => 'গ্রুপ';

  @override
  String get byDay => 'দিন অনুযায়ী';

  @override
  String get byWeek => 'সপ্তাহ অনুযায়ী';

  @override
  String get byMonth => 'মাস অনুযায়ী';

  @override
  String vsPrevious(String percent) {
    return 'আগের তুলনায় $percent';
  }

  @override
  String get revenue => 'বিক্রি';

  @override
  String marginPercent(String percent) {
    return '$percent% মার্জিন';
  }

  @override
  String get orders => 'মেমো';

  @override
  String get avgOrder => 'গড় মেমো';

  @override
  String get itemsSold => 'বিক্রিত পণ্য';

  @override
  String returnsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি ফেরত';
  }

  @override
  String get netRevenue => 'ফেরত বাদে বিক্রি';

  @override
  String get trend => 'সময় ধরে বিক্রি';

  @override
  String get detailedReport => 'বিস্তারিত রিপোর্ট';

  @override
  String get noMatchingRows => 'এমন কিছু মিলল না';

  @override
  String get noDataYet => 'এই সময়ে কিছু নেই';

  @override
  String get sortBy => 'সাজানো';

  @override
  String get sortNameAsc => 'নাম (A–Z)';

  @override
  String get sortNameDesc => 'নাম (Z–A)';

  @override
  String get sortNewest => 'নতুন যোগ করা আগে';

  @override
  String get sortOldest => 'পুরনো যোগ করা আগে';

  @override
  String get sortRecentlyUpdated => 'সম্প্রতি আপডেট করা';

  @override
  String get sortPriceLow => 'দাম: কম থেকে বেশি';

  @override
  String get sortPriceHigh => 'দাম: বেশি থেকে কম';

  @override
  String get sortStockLow => 'স্টক: কম থেকে বেশি';

  @override
  String get sortStockHigh => 'স্টক: বেশি থেকে কম';

  @override
  String shareOfSales(String percent) {
    return 'বিক্রির $percent%';
  }

  @override
  String orderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countটি মেমো',
      one: '১টি মেমো',
    );
    return '$_temp0';
  }

  @override
  String rowsShown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countটি সারি',
      one: '১টি সারি',
    );
    return '$_temp0';
  }

  @override
  String get dueApportionedNote =>
      'প্রতিটি পণ্য যত আয় করেছে সেই অনুপাতে বাকি ভাগ করা হয়েছে। আংশিক পেমেন্ট পুরো বিক্রির বিপরীতে নেওয়া হয়, ভেতরের লাইনের বিপরীতে নয়।';

  @override
  String get byCategory => 'ক্যাটাগরি অনুযায়ী';

  @override
  String get byPaymentMethod => 'পেমেন্ট মাধ্যম অনুযায়ী';

  @override
  String get topProducts => 'সেরা পণ্য';

  @override
  String get topCustomers => 'সেরা কাস্টমার';

  @override
  String productStats(num quantity, int orders) {
    final intl.NumberFormat quantityNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String quantityString = quantityNumberFormat.format(quantity);
    final intl.NumberFormat ordersNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String ordersString = ordersNumberFormat.format(orders);

    return '$quantityStringটি বিক্রি · $ordersStringটি মেমো';
  }

  @override
  String ordersCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি মেমো';
  }

  @override
  String get roleOwner => 'মালিক';

  @override
  String get roleManager => 'ম্যানেজার';

  @override
  String get roleSeller => 'কর্মচারী';

  @override
  String get roleViewer => 'দর্শক';

  @override
  String get roleOwnerHelp => 'সবকিছু, দোকান মোছাসহ';

  @override
  String get roleManagerHelp => 'দোকান মোছা ছাড়া সবকিছু';

  @override
  String get roleSellerHelp =>
      'বিক্রি করেন ও মেমো দেন; শুধু নিজের বিক্রি দেখেন';

  @override
  String get roleViewerHelp => 'শুধু দেখার অনুমতি';

  @override
  String get profile => 'প্রোফাইল';

  @override
  String get logo => 'লোগো';

  @override
  String get storeUpdated => 'দোকান আপডেট হয়েছে';

  @override
  String get membersAndInvitations => 'সদস্য ও আমন্ত্রণ';

  @override
  String get apiKeys => 'API কী';

  @override
  String get forOnlineStorefront => 'আপনার অনলাইন স্টোরফ্রন্টের জন্য';

  @override
  String get dangerZone => 'ঝুঁকিপূর্ণ';

  @override
  String get leaveThisStore => 'এই দোকান ছেড়ে দিন';

  @override
  String leaveStoreTitle(String store) {
    return '$store ছেড়ে দেবেন?';
  }

  @override
  String get leaveStoreBody =>
      'আবার আমন্ত্রণ না পাওয়া পর্যন্ত আর ঢুকতে পারবেন না।';

  @override
  String get leave => 'ছেড়ে দিন';

  @override
  String get deleteThisStore => 'এই দোকান মুছুন';

  @override
  String get deleteStoreHelp => 'সব বিক্রি, পণ্য ও রেকর্ড স্থায়ীভাবে মুছে যাবে';

  @override
  String get deleteStoreBody =>
      'এটি দোকান ও এর সব তথ্য স্থায়ীভাবে মুছে ফেলবে। নিশ্চিত করতে দোকানের নাম লিখুন।';

  @override
  String get storeDeleted => 'দোকান মুছে ফেলা হয়েছে';

  @override
  String get invite => 'আমন্ত্রণ';

  @override
  String you(String name) {
    return '$name (আপনি)';
  }

  @override
  String get pendingInvitations => 'অপেক্ষমাণ আমন্ত্রণ';

  @override
  String roleExpires(String role, String date) {
    return '$role · মেয়াদ $date';
  }

  @override
  String get cancelInvitation => 'আমন্ত্রণ বাতিল';

  @override
  String get invitationCancelled => 'আমন্ত্রণ বাতিল হয়েছে';

  @override
  String get removeFromStore => 'দোকান থেকে সরান';

  @override
  String makeRole(String role) {
    return '$role করুন';
  }

  @override
  String removeMemberTitle(String name) {
    return '$name-কে সরাবেন?';
  }

  @override
  String get memberRemoved => 'সদস্য সরানো হয়েছে';

  @override
  String get roleUpdated => 'ভূমিকা আপডেট হয়েছে';

  @override
  String get rolesAndPermissions => 'ভূমিকা ও অনুমতি';

  @override
  String get rolesAndPermissionsHelp => 'কোন ভূমিকা কী করতে পারে';

  @override
  String get rolesIntro =>
      'এই দোকানে প্রতিটি ভূমিকা কী করতে পারবে তা ঠিক করুন। “নিজের” মানে শুধু সেই সদস্যের তৈরি রেকর্ড।';

  @override
  String get rolesOwnerOnly => 'শুধু দোকানের মালিক ভূমিকা বদলাতে পারেন।';

  @override
  String get roleLockedHelp =>
      'মালিকের সব অনুমতি সবসময় থাকে, তাই কেউ মালিককে দোকান থেকে আটকে দিতে পারবে না।';

  @override
  String get roleCustomized => 'পরিবর্তিত';

  @override
  String get roleDefault => 'ডিফল্ট';

  @override
  String roleMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count জন সদস্য',
      zero: 'কোনো সদস্য নেই',
    );
    return '$_temp0';
  }

  @override
  String rolePermissionsTitle(String role) {
    return '$role-এর অনুমতি';
  }

  @override
  String get rolePermView => 'দেখা';

  @override
  String get rolePermAdd => 'যোগ';

  @override
  String get rolePermEdit => 'এডিট';

  @override
  String get rolePermDelete => 'মোছা';

  @override
  String get scopeNone => 'না';

  @override
  String get scopeOwn => 'নিজের';

  @override
  String get scopeAll => 'সব';

  @override
  String get scopeLegend => 'নিজের: শুধু এই সদস্যের তৈরি। সব: সবার।';

  @override
  String get seeCostPrices => 'কেনা দাম ও লাভ দেখা';

  @override
  String get seeCostPricesHelp => 'কেনা দাম, লাভ ও স্টকের মূল্য';

  @override
  String get seeCostPricesRequired => 'কেনা যোগ বা এডিট করতে লাগে';

  @override
  String get featureSalesHint => 'বিক্রি ফেরতসহ';

  @override
  String get featurePurchaseHint => 'কেনা ফেরতসহ';

  @override
  String get featureExpensesAndLoans => 'খরচ ও ঋণ';

  @override
  String get resetToDefault => 'ডিফল্টে ফেরান';

  @override
  String resetRoleTitle(String role) {
    return '$role ডিফল্টে ফেরাবেন?';
  }

  @override
  String get resetRoleBody =>
      'এই ভূমিকার সব পরিবর্তন বাতিল হবে, এবং এর সদস্যরা আবার ডিফল্ট অনুমতি পাবেন।';

  @override
  String get rolePermissionsSaved => 'অনুমতি সেভ হয়েছে';

  @override
  String inviteTo(String store) {
    return '$store-এ আমন্ত্রণ';
  }

  @override
  String get invitationSent => 'আমন্ত্রণ পাঠানো হয়েছে';

  @override
  String get sendInvitation => 'আমন্ত্রণ পাঠান';

  @override
  String get newKey => 'নতুন কী';

  @override
  String get noApiKeys => 'কোনো API কী নেই';

  @override
  String get noApiKeysHelp =>
      'অনলাইন স্টোরফ্রন্ট যুক্ত করতে একটি কী তৈরি করুন।';

  @override
  String get neverExpires => 'মেয়াদ নেই';

  @override
  String expiresOn(String date) {
    return 'মেয়াদ $date';
  }

  @override
  String get deleteKeyTitle => 'এই কী মুছবেন?';

  @override
  String get deleteKeyBody =>
      'এটি ব্যবহারকারী অ্যাপগুলো সাথে সাথে বন্ধ হয়ে যাবে।';

  @override
  String get newApiKey => 'নতুন API কী';

  @override
  String get copyKeyNow => 'এখনই কী কপি করুন';

  @override
  String get copyKeyBody =>
      'পুরো কী শুধু এই একবার দেখানো হবে। নিরাপদ জায়গায় রাখুন।';

  @override
  String get copy => 'কপি';

  @override
  String get copied => 'কপি হয়েছে';

  @override
  String get yourName => 'আপনার নাম';

  @override
  String get profileUpdated => 'প্রোফাইল আপডেট হয়েছে';

  @override
  String get changeEmail => 'ইমেইল বদলান';

  @override
  String get changeEmailHelp =>
      'বর্তমান ইমেইলে একটি নিশ্চিতকরণ লিংক পাঠানো হবে।';

  @override
  String get newEmail => 'নতুন ইমেইল';

  @override
  String get sendLink => 'লিংক পাঠান';

  @override
  String get checkEmailToConfirm => 'নিশ্চিত করতে ইমেইল দেখুন';

  @override
  String get deleteAccountTitle => 'আপনার অ্যাকাউন্ট মুছবেন?';

  @override
  String get deleteAccountBody =>
      'আপনাকে একটি লিংক ইমেইল করা হবে। লিংক খোলার পরেই অ্যাকাউন্ট মুছবে। আপনার মালিকানাধীন দোকান আগে হস্তান্তর বা মুছে ফেলুন।';

  @override
  String deleteAccountBodyPhone(String phone) {
    return '$phone নম্বরে SMS-এ একটা কোড যাবে। কোডটা দিলেই অ্যাকাউন্ট মুছে যাবে। আপনার মালিকানাধীন দোকান আগে হস্তান্তর বা মুছে ফেলুন।';
  }

  @override
  String get verifyAndDelete => 'যাচাই করে মুছুন';

  @override
  String get accountDeleted => 'আপনার অ্যাকাউন্ট মুছে ফেলা হয়েছে।';

  @override
  String get emailMeTheLink => 'আমাকে লিংক ইমেইল করুন';

  @override
  String get confirmationEmailSent => 'নিশ্চিতকরণ ইমেইল পাঠানো হয়েছে';

  @override
  String get profilePhoto => 'প্রোফাইল ছবি';

  @override
  String get usePhoto => 'ছবি ব্যবহার করুন';

  @override
  String get signInMethods => 'সাইন-ইন পদ্ধতি';

  @override
  String get signOutThisDevice => 'এই ডিভাইস থেকে সাইন আউট করবেন?';

  @override
  String get deleteAccount => 'অ্যাকাউন্ট মুছুন';

  @override
  String get emailAndPassword => 'ইমেইল ও পাসওয়ার্ড';

  @override
  String get emailSignInCode => 'ইমেইলে সাইন-ইন কোড';

  @override
  String get emailCodeAlwaysAvailable =>
      'আপনার অ্যাকাউন্টের ইমেইলে সবসময় পাওয়া যাবে';

  @override
  String linkedOn(String date) {
    return '$date যুক্ত';
  }

  @override
  String unlinkTitle(String provider) {
    return '$provider বিচ্ছিন্ন করবেন?';
  }

  @override
  String get unlinkBody =>
      'ফোন বা ইমেইলে পাঠানো কোড দিয়ে এখনো সাইন ইন করতে পারবেন।';

  @override
  String get unlink => 'বিচ্ছিন্ন করুন';

  @override
  String unlinked(String provider) {
    return '$provider বিচ্ছিন্ন হয়েছে';
  }

  @override
  String get devicesHelp =>
      'অ্যাপে সাইন-ইন করা ফোন ও কম্পিউটার সাইন-ইন থাকে, যতক্ষণ না আপনি এখান থেকে বা ওয়েব ড্যাশবোর্ড থেকে সাইন আউট করেন।';

  @override
  String thisDevice(String name) {
    return '$name (এই ডিভাইস)';
  }

  @override
  String appVersionShort(String version) {
    return 'অ্যাপ $version';
  }

  @override
  String activeAgo(String ago) {
    return 'সক্রিয় $ago';
  }

  @override
  String signOutDeviceTitle(String name) {
    return '$name থেকে সাইন আউট করবেন?';
  }

  @override
  String get thisDeviceLower => 'এই ডিভাইস';

  @override
  String get deviceSignedOut => 'ডিভাইস সাইন আউট হয়েছে';

  @override
  String get noCategoriesYet => 'এখনো কোনো ক্যাটাগরি নেই';

  @override
  String get categoryCreated => 'ক্যাটাগরি যোগ হয়েছে';

  @override
  String get noCategoryMatches => 'এই নামে কোনো ক্যাটাগরি নেই';

  @override
  String get searchCategories => 'ক্যাটাগরি খুঁজুন';

  @override
  String categoriesSelectedCount(String count) {
    return '$countটি বাছাই করা';
  }

  @override
  String moreCount(String count) {
    return 'আরও $countটি';
  }

  @override
  String itemsCountPlain(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি পণ্য';
  }

  @override
  String get showItems => 'পণ্য দেখুন';

  @override
  String get rename => 'নাম বদলান';

  @override
  String get noItemsInCategory => 'এই ক্যাটাগরিতে কোনো পণ্য নেই';

  @override
  String get deleteCategoryBody => 'পণ্যে ব্যবহৃত ক্যাটাগরি মোছা যায় না।';

  @override
  String get categoryDeleted => 'ক্যাটাগরি মুছে ফেলা হয়েছে';

  @override
  String get newCategory => 'নতুন ক্যাটাগরি';

  @override
  String get renameCategory => 'ক্যাটাগরির নাম বদলান';

  @override
  String get noUnitsYet => 'এখনো কোনো একক নেই';

  @override
  String get noUnitsHelp => 'পিস (pcs), বক্স, কেজি (kg)-এর মতো একক যোগ করুন।';

  @override
  String unitUsage(String short, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$short · $countStringটি পণ্যে ব্যবহৃত';
  }

  @override
  String get unitDeleted => 'একক মুছে ফেলা হয়েছে';

  @override
  String get newUnit => 'নতুন একক';

  @override
  String get editUnit => 'একক এডিট';

  @override
  String get fullName => 'পুরো নাম';

  @override
  String get unitFullHint => 'পিস';

  @override
  String get shortName => 'সংক্ষিপ্ত নাম';

  @override
  String get max10Chars => 'সর্বোচ্চ ১০ অক্ষর';

  @override
  String get itemFormFields => 'পণ্য ফর্মের ঘর';

  @override
  String get serialNumberTracking => 'সিরিয়াল নম্বর ট্র্যাকিং';

  @override
  String get wholesalePrice => 'পাইকারি দাম';

  @override
  String get taxRate => 'ট্যাক্সের হার';

  @override
  String get enableWarranty => 'ওয়ারেন্টি চালু করুন';

  @override
  String get printWarrantyOnInvoice => 'মেমোতে ওয়ারেন্টি প্রিন্ট';

  @override
  String get customPeriod => 'নিজস্ব মেয়াদ';

  @override
  String customFieldsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'নিজস্ব ঘর ($countString/৮)';
  }

  @override
  String get newCustomField => 'নতুন নিজস্ব ঘর';

  @override
  String get editCustomField => 'নিজস্ব ঘর এডিট';

  @override
  String get customFieldType => 'ধরন';

  @override
  String get fieldTypeText => 'লেখা';

  @override
  String get fieldTypeNumber => 'সংখ্যা';

  @override
  String get fieldTypeOption => 'অপশন';

  @override
  String get fieldOptions => 'অপশনগুলো';

  @override
  String get addOption => 'অপশন যোগ করুন';

  @override
  String get optionsHint => 'যেমন: সবুজ, লাল, সাদা, কালো';

  @override
  String get optionNeeded => 'অন্তত একটি অপশন যোগ করুন';

  @override
  String removeOption(String option) {
    return '$option সরান';
  }

  @override
  String notAnOption(String value) {
    return 'আগে ছিল \"$value\", যা অপশনের মধ্যে নেই';
  }

  @override
  String get enterNumber => 'একটি সংখ্যা লিখুন';

  @override
  String get fieldName => 'ঘরের নাম';

  @override
  String get fieldNameHint => 'যেমন: রং, মডেল';

  @override
  String get fieldNamesUnique => 'ঘরের নাম আলাদা হতে হবে';

  @override
  String get printedOnInvoice => 'মেমোতে প্রিন্ট হয়';

  @override
  String get notPrinted => 'প্রিন্ট হয় না';

  @override
  String get max3Printed => 'মেমোতে সর্বোচ্চ ৩টি ঘর প্রিন্ট করা যায়';

  @override
  String get settingsSaved => 'সেটিংস সেভ হয়েছে';

  @override
  String get invoiceSettingsTitle => 'মেমো সেটিংস';

  @override
  String get invoiceSettingsHelp =>
      'আপনার মেমো কীভাবে প্রিন্ট হবে। ওয়েব আর অ্যাপ একই সেটিংস পড়ে, তাই দুই জায়গাতেই একই রকম দেখাবে।';

  @override
  String get invoicePaper => 'কাগজ';

  @override
  String get invoiceDocumentName => 'ডকুমেন্টের নাম';

  @override
  String get docTitleInvoice => 'মেমো';

  @override
  String get docTitleCashMemo => 'ক্যাশ মেমো';

  @override
  String get docTitleBoth => 'মেমো / ক্যাশ মেমো';

  @override
  String get storeContactSection => 'দোকানের যোগাযোগ';

  @override
  String get storeContactHelp =>
      'দোকানের নামের নিচে ছাপা হবে। খালি রাখলে কিছুই ছাপা হবে না।';

  @override
  String get invoiceShowsSection => 'মেমোতে যা দেখাবে';

  @override
  String get showStoreLogo => 'দোকানের লোগো';

  @override
  String get showCustomerPhoneLabel => 'ক্রেতার ফোন';

  @override
  String get showCustomerAddressLabel => 'ক্রেতার ঠিকানা';

  @override
  String get showInvoiceBarcode => 'মেমো বারকোড';

  @override
  String get showAmountInWordsLabel => 'কথায় টাকার পরিমাণ';

  @override
  String get showPaidStamp => 'পরিশোধ / বাকি সিল';

  @override
  String get showSignatureLines => 'স্বাক্ষরের ঘর';

  @override
  String get showTotalQuantityLabel => 'মোট পরিমাণ';

  @override
  String get invoiceNotesSection => 'প্রতিটি মেমোতে ছাপা হবে';

  @override
  String get invoiceTermsLabel => 'শর্তাবলি';

  @override
  String get invoiceTermsHint => 'বিক্রিত পণ্য ফেরত নেওয়া হয় না।';

  @override
  String get invoiceFooterLabel => 'নিচের নোট';

  @override
  String get invoiceFooterHint => 'আপনার কেনাকাটার জন্য ধন্যবাদ।';

  @override
  String get previewInvoice => 'প্রিভিউ';

  @override
  String get addUsualUnits => 'প্রচলিত ইউনিটগুলো যোগ করুন';

  @override
  String get addUsualUnitsHelp =>
      'বেশিরভাগ দোকানে যে ইউনিটগুলো লাগে সেগুলো যোগ হবে: পিস, বক্স, কেজি, লিটার, মিটার ও আরও।';

  @override
  String unitsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countটি ইউনিট যোগ হয়েছে',
      one: '১টি ইউনিট যোগ হয়েছে',
    );
    return '$_temp0';
  }

  @override
  String get unitsAlreadyThere => 'এই ইউনিটগুলো আগে থেকেই আছে';

  @override
  String get additionalItem => 'অতিরিক্ত পণ্য';

  @override
  String get editAdditionalItem => 'অতিরিক্ত পণ্য এডিট';

  @override
  String get additionalItemHelp =>
      'পণ্যের তালিকায় নেই এমন কিছুর জন্য, যেমন মেরামত বা ডেলিভারি চার্জ। শুধু এই বিলে থাকবে, স্টকে কোনো পরিবর্তন হবে না।';

  @override
  String get additionalItemAdd => 'কার্টে যোগ করুন';

  @override
  String get additionalItemBadge => 'অতিরিক্ত';

  @override
  String get enterPrice => 'দাম লিখুন';

  @override
  String get saveToItems => 'পণ্যের তালিকায় সেভ করুন';

  @override
  String get saveToItemsHelp =>
      'তালিকায় রাখলে আবার বিক্রি করতে পারবেন, স্টকের হিসাবও থাকবে।';

  @override
  String addTypedToCart(String name) {
    return '\"$name\" কার্টে যোগ করুন';
  }

  @override
  String get addTypedToCartHelp =>
      'অতিরিক্ত পণ্য হিসেবে, পণ্যের তালিকায় সেভ না করে';

  @override
  String savedToItemsLinked(String name) {
    return '$name এখন পণ্যের তালিকায় আছে, এই বিক্রিতেও সেটিই যুক্ত হলো';
  }

  @override
  String get alreadyInItems => 'পণ্যের তালিকায় আগে থেকেই আছে';

  @override
  String get useItem => 'এটি নিন';

  @override
  String useItemHint(String name) {
    return 'এর বদলে $name কার্টে নিন';
  }

  @override
  String get saveSettings => 'সেটিংস সেভ করুন';

  @override
  String get customWarranty => 'নিজস্ব ওয়ারেন্টি';

  @override
  String get label => 'নাম';

  @override
  String get customWarrantyHint => '১৮ মাস';

  @override
  String get days => 'দিন';

  @override
  String get customFields => 'নিজস্ব ঘর';

  @override
  String get codeInUse => 'কোডটি ইতিমধ্যে ব্যবহৃত';

  @override
  String get scanSerialNumbers => 'সিরিয়াল নম্বর স্ক্যান';

  @override
  String get serialExists => 'সিরিয়াল আগে থেকেই আছে';

  @override
  String get enterConversion =>
      'কতটি দ্বিতীয় একক মিলে একটি প্রধান একক হয় লিখুন';

  @override
  String get itemUpdated => 'পণ্য আপডেট হয়েছে';

  @override
  String get itemCreated => 'পণ্য তৈরি হয়েছে';

  @override
  String get editItem => 'পণ্য এডিট';

  @override
  String get newProduct => 'নতুন পণ্য';

  @override
  String get newService => 'নতুন সার্ভিস';

  @override
  String get product => 'পণ্য';

  @override
  String get service => 'সার্ভিস';

  @override
  String get itemNameRequired => 'পণ্যের নাম আবশ্যক';

  @override
  String get itemCodeBarcode => 'পণ্যের কোড / বারকোড';

  @override
  String get scanBarcode => 'বারকোড স্ক্যান';

  @override
  String get minQty => 'কমপক্ষে পরিমাণ';

  @override
  String get unitField => 'একক';

  @override
  String get none => 'কোনোটি নয়';

  @override
  String get secondaryUnit => 'দ্বিতীয় একক';

  @override
  String conversionQuestion(String primary, String secondary) {
    return '১ $primary = কতটি $secondary?';
  }

  @override
  String get manageUnits => 'একক ব্যবস্থাপনা';

  @override
  String get newLabel => 'নতুন';

  @override
  String get trackStock => 'স্টক ট্র্যাক করুন';

  @override
  String get trackSerialNumbers => 'সিরিয়াল নম্বর ট্র্যাক করুন';

  @override
  String get trackSerialHelp =>
      'প্রতি এককে IMEI / সিরিয়াল; স্টক = হাতে থাকা সিরিয়াল';

  @override
  String get openingStock => 'শুরুর স্টক';

  @override
  String get openingStockHelp => 'এটি বদলালে বর্তমান স্টকও বদলাবে';

  @override
  String get lowStockAlertAt => 'স্টক কম সতর্কতা';

  @override
  String get enterStockIn => 'যে এককে স্টক লিখবেন';

  @override
  String serialsInStockCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'স্টকে সিরিয়াল নম্বর ($countString)';
  }

  @override
  String get scanOrTypeSerials =>
      'প্রতিটি এককের সিরিয়াল নম্বর স্ক্যান করুন বা লিখুন।';

  @override
  String soldSerialsKept(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি বিক্রিত সিরিয়াল স্বয়ংক্রিয়ভাবে থাকবে।';
  }

  @override
  String get defaultWarranty => 'ডিফল্ট ওয়ারেন্টি';

  @override
  String get visibility => 'দৃশ্যমানতা';

  @override
  String get errTimeout =>
      'সার্ভার সাড়া দিতে দেরি করছে। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।';

  @override
  String get errOffline => 'আপনি অফলাইনে আছেন অথবা সার্ভারে পৌঁছানো যাচ্ছে না।';

  @override
  String get errCancelled => 'অনুরোধ বাতিল হয়েছে';

  @override
  String get errSecureConnection => 'নিরাপদ সংযোগ ব্যর্থ হয়েছে।';

  @override
  String get errServer => 'সার্ভারে সমস্যা। আবার চেষ্টা করুন।';

  @override
  String get errSignInAgain => 'আবার সাইন ইন করুন।';

  @override
  String get errUploadFailed => 'আপলোড ব্যর্থ হয়েছে। আবার চেষ্টা করুন।';

  @override
  String get selectParty => 'পার্টি বেছে নিন';

  @override
  String get selectItem => 'পণ্য বেছে নিন';

  @override
  String get noPartiesFound => 'কোনো পার্টি পাওয়া যায়নি';

  @override
  String get scanItem => 'পণ্য স্ক্যান';

  @override
  String get nameOrCode => 'নাম বা কোড';

  @override
  String get noItemsYet => 'এখনো কোনো পণ্য নেই';

  @override
  String noMatchFor(String query) {
    return '\"$query\"-এর সাথে কিছু মেলেনি';
  }

  @override
  String stockQuantity(String quantity) {
    return 'স্টক $quantity';
  }

  @override
  String get pageNotFound => 'পাতা পাওয়া যায়নি';

  @override
  String get todaysSales => 'আজকের বিক্রি';

  @override
  String get seeAll => 'সব দেখুন';

  @override
  String get liveStatus => 'লাইভ';

  @override
  String get quickActionsTitle => 'দ্রুত কাজ';

  @override
  String get settled => 'হিসাব মিটেছে';

  @override
  String get featureFastPos => 'সেকেন্ডে বিক্রি';

  @override
  String get featureOffline => 'অফলাইনেও চলে';

  @override
  String get featureLive => 'সব ডিভাইসে লাইভ';

  @override
  String serverUnreachable(String ago) {
    return 'সার্ভারে পৌঁছানো যাচ্ছে না · $ago এর তথ্য দেখানো হচ্ছে';
  }

  @override
  String get updateCheck => 'আপডেট খুঁজুন';

  @override
  String get updateChecking => 'আপডেট খোঁজা হচ্ছে…';

  @override
  String get updateUpToDate => 'আপনার অ্যাপ সর্বশেষ সংস্করণে আছে';

  @override
  String updateUpToDateBody(String version) {
    return 'My Store $version সর্বশেষ সংস্করণ।';
  }

  @override
  String updateVersionSize(String version, String size) {
    return 'সংস্করণ $version · $size';
  }

  @override
  String get updateWhatsNew => 'নতুন যা আছে';

  @override
  String get updateDownloadInstall => 'ডাউনলোড ও ইনস্টল করুন';

  @override
  String get updateDownloading => 'আপডেট ডাউনলোড হচ্ছে…';

  @override
  String updateProgress(String done, String total) {
    return '$total-এর মধ্যে $done';
  }

  @override
  String get updateResume => 'ডাউনলোড আবার শুরু করুন';

  @override
  String get updateVerifying => 'ডাউনলোড যাচাই করা হচ্ছে…';

  @override
  String get updateInstall => 'আপডেট ইনস্টল করুন';

  @override
  String get updateInstallHint =>
      'Android আপনাকে নিশ্চিত করতে বলবে। আপনার তথ্য সার্ভারে নিরাপদ থাকবে।';

  @override
  String get updateReady => 'ইনস্টলের জন্য তৈরি';

  @override
  String get updateInstallSteps =>
      'Android নিশ্চিত করতে বলবে: আপডেট চাপুন, ইনস্টল হয়ে গেলে খুলুন চাপুন। আপনার তথ্য সার্ভারে নিরাপদ থাকবে।';

  @override
  String get updateNewVersion => 'নতুন সংস্করণ';

  @override
  String get updateStepDownload => 'ডাউনলোড';

  @override
  String get updateStepCheck => 'যাচাই';

  @override
  String get updateStepInstall => 'ইনস্টল';

  @override
  String get close => 'বন্ধ করুন';

  @override
  String get updateInstalling => 'Android ইনস্টলারে আপডেট শেষ করুন।';

  @override
  String get updatePermissionTitle => 'My Store-কে আপডেট ইনস্টলের অনুমতি দিন';

  @override
  String get updatePermissionBody =>
      'Android-এ একবার অনুমতি দিতে হবে: My Store-এর জন্য \"এই উৎস থেকে অনুমতি দিন\" চালু করে এখানে ফিরে আসুন।';

  @override
  String get updateOpenSettings => 'সেটিংস খুলুন';

  @override
  String get updateFailedNetwork =>
      'ডাউনলোড থেমে গেছে। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।';

  @override
  String get updateFailedServer =>
      'আপডেট সার্ভারে পৌঁছানো যায়নি। একটু পরে আবার চেষ্টা করুন।';

  @override
  String get updateFailedStorage => 'আপডেটের জন্য এই ফোনে যথেষ্ট জায়গা নেই।';

  @override
  String get updateFailedCorrupted =>
      'ডাউনলোড করা ফাইলটি ত্রুটিপূর্ণ ছিল, তাই মুছে ফেলা হয়েছে। আবার চেষ্টা করুন।';

  @override
  String get updateFailedUntrusted =>
      'এই আপডেটটি My Store-এর স্বাক্ষর করা নয়, তাই ইনস্টল না করে মুছে ফেলা হয়েছে।';

  @override
  String get updateFailedInstaller => 'Android ইনস্টলার খোলা যায়নি।';

  @override
  String get updateManagedByStore =>
      'My Store-এর এই কপি Google Play থেকে আপডেট পায়।';

  @override
  String get updateInstallStepsWindows =>
      'My Store বন্ধ হয়ে আপডেট ইনস্টল করবে, তারপর নিজেই আবার খুলবে। আপনার তথ্য সার্ভারে নিরাপদ থাকবে।';

  @override
  String get updateInstallingWindows =>
      'আপডেট ইনস্টল হচ্ছে। My Store কিছুক্ষণের মধ্যে আবার খুলবে।';

  @override
  String get updateFailedInstallerWindows =>
      'Windows ইনস্টলার চালু করা যায়নি।';

  @override
  String get updateFailedStorageWindows =>
      'আপডেটের জন্য এই কম্পিউটারে যথেষ্ট জায়গা নেই।';

  @override
  String get updateDownloadInstaller => 'এর বদলে ইনস্টলার ডাউনলোড করুন';

  @override
  String get updateRequiredShort => 'আবশ্যক আপডেট';

  @override
  String get googleSignInNotConfigured =>
      'অ্যাপের এই সংস্করণে Google সাইন-ইন এখনও চালু হয়নি। এর বদলে ইমেইল কোড দিয়ে সাইন ইন করুন।';

  @override
  String get pasteCode => 'কোড পেস্ট করুন';

  @override
  String get noCodeOnClipboard =>
      'ক্লিপবোর্ডে ৬ সংখ্যার কোড নেই। আগে ইমেইল থেকে কোডটি কপি করুন।';

  @override
  String get scanFromPhoto => 'ছবি থেকে স্ক্যান';

  @override
  String get noBarcodeInPhoto =>
      'ছবিতে কোনো বারকোড পাওয়া যায়নি। লেবেলের আরও কাছ থেকে পরিষ্কার ছবি তুলুন।';

  @override
  String get photoScanUnsupported => 'এই ডিভাইসে ছবি থেকে কোড পড়া যায় না।';

  @override
  String codesInPhoto(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি কোড পাওয়া গেছে — একটি বেছে নিন';
  }

  @override
  String get readingPhoto => 'ছবি পড়া হচ্ছে…';

  @override
  String get scannerGesturesHint =>
      'ফোকাসের জন্য ট্যাপ · জুমের জন্য পিঞ্চ করুন';

  @override
  String get zoomIn => 'জুম ইন';

  @override
  String get zoomOut => 'জুম আউট';

  @override
  String get autoZoom => 'অটো';

  @override
  String get resetZoom => 'রিসেট';

  @override
  String get cameraPermissionDenied =>
      'ক্যামেরার অনুমতি বন্ধ। সেটিংস থেকে চালু করুন, অথবা ছবি থেকে স্ক্যান করুন।';

  @override
  String get cameraUnavailable =>
      'ক্যামেরা চালু হয়নি। এর বদলে ছবি থেকে স্ক্যান করতে পারেন।';

  @override
  String allSalesLoaded(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'সব $countStringটি বিক্রি দেখানো হয়েছে';
  }

  @override
  String noSalesInRange(String range) {
    return 'কোনো বিক্রি নেই · $range';
  }

  @override
  String get showAllTime => 'সব সময়ের বিক্রি দেখুন';

  @override
  String get methodBanglaQr => 'বাংলা QR';

  @override
  String get transactionId => 'ট্রানজেকশন আইডি';

  @override
  String transactionIdFor(String method) {
    return '$method ট্রানজেকশন আইডি';
  }

  @override
  String get transactionIdHint => 'যেমন 9JH4K2L1MN';

  @override
  String get payForSales => 'কোন বিক্রির টাকা নিচ্ছেন?';

  @override
  String get payForPurchases => 'কোন কেনার টাকা দিচ্ছেন?';

  @override
  String payAllDue(String amount) {
    return 'সব বাকি · $amount';
  }

  @override
  String allocationSummary(String amount, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি মেমোতে $amount';
  }

  @override
  String advanceRemainder(String amount) {
    return '$amount অগ্রিম থাকবে';
  }

  @override
  String invoiceTotalPaid(String total, String paid) {
    return 'মোট $total · পরিশোধ $paid';
  }

  @override
  String get raiseAmountToApply => 'এখানে জমা করতে টাকার পরিমাণ বাড়ান';

  @override
  String get appliedTo => 'যেখানে জমা হয়েছে';

  @override
  String get advanceNotApplied => 'অগ্রিম (কোনো মেমোতে নয়)';

  @override
  String get paymentHistory => 'পেমেন্টের ইতিহাস';

  @override
  String get paidAtSale => 'বিক্রির সময়';

  @override
  String get paidAtPurchase => 'কেনার সময়';

  @override
  String get noPaymentYet => 'এখনো কোনো পেমেন্ট নেই';

  @override
  String ofPaymentAmount(String amount) {
    return '$amount-এর মধ্যে';
  }

  @override
  String get scanWithReaderHint =>
      'USB বা ব্লুটুথ বারকোড রিডার দিয়ে স্ক্যান করুন, অথবা কোড লিখে Enter চাপুন।';

  @override
  String get typeOrScanCode => 'বারকোড, সিরিয়াল বা IMEI';

  @override
  String get useCode => 'কোডটি নিন';

  @override
  String get pdfInvoiceTitle => 'মেমো';

  @override
  String get pdfCashMemoTitle => 'ক্যাশ মেমো';

  @override
  String get pdfTerms => 'শর্তাবলি';

  @override
  String get pdfPurchaseTitle => 'কেনা বিল';

  @override
  String get pdfSalesReturnTitle => 'বিক্রি ফেরত';

  @override
  String get pdfPurchaseReturnTitle => 'কেনা ফেরত';

  @override
  String get pdfInvoiceNo => 'মেমো নং';

  @override
  String get pdfDueDate => 'পরিশোধের শেষ তারিখ';

  @override
  String get pdfDescription => 'বিবরণ';

  @override
  String get pdfQty => 'পরিমাণ';

  @override
  String get pdfRate => 'দর';

  @override
  String get pdfLineAmount => 'টাকা';

  @override
  String get pdfGrandTotal => 'সর্বমোট';

  @override
  String get pdfReceivedAmount => 'জমা';

  @override
  String get pdfPaidAmount => 'পরিশোধ';

  @override
  String get pdfInWords => 'কথায়';

  @override
  String pdfTakaOnly(String words) {
    return '$words টাকা মাত্র';
  }

  @override
  String pdfTakaPaisaOnly(String taka, String paisa) {
    return '$taka টাকা $paisa পয়সা মাত্র';
  }

  @override
  String get pdfPaymentMethod => 'পেমেন্ট মাধ্যম';

  @override
  String get pdfSerialNo => 'সিরিয়াল';

  @override
  String get pdfTotalQty => 'মোট পরিমাণ';

  @override
  String get pdfCustomerSignature => 'ক্রেতার স্বাক্ষর';

  @override
  String get pdfSupplierSignature => 'সরবরাহকারীর স্বাক্ষর';

  @override
  String get pdfAuthorizedSignature => 'অনুমোদিত স্বাক্ষর';

  @override
  String get pdfThanksShopping => 'আমাদের সাথে কেনাকাটার জন্য ধন্যবাদ!';

  @override
  String get pdfThanks => 'ধন্যবাদ!';

  @override
  String pdfPageOf(String page, String pages) {
    return 'পৃষ্ঠা $page/$pages';
  }

  @override
  String get pdfMemoNo => 'নং';

  @override
  String get pdfSl => 'ক্রঃ';

  @override
  String get pdfPaisa => 'পঃ';

  @override
  String get pdfItemAndSerial => 'পণ্য ও IMEI / সিরিয়াল';

  @override
  String pdfValidUntil(String date) {
    return '$date পর্যন্ত';
  }

  @override
  String get pdfWarrantyCard => 'ওয়ারেন্টি কার্ড';

  @override
  String get pdfCutAndKeep => 'কেটে রাখুন';

  @override
  String get pdfScanToCheck => 'স্ক্যান করে মেমো যাচাই করুন';

  @override
  String pdfProprietor(String name) {
    return 'প্রোঃ $name';
  }

  @override
  String get pdfMoneyReceipt => 'মানি রিসিপ্ট';

  @override
  String get pdfPaymentVoucher => 'পেমেন্ট ভাউচার';

  @override
  String get pdfReceivedFrom => 'প্রদানকারী';

  @override
  String get pdfPaidTo => 'প্রাপক';

  @override
  String get pdfAccountStatement => 'হিসাব বিবরণী';

  @override
  String get pdfBalanceDueToUs => 'আমাদের পাওনা';

  @override
  String get pdfBalanceWeOwe => 'আমাদের দেনা';

  @override
  String get pdfAdvanceBalance => 'অগ্রিম ব্যালান্স';

  @override
  String pdfStatementNote(String time) {
    return 'সাম্প্রতিক লেনদেন দেখানো হয়েছে। ব্যালান্স $time অনুযায়ী।';
  }

  @override
  String get pdfReturn => 'ফেরত';

  @override
  String get warrantyService => 'ওয়ারেন্টি সার্ভিস';

  @override
  String get warrantyClaims => 'ওয়ারেন্টি ক্লেইম';

  @override
  String get newClaim => 'নতুন ক্লেইম';

  @override
  String get startClaim => 'ক্লেইম শুরু করুন';

  @override
  String claimRef(String number) {
    return 'ক্লেইম $number';
  }

  @override
  String get noClaimsYet => 'এখনো কোনো ওয়ারেন্টি ক্লেইম নেই';

  @override
  String get claimsEmptyHint =>
      'ওয়ারেন্টি দেখতে ও ক্লেইম শুরু করতে সিরিয়াল স্ক্যান করুন।';

  @override
  String claimOpened(String number) {
    return 'ক্লেইম $number খোলা হয়েছে';
  }

  @override
  String get claimsDisabled => 'আইটেম সেটিংসে ওয়ারেন্টি ক্লেইম বন্ধ আছে।';

  @override
  String get warrantyOff => 'ওয়ারেন্টি বন্ধ আছে';

  @override
  String get warrantyOffHelp =>
      'ওয়ারেন্টি যাচাই, ক্লেইম নেওয়া ও ওয়ারেন্টি স্টক দেখতে পণ্যের সেটিংসে ওয়ারেন্টি চালু করুন।';

  @override
  String get filterOpen => 'চলমান';

  @override
  String get filterAwaitingStock => 'স্টকের অপেক্ষায়';

  @override
  String get filterReady => 'দেওয়ার জন্য তৈরি';

  @override
  String get filterWithSupplier => 'মহাজনের কাছে';

  @override
  String get filterClosed => 'শেষ হয়েছে';

  @override
  String get statusOpen => 'চলমান';

  @override
  String get statusInRepair => 'মেরামতে';

  @override
  String get statusAwaitingStock => 'স্টকের অপেক্ষায়';

  @override
  String get statusWithSupplier => 'মহাজনের কাছে';

  @override
  String get statusReadyForHandover => 'দেওয়ার জন্য তৈরি';

  @override
  String get statusResolved => 'সমাধান হয়েছে';

  @override
  String get statusReplaced => 'বদলে দেওয়া হয়েছে';

  @override
  String get statusRepaired => 'মেরামত হয়েছে';

  @override
  String get statusRefunded => 'টাকা ফেরত';

  @override
  String get statusReturned => 'ফেরত হয়েছে';

  @override
  String get statusPartlyReturned => 'আংশিক ফেরত';

  @override
  String get statusExchanged => 'বদল হয়েছে';

  @override
  String get statusPartlyExchanged => 'আংশিক বদল';

  @override
  String returnedAmount(String amount) {
    return 'ফেরত $amount';
  }

  @override
  String get coverage => 'ওয়ারেন্টি অবস্থা';

  @override
  String get coverageInWarranty => 'ওয়ারেন্টির ভিতরে';

  @override
  String get coverageOutOfWarranty => 'ওয়ারেন্টির মেয়াদ শেষ';

  @override
  String get coverageNone => 'ওয়ারেন্টি নেই';

  @override
  String coveredDaysLeft(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'ওয়ারেন্টির $countString দিন বাকি';
  }

  @override
  String warrantyEndedDaysAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'ওয়ারেন্টি $countString দিন আগে শেষ হয়েছে';
  }

  @override
  String get soldWithoutWarranty => 'ওয়ারেন্টি ছাড়া বিক্রি হয়েছে';

  @override
  String get findTheUnit => 'পণ্যটি খুঁজুন';

  @override
  String get claimLookupHint => 'সিরিয়াল, মেমো, ফোন বা নাম';

  @override
  String get unitNotFound => 'এই সিরিয়াল, মেমো, ফোন বা নামে কিছু পাওয়া যায়নি।';

  @override
  String get selectTheUnit => 'পণ্যটি বেছে নিন';

  @override
  String get theUnit => 'পণ্যটি';

  @override
  String get problemReported => 'কাস্টমার যে সমস্যা বলেছে (ঐচ্ছিক)';

  @override
  String get problemHint => '২ মাস পর চালু হচ্ছে না';

  @override
  String get accessories => 'সাথে যা এসেছে';

  @override
  String get accessoriesHint => 'বক্স, চার্জার, ক্যাবল';

  @override
  String get priorityLabel => 'অগ্রাধিকার';

  @override
  String get priorityNormal => 'সাধারণ';

  @override
  String get priorityHigh => 'আগে দরকার';

  @override
  String get acceptOutsideWarranty => 'ওয়ারেন্টি ছাড়াই গ্রহণ করুন';

  @override
  String get overrideReason => 'কেন গ্রহণ করছেন?';

  @override
  String get overrideManagerOnly =>
      'ওয়ারেন্টির বাইরের ক্লেইম কেবল মালিক বা ম্যানেজার গ্রহণ করতে পারেন।';

  @override
  String get openClaimAction => 'ক্লেইম খুলুন';

  @override
  String get replaceNow => 'এখনই বদলে দিন';

  @override
  String get queueForStock => 'স্টকের জন্য অপেক্ষা';

  @override
  String get handOverNow => 'এখন দিয়ে দিন';

  @override
  String get sendToSupplier => 'মহাজনের কাছে পাঠান';

  @override
  String get startRepair => 'মেরামতে পাঠান';

  @override
  String get completeRepair => 'মেরামত শেষ';

  @override
  String get refundClaim => 'টাকা ফেরত';

  @override
  String get rejectClaim => 'নেওয়া হবে না';

  @override
  String get cancelClaim => 'ক্লেইম বাতিল';

  @override
  String get deleteClaim => 'ক্লেইম মুছুন';

  @override
  String get claimActions => 'ক্লেইমের কাজ';

  @override
  String get replacement => 'বদলি পণ্য';

  @override
  String get replacementUnit => 'যে ইউনিট দেওয়া হবে';

  @override
  String get anyUnit => 'যেকোনো ইউনিট';

  @override
  String availableNow(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'এখন $countStringটি আছে';
  }

  @override
  String reservedForClaims(String count) {
    return '$count ক্লেইমের জন্য রাখা';
  }

  @override
  String waitingAhead(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'আগে $countStringটি ক্লেইম অপেক্ষায়';
  }

  @override
  String get noStockQueueInstead =>
      'খালি স্টক নেই। ক্লেইমটি অপেক্ষায় থাকবে, স্টক এলেই দোকান জানতে পারবে।';

  @override
  String get stockArrivedHandOver => 'স্টক এসেছে — কাস্টমারকে দিয়ে দিন।';

  @override
  String get promisedDate => 'যেদিন দেওয়ার কথা';

  @override
  String promisedOn(String date) {
    return '$date দেওয়ার কথা';
  }

  @override
  String get handedOver => 'দিয়ে দেওয়া হয়েছে';

  @override
  String replacedWith(String item) {
    return '$item দিয়ে বদলে দেওয়া হয়েছে';
  }

  @override
  String replacementWarrantyLeft(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'বদলি পণ্যে ওয়ারেন্টি $countString দিন থাকবে';
  }

  @override
  String get supplierClaimRef => 'মহাজন ক্লেইম রেফারেন্স';

  @override
  String get expectedBack => 'ফেরত আসার সম্ভাব্য দিন';

  @override
  String sentToSupplierOn(String date) {
    return '$date মহাজনের কাছে পাঠানো হয়েছে';
  }

  @override
  String get pickSupplier => 'মহাজন বেছে নিন';

  @override
  String get repairCost => 'মেরামত খরচ';

  @override
  String get claimTimeline => 'ইতিহাস';

  @override
  String get addNote => 'নোট যোগ করুন';

  @override
  String get noteAdded => 'নোট যোগ হয়েছে';

  @override
  String get rejectReasonLabel => 'কাস্টমারকে যে কারণ বলবেন';

  @override
  String get refundAmountLabel => 'ফেরতের পরিমাণ';

  @override
  String get refundAsCredit => 'ব্যালেন্সে জমা';

  @override
  String get refundInCash => 'ক্যাশ দিন';

  @override
  String get claimResolved => 'ক্লেইম সমাধান হয়েছে';

  @override
  String get claimQueued => 'ক্লেইমটি স্টকের অপেক্ষায়';

  @override
  String get claimSentToSupplier => 'মহাজনের কাছে পাঠানো হয়েছে';

  @override
  String get claimRejectedMsg => 'নেওয়া হয়নি, লিখে রাখা হলো';

  @override
  String get claimCancelledMsg => 'ক্লেইম বাতিল হয়েছে';

  @override
  String get replacementHandedOver => 'বদলি পণ্য দিয়ে দেওয়া হয়েছে';

  @override
  String get readyToHandOver => 'দেওয়ার জন্য তৈরি';

  @override
  String get overdueLabel => 'সময় পেরিয়েছে';

  @override
  String claimsReadyCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি দেওয়ার জন্য তৈরি';
  }

  @override
  String claimsAwaitingCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি স্টকের অপেক্ষায়';
  }

  @override
  String get warrantyQueueCard => 'ওয়ারেন্টি সার্ভিস';

  @override
  String openClaimsFor(String item) {
    return '$item-এর চলমান ক্লেইম';
  }

  @override
  String get deleteClaimConfirm => 'এই ক্লেইমটি মুছে ফেলবেন?';

  @override
  String get deleteClaimWarning =>
      'ক্লেইমটি যা করেছিল সব বাতিল হবে: বদলে দেওয়া পণ্য আবার স্টকে ফিরবে এবং ফেরত দেওয়া টাকা আবার কাস্টমারের হিসাবে যোগ হবে। ইতিহাসও মুছে যাবে।';

  @override
  String get refresh => 'রিফ্রেশ';

  @override
  String get claimDeleted => 'ক্লেইম মুছে ফেলা হয়েছে';

  @override
  String get refundOnly => 'টাকা ফেরত';

  @override
  String get exchangeInstead => 'বদল';

  @override
  String get itemsTakenInstead => 'বদলে যা নিচ্ছে';

  @override
  String get addExchangeItem => 'পণ্য যোগ করুন';

  @override
  String get creditForReturn => 'ফেরত পণ্যের মূল্য';

  @override
  String get newGoods => 'নতুন পণ্যের মূল্য';

  @override
  String get customerPays => 'কাস্টমার দেবে';

  @override
  String get storeOwes => 'দোকান দেবে';

  @override
  String get collectedNow => 'এখন নেওয়া হলো';

  @override
  String get recordExchange => 'বদল সেভ করুন';

  @override
  String get exchangeRecorded => 'বদল সেভ হয়েছে';

  @override
  String get exchangeNeedsItems =>
      'কাস্টমার বদলে যা নিচ্ছে, অন্তত একটি পণ্য যোগ করুন।';

  @override
  String get howIsRefundPaid => 'ফেরত কীভাবে দেওয়া হচ্ছে?';

  @override
  String get exchangeInvoice => 'বদলের মেমো';

  @override
  String get afterSales => 'ফেরত, বদল ও ক্লেইম';

  @override
  String get returnTypeRefund => 'টাকা ফেরত';

  @override
  String get returnTypeExchange => 'বদল';

  @override
  String get returnTypeWarranty => 'ওয়ারেন্টি';

  @override
  String get priceLabel => 'দাম';

  @override
  String openClaimRow(String number) {
    return 'ক্লেইম $number';
  }

  @override
  String get startClaimForLine => 'ওয়ারেন্টি ক্লেইম';

  @override
  String get replacementFromSupplier => 'বদলি পণ্য';

  @override
  String get receiveReplacement => 'বদলি পণ্য গ্রহণ';

  @override
  String get replacementReceived => 'বদলি পণ্য এসেছে';

  @override
  String get unitsReceived => 'যতটি এসেছে';

  @override
  String get awaitingReplacement => 'মহাজনের অপেক্ষায়';

  @override
  String get replacementPurchase => 'বদলির পারচেজ';

  @override
  String get sentToSupplier => 'মহাজনের কাছে পাঠানো হয়েছে';

  @override
  String get freeReplacementHint =>
      'ফ্রি বদলিতে খরচ শূন্য; মহাজন টাকা নিলে তখনই খরচ দিন।';

  @override
  String get noSerialsYet => 'এখনও কোনো সিরিয়াল নেই';

  @override
  String get editSerial => 'সিরিয়াল সম্পাদনা';

  @override
  String get serialNumbersLabel => 'সিরিয়াল নম্বর';

  @override
  String get overrideReasonNeeded =>
      'ওয়ারেন্টির বাইরে কেন গ্রহণ করছেন, লিখুন।';

  @override
  String get claimNextStep => 'এরপর কী হবে?';

  @override
  String get decideLater => 'পরে ঠিক করব';

  @override
  String get refundAmountHint =>
      'খালি রাখলে পণ্যটির জন্য দেওয়া দামই ফেরত যাবে।';

  @override
  String get claimSlip => 'ক্লেইম স্লিপ';

  @override
  String get pdfClaimSlipTitle => 'ওয়ারেন্টি ক্লেইম';

  @override
  String get pdfHandoverSlipTitle => 'ওয়ারেন্টি বদলি';

  @override
  String get pdfUnitReceived => 'জমা নেওয়া পণ্য';

  @override
  String get pdfUnitHandedOver => 'বদলে দেওয়া পণ্য';

  @override
  String get pdfWarrantyUntil => 'ওয়ারেন্টি আছে';

  @override
  String get pdfClaimSlipNote => 'স্লিপটি রেখে দিন; পণ্য নিতে এলে সাথে আনবেন।';

  @override
  String get pdfHandoverNote =>
      'উপরের তারিখ পর্যন্ত বদলি পণ্যে ওয়ারেন্টি আছে। স্লিপটি মেমোর সাথে রাখুন।';

  @override
  String get pdfExchangeSlipTitle => 'বদলের স্লিপ';

  @override
  String get pdfOriginalInvoice => 'মূল মেমো';

  @override
  String get pdfItemsReturned => 'ফেরত দেওয়া পণ্য';

  @override
  String get pdfItemsTaken => 'বদলে নেওয়া পণ্য';

  @override
  String get pdfEvenExchange => 'সমান বদল';

  @override
  String get exchangeDifferenceLabel => 'পার্থক্য';

  @override
  String get pdfLeftOnAccount => 'হিসাবে বাকি';

  @override
  String get pdfKeptAsCredit =>
      'পার্থক্যের টাকা কাস্টমারের হিসাবে জমা রাখা হয়েছে।';

  @override
  String get pdfExchangeSlipNote =>
      'ফেরত পণ্যের দাম উপরের হিসাবে ধরা হয়েছে। স্লিপটি নতুন মেমোর সাথে রাখুন।';

  @override
  String get exchangeSlip => 'বদলের স্লিপ';

  @override
  String get openWarrantyClaims => 'চলমান ওয়ারেন্টি ক্লেইম';

  @override
  String openClaimsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি চলমান ক্লেইম';
  }

  @override
  String get returnsAndClaims => 'ফেরত ও ক্লেইম';

  @override
  String get noReturnsOrClaims => 'এখনো কোনো ফেরত বা ওয়ারেন্টি ক্লেইম নেই।';

  @override
  String tookInstead(String items) {
    return 'বদলে নিয়েছে $items';
  }

  @override
  String olderNotShown(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'আরও $countStringটি পুরোনো দেখানো হয়নি';
  }

  @override
  String get withThisSupplier => 'এই মহাজনের কাছে';

  @override
  String get unitsAtSupplier => 'মহাজনের কাছে';

  @override
  String get recoveryRate => 'ফেরত পাওয়ার হার';

  @override
  String recoveredOfDue(String recovered, String due) {
    return 'ফেরত আসার কথা $dueটির মধ্যে $recoveredটি এসেছে';
  }

  @override
  String get nothingDueBackYet => 'এখনো কিছু ফেরত আসার সময় হয়নি';

  @override
  String get nothingWithSupplier => 'এই মুহূর্তে এই মহাজনের কাছে কিছু নেই';

  @override
  String sentOn(String date) {
    return '$date পাঠানো হয়েছে';
  }

  @override
  String expectedOn(String date) {
    return '$date আসার কথা';
  }

  @override
  String get noExpectedDate => 'তারিখ দেওয়া হয়নি';

  @override
  String daysLate(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString দিন দেরি';
  }

  @override
  String get statusAwaitingReplacement => 'বদলির অপেক্ষায়';

  @override
  String get noReturnsAwaitingReplacement => 'মহাজনের কাছে কিছুই অপেক্ষায় নেই';

  @override
  String deleteSaleReturnsToo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'এর $countStringটি ফেরতও বাতিল হবে: ফেরত নেওয়া পণ্য আবার স্টক থেকে বাদ যাবে এবং ফেরতের টাকা আবার কাস্টমারের হিসাবে যোগ হবে।',
    );
    return '$_temp0';
  }

  @override
  String deleteSaleClaimsToo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'এর $countStringটি ওয়ারেন্টি ক্লেইমও মুছে যাবে: বদলে দেওয়া পণ্য আবার স্টকে ফিরবে এবং ফেরত দেওয়া টাকা আবার কাস্টমারের হিসাবে যোগ হবে।',
    );
    return '$_temp0';
  }

  @override
  String deleteSaleSupplierUnits(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$countStringটি পণ্য মহাজনের কাছে চলে গেছে, তাই সেগুলো আর স্টকে ফিরবে না — আপনার হাতে আছে তাদের পাঠানো বদলি পণ্য, যা নিজের কেনার হিসাবেই থাকবে।',
    );
    return '$_temp0';
  }

  @override
  String get warrantyStock => 'ওয়ারেন্টি স্টক';

  @override
  String get warrantyStockSubtitle => 'মহাজনের কাছে বদলের অপেক্ষায় থাকা পণ্য';

  @override
  String get warrantyStockSearchHint => 'পণ্য, মহাজন, সিরিয়াল, ক্লেইম বা কেনা';

  @override
  String get noWarrantyStock => 'ট্র্যাক করার মতো ওয়ারেন্টি পণ্য নেই';

  @override
  String get warrantyStockEmptyHint =>
      'কাস্টমারকে নিজের স্টক থেকে বদলে দিলে সে যে পণ্যটি ফেরত দেয় সেটি এখানে অপেক্ষমাণ হিসেবে আসবে। মহাজনের কাছে পাঠান, তাদের বদলি পণ্য সরাসরি আপনার স্টকে যোগ হবে।';

  @override
  String get filterPending => 'অপেক্ষমাণ';

  @override
  String get filterCompleted => 'সম্পন্ন';

  @override
  String get atTheSupplier => 'মহাজনের কাছে';

  @override
  String get supplierTicket => 'মহাজন টিকিট';

  @override
  String get turnaround => 'সময় লেগেছে';

  @override
  String get waitingCustomer => 'অপেক্ষমাণ কাস্টমার';

  @override
  String get openReturn => 'ফেরত দেখুন';

  @override
  String waitingFor(String name) {
    return '$name-এর জন্য';
  }

  @override
  String supplierRecoveryRate(String rate, String suppliers) {
    return 'ফেরত পাওয়ার কথা এমন পণ্যের $rate% ফিরে এসেছে · এখন $suppliers জন মহাজনের কাছে পণ্য আছে';
  }

  @override
  String openClaim(String claimNumber) {
    return '$claimNumber দেখুন';
  }

  @override
  String get filterAtSupplier => 'মহাজনের কাছে';

  @override
  String get inYourShop => 'আপনার দোকানে';

  @override
  String get whereIsIt => 'কোথায় আছে';

  @override
  String get inHandSince => 'হাতে আছে';

  @override
  String get sendToSupplierHint =>
      'এই পণ্যটি বদলের জন্য মহাজনের কাছে পাঠান। তারা যে বদলি পণ্য পাঠাবে সেটি আপনার স্টকে যোগ হবে।';

  @override
  String get stepPendingHint =>
      'পণ্যটি আপনার কাছে আছে। বদলের জন্য মহাজনের কাছে পাঠান।';

  @override
  String get stepSentHint => 'মহাজনের কাছে আছে। বদলি পণ্য এলে গ্রহণ করুন।';

  @override
  String get stepCompletedHint =>
      'সম্পন্ন — মহাজনের বদলি পণ্য আপনার স্টকে আছে।';

  @override
  String get newSerialNumbers => 'নতুন সিরিয়াল নম্বর';

  @override
  String get receiveAddsToStock => 'এই পণ্যগুলো আপনার স্টকে যোগ হবে।';

  @override
  String get unitLeftBehindHint =>
      'কাস্টমার যে পণ্যটি ফেরত দিয়েছে সেটি আপনার কাছে আছে। বদলের জন্য মহাজনের কাছে পাঠান, তাদের বদলি পণ্য আপনার স্টকে যোগ হবে।';

  @override
  String get openWarrantyStock => 'ওয়ারেন্টি স্টক দেখুন';

  @override
  String get allSerialNumbers => 'সব সিরিয়াল নম্বর';

  @override
  String get serialInStock => 'স্টকে আছে';

  @override
  String get serialSold => 'বিক্রি হয়েছে';

  @override
  String get serialDefective => 'নষ্ট';

  @override
  String get serialReplaced => 'বদলানো হয়েছে';

  @override
  String get serialScrapped => 'বাতিল';

  @override
  String get costOptional => 'খরচ (ঐচ্ছিক)';

  @override
  String soldOn(String date) {
    return '$date-এ বিক্রি';
  }

  @override
  String allSerialsWithOthers(String total, String others) {
    return 'সব $totalটি সিরিয়াল · $othersটি স্টকে নেই';
  }

  @override
  String get stockDoesNotMatchSerials => 'স্টক সংখ্যা সিরিয়ালের সাথে মিলছে না';

  @override
  String get recountStock => 'স্টক আবার গুনুন';

  @override
  String get stockCorrected => 'স্টক ঠিক করা হয়েছে';

  @override
  String stockMismatchDetail(String stock, String serials) {
    return 'কার্ডে $stock দেখাচ্ছে, কিন্তু সিরিয়াল আছে এমন পণ্য মাত্র $serialsটি। একটি সিরিয়াল মানে একটি পণ্য, তাই আসলে $serialsটি বিক্রি করতে পারবেন।';
  }

  @override
  String setStockTo(String count) {
    return 'স্টক $count করুন';
  }

  @override
  String recountStockBody(String stock, String serials) {
    return 'সিরিয়াল নম্বর থেকে গুনে স্টক $stock থেকে $serials হবে। পরিবর্তনটি এই পণ্যের স্টক ইতিহাসে থাকবে।';
  }

  @override
  String get warrantyReplacement => 'ওয়ারেন্টি বদলি';

  @override
  String get aiVisualSearch => 'এআই ছবি সার্চ';

  @override
  String get aiVisualSearchBlurb =>
      'ছবি তুলে পণ্য খুঁজুন। একবার সেটআপ হলে ইন্টারনেট ছাড়াই কাজ করে।';

  @override
  String aiModelDownloadSize(String size) {
    return 'একবার $size ডাউনলোড হবে';
  }

  @override
  String get aiModelNeedsInternet =>
      'ডাউনলোডের জন্য ইন্টারনেট লাগবে। এরপর সার্চ অফলাইনেই চলবে।';

  @override
  String get aiDownloadModel => 'এআই মডেল ডাউনলোড করুন';

  @override
  String get aiResumeDownload => 'ডাউনলোড চালিয়ে যান';

  @override
  String get aiStatusNotInstalled => 'ইনস্টল করা নেই';

  @override
  String get aiStatusChecking => 'দেখা হচ্ছে…';

  @override
  String get aiStatusDownloading => 'ডাউনলোড হচ্ছে';

  @override
  String get aiStatusVerifying => 'যাচাই হচ্ছে';

  @override
  String get aiStatusInstalling => 'ইনস্টল হচ্ছে';

  @override
  String get aiStatusStarting => 'চালু হচ্ছে';

  @override
  String get aiStatusIndexing => 'পণ্যের ছবি প্রস্তুত হচ্ছে';

  @override
  String get aiStatusReady => 'তৈরি';

  @override
  String get aiStatusUpdateAvailable => 'আপডেট আছে';

  @override
  String get aiStatusFailed => 'ব্যর্থ';

  @override
  String aiDownloadProgress(String received, String total) {
    return '$total-এর মধ্যে $received';
  }

  @override
  String aiIndexProgress(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalStringটি ছবির মধ্যে $doneStringটি';
  }

  @override
  String aiIndexedPhotos(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি পণ্যের ছবি প্রস্তুত';
  }

  @override
  String aiIndexRemaining(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'আরও $countStringটি বাকি';
  }

  @override
  String aiIndexFailedPhotos(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি ছবি পড়া যায়নি';
  }

  @override
  String get aiKeepUsing =>
      'এটি চলার সময়েও অ্যাপ স্বাভাবিকভাবে ব্যবহার করতে পারবেন।';

  @override
  String get aiIndexDataNote => 'পণ্যের ছবি একবারই, ছোট আকারে ডাউনলোড হয়।';

  @override
  String get aiSearchOnline => 'সার্ভারে খুঁজুন';

  @override
  String get aiSearchOnDevice => 'এই ফোনেই খুঁজুন';

  @override
  String get aiNoMatchTitle => 'মিলে যাওয়া পণ্য নেই';

  @override
  String get aiNoMatchBody =>
      'এই দোকানের কোনো পণ্যের সাথে যথেষ্ট মিল পাওয়া যায়নি। অন্য দিক থেকে ছবি তুলুন, বা নাম বা কোড দিয়ে খুঁজুন।';

  @override
  String get aiNothingIndexed => 'কোনো পণ্যের ছবি প্রস্তুত নেই';

  @override
  String get aiNothingIndexedBody =>
      'পণ্যে ছবি যোগ করুন, প্রস্তুত করুন, তারপর ছবি দিয়েই পণ্য খুঁজে পাবেন।';

  @override
  String get aiIndexForOffline =>
      'ছবি দিয়ে খোঁজা এখনই কাজ করছে। ইন্টারনেট ছাড়াও ব্যবহার করতে এই ডিভাইসে ছবি প্রস্তুত করুন।';

  @override
  String get aiIndexNow => 'পণ্যের ছবি প্রস্তুত করুন';

  @override
  String get aiPauseIndexing => 'থামান';

  @override
  String get aiRebuildIndex => 'আবার প্রস্তুত করুন';

  @override
  String get aiUpdateModel => 'এআই মডেল আপডেট করুন';

  @override
  String get aiRemoveModel => 'এআই মডেল মুছে ফেলুন';

  @override
  String get aiRemoveModelConfirm =>
      'এআই মডেল মুছে ফেলবেন? ছবি দিয়ে খোঁজা আবার সার্ভারের মাধ্যমে হবে, আর পরে আবার ডাউনলোড করতে পারবেন।';

  @override
  String aiModelVersion(String version, String size) {
    return 'ভার্সন $version · $size';
  }

  @override
  String get aiFailedNetwork =>
      'ডাউনলোড থেমে গেছে। ইন্টারনেট দেখে আবার চেষ্টা করুন।';

  @override
  String get aiFailedServer => 'এআই মডেল আনা যায়নি। পরে আবার চেষ্টা করুন।';

  @override
  String get aiFailedManifest => 'এআই মডেলের সেটিংস পড়া যায়নি।';

  @override
  String get aiFailedStorage => 'এআই মডেলের জন্য ফোনে যথেষ্ট জায়গা নেই।';

  @override
  String get aiFailedCorrupted =>
      'ডাউনলোড করা ফাইলটি মেলেনি, তাই বাদ দেওয়া হয়েছে। আবার চেষ্টা করুন।';

  @override
  String get aiFailedRuntime => 'এই ফোনে এআই মডেলটি চলে না।';

  @override
  String get aiFailedPhoto => 'ছবিটি পড়া যায়নি। আবার তুলুন।';

  @override
  String get aiFailedSearch => 'খোঁজা শেষ হয়নি। আবার চেষ্টা করুন।';

  @override
  String get aiSearching => 'মিল খোঁজা হচ্ছে…';

  @override
  String get stockByOption => 'অপশন অনুযায়ী স্টক';

  @override
  String get countStockByOption => 'অপশন অনুযায়ী স্টক গণনা';

  @override
  String get countStockByOptionHelp =>
      'রঙ, সাইজ ইত্যাদির জন্য আলাদা স্টক রাখুন। আগে অপশন ফিল্ড বাছুন, তারপর এই পণ্যটি যে যে অপশনে আসে সেগুলো।';

  @override
  String get needOptionFieldFirst =>
      'আগে আইটেম সেটিংসে রঙের মতো একটি অপশন কাস্টম ফিল্ড যোগ করুন।';

  @override
  String optionsItemComesIn(String field) {
    return 'এই পণ্যটি যে $field-এ আসে';
  }

  @override
  String combinationsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countStringটি কম্বিনেশন',
      one: '১টি কম্বিনেশন',
    );
    return '$_temp0';
  }

  @override
  String chooseCombination(String fields) {
    return '$fields বাছুন';
  }

  @override
  String useCombination(String label) {
    return '$label নিন';
  }

  @override
  String get combinationLabel => 'কম্বিনেশন';

  @override
  String get chooseCombinationFirst => 'আগে কম্বিনেশন বাছুন';

  @override
  String shareOutStock(num total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'স্টকে থাকা $totalString সব কম্বিনেশনে ভাগ করে দিন।';
  }

  @override
  String stockLeftToPlace(num left) {
    final intl.NumberFormat leftNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String leftString = leftNumberFormat.format(left);

    return 'আরও $leftString বসাতে হবে';
  }

  @override
  String stockOverPlaced(num over) {
    final intl.NumberFormat overNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String overString = overNumberFormat.format(over);

    return 'পণ্যটিতে যা আছে তার চেয়ে $overString বেশি';
  }

  @override
  String get allStockPlaced => 'সব স্টক বসানো হয়েছে';

  @override
  String get serialCombinationsTitle => 'প্রতিটি ইউনিট কোন কম্বিনেশনের?';

  @override
  String serialsNeedCombination(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countStringটি সিরিয়ালের কম্বিনেশন বাকি',
      one: '১টি সিরিয়ালের কম্বিনেশন বাকি',
    );
    return '$_temp0';
  }

  @override
  String unassignedStockNote(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'স্টকে থাকা $countString এখনো কোনো কম্বিনেশনে নেই — স্টক অ্যাডজাস্ট করে বসিয়ে দিন।';
  }

  @override
  String onlyCombinationInStock(String amount, String label) {
    return '$label-এর স্টকে মাত্র $amount আছে';
  }

  @override
  String combinationOutOfStock(String label) {
    return '$label স্টকে নেই';
  }

  @override
  String serialIsCombination(String serial, String label) {
    return '$serial হলো $label';
  }

  @override
  String oneLinePerCombination(String fields) {
    return 'প্রতি কম্বিনেশনে একটি লাইন। অন্য $fields-এর জন্য নতুন লাইন যোগ করুন।';
  }

  @override
  String combinationPicked(String label) {
    return '$label বাছা হয়েছে';
  }

  @override
  String get smsSendTitle => 'বাকির রিমাইন্ডার পাঠান';

  @override
  String get smsSendButton => 'এসএমএস পাঠান';

  @override
  String get smsMessageLabel => 'মেসেজ';

  @override
  String smsTo(String phone) {
    return 'প্রাপক $phone';
  }

  @override
  String smsDueLine(String amount) {
    return 'বাকি $amount';
  }

  @override
  String smsCharacterCount(int count, int perPart) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat perPartNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String perPartString = perPartNumberFormat.format(perPart);

    return '$countString / $perPartString অক্ষর';
  }

  @override
  String smsPartCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি এসএমএস';
  }

  @override
  String get smsUnicodeBadge => 'ইউনিকোড';

  @override
  String smsUnicodeBecause(String character) {
    return '“$character” অক্ষরটি থাকায় মেসেজটি ইউনিকোড হয়েক্ষে, তাই প্রতি পার্টে ১৬০ নয়, ৭০ অক্ষর ধরেখ4';
  }

  @override
  String get smsBlockedPhoneMissing =>
      'এই কাস্টমারের কোনো ফোন নম্বর সেভ করা নেই।';

  @override
  String get smsBlockedPhoneInvalid =>
      'এই ফোন নম্বরটি সঠিক বাংলাদেশি মোবাইল নম্বর নয়।';

  @override
  String get smsBlockedNoDue => 'এই কাস্টমারকে জানানোর মতো কোনো বাকি নেই।';

  @override
  String get smsBlockedNotCustomer => 'এই মেসেজগুলো কেবল কাস্টমারকে পাঠানো হয়।';

  @override
  String get smsBlockedDisabled => 'এই দোকানের কাস্টমার এসএমএস বন্ধ করা আছে।';

  @override
  String get smsBlockedNotConfigured => 'সার্ভারে এখনো এসএমএস সেটআপ করা হয়নি।';

  @override
  String get smsAddPhoneAction => 'ফোন নম্বর যোগ করুন';

  @override
  String get smsOpenSettingsAction => 'এসএমএস সেটিংস খুলুন';

  @override
  String get smsSettingsTitle => 'কাস্টমার এসএমএস';

  @override
  String get smsSettingsHelp =>
      'আপনার কাস্টমারকে তাঁর বিল, পেমেন্ট আর বাকির কথা যেভাবে জানানো হয়। দোকানের নাম, কাস্টমারের নাম আর টাকার অঙ্ক পাঠানোর সময় বসিয়ে দেওয়া হয়।';

  @override
  String get smsNotConfiguredTitle => 'এখনো সেটআপ হয়নি';

  @override
  String get smsNotConfiguredBody =>
      'সার্ভারে এসএমএস গেটওয়ের কি দেওয়া নেই, তাই কিছু পাঠানো যাবে না। আপনার লেখা সেভ হয়ে আছে।';

  @override
  String get smsEnabledLabel => 'কাস্টমারকে এসএমএস পাঠানো';

  @override
  String get smsEnabledHelp =>
      'মূল স্থুয়ি। বন্ধ থাকলে নিচে যাই সেট করা হোক, কিছুই যাবে না।';

  @override
  String get smsDefaultLanguage => 'ডিফল্ট ভাষা';

  @override
  String smsTemplateFor(String language) {
    return '$language মেসেজ';
  }

  @override
  String get smsInsertHint => 'ট্যাপ করে বসান:';

  @override
  String get smsExampleLabel => 'উদাহরণ';

  @override
  String smsTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'মেসেজ $maxString অক্ষরের মধ্যে রাখুন।';
  }

  @override
  String get smsPlaceholderStore => 'আপনার দোকানের নাম';

  @override
  String get smsPlaceholderName => 'কাস্টমারের নাম';

  @override
  String get smsPlaceholderDue => 'বাকি টাকার পরিমাণ';

  @override
  String get smsPlaceholderDate => 'আজের তারিখ';

  @override
  String get smsPlaceholderStorePhone => 'মেমো সেটিংসের দোকানের ফোন';

  @override
  String get smsDueReminderSection => 'বাকির রিমাইন্ডার';

  @override
  String get smsNeverSent => 'এখনো কোনো রিমাইন্ডার পাঠানো হয়নি';

  @override
  String smsLastSent(String when) {
    return 'শেষ পাঠানো $when';
  }

  @override
  String smsLastFailed(String when) {
    return '$when শেষ বার পাঠাতে ব্যর্থ হয়েছে';
  }

  @override
  String smsHistoryLink(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি রিমাইন্ডার পাঠানো হয়েছে';
  }

  @override
  String get smsHistoryTitle => 'পাঠানো রিমাইন্ডার';

  @override
  String get smsStatusSent => 'পাঠানো হয়েছে';

  @override
  String get smsStatusSimulated => 'পরীক্ষা';

  @override
  String get smsStatusFailed => 'ব্যর্থ';

  @override
  String get smsSent => 'রিমাইন্ডার পাঠানো হয়েছে';

  @override
  String get smsSimulated => 'পরীক্ষা মোড: আসলে কিছু পাঠানো হয়নি';

  @override
  String get smsSaleTitle => 'এই বিলের কথা কাস্টমারকে জানান';

  @override
  String get smsPaymentTitle => 'এই পেমেন্টের কথা কাস্টমারকে জানান';

  @override
  String get smsTellCustomer => 'কাস্টমারকে এসএমএস করুন';

  @override
  String get smsPaidLine => 'সম্পূর্ণ পরিশোধিত';

  @override
  String get smsEventsSection => 'কোন মেসেজ পাঠাবেন';

  @override
  String get smsEventsDisabledNote =>
      'এগুলো ব্যবহার করতে উপরের এসএমএস পাঠানো চালু করুন।';

  @override
  String get smsEventDueReminder => 'বাকির রিমাইন্ডার';

  @override
  String get smsEventDueReminderHelp =>
      'বাকি আছে এমন কাস্টমারের পাতায় ট্যাপ করলে পাঠানো হয়।';

  @override
  String get smsEventSaleDue => 'বাকি রেখে বিক্রি';

  @override
  String get smsEventSaleDueHelp =>
      'বাকি রেখে বিক্রির পর অফার করা হয়: মোট, জমা, বাকি।';

  @override
  String get smsEventSalePaid => 'সম্পূর্ণ পরিশোধের রিসিপ্ট';

  @override
  String get smsEventSalePaidHelp =>
      'বাকি নেই এমন বিক্রির পর অফার হয়। প্রতিটি বিক্রিতে একটি এসএমএস খরচ হবে।';

  @override
  String get smsEventPayment => 'পেমেন্ট পেলে';

  @override
  String get smsEventPaymentHelp =>
      'টাকা নেওয়ার পর অফার হয়: কত নিলেন, কত বাকি আছে।';

  @override
  String get smsEditWording => 'মেসেজের লেখা বদলান';

  @override
  String get smsHideWording => 'লেখা লুকান';

  @override
  String get smsBlockedEventOff => 'এসএমএস সেটিংসে এই মেসেজটি বন্ধ আছে।';

  @override
  String get smsPlaceholderTotal => 'বিলের মোট';

  @override
  String get smsPlaceholderReceived => 'কাস্টমার যত জমা দিয়েছেন';

  @override
  String get smsPlaceholderInvoice => 'ইনভয়স নম্বর';

  @override
  String get smsPlaceholderReference => 'রিসিপ্ট বা রেফারেন্স নম্বর';

  @override
  String get salePaymentDate => 'পেমেন্টের তারিখ';

  @override
  String get salePaymentDateHelp => 'কাস্টমার পরে দিলে তারিখ নিয়ে রাখুন';

  @override
  String salePromisedOn(String when) {
    return '$when-এ দেওয়ার কথা';
  }

  @override
  String get salePromisedToPay => 'কাস্টমার দিতে চেয়েছেন';

  @override
  String get smsSaleHelp => 'মোট, জমা আর বাকি কত — জানিয়ে দেবে';

  @override
  String get smsSaleWithDateHelp =>
      'মোট, বাকি আর দেওয়ার দিন এখনই জানাবে; সেই দিনেও নিজে থেকে SMS যাবে';

  @override
  String get smsPaymentHelp => 'কত নিলেন আর কত বাকি — জানিয়ে দেবে';

  @override
  String get smsEventSaleDueDated => 'পেমেন্টের তারিখ সহ';

  @override
  String get notificationTitle => 'নোটিফিকেশন';

  @override
  String get notificationGone => 'এই নোটিফিকেশনটি আর নেই';

  @override
  String get notificationOpen => 'খুলুন';

  @override
  String get smsEventDueToday => 'আজ পেমেন্টের রিমাইন্ডার';

  @override
  String get smsEventDueTodayHelp =>
      'কাস্টমার যেদিন দেওয়ার কথা, সেদিন নিজে থেকেই যায় — প্রতি বিলে একবার';

  @override
  String get notificationSettingsTitle => 'নোটিফিকেশন';

  @override
  String get notificationsKindsSection => 'কী জানাতে হবে';

  @override
  String get notificationsQuietSection => 'নীরব সময়';

  @override
  String get notificationsPushToggle => 'ফোনে জানান';

  @override
  String get notificationsPushHelp => 'অ্যাপ বন্ধ থাকলেও খবর পৌঁছাবে।';

  @override
  String get notificationsKindOffForStore => 'পুরো দোকানের জন্য বন্ধ';

  @override
  String get notificationsQuietToggle => 'রাতে চুপ থাকুক';

  @override
  String get notificationsQuietHelp =>
      'এই সময়ে কিছু বাজবে না। তবে টাকা জমা হলে জানানো হবে।';

  @override
  String get notificationsQuietFrom => 'থেকে';

  @override
  String get notificationsQuietTo => 'পর্যন্ত';

  @override
  String get notificationsPushAskTitle => 'নোটিফিকেশন চালু করুন';

  @override
  String get notificationsPushAskBody =>
      'আজ কার পেমেন্ট পাওয়ার কথা, নতুন অর্ডার এল কি না, স্টক কমে গেল কি না — সব জেনে যান।';

  @override
  String get notificationsPushEnable => 'চালু করুন';

  @override
  String get notificationsPushOnTitle => 'নোটিফিকেশন চালু আছে';

  @override
  String get notificationsPushOnBody => 'এই ফোনে খবর পৌঁছাবে।';

  @override
  String get notificationsPushConnecting => 'ফোন যুক্ত হচ্ছে…';

  @override
  String get notificationsPushDeniedTitle => 'নোটিফিকেশন বন্ধ করা আছে';

  @override
  String get notificationsPushDeniedBody =>
      'ফোনের Settings → Notifications-এ গিয়ে My Store-এর জন্য আবার চালু করুন।';

  @override
  String get notificationsPushUnavailableTitle => 'নোটিফিকেশন পাওয়া যাচ্ছে না';

  @override
  String get notificationsPushNotSetUp =>
      'এই বিল্ডে নোটিফিকেশন সেবা সেট করা নেই, তাই খবর শুধু অ্যাপের ভিতরেই দেখাবে।';

  @override
  String get notificationsPushNoPlatform => 'এই ডিভাইসে পুশ নোটিফিকেশন আসে না।';

  @override
  String get notificationsStoreOffTitle => 'এই দোকানের জন্য বন্ধ';

  @override
  String get notificationsStoreOffBody =>
      'মালিক পুরো দোকানের নোটিফিকেশন বন্ধ রেখেছেন, তাই কিছু পাঠানো হচ্ছে না।';

  @override
  String get notificationsNoSchedulerTitle => 'রিমাইন্ডার চালু নেই';

  @override
  String get notificationsNoSchedulerBody =>
      'সার্ভারে শিডিউলার সেট করা নেই, তাই রিমাইন্ডার ও দিনের হিসাব আসবে না।';

  @override
  String get notifKindPaymentReminder => 'পেমেন্টের তাগিদ';

  @override
  String get notifKindPaymentReceived => 'পেমেন্ট জমা';

  @override
  String get notifKindOrderStatus => 'অনলাইন অর্ডার';

  @override
  String get notifKindLowStock => 'স্টক কম';

  @override
  String get notifKindSubscription => 'সাবস্ক্রিপশন';

  @override
  String get notifKindDailyReport => 'দিনের হিসাব';

  @override
  String get notifKindWeeklyReport => 'সপ্তাহের হিসাব';

  @override
  String get notifKindMonthlyReport => 'মাসিক হিসাব';

  @override
  String get notifKindWarranty => 'ওয়ারেন্টি ও সার্ভিস';

  @override
  String get notifKindBroadcast => 'দোকানের নোটিশ';

  @override
  String get notifKindCustom => 'অন্য রিমাইন্ডার';

  @override
  String get notifKindSystem => 'অ্যাপ যে সমস্যা ধরেছে';

  @override
  String get adminConsole => 'অ্যাডমিন কনসোল';

  @override
  String get adminConsoleHelp =>
      'এই প্ল্যাটফর্মের সব দোকান, ব্যবহারকারী ও ডিভাইস';

  @override
  String get adminPlatform => 'প্ল্যাটফর্ম';

  @override
  String get adminOverview => 'সারসংক্ষেপ';

  @override
  String get adminStores => 'দোকান';

  @override
  String get adminUsers => 'ব্যবহারকারী';

  @override
  String get adminAudit => 'অডিট লগ';

  @override
  String get adminAuditHelp => 'অ্যাডমিনরা কী বদলেছেন, কখন';

  @override
  String get adminSearchStores => 'দোকান খুঁজুন';

  @override
  String get adminSearchUsers => 'নাম বা ইমেইল';

  @override
  String adminNewThisWeek(String count) {
    return 'এই সপ্তাহে নতুন $count';
  }

  @override
  String get adminSalesToday => 'আজকের বিক্রি';

  @override
  String get adminSalesLast30 => '৩০ দিনের বিক্রি';

  @override
  String get adminDevicesSignedIn => 'ডিভাইস';

  @override
  String adminActiveToday(String count) {
    return 'আজ সক্রিয় $count';
  }

  @override
  String adminSuspendedCount(String count) {
    return '$count স্থগিত';
  }

  @override
  String adminWaitingCount(String count) {
    return '$count অপেক্ষমাণ';
  }

  @override
  String get adminOpenStore => 'এই দোকানে ঢুকুন';

  @override
  String get adminOpenStoreHelp => 'মালিকের মতো সব অ্যাক্সেস নিয়ে কাজ করুন';

  @override
  String adminOpenStoreTitle(String store) {
    return '$store-এ অ্যাডমিন হিসেবে ঢুকবেন?';
  }

  @override
  String get adminOpenStoreBody =>
      'আপনি এই দোকানের সদস্য নন। সেখানে যা বদলাবেন তা তাদের আসল তথ্য, এবং তা রেকর্ড হয়।';

  @override
  String adminAccessBanner(String store) {
    return 'অ্যাডমিন অ্যাক্সেস: $store';
  }

  @override
  String get adminAccessBannerHelp => 'আপনি এই দোকানের সদস্য নন';

  @override
  String get adminExitStore => 'বেরিয়ে যান';

  @override
  String get adminLeftStore => 'দোকান থেকে বেরিয়ে এসেছেন';

  @override
  String get adminOwnerLabel => 'মালিক';

  @override
  String get adminNoOwner => 'মালিক নেই';

  @override
  String get adminEditStore => 'দোকান সম্পাদনা';

  @override
  String get adminStoreUpdated => 'দোকান হালনাগাদ হয়েছে';

  @override
  String get adminDeleteStore => 'এই দোকান মুছুন';

  @override
  String get adminDeleteStoreBody =>
      'পণ্য, মেমো, পার্টি, রিপোর্ট ও সদস্য সব মুছে যাবে। এটি ফেরানো যাবে না।';

  @override
  String get adminStoreDeleted => 'দোকান মুছে ফেলা হয়েছে';

  @override
  String adminLastSale(String date) {
    return 'শেষ বিক্রি $date';
  }

  @override
  String get adminNoSales => 'এখনও কোনো বিক্রি নেই';

  @override
  String adminCreatedOn(String date) {
    return 'তৈরি $date';
  }

  @override
  String adminStoresCount(String count) {
    return '$count দোকান';
  }

  @override
  String get adminStatMembers => 'সদস্য';

  @override
  String get adminStatProducts => 'পণ্য';

  @override
  String get adminStatParties => 'পার্টি';

  @override
  String get adminStatInvoices => 'মেমো';

  @override
  String get adminStatRevenue => 'আয়';

  @override
  String get adminStatApiKeys => 'এপিআই কী';

  @override
  String get adminPlatformAdmin => 'অ্যাডমিনিস্ট্রেটর';

  @override
  String get adminShopUser => 'দোকান ব্যবহারকারী';

  @override
  String get adminMakeAdmin => 'অ্যাডমিন বানান';

  @override
  String adminMakeAdminBody(String name) {
    return '$name এই প্ল্যাটফর্মের যেকোনো দোকান খুলতে, বদলাতে ও মুছতে পারবেন।';
  }

  @override
  String get adminRemoveAdmin => 'অ্যাডমিন সরান';

  @override
  String get adminRoleUpdated => 'ভূমিকা হালনাগাদ হয়েছে';

  @override
  String get adminSuspend => 'অ্যাকাউন্ট স্থগিত করুন';

  @override
  String get adminSuspendBody =>
      'সব জায়গা থেকে সাইন আউট হবে, আর আপনি ফেরত না আনা পর্যন্ত আবার ঢুকতে পারবে না।';

  @override
  String get adminSuspendReason => 'কারণ (ঐচ্ছিক)';

  @override
  String get adminSuspendDays => 'দিন (খালি = সীমা নেই)';

  @override
  String get adminSuspended => 'অ্যাকাউন্ট স্থগিত হয়েছে';

  @override
  String get adminRestore => 'অ্যাকাউন্ট ফেরান';

  @override
  String get adminRestored => 'অ্যাকাউন্ট ফেরানো হয়েছে';

  @override
  String adminSuspendedUntil(String date) {
    return '$date পর্যন্ত স্থগিত';
  }

  @override
  String get adminSuspendedLabel => 'স্থগিত';

  @override
  String get adminSignOutEverywhere => 'সব জায়গা থেকে সাইন আউট';

  @override
  String get adminSignOutEverywhereBody =>
      'এই অ্যাকাউন্টের সব ওয়েব সেশন ও অ্যাপ ডিভাইস বন্ধ হবে।';

  @override
  String get adminSignedOutEverywhere => 'সব জায়গা থেকে সাইন আউট হয়েছে';

  @override
  String adminSessionsActive(String count) {
    return '$countটি সক্রিয় সেশন';
  }

  @override
  String adminJoinedOn(String date) {
    return 'যোগ $date';
  }

  @override
  String get adminFilterAdmins => 'অ্যাডমিন';

  @override
  String get adminFilterSuspended => 'স্থগিত';

  @override
  String get adminSortNewest => 'নতুন আগে';

  @override
  String get adminSortName => 'নাম';

  @override
  String get adminSortMembers => 'সদস্য';

  @override
  String get adminNoStoresFound => 'কোনো দোকান পাওয়া যায়নি';

  @override
  String get adminNoUsersFound => 'কোনো ব্যবহারকারী পাওয়া যায়নি';

  @override
  String get adminNoEvents => 'এখনও কিছু রেকর্ড হয়নি';

  @override
  String get adminEmailNotVerified => 'ইমেইল যাচাই হয়নি';

  @override
  String get adminEventsAdmin => 'অ্যাডমিন';

  @override
  String get adminEventsSecurity => 'নিরাপত্তা';

  @override
  String get adminThisIsYou => 'এটি আপনি';

  @override
  String get purchaseSupplierHint => 'ঐচ্ছিক · কত টাকা বাকি তার হিসাব রাখে';

  @override
  String get addBillNo => 'বিল নং যোগ করুন';

  @override
  String billNoValue(String number) {
    return 'বিল $number';
  }

  @override
  String get purchaseEmpty => 'এখনও কোনো পণ্য নেই';

  @override
  String get purchaseEmptyHelp =>
      'যে পণ্যগুলো কিনছেন সেগুলো খুঁজুন বা স্ক্যান করুন।';

  @override
  String get purchaseEmptyHelpNoScan => 'যে পণ্যগুলো কিনছেন সেগুলো খুঁজুন।';

  @override
  String get addCost => 'কেনা দাম দিন';

  @override
  String itemsNeedSerials(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি পণ্যের সিরিয়াল নম্বর এখনও বাকি';
  }

  @override
  String itemsNeedQuantity(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countStringটি পণ্যের পরিমাণ দেওয়া হয়নি';
  }

  @override
  String get discountAndNotes => 'ছাড় ও নোট';

  @override
  String get scanItemBarcodes => 'পণ্যের বারকোড স্ক্যান করুন';

  @override
  String scanSerialsOnBill(String name) {
    return '$name যোগ হয়েছে। বিলে এর সিরিয়াল স্ক্যান করুন।';
  }

  @override
  String get planAndBilling => 'প্ল্যান ও বিলিং';

  @override
  String get planFree => 'ফ্রি';

  @override
  String get planBasic => 'বেসিক';

  @override
  String get planBusiness => 'বিজনেস';

  @override
  String get planPro => 'প্রো';

  @override
  String get planUnlimited => 'আনলিমিটেড';

  @override
  String get featureReturns => 'বিক্রি ও কেনা ফেরত';

  @override
  String get featureFullReports => 'সম্পূর্ণ রিপোর্ট ইতিহাস';

  @override
  String get featureCustomBranding => 'মেমোতে আপনার লোগো';

  @override
  String get featureAdvancedPricing => 'MRP, পাইকারি দাম ও ট্যাক্স';

  @override
  String get featureSms => 'কাস্টমারকে SMS';

  @override
  String get featureSerials => 'সিরিয়াল নম্বর ট্র্যাকিং';

  @override
  String get featureVariants => 'সাইজ, রং ও অন্যান্য অপশনে স্টক';

  @override
  String get featureCustomFields => 'কাস্টম আইটেম ফিল্ড';

  @override
  String get featureVisualSearch => 'ছবি দিয়ে আইটেম খোঁজা';

  @override
  String get featureWarranty => 'ওয়ারেন্টি ও সার্ভিস ক্লেইম';

  @override
  String get featureLoans => 'ঋণ';

  @override
  String get featureStaff => 'স্টাফ ও হাজিরা';

  @override
  String get featureCustomRoles => 'কাস্টম রোল';

  @override
  String get featureDuePromises => 'বাকির তারিখে দোকানকে জানানো';

  @override
  String get featureReportDigests => 'সপ্তাহ ও মাসের রিপোর্ট নোটিফিকেশন';

  @override
  String get featureOnlineStore => 'অনলাইন দোকান';

  @override
  String get featureApiKeys => 'API কী';

  @override
  String featureNeedsPlan(String feature, String plan) {
    return '$feature-এর জন্য $plan প্ল্যান লাগবে';
  }

  @override
  String get billingStatusTrial => 'ট্রায়াল';

  @override
  String get billingStatusActive => 'চালু';

  @override
  String get billingStatusGrace => 'অতিরিক্ত সময়';

  @override
  String get billingStatusEnded => 'শেষ';

  @override
  String get billingStatusCancelled => 'বাতিল';

  @override
  String get cycleMonthly => 'মাসিক';

  @override
  String get cycleYearly => 'বার্ষিক';

  @override
  String get cycleThreeYears => '৩ বছর';

  @override
  String get cycleNoEnd => 'মেয়াদহীন';

  @override
  String get cycleCustom => 'কাস্টম';

  @override
  String get paymentStatusPending => 'অপেক্ষমাণ';

  @override
  String get paymentStatusPaid => 'পরিশোধিত';

  @override
  String get paymentStatusReview => 'যাচাই চলছে';

  @override
  String get paymentStatusFailed => 'ব্যর্থ';

  @override
  String get paymentStatusCancelled => 'বাতিল';

  @override
  String get paymentStatusExpired => 'মেয়াদোত্তীর্ণ';

  @override
  String get paymentStatusRefunded => 'রিফান্ড হয়েছে';

  @override
  String smsPackName(String count) {
    return '$count SMS';
  }

  @override
  String planWithCycle(String plan, String cycle) {
    return '$plan, $cycle';
  }

  @override
  String get unlimitedLimit => 'আনলিমিটেড';

  @override
  String get planUpgradeTitle => 'প্ল্যান আপগ্রেড করুন';

  @override
  String get planUpgradeBody =>
      'এটি ব্যবহার করতে প্ল্যান আপগ্রেড করুন। আপনার আগের সব কিছু থাকবে।';

  @override
  String get seePlans => 'প্ল্যান দেখুন';

  @override
  String get askOwnerToUpgrade => 'প্ল্যান আপগ্রেড করতে দোকানের মালিককে বলুন।';

  @override
  String get planEndedTitle => 'আপনার প্ল্যানের মেয়াদ শেষ';

  @override
  String get planEndedBody =>
      'পেইড ফিচার বন্ধ; আপনার ডেটা নিরাপদ। চালু করতে রিনিউ করুন।';

  @override
  String planGraceTitle(String days) {
    return 'মেয়াদ শেষ: রিনিউ করতে $days দিন বাকি';
  }

  @override
  String get planGraceBody => 'সব ফিচার চালু রাখতে এখনই পেমেন্ট করুন';

  @override
  String trialDaysLeft(String plan, String days) {
    return '$plan ট্রায়াল: আর $days দিন';
  }

  @override
  String get trialBannerBody =>
      'ট্রায়ালের পরেও সব চালু রাখতে প্ল্যান বেছে নিন';

  @override
  String planEndsInDays(String plan, String days) {
    return '$plan আর $days দিনে শেষ হবে';
  }

  @override
  String get planRenewBody => 'কিছু যেন বন্ধ না হয়, এখনই রিনিউ করুন';

  @override
  String get choosePlan => 'প্ল্যান বেছে নিন';

  @override
  String get yearlySaving => '২ মাস ফ্রি';

  @override
  String get threeYearSaving => 'প্রায় ১১ মাস ফ্রি';

  @override
  String get bkashUnavailable =>
      'এখন bKash পেমেন্ট চালু নেই। পেমেন্টের জন্য সাপোর্টে যোগাযোগ করুন।';

  @override
  String get smsPacks => 'SMS প্যাক';

  @override
  String get smsPackHint => 'অতিরিক্ত SMS, মাসিকগুলো শেষ হলে খরচ হবে';

  @override
  String get noBillingPayments => 'এখনো কোনো পেমেন্ট নেই';

  @override
  String get unlimitedPlanBody => 'সব ফিচার চালু, কোনো সীমা বা মেয়াদ নেই।';

  @override
  String get currentPlan => 'বর্তমান প্ল্যান';

  @override
  String get planNeverEnds => 'মেয়াদ শেষ হয় না';

  @override
  String planLapsedLine(String plan) {
    return '$plan-এর মেয়াদ শেষ। পেইড ফিচার বন্ধ।';
  }

  @override
  String trialEndsOn(String date, String days) {
    return 'ট্রায়াল শেষ $date ($days দিন বাকি)';
  }

  @override
  String graceEndsOn(String date, String days) {
    return '$date পর্যন্ত পেইড ফিচার চালু থাকবে ($days দিন)';
  }

  @override
  String planActiveUntil(String date, String days) {
    return '$date পর্যন্ত চালু ($days দিন বাকি)';
  }

  @override
  String discountPercentOff(String percent) {
    return '$percent% ছাড়';
  }

  @override
  String discountAmountOff(String amount) {
    return '$amount ছাড়';
  }

  @override
  String get planUsage => 'ব্যবহার';

  @override
  String get smsThisMonth => 'এই মাসের SMS';

  @override
  String smsCreditsLeft(String count) {
    return '$countটি অতিরিক্ত SMS বাকি';
  }

  @override
  String usedOfLimit(String used, String limit) {
    return '$limit-এর মধ্যে $used';
  }

  @override
  String usedOfUnlimited(String used) {
    return '$used · সীমাহীন';
  }

  @override
  String get renewPlan => 'রিনিউ করুন';

  @override
  String choosePlanAction(String plan) {
    return '$plan নিন';
  }

  @override
  String switchToPlan(String plan) {
    return '$plan-এ যান';
  }

  @override
  String perMonthEquivalent(String amount) {
    return 'মাসে $amount';
  }

  @override
  String limitMembers(String count) {
    return '$count জন সদস্য';
  }

  @override
  String limitProducts(String count) {
    return '$countটি প্রোডাক্ট';
  }

  @override
  String limitSms(String count) {
    return 'মাসে $count SMS';
  }

  @override
  String everythingInPlus(String plan) {
    return '$plan-এর সব কিছু, সাথে:';
  }

  @override
  String get recommended => 'প্রস্তাবিত';

  @override
  String get bkashTrxId => 'bKash TrxID';

  @override
  String get bkashWallet => 'bKash ওয়ালেট';

  @override
  String get coversUntil => 'মেয়াদ পর্যন্ত';

  @override
  String get payWithBkash => 'bKash-এ পেমেন্ট করুন';

  @override
  String payWithBkashTitle(String amount) {
    return '$amount পরিশোধ করবেন?';
  }

  @override
  String payWithBkashBody(String item) {
    return '$item। পেমেন্টের জন্য bKash খুলবে; শেষ হলে এখানে ফিরে আসুন।';
  }

  @override
  String get planActivated => 'প্ল্যান চালু হয়েছে';

  @override
  String get couldNotOpenBkash => 'bKash খোলা যায়নি। আবার চেষ্টা করুন।';

  @override
  String get paymentReceivedBody => 'ধন্যবাদ। আপনার প্ল্যান আপডেট হয়েছে।';

  @override
  String get paymentInReview => 'পেমেন্টটি যাচাই করা হচ্ছে';

  @override
  String get paymentInReviewBody =>
      'bKash পেমেন্ট নিয়েছে, কিন্তু কিছু মেলেনি। আমরা যাচাই করে চালু করে দেব; আপনাকে আর কিছু করতে হবে না।';

  @override
  String get paymentFailed => 'পেমেন্ট সম্পন্ন হয়নি';

  @override
  String get paymentNotCharged =>
      'কোনো টাকা কাটা হয়নি। আবার চেষ্টা করতে পারেন।';

  @override
  String get paymentStillWaiting => 'এখনো bKash-এর অপেক্ষায়';

  @override
  String get paymentStillWaitingBody =>
      'পেমেন্ট করে থাকলে কয়েক মিনিটের মধ্যে প্ল্যান নিজে থেকেই আপডেট হবে। এটি বন্ধ করতে পারেন।';

  @override
  String get waitingForBkash => 'bKash-এর অপেক্ষায়';

  @override
  String get waitingForBkashBody =>
      'bKash-এ পেমেন্ট শেষ করুন। এটি নিজে থেকেই আপডেট হবে।';

  @override
  String bkashTrxIdValue(String trxId) {
    return 'TrxID: $trxId';
  }

  @override
  String get openBkashAgain => 'আবার bKash খুলুন';

  @override
  String get checkAgain => 'আবার দেখুন';

  @override
  String get adminBilling => 'বিলিং';

  @override
  String get adminBillingHelp => 'প্ল্যান, পেমেন্ট ও bKash যাচাই';

  @override
  String get adminBillingStoreHelp => 'প্ল্যান, ছাড়, SMS ও পেমেন্ট';

  @override
  String get adminPayments => 'পেমেন্ট';

  @override
  String get adminPaymentsToReview => 'যাচাই বাকি';

  @override
  String get adminPaymentsToReviewHelp =>
      'যে bKash পেমেন্ট মেলেনি; মার্চেন্ট পোর্টালে মিলিয়ে দেখুন';

  @override
  String get adminAllPayments => 'সব পেমেন্ট';

  @override
  String adminPaymentsWaiting(String count) {
    return '$countটি bKash-এর অপেক্ষায়';
  }

  @override
  String get adminStoresByPlan => 'প্ল্যান অনুযায়ী দোকান';

  @override
  String get adminNotStarted => 'এখনো খোলা হয়নি';

  @override
  String get adminNotStartedHelp =>
      'বিলিং চালুর পর খোলা হয়নি; প্রথমবার খুললে ট্রায়াল শুরু হবে';

  @override
  String get adminRecentPayments => 'সাম্প্রতিক পেমেন্ট';

  @override
  String get adminMonthlyRevenue => 'মাসিক আয়';

  @override
  String get adminMonthlyRevenueHelp => 'পেইড প্ল্যান, মাসপ্রতি';

  @override
  String get adminRevenue30 => 'গত ৩০ দিনে পাওয়া';

  @override
  String adminPaymentsCount(String count) {
    return '$countটি পেমেন্ট';
  }

  @override
  String adminPayingAndTrials(String paying, String trials) {
    return '$paying পেইড · $trials ট্রায়ালে';
  }

  @override
  String get adminEndingSoon => '৭ দিনে শেষ হচ্ছে';

  @override
  String get adminEndingSoonHelp => 'ট্রায়াল ও পেইড প্ল্যান';

  @override
  String get adminSearchPayments => 'দোকান, মেমো বা TrxID';

  @override
  String get adminVerifyWithBkash => 'bKash-এ যাচাই করুন';

  @override
  String get adminPaymentVerified => 'bKash-এ যাচাই হয়েছে';

  @override
  String get adminApprovePayment => 'অনুমোদন করে চালু করুন';

  @override
  String adminApprovePaymentTitle(String amount) {
    return '$amount অনুমোদন করবেন?';
  }

  @override
  String get adminApprovePaymentBody =>
      'bKash মার্চেন্ট পোর্টালে একই পরিমাণের এই লেনদেনটি খুঁজে পাওয়ার পরই অনুমোদন করুন। প্ল্যান বা SMS সঙ্গে সঙ্গে চালু হবে।';

  @override
  String get adminPaymentApproved => 'পেমেন্ট অনুমোদিত ও চালু হয়েছে';

  @override
  String get adminRefund => 'রিফান্ড';

  @override
  String adminRefundTitle(String amount) {
    return '$amount রিফান্ড';
  }

  @override
  String get adminRefundBkashHelp =>
      'টাকা পেমেন্টকারীর bKash ওয়ালেটে ফেরত যাবে। প্ল্যান বদলাবে না; দরকার হলে আলাদা করে বদলান।';

  @override
  String get adminRefundManualHelp =>
      'পেমেন্টটি রিফান্ড হিসেবে চিহ্নিত হবে। টাকা নিজে ফেরত দিন; প্ল্যান বদলাবে না।';

  @override
  String get adminRefundAmountInvalid =>
      'যা দেওয়া হয়েছে তার মধ্যে পরিমাণ লিখুন';

  @override
  String get adminReasonRequired => 'কারণ লিখুন';

  @override
  String get adminRefunded => 'রিফান্ড হয়েছে';

  @override
  String get adminOpenStoreBilling => 'দোকানের প্ল্যান খুলুন';

  @override
  String get adminPlanControls => 'পরিচালনা';

  @override
  String get adminChangePlan => 'প্ল্যান বদলান';

  @override
  String get adminChangePlanHelp =>
      'যেকোনো প্ল্যান, যেকোনো মেয়াদে, বা ট্রায়াল';

  @override
  String get adminMakeUnlimited => 'আনলিমিটেড করুন';

  @override
  String get adminMakeUnlimitedHelp =>
      'সব ফিচার, কোনো সীমা নেই, মেয়াদ শেষ হয় না';

  @override
  String get adminMakeUnlimitedTitle => 'এই দোকানকে আনলিমিটেড দেবেন?';

  @override
  String get adminMakeUnlimitedBody =>
      'সব ফিচার চালু হবে, কোনো সীমা বা মেয়াদ ছাড়া, যতক্ষণ না কোনো অ্যাডমিন বদলান।';

  @override
  String get adminExtend => 'দিন যোগ করুন';

  @override
  String adminEndsOn(String date) {
    return 'শেষ হবে $date';
  }

  @override
  String get adminDiscount => 'ছাড়';

  @override
  String get adminNoDiscount => 'নেই';

  @override
  String get adminUntilRemoved => 'সরানো পর্যন্ত';

  @override
  String adminUntilDate(String date) {
    return '$date পর্যন্ত';
  }

  @override
  String get adminSmsCredits => 'SMS ক্রেডিট';

  @override
  String get adminExtraSeats => 'অতিরিক্ত সদস্য';

  @override
  String adminExtraSeatsValue(String count) {
    return 'প্ল্যানের বাইরে $count জন';
  }

  @override
  String get adminExtraSeatsHelp =>
      'প্ল্যানের সীমার বাইরে যতজন সদস্য রাখা যাবে';

  @override
  String get adminRecordPayment => 'পেমেন্ট লিখুন';

  @override
  String get adminRecordPaymentHelp =>
      'হাতে নেওয়া ক্যাশ, ব্যাংক বা bKash; সঙ্গে সঙ্গে চালু হবে';

  @override
  String get adminNote => 'নোট';

  @override
  String get adminNoNote => 'শুধু অ্যাডমিনরা দেখেন';

  @override
  String get adminNoteHelp => 'শুধু অ্যাডমিনদের জন্য; দোকান এটি দেখে না';

  @override
  String get adminBillingHistory => 'প্ল্যানের ইতিহাস';

  @override
  String get adminNoBillingHistory => 'এখনো কোনো পরিবর্তন নেই';

  @override
  String get adminPlanUpdated => 'প্ল্যান আপডেট হয়েছে';

  @override
  String get adminDays => 'দিন';

  @override
  String adminDaysCount(String count) {
    return '$count দিন';
  }

  @override
  String get adminDaysHelp => 'মাইনাস সংখ্যা দিলে দিন কমবে';

  @override
  String get adminDaysInvalid => 'দিনের সংখ্যা লিখুন (৩৬৫০ পর্যন্ত)';

  @override
  String get adminDiscountRemoved => 'ছাড় সরানো হয়েছে';

  @override
  String get adminDiscountSaved => 'ছাড় সংরক্ষণ হয়েছে';

  @override
  String get adminSmsInvalid => 'SMS-এর সংখ্যা লিখুন';

  @override
  String get adminSmsToAdd => 'যোগ করার SMS';

  @override
  String get adminSmsToAddHelp => 'মাইনাস সংখ্যা দিলে ক্রেডিট কমবে';

  @override
  String get adminSmsCreditsSaved => 'SMS ক্রেডিট আপডেট হয়েছে';

  @override
  String get adminSeatsInvalid => '০ থেকে ৫০০ লিখুন';

  @override
  String get adminPaymentRecorded => 'পেমেন্ট লেখা হয়েছে';

  @override
  String get adminChooseEndDate => 'শেষের তারিখ বেছে নিন';

  @override
  String get adminUnlimitedHelp =>
      'সব ফিচার, কোনো সীমা নেই, মেয়াদও শেষ হয় না।';

  @override
  String get adminFreeHelp =>
      'ফ্রি প্ল্যানের মেয়াদ শেষ হয় না। পেইড ফিচার বন্ধ হবে, কিছুই মুছবে না।';

  @override
  String get adminAsTrial => 'ট্রায়াল হিসেবে';

  @override
  String get adminAsTrialHelp =>
      'দোকান এটিকে ট্রায়াল হিসেবে দেখবে, আপনার বেছে নেওয়া তারিখে শেষ হবে';

  @override
  String get adminOneCycle => 'এক মেয়াদ';

  @override
  String get adminUntilADate => 'নির্দিষ্ট তারিখ';

  @override
  String get adminEndDate => 'শেষের তারিখ';

  @override
  String get adminNoEndHelp =>
      'কোনো অ্যাডমিন না বদলানো পর্যন্ত প্ল্যানটি থাকবে।';

  @override
  String get adminDiscountInvalid =>
      'ছাড়ের পরিমাণ লিখুন (শতাংশ হলে ১০০ পর্যন্ত)';

  @override
  String get adminDiscountHelp =>
      'এই দোকানের প্রতিটি প্ল্যানের দাম থেকে কাটা হবে, শেষ হওয়া বা সরিয়ে দেওয়া পর্যন্ত।';

  @override
  String get adminPercentOff => 'শতাংশ ছাড়';

  @override
  String get adminAmountOff => 'টাকা ছাড়';

  @override
  String get adminPercent => 'শতাংশ';

  @override
  String get adminAmountOffEachPayment => 'প্রতি পেমেন্টে ছাড়ের টাকা';

  @override
  String get adminDiscountEnds => 'ছাড় শেষ হবে (ঐচ্ছিক)';

  @override
  String get adminRemoveDiscount => 'ছাড় সরান';

  @override
  String get adminAmountInvalid => 'পাওয়া টাকার পরিমাণ লিখুন';

  @override
  String get adminTrxRequired => 'bKash TrxID লিখুন';

  @override
  String get adminForPlan => 'প্ল্যান';

  @override
  String get adminAmountReceived => 'পাওয়া টাকা';

  @override
  String get adminMethodBank => 'ব্যাংক';

  @override
  String get adminMethodOther => 'অন্যান্য';

  @override
  String get adminReference => 'রেফারেন্স (ঐচ্ছিক)';

  @override
  String eventPlanChanged(String plan) {
    return 'প্ল্যান $plan করা হয়েছে';
  }

  @override
  String eventTrialStarted(String plan) {
    return '$plan ট্রায়াল শুরু';
  }

  @override
  String eventPaymentCompleted(String amount) {
    return '$amount পরিশোধ';
  }

  @override
  String eventSmsPack(String amount) {
    return '$amount-এ SMS প্যাক কেনা';
  }

  @override
  String eventPeriodExtended(String days) {
    return '$days দিন যোগ হয়েছে';
  }

  @override
  String get eventDiscountSet => 'ছাড় দেওয়া হয়েছে';

  @override
  String get eventDiscountCleared => 'ছাড় সরানো হয়েছে';

  @override
  String eventSmsCredits(String count) {
    return 'SMS ক্রেডিট $count পরিবর্তন';
  }

  @override
  String eventSeatsChanged(String count) {
    return 'অতিরিক্ত সদস্য $count জন করা হয়েছে';
  }

  @override
  String get eventPaymentReview => 'পেমেন্ট যাচাইয়ের জন্য রাখা হয়েছে';

  @override
  String get eventPaymentFailed => 'পেমেন্ট ব্যর্থ';

  @override
  String eventRefunded(String amount) {
    return '$amount রিফান্ড';
  }

  @override
  String eventExpired(String plan) {
    return '$plan শেষ হয়েছে';
  }

  @override
  String get branches => 'শাখা';

  @override
  String get branchesHint => 'অন্য জায়গার দোকানগুলো';

  @override
  String get mainStore => 'মূল দোকান';

  @override
  String get branchLabel => 'শাখা';

  @override
  String branchOf(String store) {
    return '$store-এর শাখা';
  }

  @override
  String get addBranch => 'শাখা যোগ করুন';

  @override
  String get linkStore => 'দোকান যুক্ত করুন';

  @override
  String get linkStoreHelp =>
      'আপনার চালানো আরেকটি দোকানকে এই দোকানের শাখা বানান';

  @override
  String get branchName => 'শাখার নাম';

  @override
  String get branchCode => 'সংক্ষিপ্ত কোড';

  @override
  String get branchCodeHelp => '২ থেকে ৬টি অক্ষর বা সংখ্যা, যেমন MIR';

  @override
  String get branchCodeInvalid => '২ থেকে ৬টি অক্ষর বা সংখ্যা দিন';

  @override
  String get copyFromMain => 'মূল দোকান থেকে নিন';

  @override
  String get copyItems => 'পণ্য ও দাম';

  @override
  String get copySettings => 'পণ্য, মেমো ও SMS সেটিংস';

  @override
  String get branchStockStartsZero =>
      'স্টক ০ থেকে শুরু হবে। কেনা বা শুরুর স্টক দিয়ে পূরণ করুন।';

  @override
  String get createBranch => 'শাখা তৈরি করুন';

  @override
  String branchCreated(String store) {
    return '$store তৈরি হয়েছে';
  }

  @override
  String branchCopiedItems(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countStringটি পণ্য কপি হয়েছে',
      zero: 'কোনো পণ্য কপি হয়নি',
    );
    return '$_temp0';
  }

  @override
  String get openStore => 'খুলুন';

  @override
  String get editBranch => 'শাখা সম্পাদনা';

  @override
  String get branchUpdated => 'শাখা আপডেট হয়েছে';

  @override
  String get unlinkBranch => 'আলাদা করুন';

  @override
  String unlinkBranchTitle(String store) {
    return '$store আলাদা করবেন?';
  }

  @override
  String get unlinkBranchBody =>
      'এটি আবার আলাদা দোকান হবে, এর সব বিক্রি, স্টক ও স্টাফ থেকে যাবে। এর জন্য আলাদা প্ল্যান লাগবে।';

  @override
  String get branchUnlinked => 'শাখা আলাদা করা হয়েছে';

  @override
  String storeLinked(int matched, int unmatched) {
    final intl.NumberFormat matchedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String matchedString = matchedNumberFormat.format(matched);
    final intl.NumberFormat unmatchedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String unmatchedString = unmatchedNumberFormat.format(unmatched);

    return 'যুক্ত হয়েছে। $matchedStringটি পণ্য মূল দোকানের সাথে মিলেছে, $unmatchedStringটি মেলেনি।';
  }

  @override
  String get pickStoreToLink => 'যে দোকান যুক্ত করবেন';

  @override
  String get noStoresToLink => 'যুক্ত করার মতো আপনার আর কোনো আলাদা দোকান নেই।';

  @override
  String branchesUsed(int used, int max) {
    final intl.NumberFormat usedNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String usedString = usedNumberFormat.format(used);
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'আপনার প্ল্যানে $maxStringটির মধ্যে $usedStringটি শাখা';
  }

  @override
  String get branchesNoLimit => 'আপনার প্ল্যানে শাখার কোনো সীমা নেই';

  @override
  String get noBranchesTitle => 'এখনো কোনো শাখা নেই';

  @override
  String get noBranchesMessage =>
      'অন্য জায়গায় দোকান খুলেছেন? শাখা হিসেবে যোগ করুন: এক লগইনে সব দোকান, প্রতিটির নিজের স্টক ও ক্যাশ।';

  @override
  String branchPlanNote(String store) {
    return '$store-এর প্ল্যান ব্যবহার করে';
  }

  @override
  String get notAMember => 'সদস্য নন';

  @override
  String get openNow => 'এখন খোলা';

  @override
  String get branchesOwnerOnly =>
      'শুধু মূল দোকানের মালিক শাখা যোগ বা পরিবর্তন করতে পারেন।';

  @override
  String get branchesNeedPlan =>
      'আপনার প্ল্যানে শাখা নেই। শাখা যোগ করতে প্ল্যান আপগ্রেড করুন।';

  @override
  String get linkThisStore => 'যুক্ত করুন';

  @override
  String get shopTypeElectronics => 'ইলেকট্রনিক্স ও মোবাইল';

  @override
  String get shopTypeElectronicsExamples => 'মোবাইল, টিভি, ফ্রিজ, ফ্যান';

  @override
  String get shopTypeGrocery => 'মুদি দোকান';

  @override
  String get shopTypeGroceryExamples => 'চাল, ডাল, তেল, সাবান';

  @override
  String get shopTypePharmacy => 'ওষুধের দোকান';

  @override
  String get shopTypePharmacyExamples => 'ট্যাবলেট, সিরাপ, সার্জিক্যাল';

  @override
  String get shopTypeConstruction => 'রড-সিমেন্ট';

  @override
  String get shopTypeConstructionExamples => 'রড, সিমেন্ট, বালু, ইট';

  @override
  String get shopTypeClothing => 'কাপড় ও জুতা';

  @override
  String get shopTypeClothingExamples => 'শার্ট, শাড়ি, প্যান্ট, জুতা';

  @override
  String get shopTypeOther => 'অন্যান্য দোকান';

  @override
  String get shopTypeOtherExamples => 'স্টেশনারি, কসমেটিকস, হার্ডওয়্যার';

  @override
  String get moduleSerial => 'IMEI ও সিরিয়াল নম্বর';

  @override
  String get moduleSerialDesc => 'প্রতিটি ফোন বা যন্ত্রের নম্বর ধরে কেনা-বেচা';

  @override
  String get moduleWarranty => 'ওয়ারেন্টি';

  @override
  String get moduleWarrantyDesc =>
      'কোন জিনিসের ওয়ারেন্টি কবে শেষ, ক্লেইম এক জায়গায়';

  @override
  String get moduleMrp => 'MRP (গায়ের দাম)';

  @override
  String get moduleMrpDesc => 'প্যাকেটের গায়ের দাম আলাদা রাখা';

  @override
  String get moduleWholesale => 'পাইকারি দাম';

  @override
  String get moduleWholesaleDesc => 'খুচরা আর পাইকারি দুই দাম';

  @override
  String get moduleVariants => 'রঙ, সাইজ বা মডেল';

  @override
  String get moduleVariantsDesc => 'একই পণ্যের রঙ-সাইজ অনুযায়ী আলাদা স্টক';

  @override
  String get modulePhotoSearch => 'ছবি তুলে পণ্য খোঁজা';

  @override
  String get modulePhotoSearchDesc => 'ক্যামেরায় পণ্যের ছবি তুললেই খুঁজে দেবে';

  @override
  String get moduleDualUnit => 'দুই একক';

  @override
  String get moduleDualUnitDesc => 'পাতা-বক্স, টন-কেজির মতো বড় ও ছোট একক';

  @override
  String get moduleShopLoan => 'দোকানের ঋণ ও কিস্তি';

  @override
  String get moduleShopLoanDesc =>
      'ব্যাংক, এনজিও বা কারো কাছ থেকে নেওয়া ঋণ, কিস্তির দিন মনে করানো';

  @override
  String get moduleSalary => 'কর্মচারীর বেতন ও ছুটি';

  @override
  String get moduleSalaryDesc => 'কার কত বেতন, কত দেওয়া হলো, কে কবে ছুটিতে';

  @override
  String get moduleOnlineStore => 'অনলাইন অর্ডার';

  @override
  String get moduleOnlineStoreDesc => 'পণ্য অনলাইনে দেওয়া আর অর্ডার নেওয়া';

  @override
  String get moduleApiKeys => 'API key';

  @override
  String get moduleApiKeysDesc =>
      'নিজের ওয়েবসাইট বা সফটওয়্যার দোকানের তথ্য পড়তে পারবে';

  @override
  String get moduleCustomRoles => 'বিস্তারিত অনুমতি';

  @override
  String get moduleCustomRolesDesc =>
      'ম্যানেজার ও দর্শক পদ, আর কে কী করতে পারবে তা বদলানো';

  @override
  String setupStepOf(int step, int total) {
    final intl.NumberFormat stepNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String stepString = stepNumberFormat.format(step);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'ধাপ $stepString/$totalString';
  }

  @override
  String get setupNameTitle => 'আপনার দোকানের নাম কী?';

  @override
  String get setupNameHelp => 'যে নাম মেমোতে ছাপা হবে';

  @override
  String get shopName => 'দোকানের নাম';

  @override
  String get shopPhone => 'দোকানের মোবাইল নম্বর';

  @override
  String get shopPhoneHelp => 'মেমোতে ছাপা হবে। পরেও দেওয়া যাবে।';

  @override
  String get invalidBdMobile => '০১ দিয়ে শুরু ১১ সংখ্যার নম্বর দিন';

  @override
  String get nextStep => 'পরের ধাপ';

  @override
  String get setupTypeTitle => 'কী ধরনের দোকান?';

  @override
  String get setupTypeHelp =>
      'আপনার দোকানের যা দরকার তা চালু থাকবে। পরে বদলানো যাবে।';

  @override
  String get setupReadyTitle => 'দোকান খোলার জন্য তৈরি';

  @override
  String get setupReadyModules => 'আপনার দোকানে যা চালু থাকবে';

  @override
  String get setupReadyNone =>
      'বাড়তি কিছু চালু নেই। দরকার হলে “আরও ফিচার” থেকে যেকোনোটা চালু করবেন।';

  @override
  String get setupLaterHint => 'সবকিছু পরে “আরও ফিচার” থেকে বদলানো যাবে।';

  @override
  String get openShop => 'দোকান খুলুন';

  @override
  String get changeShopTypeLink => 'দোকানের ধরন বদলাবো';

  @override
  String get shopOpened => 'আপনার দোকান খোলা হলো';

  @override
  String get pickTypeTitle => 'আপনার দোকান কী ধরনের?';

  @override
  String get pickTypeBody =>
      'একবার বেছে নিন, অ্যাপে শুধু আপনার দোকানের দরকারি জিনিস থাকবে। আপনার সব হিসাব যেমন আছে তেমনই থাকবে।';

  @override
  String get pickTypeSaved => 'দোকানের ধরন রাখা হলো';

  @override
  String get moreFeatures => 'আরও ফিচার';

  @override
  String get moreFeaturesHint => 'দোকানের ধরন আর কী কী চালু';

  @override
  String get shopTypeLabel => 'দোকানের ধরন';

  @override
  String get changeAction => 'বদলান';

  @override
  String get modulesOn => 'চালু আছে';

  @override
  String get modulesOff => 'আরও যা চালু করা যায়';

  @override
  String get modulesAdvanced => 'বড় দোকানের জন্য';

  @override
  String get modulesOwnerOnly => 'শুধু মালিক চালু-বন্ধ করতে পারেন।';

  @override
  String get moduleNotInPlan => 'আপনার প্ল্যানে নেই';

  @override
  String moduleOnSaved(String name) {
    return '$name চালু হলো';
  }

  @override
  String moduleOffSaved(String name) {
    return '$name বন্ধ হলো';
  }

  @override
  String changeTypeTitle(String type) {
    return '$type করবেন?';
  }

  @override
  String get changeTypeBody =>
      'এই ধরনের দোকানের দরকারি ফিচার চালু হবে। আপনি নিজে যা চালু করেছিলেন তা থাকবে, আর আপনার হিসাবের কিছুই বদলাবে না।';

  @override
  String get branchTypeFromMain => 'শাখার ধরন মূল দোকানের মতোই থাকে।';

  @override
  String get tilePurchase => 'মাল কেনা';

  @override
  String get tileKhata => 'বাকির খাতা';

  @override
  String get tileStock => 'স্টক';

  @override
  String get tileMemo => 'মেমো';

  @override
  String get tileExpense => 'খরচ';

  @override
  String get tileReport => 'হিসাব';

  @override
  String get tileReturns => 'ফেরত ও বদল';

  @override
  String get tileSerial => 'IMEI খুঁজুন';

  @override
  String get tileWarranty => 'ওয়ারেন্টি';

  @override
  String get tileMore => 'আরও';

  @override
  String get homeCashIn => 'ক্যাশে এসেছে';

  @override
  String get homeOnCredit => 'বাকিতে গেছে';

  @override
  String get homeMyCashIn => 'হাতে নিয়েছেন';

  @override
  String get homeMyOnCredit => 'বাকিতে দিয়েছেন';

  @override
  String get homeLastMemos => 'শেষ মেমো';

  @override
  String get homeNoMemos =>
      'এখনো কোনো মেমো নেই। “নতুন বিক্রি” বোতামে চাপ দিয়ে প্রথম বিক্রিটা করুন।';

  @override
  String get itemMoreInfo => 'আরও তথ্য';

  @override
  String get itemMoreInfoHint =>
      'ছবি, বারকোড, কেনা দাম, একক ইত্যাদি। কোনোটাই বাধ্যতামূলক নয়।';

  @override
  String partyMoreInfoHint(String fields) {
    return 'ঠিকানা, আগের হিসাব, $fields। কোনোটাই বাধ্যতামূলক নয়।';
  }

  @override
  String get partyMoreInfoHintPlain =>
      'ঠিকানা, আগের হিসাব, ইমেইল, ছবি। কোনোটাই বাধ্যতামূলক নয়।';

  @override
  String get partyFieldFatherName => 'পিতার নাম';

  @override
  String get partyFieldNid => 'NID নম্বর';

  @override
  String get partyFieldNidPhoto => 'NID-এর ছবি';

  @override
  String get partyFieldGuarantor => 'জামিনদার';

  @override
  String get partyFieldOtherPapers => 'অন্য কাগজপত্র';

  @override
  String get guarantorName => 'জামিনদারের নাম';

  @override
  String get guarantorPhone => 'জামিনদারের মোবাইল';

  @override
  String get guarantorRelation => 'সম্পর্ক';

  @override
  String get guarantorRelationHint => 'যেমন: ভাই';

  @override
  String get nidHelp => '১০, ১৩ বা ১৭ সংখ্যার';

  @override
  String get nidInvalid => 'NID নম্বর ১০, ১৩ বা ১৭ সংখ্যার হয়';

  @override
  String get nidSavedOwnerOnly => 'সেভ করা NID শুধু মালিক বদলাতে পারবেন';

  @override
  String get nidChange => 'বদলান';

  @override
  String get nidWillBeRemoved => 'সেভ করলে মুছে যাবে';

  @override
  String get nidFront => 'সামনের দিক';

  @override
  String get nidBack => 'পেছনের দিক';

  @override
  String get paperSaved => 'সেভ করা আছে';

  @override
  String get paperOwnerReplaces => 'বদলাতে পারবেন শুধু মালিক';

  @override
  String get paperNew => 'নতুন, সেভ করলে উঠবে';

  @override
  String get addPaper => 'কাগজ যোগ করুন';

  @override
  String get paperPdf => 'PDF ফাইল';

  @override
  String get paperName => 'কাগজের নাম';

  @override
  String get paperNameHint => 'যেমন: ট্রেড লাইসেন্স';

  @override
  String get paperTooLarge => 'ফাইল ৫ MB-এর কম হতে হবে';

  @override
  String get papersMax => 'একজনের সর্বোচ্চ ১০টা কাগজ রাখা যায়';

  @override
  String papersUploadFailed(int count) {
    return '$countটা কাগজ ওঠেনি। পার্টির পাতা থেকে আবার দিন।';
  }

  @override
  String get nidInUseTitle => 'এই NID আরেকজনেরও আছে';

  @override
  String nidInUseBody(String name) {
    return '$name-এর সাথেও এই NID নম্বর দেওয়া আছে। তবুও সেভ করবেন?';
  }

  @override
  String get saveAnyway => 'তবুও সেভ করুন';

  @override
  String get partyPapers => 'কাগজপত্র';

  @override
  String get showNid => 'দেখুন';

  @override
  String get nidRevealLogged => 'দেখার কথাটা লগে রাখা হলো।';

  @override
  String get paperOwnerOnly => 'কাগজ খুলতে পারেন শুধু মালিক';

  @override
  String get openInBrowser => 'ব্রাউজারে খুলুন';

  @override
  String get deletePaperBody => 'ফাইলটা একেবারে মুছে যাবে।';

  @override
  String get paperDeleted => 'কাগজ মুছে ফেলা হলো';

  @override
  String get paperAdded => 'কাগজ যোগ হলো';

  @override
  String get accessLog => 'কে দেখেছে';

  @override
  String get accessLogEmpty => 'এখনো কেউ NID বা কাগজ খোলেনি।';

  @override
  String get accessLogNid => 'NID নম্বর দেখেছেন';

  @override
  String accessLogDocument(String name) {
    return '$name খুলেছেন';
  }

  @override
  String neededForCreditMissing(String fields) {
    return 'বাকির আগে লাগবে: $fields';
  }

  @override
  String get partyInfoNeededTitle => 'বাকির জন্য তথ্য লাগবে';

  @override
  String partyInfoNeededBody(String name, String fields) {
    return '$name-কে বাকিতে দেওয়ার আগে এগুলো দিন: $fields।';
  }

  @override
  String get partyInfoNeededNoEdit =>
      'মালিক বা ম্যানেজারকে তথ্যগুলো দিতে বলুন।';

  @override
  String get fillDetails => 'তথ্য দিন';

  @override
  String get partySettingsTitle => 'পার্টির তথ্য';

  @override
  String get partySettingsHint =>
      'নাম-মোবাইলের বাইরে কাস্টমার ও মহাজনের কী তথ্য রাখবেন';

  @override
  String get partyFieldShown => 'ফর্মে দেখাবে';

  @override
  String get partyFieldNeededForCredit => 'বাকির আগে লাগবে';

  @override
  String get partyFieldNeededForCreditHint =>
      'এটা না দিলে বাকি বা কিস্তিতে বিক্রি হবে না';

  @override
  String get partyFieldPrint => 'মেমো ও স্টেটমেন্টে ছাপা হবে';

  @override
  String get partyFieldNeverPrints => 'NID আর কাগজপত্র কখনো ছাপা হয় না';

  @override
  String get partyFieldOff => 'বন্ধ';

  @override
  String partyCustomFieldsCount(int count) {
    return 'নিজের ঘর ($count/১০)';
  }

  @override
  String get partyBuiltInFields => 'আগে থেকে দেওয়া ঘর';

  @override
  String get fieldTypeDate => 'তারিখ';

  @override
  String get fieldTypeFile => 'ছবি বা কাগজ';

  @override
  String get fieldNamePartyHint => 'যেমন: দোকানের নাম, এলাকা';

  @override
  String get searchPartyHint => 'নাম, মোবাইল, NID বা পিতার নাম';

  @override
  String partyEditFieldTitle(String name) {
    return 'ঘর: $name';
  }

  @override
  String get mobileNumber => 'মোবাইল নম্বর';

  @override
  String get enterMobileNumber => 'মোবাইল নম্বর লিখুন';

  @override
  String get invalidMobileNumber =>
      'সঠিক মোবাইল নম্বর দিন (০১ দিয়ে শুরু, ১১ অঙ্ক)';

  @override
  String get sendSmsCode => 'SMS-এ কোড পাঠান';

  @override
  String get signInWithEmail => 'ইমেইল দিয়ে ঢুকুন';

  @override
  String get signInWithMobile => 'মোবাইল নম্বর দিয়ে ঢুকুন';

  @override
  String get checkYourSms => 'SMS দেখুন';

  @override
  String get codeSentToNumber => '৬ অঙ্কের কোড পাঠানো হয়েছে এই নম্বরে: ';

  @override
  String get verifyAndSave => 'মিলিয়ে সেভ করুন';

  @override
  String get yourNameTitle => 'আপনার নাম কী?';

  @override
  String get yourNameHelp =>
      'মেমো আর কর্মচারীর তালিকায় এই নাম দেখা যাবে। পরে বদলাতে পারবেন।';

  @override
  String get enterYourName => 'আপনার নাম লিখুন';

  @override
  String get addMobileTitle => 'মোবাইল নম্বর যোগ করুন';

  @override
  String get changeMobileTitle => 'মোবাইল নম্বর বদলান';

  @override
  String get addMobileHelp =>
      'এরপর এই নম্বর দিয়েও ঢুকতে পারবেন, আর দোকানের আমন্ত্রণও এই নম্বরে আসবে।';

  @override
  String get mobileNumberSaved => 'মোবাইল নম্বর সেভ হয়েছে';

  @override
  String get noMobileNumber => 'যোগ করা নেই';

  @override
  String get smsSignInCode => 'নম্বরে SMS কোড';

  @override
  String get errWrongCode => 'কোড মেলেনি। আবার দেখে লিখুন।';

  @override
  String get errCodeExpired => 'কোডের সময় শেষ। নতুন কোড নিন।';

  @override
  String get errTooManyTries => 'অনেকবার ভুল হয়েছে। নতুন কোড নিন।';

  @override
  String get errSmsFailed =>
      'কোড পাঠানো যায়নি। এক মিনিট পরে আবার চেষ্টা করুন।';

  @override
  String get errPhoneInUse => 'এই নম্বর দিয়ে অন্য একটা অ্যাকাউন্টে ঢোকা হয়।';

  @override
  String get errAlreadyMember => 'এই নম্বরের মানুষ আগে থেকেই দোকানে আছেন।';

  @override
  String get errTryLater => 'অনেকবার চেষ্টা হয়েছে। একটু পরে আবার চেষ্টা করুন।';

  @override
  String get inviteByMobileHelp =>
      'উনি এই নম্বর দিয়ে My Store-এ ঢুকে আমন্ত্রণ গ্রহণ করবেন। কোনো SMS যাবে না, আপনি মুখে বলে দিন।';

  @override
  String get inviteByMobileInstead => 'মোবাইল নম্বরে আমন্ত্রণ';

  @override
  String get inviteByEmailInstead => 'ইমেইলে আমন্ত্রণ পাঠান';

  @override
  String get invitationReadyByMobile =>
      'আমন্ত্রণ তৈরি। ওনাকে এই নম্বর দিয়ে ঢুকতে বলুন।';

  @override
  String get creditCustomerTitle => 'বাকি কার নামে?';

  @override
  String get creditCustomerHelp =>
      'বাকিতে বেচতে কাস্টমারের নাম আর মোবাইল নম্বর লাগবে।';

  @override
  String get creditNameNeeded => 'কাস্টমারের নাম লিখুন';

  @override
  String get sendDueSms => 'কাস্টমারকে এসএমএস পাঠান';

  @override
  String errBelowCost(String items) {
    return '$items: এই দাম কেনা দামের চেয়ে কম। ছাড় কম দিন।';
  }

  @override
  String get errSaleCancelled => 'এই মেমো বাতিল করা হয়েছে।';

  @override
  String get errSharedPartyCredit =>
      'এই মানুষটি অন্য শাখার। তাঁর সাথে বাকিতে বিক্রি বা কেনার অনুমতি আপনার নেই।';

  @override
  String get cancelSale => 'মেমো বাতিল';

  @override
  String cancelSaleTitle(String invoice) {
    return '$invoice বাতিল করবেন?';
  }

  @override
  String get cancelSaleBody =>
      'মেমোটা তালিকায় থেকে যাবে, বাতিল চিহ্ন নিয়ে। মাল আর সিরিয়াল নম্বর স্টকে ফিরবে, কাস্টমারের হিসাবও ঠিক হয়ে যাবে।';

  @override
  String get cancelReasonOptional => 'কেন বাতিল? (না লিখলেও চলবে)';

  @override
  String get keepSale => 'মেমো রেখে দিন';

  @override
  String get saleCancelled => 'মেমো বাতিল হয়েছে';

  @override
  String get memoHistory => 'মেমোর ইতিহাস';

  @override
  String historyCreated(String name) {
    return '$name বানিয়েছেন';
  }

  @override
  String historyEdited(String name) {
    return '$name বদলেছেন';
  }

  @override
  String historyCancelled(String name) {
    return '$name বাতিল করেছেন';
  }

  @override
  String get historySomeone => 'কেউ একজন';

  @override
  String historyItemAdded(String item) {
    return '$item যোগ হয়েছে';
  }

  @override
  String historyItemRemoved(String item) {
    return '$item বাদ গেছে';
  }

  @override
  String get keptOnPhone => 'ফোনে রাখা হলো';

  @override
  String get keptOnPhoneBody =>
      'এখন নেট নেই। নেট এলে নিজে থেকে দোকানের হিসাবে চলে যাবে।';

  @override
  String unsentBar(int count) {
    return '$countটা মেমো বা জমা ফোনে আছে — নেট এলে যাবে';
  }

  @override
  String unsentStuckBar(int count) {
    return '$countটা দোকানের হিসাবে যায়নি — দেখুন';
  }

  @override
  String get unsentTitle => 'এখনো পাঠানো হয়নি';

  @override
  String get notSent => 'পাঠানো হয়নি';

  @override
  String get couldNotGo => 'যায়নি';

  @override
  String get waitingForInternet => 'নেটের অপেক্ষায়';

  @override
  String get sendNow => 'এখনই পাঠান';

  @override
  String get sentAll => 'সব দোকানের হিসাবে চলে গেছে';

  @override
  String get stillNoInternet => 'এখনো নেট নেই — পরে নিজে থেকে যাবে';

  @override
  String get numberComesLater => 'নম্বর পরে আসবে';

  @override
  String get makeAgain => 'ঠিক করে আবার বানান';

  @override
  String get makeAgainHelp =>
      'একই জিনিস আর একই নম্বর দিয়ে বিক্রিটা আবার খুলবে। যেটা ভুল সেটা বদলে বিক্রি শেষ করুন।';

  @override
  String get removeFromPhone => 'ফোন থেকে মুছুন';

  @override
  String removeUnsentTitle(String invoice) {
    return '$invoice ফোন থেকে মুছবেন?';
  }

  @override
  String get removeUnsentBody =>
      'এটা দোকানের হিসাবে কখনো যায়নি। বিক্রিটা আসলে না হয়ে থাকলেই শুধু মুছুন।';

  @override
  String get unsentRemoved => 'ফোন থেকে মুছে ফেলা হয়েছে';

  @override
  String unsentPayment(String name) {
    return '$name-এর জমা';
  }

  @override
  String get paymentKeptOnPhone => 'জমা ফোনে রাখা হলো — নেট এলে যাবে';

  @override
  String madeAt(String time) {
    return 'বানানো $time';
  }

  @override
  String get signOutUnsentTitle => 'আগে এগুলো পাঠান';

  @override
  String signOutUnsentBody(int count) {
    return 'এই ফোনের $countটা মেমো বা জমা এখনো দোকানের হিসাবে যায়নি। সাইন আউটের আগে নেট চালু করে পাঠিয়ে দিন।';
  }

  @override
  String errSerialSold(String serials) {
    return '$serials: এই সেটটা অন্য মেমোতে বিক্রি হয়ে গেছে। অন্য সেট বেছে নিন।';
  }

  @override
  String get smsAfterSending => 'পাঠানো হলে কাস্টমার এসএমএস পাবেন';

  @override
  String get finishOpenSaleFirst => 'আগে এখন খোলা বিক্রিটা শেষ করুন বা মুছুন';

  @override
  String get unsentSending => 'পাঠানো হচ্ছে…';

  @override
  String get cashClose => 'ক্যাশ মেলানো';

  @override
  String get cashCloseHome => 'ক্যাশ মেলান';

  @override
  String get cashCountAction => 'ক্যাশ গুনুন';

  @override
  String get cashYourDrawer => 'আপনার ক্যাশ';

  @override
  String get cashSinceStartOfDay => 'আজ দিনের শুরু থেকে';

  @override
  String cashSince(String time) {
    return '$time থেকে';
  }

  @override
  String get cashBlindHint =>
      'আগে ড্রয়ারের টাকা গুনুন। গোনা জমা দেওয়ার পর দেখাবে মিলেছে কি না।';

  @override
  String get cashFirstOpeningQuestion =>
      'আজ দিনের শুরুতে ড্রয়ারে কত টাকা ছিল?';

  @override
  String get cashFirstOpeningHint =>
      'প্রথমবার একবারই জিজ্ঞেস করা হবে। এরপর থেকে যত টাকা রেখে যাবেন, সেটাই শুরুর টাকা।';

  @override
  String cashLastClosed(String time) {
    return 'শেষ মেলানো $time';
  }

  @override
  String get cashNotClosedYet => 'এখনো মেলানো হয়নি';

  @override
  String cashShouldHave(String amount) {
    return 'থাকার কথা $amount';
  }

  @override
  String get cashEveryone => 'সবার ক্যাশ';

  @override
  String get cashEveryoneTotal => 'এখন সবার কাছে মোট থাকার কথা';

  @override
  String get cashSomeone => 'একজন সদস্য';

  @override
  String get cashPastCloses => 'আগের মেলানো';

  @override
  String cashClosesOf(String name) {
    return '$name-এর মেলানো';
  }

  @override
  String get cashNoCloses => 'এখনো কোনো ক্যাশ মেলানো হয়নি';

  @override
  String get cashOpening => 'শুরুতে ছিল';

  @override
  String get cashSales => 'ক্যাশ বিক্রি';

  @override
  String get cashReceived => 'বাকি আদায়';

  @override
  String get cashExpenses => 'খরচ';

  @override
  String get cashRefunds => 'ফেরত দেওয়া';

  @override
  String get cashSuppliers => 'সাপ্লায়ারকে দেওয়া';

  @override
  String get cashExpected => 'থাকার কথা';

  @override
  String get cashCounted => 'গোনা';

  @override
  String get cashKept => 'ড্রয়ারে রাখা';

  @override
  String get cashHandedOver => 'মালিককে দেওয়া';

  @override
  String get cashOtherMethods => 'ড্রয়ারে নেই (অন্য মাধ্যমে)';

  @override
  String cashMethodIn(String amount) {
    return 'এসেছে $amount';
  }

  @override
  String cashMethodOut(String amount) {
    return 'গেছে $amount';
  }

  @override
  String get cashMatched => 'মিলেছে';

  @override
  String cashShort(String amount) {
    return '$amount কম';
  }

  @override
  String cashOver(String amount) {
    return '$amount বেশি';
  }

  @override
  String cashExpectedCounted(String expected, String counted) {
    return 'থাকার কথা $expected, গোনা হয়েছে $counted';
  }

  @override
  String get cashOwnerTold => 'মালিককে জানানো হয়েছে।';

  @override
  String get cashHowItAddsUp => 'হিসাব';

  @override
  String get cashNotesCounted => 'গোনা নোট';

  @override
  String get cashCountTitle => 'ড্রয়ারের টাকা গুনুন';

  @override
  String get cashByNotes => 'নোট গুনে';

  @override
  String get cashByTotal => 'মোট লিখে';

  @override
  String get cashTotalCounted => 'মোট গোনা';

  @override
  String get cashKeptQuestion => 'ড্রয়ারে কত টাকা রেখে যাচ্ছেন?';

  @override
  String cashGivingOwner(String amount) {
    return 'মালিককে দিচ্ছেন $amount';
  }

  @override
  String cashTakingOut(String amount) {
    return 'তুলে নিচ্ছেন $amount';
  }

  @override
  String get cashKeptTooMuch => 'গোনা টাকার চেয়ে বেশি রাখা যায় না';

  @override
  String get cashSave => 'গোনা জমা দিন';

  @override
  String get cashSaveFinal => 'জমা দেওয়ার পর আর বদলানো যাবে না।';

  @override
  String get cashNeedsInternet => 'ক্যাশ মেলাতে ইন্টারনেট লাগবে';

  @override
  String get cashSendUnsentFirst =>
      'ফোনে এখনো মেমো বা জমা রয়ে গেছে। আগে সেগুলো পাঠান, যাতে এই হিসাবে আসে।';

  @override
  String cancelMoneyQuestion(String amount) {
    return 'এই মেমোতে $amount নেওয়া হয়েছিল। টাকা ফেরত দিয়েছেন?';
  }

  @override
  String get cancelRefundedYes => 'হ্যাঁ, ফেরত দিয়েছি';

  @override
  String get cancelRefundedYesHint =>
      'ক্যাশ মেলানোর সময় আপনার ক্যাশ থেকে বাদ যাবে';

  @override
  String get cancelRefundedNo => 'না, কাস্টমারের অগ্রিম জমা থাকবে';

  @override
  String get cancelRefundedNoHint => 'তাঁর হিসাবে অগ্রিম হিসেবে থাকবে';

  @override
  String cancelWalkInRefund(String amount) {
    return 'এই মেমোতে $amount নেওয়া হয়েছিল। সাধারণ কাস্টমারের কোনো হিসাব নেই, তাই টাকাটা ফেরত দিন। ক্যাশ মেলানোর সময় আপনার ক্যাশ থেকে বাদ যাবে।';
  }

  @override
  String get cancelPaidBack => 'বাতিলের সময় ফেরত';

  @override
  String get cancelKeptAsAdvance => 'কাস্টমারের অগ্রিম জমা';

  @override
  String get errNoAccountForAdvance =>
      'সাধারণ কাস্টমারের কোনো হিসাব নেই, তাই টাকা ফেরত দিতে হবে।';

  @override
  String get errNotesDoNotAddUp =>
      'নোটগুলোর যোগফল টাকার সঙ্গে মিলছে না। আবার গুনুন।';

  @override
  String get errOpeningNeeded => 'দিনের শুরুতে ড্রয়ারে কত টাকা ছিল, লিখুন।';

  @override
  String get printer => 'প্রিন্টার';

  @override
  String get bluetoothPrinter => 'ব্লুটুথ প্রিন্টার';

  @override
  String get printerNotChosen =>
      'বাছা হয়নি · প্রিন্ট হয় ফোনের প্রিন্ট মেনু দিয়ে';

  @override
  String get printerPaper => 'কাগজ';

  @override
  String get paper58 => '৫৮ মিমি';

  @override
  String get paper80 => '৮০ মিমি';

  @override
  String get printerPaired => 'এই ফোনে জোড়া করা';

  @override
  String get printerNonePaired => 'এই ফোনে এখনো কোনো ডিভাইস জোড়া করা নেই।';

  @override
  String get printerPairNew => 'নতুন প্রিন্টার জোড়া করুন';

  @override
  String get printerPairHint =>
      'প্রিন্টার চালু করে ফোনের ব্লুটুথ সেটিংসে জোড়া করুন (PIN সাধারণত 0000 বা 1234)। তারপর এখানে ফিরে এসে বেছে নিন।';

  @override
  String get printerAutoPrint => 'বিক্রির পর নিজে থেকে প্রিন্ট';

  @override
  String get printerAutoPrintHint => 'মেমো সেভ হলেই এক কপি';

  @override
  String get printerTest => 'টেস্ট প্রিন্ট';

  @override
  String get printerTestTitle => 'টেস্ট প্রিন্ট';

  @override
  String get printerTestBangla => 'বাংলা ঠিক আছে তো? আমার দোকান, ধন্যবাদ।';

  @override
  String get printerForget => 'এই প্রিন্টার আর ব্যবহার করব না';

  @override
  String get printerPermissionNeeded =>
      'প্রিন্টারে পৌঁছাতে অ্যাপকে \"কাছের ডিভাইস\" অনুমতি দিন।';

  @override
  String get printerAllow => 'অনুমতি দিন';

  @override
  String get printerBluetoothOff => 'ফোনের ব্লুটুথ বন্ধ।';

  @override
  String get printerOpenBluetooth => 'ব্লুটুথ সেটিংস';

  @override
  String get printerNoBluetooth => 'এই ফোনে ব্লুটুথ নেই।';

  @override
  String get printSent => 'প্রিন্টারে পাঠানো হয়েছে';

  @override
  String get printFailedTitle => 'প্রিন্ট হয়নি';

  @override
  String get printOtherWay => 'অন্যভাবে প্রিন্ট';

  @override
  String get printErrBtOff => 'ফোনের ব্লুটুথ বন্ধ। চালু করে আবার চেষ্টা করুন।';

  @override
  String get printErrPermission =>
      'অ্যাপের ব্লুটুথ অনুমতি নেই। ফোনের সেটিংসে My Store-এর \"কাছের ডিভাইস\" অনুমতি চালু করুন।';

  @override
  String get printErrConnect =>
      'প্রিন্টারে যুক্ত হওয়া যায়নি। প্রিন্টার চালু আছে, কাগজ আছে আর ফোনের কাছে আছে কিনা দেখুন।';

  @override
  String get printErrWrite =>
      'প্রিন্টের মাঝে প্রিন্টারের সংযোগ কেটে গেছে। আবার চেষ্টা করুন।';

  @override
  String get printErrRender => 'প্রিন্টারের জন্য রিসিট বানানো যায়নি।';

  @override
  String get printErrNoPrinter =>
      'কোনো প্রিন্টার বাছা হয়নি। অ্যাপ সেটিংস → প্রিন্টার থেকে বাছুন।';

  @override
  String get printing => 'প্রিন্ট হচ্ছে…';

  @override
  String get printDone => 'প্রিন্ট হয়েছে';

  @override
  String get printNotDone => 'প্রিন্ট হয়নি। আবার চেষ্টা করতে প্রিন্ট চাপুন।';

  @override
  String get printReceipt => 'রসিদ প্রিন্ট';

  @override
  String get sendOnWhatsApp => 'হোয়াটসঅ্যাপে পাঠান';

  @override
  String get whatsApp => 'হোয়াটসঅ্যাপ';

  @override
  String get whatsAppBusiness => 'হোয়াটসঅ্যাপ বিজনেস';

  @override
  String get whatsAppPick => 'কোনটা দিয়ে পাঠাবেন';

  @override
  String get whatsAppNotOpened => 'হোয়াটসঅ্যাপ খোলা যায়নি।';

  @override
  String get hideCost => 'কেনা দাম লুকান';

  @override
  String get hideCostHelp =>
      'এই যন্ত্রে কেনা দাম, লাভ আর স্টকের মূল্য দেখাবে না; শুধু মাল কেনার পাতায় থাকবে';

  @override
  String get costHiddenNote => 'কেনা দাম লুকানো আছে';

  @override
  String get showCostTitle => 'কেনা দাম আবার দেখান';

  @override
  String get showCostHelp => 'এই যন্ত্রে কেনা দাম দেখাতে অ্যাপ লকের পিন দিন।';

  @override
  String get useFingerprint => 'আঙুলের ছাপ বা ফেস দিয়ে';

  @override
  String get showCostAction => 'দেখান';

  @override
  String get allShops => 'সব শাখা';

  @override
  String get allShopsToday => 'সব শাখা · আজ';

  @override
  String get shopMoneyIn => 'টাকা পাওয়া';

  @override
  String get withDueCollected => 'বাকি আদায়সহ';

  @override
  String get shopNewDue => 'নতুন বাকি';

  @override
  String get allShopsTotal => 'সব শাখা মিলিয়ে';

  @override
  String get mainShopTag => 'মূল';

  @override
  String get allShopsAccounts => 'হিসাব';

  @override
  String get allShopsCash => 'ক্যাশ মেলানো';

  @override
  String drawersShouldHave(String amount) {
    return 'এখন ড্রয়ারে থাকার কথা: $amount';
  }

  @override
  String get notCountedToday => 'আজ গোনা হয়নি';

  @override
  String lowStockLine(String stock, String min) {
    return 'আছে $stock · সীমা $min';
  }

  @override
  String get nothingLow => 'কম কিছু নেই';

  @override
  String moreItems(String count) {
    return 'আরও $countটি';
  }

  @override
  String get allShopsStockValue => 'স্টকের মূল্য (কেনা দামে)';

  @override
  String get allShopsDues => 'কাস্টমারের বাকি';

  @override
  String get noOneOwes => 'কারও বাকি নেই';

  @override
  String morePeople(String count) {
    return 'আরও $count জন';
  }

  @override
  String get noNumber => 'নম্বর নেই';

  @override
  String get dueInAllShops => 'সব শাখায় মোট বাকি';

  @override
  String get transfers => 'মাল পাঠানো';

  @override
  String get newTransfer => 'নতুন চালান';

  @override
  String get challan => 'চালান';

  @override
  String get transferOnTheWay => 'পথে আছে';

  @override
  String get transferShort => 'কম পৌঁছেছে';

  @override
  String get transferReceived => 'পৌঁছেছে';

  @override
  String get transferCanceled => 'বাতিল';

  @override
  String get transfersBoxAll => 'সব';

  @override
  String get transfersBoxIn => 'আসা মাল';

  @override
  String get transfersBoxOut => 'পাঠানো মাল';

  @override
  String get noTransfers => 'এখনো কোনো চালান নেই';

  @override
  String get noTransfersHint =>
      'আপনার দোকানগুলোর মধ্যে পাঠানো মাল এখানে দেখাবে।';

  @override
  String onTheWaySummary(String count, String value) {
    return 'পথে আছে: $countটি চালান, $value';
  }

  @override
  String onTheWayCount(String count) {
    return 'পথে আছে: $countটি চালান';
  }

  @override
  String get nothingOnTheWay => 'পথে কোনো মাল নেই';

  @override
  String get earlierTransfers => 'আগের চালান';

  @override
  String transferProductsQty(String products, String quantity) {
    return '$productsটি পণ্য · মোট $quantity';
  }

  @override
  String transferPendingQty(String quantity) {
    return '$quantity এখনো পথে';
  }

  @override
  String get printChallan => 'চালান প্রিন্ট';

  @override
  String get shareChallan => 'চালান শেয়ার';

  @override
  String get transferFrom => 'যেখান থেকে';

  @override
  String get transferTo => 'যেখানে';

  @override
  String get transferSentOn => 'পাঠানো হয়েছে';

  @override
  String get transferReceivedOn => 'বুঝে নেওয়া হয়েছে';

  @override
  String get transferCanceledOn => 'বাতিল হয়েছে';

  @override
  String get transferSentQty => 'পাঠানো';

  @override
  String get transferArrivedQty => 'পৌঁছেছে';

  @override
  String get transferReturnedQty => 'ফেরত';

  @override
  String get transferLostQty => 'হারিয়েছে';

  @override
  String transferNewProduct(String shop) {
    return '$shop-এ নতুন পণ্য হিসেবে যোগ হয়েছে';
  }

  @override
  String get transferValue => 'কেনা দামে মূল্য';

  @override
  String get transferLossValue => 'ক্ষতি (কেনা দামে)';

  @override
  String get cancelTransfer => 'চালান বাতিল';

  @override
  String cancelTransferTitle(String number) {
    return '$number বাতিল করবেন?';
  }

  @override
  String cancelTransferBody(String shop) {
    return 'সব মাল আবার $shop-এর স্টকে ফিরবে। চালানটি মুছবে না, বাতিল হিসেবে থাকবে।';
  }

  @override
  String get transferCanceledMsg => 'চালান বাতিল হয়েছে';

  @override
  String get settleRest => 'যা পৌঁছায়নি';

  @override
  String settleRestTitle(String count) {
    return '$countটি পৌঁছায়নি';
  }

  @override
  String get settleLater => 'পরে পৌঁছেছে';

  @override
  String settleLaterHint(String shop) {
    return '$shop থেকে “পেয়েছি” চাপলে স্টকে উঠবে।';
  }

  @override
  String settleReturn(String shop) {
    return '$shop-এ ফেরত';
  }

  @override
  String settleReturnTitle(String count, String shop) {
    return 'বাকি $countটি $shop-এ ফেরত নেবেন?';
  }

  @override
  String get settleReturnHint => 'পাঠানো দোকানের স্টকে আবার ফিরবে।';

  @override
  String get settleLost => 'হারিয়েছে';

  @override
  String settleLostTitle(String count) {
    return 'বাকি $countটি হারানো হিসেবে লিখবেন?';
  }

  @override
  String settleLostHint(String shop) {
    return '$shop-এর ক্ষতি হিসেবে কেনা দামে লেখা হবে। এটি ফেরানো যাবে না।';
  }

  @override
  String get settledReturn => 'ফেরত নেওয়া হয়েছে';

  @override
  String get settledLost => 'হারানো হিসেবে লেখা হয়েছে';

  @override
  String get receiveGoods => 'গুনে নিন';

  @override
  String get receiveHint => 'চালানের সংখ্যা বসানো আছে। কম এলে সংখ্যা বদলান।';

  @override
  String get receiveAll => 'সব পেয়েছি';

  @override
  String receiveSome(String count) {
    return 'পেয়েছি $countটি';
  }

  @override
  String receiveOfSent(String arrived, String sent) {
    return '$sent-এর মধ্যে $arrived';
  }

  @override
  String get receiveNothing => 'অন্তত একটি গুনে নিন';

  @override
  String get receiveShortTitle => 'কম এসেছে?';

  @override
  String receiveShortBody(String count) {
    return '$countটি আসেনি। মালিক ঠিক না করা পর্যন্ত এগুলো পথে থাকবে।';
  }

  @override
  String get receivedMsg => 'মাল বুঝে নেওয়া হয়েছে';

  @override
  String get tickSerials => 'যেগুলো এসেছে স্ক্যান করুন';

  @override
  String serialNotOnTransfer(String serial) {
    return '$serial এই চালানে নেই';
  }

  @override
  String cantSendNoStock(String name) {
    return '$name-এর স্টক রাখা হয় না, তাই পাঠানো যাবে না';
  }

  @override
  String outOfStockCantSend(String name) {
    return '$name স্টকে নেই';
  }

  @override
  String inStockNow(String count) {
    return 'স্টকে আছে: $count';
  }

  @override
  String get pickShopToSend => 'কোন দোকানে পাঠাবেন বাছুন';

  @override
  String get nothingToSend => 'পাঠানোর পণ্য যোগ করুন';

  @override
  String sendingFrom(String shop) {
    return '$shop থেকে পাঠানো হচ্ছে';
  }

  @override
  String get sendTo => 'কোথায় পাঠাবেন';

  @override
  String sendProducts(String count) {
    return 'পাঠান ($countটি পণ্য)';
  }

  @override
  String transferSentMsg(String number) {
    return '$number পাঠানো হয়েছে';
  }

  @override
  String get challanTotalCount => 'মোট সংখ্যা';

  @override
  String get challanSentBy => 'পাঠিয়েছেন';

  @override
  String get challanReceivedBy => 'বুঝে নিয়েছেন';

  @override
  String goodsComing(String count) {
    return 'মাল আসছে ($count)';
  }

  @override
  String goodsComingFrom(String shop, String number) {
    return '$shop থেকে $number';
  }

  @override
  String get receivedToday => 'আজ এসেছে';

  @override
  String get sentToday => 'আজ পাঠানো';

  @override
  String receivedTodayCount(String count) {
    return 'আজ এসেছে: $countটি চালান';
  }

  @override
  String sentTodayCount(String count) {
    return 'আজ পাঠানো: $countটি চালান';
  }

  @override
  String get nothingToday => 'আজ এখনো কিছু নেই';

  @override
  String get stockInShops => 'অন্য শাখায় কত আছে';

  @override
  String get sendGoods => 'মাল পাঠান';

  @override
  String get buyGoods => 'মাল কেনা';

  @override
  String get thisShop => 'এই দোকান';

  @override
  String get notInShop => 'এই দোকানে নেই';

  @override
  String get godown => 'গুদাম';

  @override
  String get godownToday => 'গুদাম · আজ';

  @override
  String get keepAsGodown => 'গুদাম হিসেবে চালান';

  @override
  String get keepAsGodownHint =>
      'মাল কেনা, রাখা আর পাঠানো হয়। বিক্রি আর কাস্টমার থাকে না। আগের বিক্রি যেমন আছে থাকবে।';

  @override
  String get movementTransferOut => 'অন্য দোকানে পাঠানো';

  @override
  String get movementTransferIn => 'অন্য দোকান থেকে এসেছে';

  @override
  String get movementTransferBack => 'চালান থেকে ফেরত';

  @override
  String get movementAdjustIn => 'স্টক যোগ';

  @override
  String get movementAdjustOut => 'স্টক কমানো';

  @override
  String get movementMemoEdited => 'মেমো এডিট';

  @override
  String get movementExchangeOut => 'বদলে দেওয়া';

  @override
  String get movementExchangeIn => 'বদল থেকে ফেরত';

  @override
  String get movementWarrantyOut => 'ওয়ারেন্টিতে দেওয়া';

  @override
  String get movementWarrantyIn => 'ওয়ারেন্টিতে এসেছে';

  @override
  String get movementWarrantyCancel => 'ওয়ারেন্টি ক্লেইম বাতিল';

  @override
  String get errTransferStock =>
      'কিছু পণ্য স্টকে এর চেয়ে কম আছে। দাগ দেওয়া লাইন দেখুন।';

  @override
  String get errGodownNoSales =>
      'গুদাম থেকে বিক্রি হয় না। দোকান থেকে বিক্রি করুন।';

  @override
  String get errTransferNotCancellable => 'এই চালান আর বাতিল করা যাবে না।';

  @override
  String get errTransferNotOnTheWay => 'এই চালানের কোনো মাল আর পথে নেই।';

  @override
  String get errTransferItemGone =>
      'এই চালানের একটি পণ্য এই দোকানে মুছে ফেলা হয়েছে। আবার যোগ করে তারপর গুনে নিন।';

  @override
  String get errMoreThanSent => 'যত মাল পথে আছে তার চেয়ে বেশি।';

  @override
  String errSerialsNotOnTheWay(String serials) {
    return 'এগুলো আর পথে নেই: $serials';
  }

  @override
  String errSerialsNotInStock(String serials) {
    return 'এই দোকানে স্টকে নেই: $serials';
  }

  @override
  String errSerialOnTheWay(String serials) {
    return 'অন্য দোকানে পাঠানো, পথে আছে: $serials';
  }

  @override
  String get roleBranchManager => 'শাখার ম্যানেজার';

  @override
  String get pushToBranchesNew => 'শাখাতেও যোগ করুন';

  @override
  String get pushToBranchesNewHelp => 'সব শাখা ও গুদামে যোগ হবে, স্টক ০।';

  @override
  String get pushToBranchesEdit => 'শাখাতেও বদলান';

  @override
  String get pushToBranchesEditHelp =>
      'নাম, কোড, দাম, ক্যাটাগরি, একক, ভ্যাট, ছবি সহ সব শাখায় যাবে। স্টক, কেনা দাম আর কম-স্টক সীমা প্রতিটি দোকানের নিজের থাকবে।';

  @override
  String branchPricesDiffered(String count) {
    return '$countটি শাখায় দাম আলাদা ছিল';
  }

  @override
  String get mainPriceWins => 'মূল দোকানের দাম সব শাখায় বসবে।';

  @override
  String get matchBranchPrices => 'শাখায় দাম মেলান';

  @override
  String get matchBranchPricesShort => 'যেসব পণ্যের দাম আলাদা বা শাখায় নেই';

  @override
  String get matchBranchPricesHelp =>
      'শুধু যেসব পণ্যের দাম কোনো শাখায় আলাদা, বা শাখায় এখনো নেই। টিক দিয়ে পাঠান: মূল দোকানের দাম সব শাখায় যাবে।';

  @override
  String get branchPricesMatch => 'সব শাখায় দাম মিলে আছে';

  @override
  String get branchPricesMatchHelp =>
      'প্রতিটি শাখায় প্রতিটি পণ্যের দাম মূল দোকানের মতো।';

  @override
  String pushToBranchesCount(String count) {
    return '$countটি শাখায় পাঠান';
  }

  @override
  String pushedToBranches(String updated, String created) {
    return 'শাখায় $updatedটি বদলানো হয়েছে, $createdটি নতুন যোগ হয়েছে';
  }

  @override
  String get wholesaleShort => 'পাইকারি';

  @override
  String inStockCount(String count) {
    return 'স্টকে $count';
  }

  @override
  String branchOwnItems(String count) {
    return 'শাখার নিজের পণ্য ($count)';
  }

  @override
  String get branchOwnItemsTitle => 'শাখার নিজের পণ্য';

  @override
  String get branchOwnItemsHelp =>
      'যেসব পণ্য কোনো শাখা নিজে যোগ করেছে। মূল দোকানের তালিকায় আর সব শাখায় তুলুন।';

  @override
  String get noBranchOwnItems => 'কোনো শাখার নিজের পণ্য নেই';

  @override
  String get promoteToAllShops => 'মূলে আর সব শাখায় তুলুন';

  @override
  String promoteJoins(String shop, String name) {
    return '$shop-এর \"$name\"-এর সাথে মিলবে';
  }

  @override
  String promoteMakes(String shops) {
    return 'নতুন যোগ হবে: $shops';
  }

  @override
  String get promoteConfirm => 'তুলুন';

  @override
  String promoted(String count) {
    return '$countটি পণ্য এখন সব দোকানে আছে';
  }

  @override
  String get peopleInShops => 'দোকানগুলোর লোকজন';

  @override
  String get addPerson => 'লোক যোগ করুন';

  @override
  String get addPersonHelp =>
      'মোবাইল নম্বর, কোন কোন দোকানে কাজ করবেন, আর প্রতিটিতে ভূমিকা।';

  @override
  String get invitedByMobile => 'মোবাইলে আমন্ত্রিত';

  @override
  String get pickAShop => 'অন্তত একটি দোকানে টিক দিন';

  @override
  String get managerSeesCost => 'ম্যানেজার কেনা দাম দেখবেন';

  @override
  String get managerSeesCostHelp =>
      'বন্ধ থাকলে এই দোকানের ম্যানেজার কেনা দাম ও লাভ দেখবেন না, শুধু কেনার পাতায় ছাড়া।';

  @override
  String get inOtherShops => 'অন্য শাখায়';

  @override
  String get inStockHere => 'সেখানে স্টকে আছে';

  @override
  String get collectAllDues => 'সব শাখার বাকি নিন';

  @override
  String get collectAllDuesHelp =>
      'এক টাকায় আগে এই দোকানের বাকি, তারপর প্রতিটি শাখার বাকি শোধ হবে।';

  @override
  String get collectAllDuesDrawer =>
      'প্রতিটি দোকান নিজের জমা নিজের ক্যাশে লিখবে।';

  @override
  String moreThanAllDues(String amount) {
    return '$amount সব বাকির চেয়ে বেশি, নেওয়া হবে না';
  }

  @override
  String collectedAcross(String count) {
    return '$countটি দোকানে জমা লেখা হয়েছে';
  }

  @override
  String get branchClosed => 'বন্ধ';

  @override
  String get closeBranch => 'শাখা বন্ধ করুন';

  @override
  String get reopenBranch => 'আবার চালু করুন';

  @override
  String closeBranchTitle(String name) {
    return '$name বন্ধ করবেন?';
  }

  @override
  String reopenBranchTitle(String name) {
    return '$name আবার চালু করবেন?';
  }

  @override
  String closeStockLine(String products, String quantity) {
    return 'স্টক: $productsটি পণ্য, মোট $quantity';
  }

  @override
  String closeDuesLine(String count, String amount) {
    return 'কাস্টমারের বাকি: $count জন, $amount';
  }

  @override
  String closePayablesLine(String count, String amount) {
    return 'সাপ্লায়ারকে দেনা: $count জন, $amount';
  }

  @override
  String get closeSendGoodsFirst => 'আগে মাল অন্য শাখায় পাঠিয়ে দেওয়া ভালো।';

  @override
  String get closeBranchEffect =>
      'বন্ধ হলে এর কর্মীরা ঢুকতে পারবেন না; আপনি শুধু দেখতে পারবেন। কিছুই মুছবে না।';

  @override
  String get errStoreClosed => 'এই শাখা বন্ধ।';

  @override
  String get moduleBatch => 'ব্যাচ নম্বর';

  @override
  String get moduleBatchDesc =>
      'কেনার সময় প্রতি লটের ব্যাচ নম্বর; আগের মাল আগে যায়।';

  @override
  String get moduleExpiry => 'মেয়াদ';

  @override
  String get moduleExpiryDesc =>
      'প্রতি লটের মেয়াদ, ৯০ দিন আগে হোমে সতর্কতা, মেয়াদ শেষ মাল বিক্রিতে লাল।';

  @override
  String get moduleGeneric => 'জেনেরিক নাম';

  @override
  String get moduleGenericDesc =>
      'ওষুধের জেনেরিক নাম, খোঁজা যায়, একই জেনেরিকের অন্য ব্র্যান্ড দেখায়।';

  @override
  String get moduleShelf => 'তাক';

  @override
  String get moduleShelfDesc =>
      'কোন তাকে আছে (A-3), বিক্রি ও খোঁজার সময় নামের পাশে।';

  @override
  String get moduleLoose => 'খোলা মাল';

  @override
  String get moduleLooseDesc =>
      'টাকায় বিক্রি, বা এক চাপে ২৫০ গ্রাম / ৫০০ গ্রাম / ১ কেজি।';

  @override
  String get moduleQuickSale => 'দ্রুত বিক্রি';

  @override
  String get moduleQuickSaleDesc =>
      'বিক্রির পাতায় সবচেয়ে বেশি বিক্রি হওয়া ৩টি পণ্যের বোতাম; চেপে ধরে পিন করুন।';

  @override
  String get moduleDailyPrice => 'আজকের দাম';

  @override
  String get moduleDailyPriceDesc =>
      'এক পাতায় আজকের দাম, পাশে গতকালের দাম আর আগের ইতিহাস।';

  @override
  String get tileExpiry => 'মেয়াদ';

  @override
  String get tileGeneric => 'জেনেরিক';

  @override
  String expiringSoon(String count) {
    return 'মেয়াদ শেষ হচ্ছে ($count)';
  }

  @override
  String expiringWithExpired(String count, String expired) {
    return 'মেয়াদ শেষ হচ্ছে ($count) · $expiredটির মেয়াদ শেষ';
  }

  @override
  String get expiryTitle => 'মেয়াদ';

  @override
  String get nothingExpiring => 'আগামী ৯০ দিনে কিছুর মেয়াদ শেষ হচ্ছে না';

  @override
  String get batch => 'ব্যাচ';

  @override
  String get noBatch => 'ব্যাচ নেই';

  @override
  String expiredOn(String date) {
    return 'মেয়াদ শেষ $date';
  }

  @override
  String get batchesAndExpiry => 'ব্যাচ ও মেয়াদ';

  @override
  String get expiryDate => 'মেয়াদ শেষের তারিখ';

  @override
  String get expiredWarning => 'মেয়াদ শেষ: বিক্রির আগে দেখে নিন';

  @override
  String get genericName => 'জেনেরিক নাম';

  @override
  String get shelf => 'তাক';

  @override
  String sameGeneric(String name) {
    return 'একই জেনেরিক: $name';
  }

  @override
  String get noSameGeneric => 'এই জেনেরিকের আর কোনো ওষুধ নেই';

  @override
  String get looseSale => 'খোলা';

  @override
  String get byTaka => 'টাকায়';

  @override
  String get byTakaShort => 'টাকায়';

  @override
  String looseQtyFor(String qty, String unit, String price) {
    return '$price দরে $qty $unit';
  }

  @override
  String get looseNeedsPrice => 'আগে দাম দিন';

  @override
  String get dailyPriceTitle => 'আজকের দাম';

  @override
  String yesterdayPrice(String price) {
    return 'গতকাল $price';
  }

  @override
  String get today => 'আজ';

  @override
  String savePricesCount(String count) {
    return '$countটি দাম সংরক্ষণ';
  }

  @override
  String pricesSaved(String count) {
    return '$countটি দাম বদলানো হয়েছে';
  }

  @override
  String get priceHistory => 'দামের ইতিহাস';

  @override
  String get noPriceChanges => 'এখনো বদলানো হয়নি';

  @override
  String get moduleChallan => 'ডেলিভারি চালান';

  @override
  String get moduleChallanDesc =>
      'মেমোর মালের চালান (গাড়ি, চালক, ঠিকানা, দাম ছাড়া), আর লরি ভাড়া।';

  @override
  String get moduleSiteDue => 'কাস্টমারের সাইট';

  @override
  String get moduleSiteDueDesc =>
      'মেমো আর টাকায় কাস্টমারের সাইট; সাইট ধরে বাকি আর হিসাব।';

  @override
  String get moduleEmi => 'কিস্তি';

  @override
  String get moduleEmiDesc =>
      'দৈনিক, সাপ্তাহিক বা মাসিক কিস্তিতে বিক্রি: ডাউন পেমেন্ট, বাড়তি দাম, মনে করানো, বাকি পড়াগুলো আগে।';

  @override
  String get moduleBarcodeLabel => 'বারকোড লেবেল';

  @override
  String get moduleBarcodeLabelDesc =>
      'A4 কাগজে বা ব্লুটুথ প্রিন্টারে বারকোডসহ দামের লেবেল ছাপুন।';

  @override
  String get tileChallan => 'চালান';

  @override
  String get deliveryChallan => 'ডেলিভারি চালান';

  @override
  String get vehicleNumber => 'গাড়ি নম্বর';

  @override
  String get driverName => 'চালকের নাম';

  @override
  String get driverPhone => 'চালকের ফোন';

  @override
  String get deliveryAddress => 'ডেলিভারির ঠিকানা';

  @override
  String get lorryFare => 'লরি ভাড়া';

  @override
  String get farePaidByCustomer => 'কাস্টমার দেবেন (মেমোতে)';

  @override
  String get farePaidByShop => 'দোকানের খরচ';

  @override
  String fareRecorded(String amount, String who) {
    return 'ভাড়া $amount: $who';
  }

  @override
  String get challanSaved => 'চালান রাখা হয়েছে';

  @override
  String get serviceChargeLine => 'কিস্তির সার্ভিস চার্জ';

  @override
  String get site => 'সাইট';

  @override
  String get sites => 'সাইট';

  @override
  String get newSite => 'নতুন সাইট';

  @override
  String get siteName => 'সাইটের নাম';

  @override
  String get noSites => 'এখনো কোনো সাইট নেই';

  @override
  String siteMemos(String count, String amount) {
    return '$countটি মেমো · $amount';
  }

  @override
  String get noSiteMemos => 'এই সাইটের কোনো মেমো নেই';

  @override
  String get onInstallments => 'কিস্তিতে দিন';

  @override
  String get downPayment => 'ডাউন পেমেন্ট';

  @override
  String get installmentMonths => 'কয় কিস্তি';

  @override
  String firstInstallment(String date) {
    return 'প্রথম কিস্তি: $date';
  }

  @override
  String get serviceChargeOptional => 'কিস্তিতে বাড়তি (ইচ্ছামতো)';

  @override
  String get startInstallments => 'কিস্তি শুরু করুন';

  @override
  String get installmentsStarted => 'কিস্তি শুরু হলো';

  @override
  String get warnNoNid => 'কাস্টমারের NID নম্বর নেই';

  @override
  String get warnNoGuarantor => 'জামিনদার নেই';

  @override
  String get installments => 'কিস্তি';

  @override
  String get noInstallments => 'কিস্তির কোনো বিক্রি নেই';

  @override
  String installmentProgress(String paid, String months, String monthly) {
    return '$monthsটির $paidটি দেওয়া · $monthly';
  }

  @override
  String lateAmount(String amount) {
    return '$amount বাকি পড়েছে';
  }

  @override
  String nextOn(String date) {
    return 'পরের কিস্তি $date';
  }

  @override
  String installmentLeft(String amount) {
    return 'আরও $amount';
  }

  @override
  String get takeInstallment => 'কিস্তি নিন';

  @override
  String get installmentTaken => 'কিস্তি নেওয়া হলো';

  @override
  String get labelsTitle => 'বারকোড লেবেল';

  @override
  String get labelsHelp =>
      'যেগুলো ছাপবেন সব এখানে জমা হয়, দোকানের সবার ফোন থেকে। কয়েক পণ্যের লেবেল একসাথে ছাপলে পাতা ভরে যায়, কাগজ বাঁচে।';

  @override
  String get labelsAddItem => 'পণ্য যোগ';

  @override
  String get labelsPickItems => 'পণ্যে টিক দিন';

  @override
  String labelsAddItems(String count) {
    return '$countটি পণ্য যোগ করুন';
  }

  @override
  String get labelsFromPurchase => 'কেনার মেমো থেকে';

  @override
  String get labelsTyped => 'হাতে লিখে';

  @override
  String get labelsTypedHelp => 'দোকানের পণ্যের তালিকায় নেই এমন কিছুর লেবেল';

  @override
  String get labelsCodeHint => 'খালি রাখলে নতুন বারকোড হবে';

  @override
  String get labelsCodeBad => 'শুধু ইংরেজি অক্ষর আর অঙ্ক, সর্বোচ্চ ৪০টি';

  @override
  String get labelsHowMany => 'কয়টা লেবেল';

  @override
  String labelForEach(String unit) {
    return 'প্রতি $unit';
  }

  @override
  String labelsAdd(String count) {
    return 'লেবেলে যোগ করুন ($countটি)';
  }

  @override
  String labelsAdded(String count) {
    return '$countটি লেবেল জমা হলো';
  }

  @override
  String get labelsOpen => 'দেখুন';

  @override
  String get labelsPrintNow => 'এখনই ছাপুন';

  @override
  String get labelsAddHelp =>
      'জমা রেখে পরে সব পণ্যের লেবেল একসাথে ছাপলে কাগজ নষ্ট হয় না।';

  @override
  String get labelsNoPurchase => 'লেবেল দেওয়ার মতো কেনা মাল পাওয়া যায়নি';

  @override
  String get labelsNoCode => 'এখনো বারকোড নেই';

  @override
  String get labelsCodeTooLong =>
      'এই মাপে বারকোড স্ক্যান নাও হতে পারে; বড় লেবেল নিন';

  @override
  String get labelsEmpty => 'ছাপার জন্য কোনো লেবেল জমা নেই';

  @override
  String get labelsEmptyBody =>
      'পণ্য যোগ করুন, বা মাল কেনার পর সেখান থেকেই পাঠান।';

  @override
  String get labelsEmptyList => 'তালিকা খালি করুন';

  @override
  String get labelsEmptyConfirm =>
      'জমা থাকা সব লেবেল সরে যাবে, সবার ফোন থেকেই। পণ্যের কিছু হবে না।';

  @override
  String get labelsPrintedTitle => 'ঠিকমতো ছাপা হয়েছে?';

  @override
  String get labelsPrintedBody =>
      'হয়ে থাকলে এগুলো তালিকা থেকে সরিয়ে দিন। না হলে থাক, আবার ছাপতে পারবেন।';

  @override
  String get labelsPaperSection => 'লেবেলের কাগজ';

  @override
  String get labelsPaper => 'লেবেলের মাপ';

  @override
  String labelsPaperA4(String count) {
    return 'A4, এক পাতায় $countটি';
  }

  @override
  String labelsPaperA4Small(String count) {
    return 'A4, এক পাতায় $countটি (ছোট)';
  }

  @override
  String get labelsPaperCustom => 'A4, নিজের মতো ঘর';

  @override
  String labelsPaperRoll(String size) {
    return 'লেবেল প্রিন্টারের রোল, $size মিমি';
  }

  @override
  String get labelsColumns => 'পাশাপাশি কয়টা';

  @override
  String get labelsRows => 'উপর-নিচে কয়টা';

  @override
  String get labelsCutLines => 'কাটার দাগ';

  @override
  String get labelsFrom => 'কত নম্বর ঘর থেকে শুরু';

  @override
  String get labelsShows => 'লেবেলে যা থাকবে';

  @override
  String get labelsShowShop => 'দোকানের নাম';

  @override
  String get labelsShowName => 'পণ্যের নাম';

  @override
  String get labelsShowVariant => 'সাইজ আর রং';

  @override
  String get labelsShowPrice => 'দাম';

  @override
  String get labelsShowNumber => 'বারকোডের নিচে নম্বর';

  @override
  String get labelsShowDate => 'মাল তোলার তারিখ';

  @override
  String labelsTotal(String count) {
    return '$countটি লেবেল';
  }

  @override
  String labelsPages(String count) {
    return '$count পাতা';
  }

  @override
  String labelsPlacesEmpty(String count) {
    return '$countটি ঘর খালি';
  }

  @override
  String get labelsNoneEmpty => 'কোনো ঘর খালি নেই';

  @override
  String get labelsFillPage => 'পাতা ভরে দিন';

  @override
  String get labelsPdf => 'PDF নিন';

  @override
  String get labelsPreview => 'পাতাটা যেমন ছাপা হবে';

  @override
  String get helpLabelsPaper =>
      'এক পাতায় কয়টা লেবেল হবে। ২৪টায় লেবেল বড়, ৬৫টায় ছোট। আগে থেকে কাটা স্টিকার হলে তার ঘরের সংখ্যা মিলিয়ে নিন।';

  @override
  String get helpLabelsCutLines =>
      'লেবেলের চারপাশে হালকা ছেঁড়া দাগ, কাঁচি দিয়ে কাটতে সুবিধা। আগে থেকে কাটা স্টিকারে বন্ধ রাখুন।';

  @override
  String get helpLabelsFrom =>
      'স্টিকারের পাতার প্রথম কয়েকটা আগে ব্যবহার হয়ে গেলে যেখান থেকে খালি, সেই ঘরের নম্বর দিন। বাঁ থেকে ডানে গুনুন।';

  @override
  String get helpLabelsShowDate =>
      'কোন মাল কবে তোলা, লেবেল দেখেই বোঝা যায়। পুরোনো মাল আগে বেচতে কাজে লাগে।';

  @override
  String get helpLabelsShowNumber =>
      'স্ক্যানার না থাকলে এই নম্বর লিখেও পণ্য খোঁজা যায়।';

  @override
  String get labelsBluetooth => 'লেবেল প্রিন্টারে';

  @override
  String get smsReminder => 'SMS';

  @override
  String get setupStepItems => 'পণ্য যোগ করুন';

  @override
  String get setupStepSale => 'প্রথম বিক্রি করুন';

  @override
  String get setupStepStaff => 'কর্মচারী যোগ করুন';

  @override
  String get setupStepPrinter => 'প্রিন্টার যুক্ত করুন';

  @override
  String get setupStepCredit => 'একবার বাকিতে বিক্রি করুন';

  @override
  String get gotIt => 'ঠিক আছে';

  @override
  String get tipPresets =>
      'আপনার দোকানে যা আছে টিক দিন; দাম আর স্টক পরে প্রতিটি পণ্যে বসাবেন।';

  @override
  String get tipItemForm =>
      'শুধু নাম আর বিক্রির দাম লাগবেই; স্টক আর বাকি সব পরে দিলেও চলবে।';

  @override
  String get tipPurchaseForm =>
      'সাপ্লায়ার বেছে যা এসেছে যোগ করুন; সংরক্ষণ করলে স্টক বাড়বে।';

  @override
  String get tipPaymentForm => 'কাস্টমার আর টাকা দিন; তাঁর বাকি থেকে কমে যাবে।';

  @override
  String get tipExpenseForm =>
      'ভাড়া, বিল, চা: এখানে প্রতিটি খরচ লিখলে লাভের হিসাব ঠিক থাকে।';

  @override
  String get tipPos =>
      'নাম লিখুন বা বারকোড স্ক্যান করুন, তারপর টাকা নিয়ে সংরক্ষণ করুন।';

  @override
  String get tipItems => 'পণ্যে চাপ দিলে স্টক আর ইতিহাস; + দিয়ে নতুন পণ্য।';

  @override
  String get tipSales => 'সব মেমো এখানে; চাপ দিয়ে ছাপুন, পাঠান বা ফেরত নিন।';

  @override
  String get tipParties =>
      'কাস্টমার আর সাপ্লায়ার, কার কত বাকি; চাপ দিয়ে টাকা নিন।';

  @override
  String get tipPurchases =>
      'যে মাল কিনেছেন; প্রতিটি চালান লিখলে স্টক ঠিক থাকে।';

  @override
  String get tipExpenses => 'দোকানের খরচ, দিন আর ধরন অনুযায়ী।';

  @override
  String get tipReports => 'যে কোনো দিন বা মাসের বিক্রি, লাভ আর বাকি।';

  @override
  String get tipPayments =>
      'কাস্টমারের কাছ থেকে নেওয়া আর সাপ্লায়ারকে দেওয়া টাকা।';

  @override
  String get tipCashClose => 'দিন শেষে ক্যাশ গুনুন; কত থাকার কথা অ্যাপ দেখাবে।';

  @override
  String get presetTitle => 'তৈরি তালিকা';

  @override
  String get presetHint =>
      'আপনার ধরনের দোকানের জনপ্রিয় পণ্য। টিক দিয়ে যোগ করুন; দাম আর স্টক পরে বসাবেন।';

  @override
  String get presetFromList => 'তৈরি তালিকা থেকে যোগ';

  @override
  String get presetAlreadyAdded => 'আগেই যোগ করা আছে';

  @override
  String presetAddCount(String count) {
    return '$countটি পণ্য যোগ করুন';
  }

  @override
  String presetAdded(String count) {
    return '$countটি পণ্য যোগ হলো; এবার দাম বসান';
  }

  @override
  String get tickAll => 'সব টিক';

  @override
  String get voiceSearch => 'বলে খুঁজুন';

  @override
  String get voiceSpeakNow => 'এবার বলুন…';

  @override
  String get voiceUnavailable => 'এই ফোনে বলে খোঁজা যাচ্ছে না';

  @override
  String get voiceNotHeard =>
      'শোনা গেল না। অ্যাপকে মাইক্রোফোন ব্যবহারের অনুমতি দেওয়া আছে কি না দেখে আবার চেষ্টা করুন।';

  @override
  String get voiceTryAgain => 'আবার বলুন';

  @override
  String get loginNext => 'পরবর্তী';

  @override
  String get passwordLabel => 'পাসওয়ার্ড';

  @override
  String get enterPasswordTitle => 'পাসওয়ার্ড দিন';

  @override
  String get signInButton => 'ঢুকুন';

  @override
  String get useCodeInstead => 'কোড দিয়ে ঢুকুন';

  @override
  String get forgotPassword => 'পাসওয়ার্ড ভুলে গেছি';

  @override
  String get errWrongPassword => 'পাসওয়ার্ড ভুল';

  @override
  String get errPasswordLocked =>
      'অনেকবার ভুল পাসওয়ার্ড। কোড দিয়ে ঢুকুন, বা ১৫ মিনিট পরে আবার চেষ্টা করুন।';

  @override
  String get passwordMin8 => 'কমপক্ষে ৮ অক্ষর দিন';

  @override
  String get newPasswordLabel => 'নতুন পাসওয়ার্ড';

  @override
  String get currentPasswordLabel => 'বর্তমান পাসওয়ার্ড';

  @override
  String get enterCurrentPassword => 'বর্তমান পাসওয়ার্ড দিন';

  @override
  String get setPasswordTitle => 'পাসওয়ার্ড সেট করুন';

  @override
  String get setPasswordBody =>
      'পরের বার কোডের অপেক্ষা ছাড়াই পাসওয়ার্ড দিয়ে ঢুকতে পারবেন।';

  @override
  String get changePasswordBody => 'বদলালে অন্য সব ফোন থেকে লগআউট হবে।';

  @override
  String get setPasswordLater => 'পরে করব';

  @override
  String get changePasswordTitle => 'পাসওয়ার্ড বদলান';

  @override
  String get passwordSaved => 'পাসওয়ার্ড সেভ হয়েছে';

  @override
  String get passwordChanged =>
      'পাসওয়ার্ড বদলানো হয়েছে। অন্য সব ফোন থেকে লগআউট হয়েছে।';

  @override
  String get resetPasswordTitle => 'নতুন পাসওয়ার্ড দিন';

  @override
  String get resetCodeLabel => 'কোড';

  @override
  String get resetAndSignIn => 'সেভ করে ঢুকুন';

  @override
  String get passwordNotSet => 'সেট করা নেই';

  @override
  String get passwordIsSet => 'সেট করা আছে';

  @override
  String get showPassword => 'পাসওয়ার্ড দেখান';

  @override
  String get hidePassword => 'পাসওয়ার্ড লুকান';

  @override
  String get sharePartiesTitle => 'কাস্টমার ও মহাজন';

  @override
  String get sharePartiesHelp =>
      'সব দোকানে একই তালিকা। বাকি থাকে যে দোকান বিক্রি বা কেনা করেছে সেখানেই।';

  @override
  String get shareWithAll => 'সব শাখার সাথে';

  @override
  String get shareWithMain => 'শুধু মূল দোকানের সাথে';

  @override
  String get shareOff => 'বন্ধ';

  @override
  String get featureSharedParties => 'অন্য শাখার কাস্টমার ও মহাজন';

  @override
  String get featureSharedPartiesHint => 'গ্রুপের অন্য দোকানে যোগ করা মানুষ';

  @override
  String get rolePermTradeOnCredit => 'বাকিতে বিক্রি ও কেনা';

  @override
  String get rolePermEditNamePhone => 'নাম-ফোন বদলানো';

  @override
  String get feedback => 'সমস্যা বা পরামর্শ জানান';

  @override
  String get feedbackHint => 'কোনো ভুল, বা নতুন কিছু দরকার হলে';

  @override
  String get feedbackTypeBug => 'সমস্যা';

  @override
  String get feedbackTypeFeature => 'নতুন কিছু চাই';

  @override
  String get feedbackTypeOther => 'অন্য কথা';

  @override
  String get feedbackTitle => 'শিরোনাম';

  @override
  String get feedbackTitleHint => 'এক লাইনে: কী হয়েছে, বা কী চান';

  @override
  String get feedbackDescription => 'বিস্তারিত';

  @override
  String get feedbackDescriptionHint =>
      'কী করছিলেন, কী হওয়ার কথা ছিল, আর কী হলো?';

  @override
  String get feedbackPhotos => 'স্ক্রিনশট (৩টা পর্যন্ত)';

  @override
  String get feedbackWhatGoes =>
      'আপনার নাম, ফোন নম্বর আর অ্যাপের তথ্য সাথে যাবে, যাতে আমরা সমস্যাটা খুঁজে পাই।';

  @override
  String get feedbackSend => 'পাঠান';

  @override
  String feedbackSent(String number) {
    return 'পাঠানো হয়েছে, ধন্যবাদ। নম্বর #$number';
  }

  @override
  String get feedbackTitleTooShort => 'অন্তত ৫ অক্ষর লিখুন';

  @override
  String get feedbackNeedsInternet =>
      'পাঠাতে ইন্টারনেট লাগবে। আপনার লেখা এখানেই আছে, ইন্টারনেট এলে পাঠান।';

  @override
  String get errFeedbackOff =>
      'এখন রিপোর্ট পাঠানো যাচ্ছে না। পরে আবার চেষ্টা করুন।';

  @override
  String get addMoreItems => 'আরও পণ্য যোগ করুন';

  @override
  String get duplicateItem => 'ডুপ্লিকেট';

  @override
  String copyOfName(String name) {
    return '$name (কপি)';
  }

  @override
  String copiedValue(String value) {
    return 'কপি হয়েছে: $value';
  }

  @override
  String advanceAvailable(String amount) {
    return 'অগ্রিম আছে $amount';
  }

  @override
  String get payFromAdvance => 'এই বিল অগ্রিম থেকে কাটুন';

  @override
  String fromAdvanceHelp(String used, String left) {
    return 'অগ্রিম থেকে $used কাটা হবে, $left অগ্রিম থাকবে';
  }

  @override
  String errNotEnoughAdvance(String amount) {
    return 'অগ্রিম থেকে এখন সর্বোচ্চ $amount কাটা যাবে। আবার চেষ্টা করুন।';
  }

  @override
  String get goodNoon => 'শুভ দুপুর';

  @override
  String get goodNight => 'শুভ রাত্রি';

  @override
  String get halfAmount => 'অর্ধেক';

  @override
  String get voiceInputSetting => 'ভয়েস দিয়ে লেখা';

  @override
  String get voiceInputSettingHint => 'খোঁজা আর নামের ঘরে মাইক বাটন দেখাবে';

  @override
  String get sameItemTitle => 'এই পণ্যটা আগে থেকেই আছে';

  @override
  String get sameItemHelp =>
      'নতুন না বানিয়ে এটাই ব্যবহার করলে স্টক আর হিসাব এক জায়গায় থাকবে।';

  @override
  String get useThisItem => 'এটাই ব্যবহার করুন';

  @override
  String get createAnyway => 'তবুও নতুন বানান';

  @override
  String get newItemQuickSave =>
      'নতুন পণ্য। কেনা দাম দিলে দোকানের তালিকাতেও সেভ হবে';

  @override
  String get saveAndAddToCart => 'সেভ করে কার্টে যোগ করুন';

  @override
  String get saveWithMoreDetails => 'আরো তথ্যসহ সেভ';

  @override
  String get pressBackAgainToLeave => 'বের হতে আবার ব্যাক চাপুন';

  @override
  String invoiceFormatRemembered(String format) {
    return 'এখন থেকে এই ফোনে $format। বদলাতে: অ্যাপ সেটিংস → মেমোর ধরন';
  }

  @override
  String get memoDesign => 'মেমোর নকশা';

  @override
  String get memoDesignHelp =>
      'A5 আর A4 কাগজে মেমো দেখতে কেমন হবে। রসিদ প্রিন্টারে সবসময় রসিদই ছাপা হয়।';

  @override
  String get memoDesignRecommended => 'আপনার দোকানের জন্য';

  @override
  String get memoDesignOffline => 'অন্য নকশাগুলো দেখতে ইন্টারনেট চালু করুন।';

  @override
  String get memoPreview => 'মেমো দেখুন';

  @override
  String get memoPreviewHelp =>
      'নমুনা বিক্রি, আপনার এখনকার সেটিং দিয়ে (সেভ করা হোক বা না হোক)।';

  @override
  String get memoPreviewCustomer => 'মোঃ করিম মিয়া';

  @override
  String get memoPreviewAddress => 'স্টেশন রোড';

  @override
  String get memoPreviewItem1 => 'স্যামসাং গ্যালাক্সি A15 (৮/২৫৬)';

  @override
  String get memoPreviewItem2 => '৩৩ ওয়াট চার্জার';

  @override
  String get memoPreviewItem3 => 'সিলিং ফ্যান ৫৬\"';

  @override
  String get memoPreviewWarranty => '১ বছর';

  @override
  String get memoLanguage => 'মেমোর ভাষা';

  @override
  String get memoLanguageApp => 'যে ফোন থেকে ছাপা, তার অ্যাপের ভাষা';

  @override
  String get memoLanguageHelp =>
      'বদলায় শুধু মেমোর নিজের লেখা, তারিখ আর টাকার অঙ্ক। নাম, পণ্য আর নম্বর যেভাবে লেখা আছে সেভাবেই ছাপা হয়।';

  @override
  String get memoInk => 'কালির রং';

  @override
  String get memoInkTemplate => 'নকশার নিজের রং';

  @override
  String get memoInkCustom => 'নিজের রং কোড';

  @override
  String get memoInkInvalid => '#1D4F91 এর মতো রং কোড দিন';

  @override
  String get memoInkHelp => 'গাঢ় রং সাদা-কালো প্রিন্টারেও ভালো ছাপা হয়।';

  @override
  String get memoHeaderSection => 'মেমোর মাথা';

  @override
  String get memoHeaderHelp =>
      'পণ্যের তালিকার উপরে যা ছাপা হয়। কোনো ঘর খালি রাখলে সেখানে কিছু ছাপা হয় না।';

  @override
  String get memoTopLine => 'নামের উপরের লাইন';

  @override
  String get memoTopLineHint => 'যেমন: বিসমিল্লাহির রাহমানির রাহিম';

  @override
  String get memoProprietor => 'প্রোপ্রাইটর (প্রোঃ)';

  @override
  String get memoTagline => 'কী কী পাওয়া যায়';

  @override
  String get memoTaglineHint =>
      'যেমন: এখানে টিভি, ফ্রিজ, এসি ও সব ধরনের ইলেকট্রিক মাল পাওয়া যায়';

  @override
  String get memoLineBreakHelp =>
      'এই দুই ঘরে যেখানে Enter চাপবেন, মেমোতেও সেখান থেকে নতুন লাইন হবে।';

  @override
  String get memoHeadFirst => 'কোনটা ওপরে থাকবে';

  @override
  String get memoGoods => 'কী কী পাওয়া যায়, ছবিতে';

  @override
  String get memoGoodsHelp =>
      'নাম-ঠিকানার নিচে এক সারিতে ছোট ছবি আর নাম ছাপা হয়, মেমোর কালিতেই। নাম বদলানো যায়, ডানের তীর চিহ্ন ধরে টেনে আগে-পরে করা যায়। রসিদ প্রিন্টারে ছাপা হয় না।';

  @override
  String get memoGoodsPick => 'ছবি বাছুন';

  @override
  String memoGoodsCount(String count, String max) {
    return '$maxটির মধ্যে $countটি';
  }

  @override
  String memoGoodsFull(String max) {
    return 'সর্বোচ্চ $maxটি নেওয়া যায়। অন্যটা নিতে আগে একটা বাদ দিন।';
  }

  @override
  String get memoGoodsNone => 'এই নামে কোনো ছবি নেই';

  @override
  String get memoPhones => 'মেমোর নম্বর';

  @override
  String get memoPhonesHelp =>
      'কোন নম্বরে কী আছে টিক দিন; পাশে তাদের লোগো ছাপা হবে।';

  @override
  String get memoAddPhone => 'নম্বর যোগ করুন';

  @override
  String get memoFacebook => 'ফেসবুক পেজ';

  @override
  String get memoFacebookHint => 'facebook.com/yourshop';

  @override
  String get memoWebsite => 'ওয়েবসাইট';

  @override
  String get showContactIconsLabel => 'নম্বরের পাশে লোগো';

  @override
  String get showVerifyQrLabel => 'মেমো যাচাইয়ের QR';

  @override
  String get showVerifyQrHelp => 'কাস্টমার স্ক্যান করে দেখবেন মেমো আসল কিনা।';

  @override
  String get showPaidStampHelp => 'নতুন নকশায় পেছনে হালকা জলছাপ।';

  @override
  String get adminTemplates => 'মেমো টেমপ্লেট';

  @override
  String get adminTemplatesHelp =>
      'দোকানগুলো যে নকশা বাছতে পারে, দোকানের ধরন অনুযায়ী';

  @override
  String get adminTemplateUpload => 'টেমপ্লেট আপলোড';

  @override
  String get adminTemplateBuiltIn => 'অ্যাপের সাথে আছে';

  @override
  String get adminTemplateUploaded => 'আপলোড করা';

  @override
  String get adminTemplateHidden => 'লুকানো';

  @override
  String adminTemplateStoresUsing(String count) {
    return '$countটা দোকান ব্যবহার করছে';
  }

  @override
  String get adminTemplateShopTypes => 'যে ধরনের দোকান দেখবে';

  @override
  String get adminTemplateDefaultFor =>
      'এই ধরনের নতুন দোকান এটা দিয়ে শুরু করবে';

  @override
  String get adminTemplateDefaultHelp =>
      'প্রতিটা ধরনের একটাই থাকে; এখানে টিক দিলে আগেরটা থেকে সরে আসবে। চালু দোকানের নকশা বদলায় না।';

  @override
  String get adminTemplateHide => 'দোকানগুলো থেকে লুকান';

  @override
  String get adminTemplateHideHelp =>
      'আর কেউ বাছতে পারবে না; যারা এখন ব্যবহার করছে তাদেরটা থাকবে।';

  @override
  String get adminTemplateFile => 'টেমপ্লেট ফাইল';

  @override
  String get adminTemplateFileHelp =>
      'ফাইলের লেখা এখানে পেস্ট করুন। ফরম্যাট: সার্ভারের docs/mobile-api/INVOICE_TEMPLATES.md।';

  @override
  String get adminTemplatePaste => 'পেস্ট করুন';

  @override
  String get adminTemplateCheck => 'যাচাই ও প্রিভিউ';

  @override
  String get adminTemplateNotJson =>
      'এটা টেমপ্লেট ফাইল নয় (JSON হিসেবে পড়া যাচ্ছে না)।';

  @override
  String get adminTemplateNotDrawable =>
      'এই অ্যাপ ফাইলটার সব অংশ আঁকতে পারে না: ব্লক আর স্টাইল দেখুন, বা অ্যাপ আপডেট করুন।';

  @override
  String get adminTemplateReplace => 'ফাইল বদলান';

  @override
  String get adminTemplateReplaceHelp =>
      'যে দোকানগুলো এটা ব্যবহার করে, সবাই নতুনটা ছাপবে।';

  @override
  String get adminTemplateUploaded1 => 'টেমপ্লেট আপলোড হয়েছে';

  @override
  String get keyboardShortcuts => 'কীবোর্ড শর্টকাট';

  @override
  String get shortcutSave => 'সেভ (পাতার মূল বাটন)';

  @override
  String get shortcutBack => 'পাতা থেকে পেছনে';

  @override
  String get shortcutHelp => 'এই তালিকা';

  @override
  String get memoLogoSection => 'লোগো';

  @override
  String get memoLogoHelp =>
      'প্রতিটা মেমোয় দোকানের লোগো। এখানে বদলালে দোকানের লোগোও বদলায়।';

  @override
  String get memoShowLogo => 'মেমোয় লোগো দেখান';

  @override
  String get memoLogoPosition => 'লোগোর জায়গা';

  @override
  String get memoLogoLeft => 'বাঁয়ে';

  @override
  String get memoLogoCenter => 'নামের উপরে';

  @override
  String get memoLogoRight => 'ডানে';

  @override
  String get memoLivePreviewHint =>
      'নমুনা বিক্রি, আপনার এখনকার সেটিং দিয়ে। চাপ দিলে বড় করে দেখাবে।';

  @override
  String get roleLowStockAlerts => 'স্টক কমার নোটিফিকেশন';

  @override
  String get roleLowStockAlertsHelp =>
      'কোনো পণ্যের স্টক সীমায় নামলে জানবে। মালিক সবসময় জানেন।';

  @override
  String get lowStockDelayTitle => 'স্টক কমলে কতক্ষণ পরে জানাবে';

  @override
  String buyShortItems(String count) {
    return 'ক্রয় করুন ($countটি পণ্য)';
  }

  @override
  String advanceGoesBack(String amount) {
    return 'অগ্রিম থেকে কাটা $amount আবার অগ্রিমে ফেরত যাবে।';
  }

  @override
  String get paidFromAdvanceLabel => 'অগ্রিম থেকে কাটা';

  @override
  String get loginTagline => 'আপনার দোকানের সব হিসাব এক জায়গায়';

  @override
  String get shopTypePaddy => 'ধান-চাল';

  @override
  String get shopTypePaddyExamples => 'ধান-চাল কেনাবেচা, মণ আর কেজিতে';

  @override
  String get paddyKg => 'কেজি';

  @override
  String paddyMaundKg(String maunds, String kg) {
    return '$maunds মণ $kg কেজি';
  }

  @override
  String paddyMaundsOnly(String maunds) {
    return '$maunds মণ';
  }

  @override
  String paddyKgOnly(String kg) {
    return '$kg কেজি';
  }

  @override
  String get paddyWeighTitle => 'ওজন ও দর';

  @override
  String get paddyGrossWeight => 'মোট ওজন';

  @override
  String get paddyBags => 'বস্তা';

  @override
  String get paddyBagDeduct => 'বস্তা প্রতি বাদ';

  @override
  String get paddyMaundDeduct => 'মণ প্রতি বাদ (ধলতা)';

  @override
  String get paddyPercentDeduct => 'শতাংশে বাদ';

  @override
  String get paddyRatePerMaund => 'মণ প্রতি দর';

  @override
  String get paddyDeduction => 'বাদ';

  @override
  String get paddyNetWeight => 'আসল ওজন';

  @override
  String get paddyAmount => 'টাকা';

  @override
  String paddyDeductBags(String kg) {
    return 'বস্তা $kg';
  }

  @override
  String paddyDeductMaund(String kg) {
    return 'ধলতা $kg';
  }

  @override
  String paddyDeductPercent(String kg) {
    return 'শতাংশ $kg';
  }

  @override
  String paddyBagsCount(String count) {
    return '$count বস্তা';
  }

  @override
  String get paddyAddWeight => 'ওজন লিখুন';

  @override
  String get paddyNothingLeft => 'বাদ দেওয়ার পর ওজন কিছু থাকছে না';

  @override
  String get duePaidQuestion => 'টাকা পেয়েছেন?';

  @override
  String duePaidFull(String amount) {
    return 'পেয়েছি $amount';
  }

  @override
  String get duePaidPart => 'আংশিক পেয়েছি';

  @override
  String get dueNewDate => 'না, নতুন তারিখ';

  @override
  String get dueNewDateTitle => 'নতুন পেমেন্ট তারিখ';

  @override
  String get dueNewDateSaved => 'নতুন তারিখ সেভ হয়েছে';

  @override
  String get dueNewDateSms => 'সেই দিন কাস্টমারকে SMS যাবে';

  @override
  String get dueNewDatePast => 'সামনের একটা সময় দিন';

  @override
  String get buySms => 'SMS কিনুন';

  @override
  String get installmentSwitch => 'কিস্তিতে';

  @override
  String get installmentSwitchHelp => 'বাকিটা ভাগ ভাগ করে দেবে';

  @override
  String installmentCountRange(String max) {
    return '১ থেকে $max-এর মধ্যে দিন';
  }

  @override
  String get itemEmiAllowed => 'কিস্তিতে বেচা যায়';

  @override
  String get itemEmiAllowedHelp => 'বিক্রির সময় কিস্তির সুইচ আসবে';

  @override
  String get installmentsLate => 'বাকি পড়া';

  @override
  String get noInstallmentsToday => 'আজ কোনো কিস্তি নেই';

  @override
  String get noInstallmentsLate => 'কারো কিস্তি বাকি পড়েনি';

  @override
  String takeAmount(String amount) {
    return '$amount নিলাম';
  }

  @override
  String get takeOther => 'অন্য অঙ্ক';

  @override
  String installmentEachDay(String amount) {
    return 'দিনে $amount';
  }

  @override
  String installmentEachWeek(String amount) {
    return 'সপ্তাহে $amount';
  }

  @override
  String installmentEachMonth(String amount) {
    return 'মাসে $amount';
  }

  @override
  String get installmentCard => 'কিস্তির কার্ড';

  @override
  String installmentPaidOn(String date) {
    return 'দিয়েছে $date';
  }

  @override
  String installmentPartPaid(String amount) {
    return '$amount দিয়েছে';
  }

  @override
  String get installmentPaidOff => 'সব শোধ';

  @override
  String get installmentClosed => 'বন্ধ';

  @override
  String get smsEventInstallment => 'কিস্তি মনে করানো';

  @override
  String get smsEventInstallmentHelp =>
      'কিস্তির আগের দিন নিজে থেকেই যায়, না দিলে আবার যায়';

  @override
  String get featureMemoTemplates => 'মেমোর ডিজাইন বাছাই';

  @override
  String get featureMemoDesign => 'নিজের মতো মেমো সাজানো, আমাদের লাইন ছাড়া';

  @override
  String get featureDueAutoSms => 'বাকির তারিখে কাস্টমারকে নিজে থেকে SMS';

  @override
  String get featureLowStockSoon => 'স্টক কমলে কয়েক মিনিটেই খবর';

  @override
  String get featureDailyReport => 'দিনের রিপোর্ট নোটিফিকেশন';

  @override
  String get memoMadeWithTitle => 'মেমোর নিচের লাইন';

  @override
  String get lowStockNightly => 'দিনে একবার, রাতে';

  @override
  String get smsSaleWithDateNow => 'মোট, বাকি আর দেওয়ার দিন এখনই জানিয়ে দেবে';

  @override
  String installmentLast(String amount) {
    return 'শেষটা $amount';
  }

  @override
  String get addSecondUnit => 'দ্বিতীয় একক (১ বক্স = ১২ পিস)';

  @override
  String get pickUnitFirst => 'আগে উপরে প্রথম একক বাছুন';

  @override
  String setupStepsLeft(String count) {
    return 'আর $countটা ধাপ বাকি';
  }

  @override
  String setupStepsDone(String done, String total) {
    return '$totalটির $doneটি';
  }

  @override
  String get moduleGroupItems => 'পণ্য ও স্টক';

  @override
  String get moduleGroupMoney => 'টাকা ও খরচ';

  @override
  String get moduleGroupTeam => 'টিম ও বড় দোকান';

  @override
  String get findFeature => 'ফিচার খুঁজুন: কিস্তি, মেয়াদ…';

  @override
  String noFeatureMatches(String query) {
    return '\"$query\" নামে কোনো ফিচার নেই';
  }

  @override
  String get whatYouCanDo => 'কী কী করা যায়';

  @override
  String get whatYouCanDoHint => 'প্রতিটা ফিচার এক লাইনে, এক চাপে খুলুন';

  @override
  String get searchPages => 'পাতা ও ফিচার';

  @override
  String get openFeature => 'খুলুন';

  @override
  String get turnOnFeature => 'চালু করুন';

  @override
  String get featureOff => 'বন্ধ আছে';

  @override
  String get featNewSale => 'মেমো বানান, টাকা নিন, ছাপুন বা পাঠান';

  @override
  String get featMemos => 'সব মেমো: দেখা, ছাপা, ঠিক করা, বাতিল';

  @override
  String get featSalesReturns => 'কাস্টমার মাল ফেরত দিলে স্টক আর টাকা ঠিক হয়';

  @override
  String get featPriceChecker => 'বারকোড স্ক্যান করে দাম দেখুন';

  @override
  String get featNewItem => 'নাম আর দাম দিলেই হয়; একক, ছবি, বারকোড পরে';

  @override
  String get featPresets =>
      'আপনার ধরনের দোকানের পণ্য টিক দিয়ে একসাথে যোগ করুন';

  @override
  String get featStock => 'কোন পণ্য কত আছে';

  @override
  String get featRestockTitle => 'কমে আসা পণ্য';

  @override
  String get featRestock => 'যা শেষ হয়ে আসছে, এখান থেকেই কিনুন';

  @override
  String get featPurchase => 'মাল কিনলে স্টক বাড়ে, বাকি মহাজনের খাতায় ওঠে';

  @override
  String get featPurchaseReturns => 'মহাজনকে মাল ফেরত দিলে';

  @override
  String get featTransfers => 'এক শাখা থেকে আরেক শাখায় মাল';

  @override
  String get featCategories => 'পণ্য ভাগ করে সাজান';

  @override
  String get featUnits => 'পিস, বক্স, কেজি: নিজের একক বানান';

  @override
  String get featPayments => 'কাস্টমারের টাকা নেওয়া, মহাজনকে দেওয়া';

  @override
  String get featExpenses => 'ভাড়া, বিল, চা-নাস্তা: কোথায় কত গেল';

  @override
  String get featCashClose => 'দিন শেষে ড্রয়ারের টাকা গুনে মেলান';

  @override
  String get featReports => 'কত বিক্রি, কত লাভ, কী বেশি চলে';

  @override
  String get featAllShops => 'সব শাখার হিসাব এক পাতায়';

  @override
  String get featKhata => 'কে কত দেবে, কাকে কত দেবেন';

  @override
  String get featSms => 'বিক্রি, বাকি আর তারিখের কথা কাস্টমারকে SMS-এ';

  @override
  String get featLeaves => 'কর্মীর ছুটি চাওয়া আর মঞ্জুর';

  @override
  String get featMemoSettings => 'মেমোর নকশা, লোগো, ভাষা আর কাগজের মাপ';

  @override
  String get featPrinter =>
      'ব্লুটুথ প্রিন্টার জোড়া, বিক্রির পর নিজে থেকে ছাপা';

  @override
  String get featMembers => 'কর্মচারীকে তার নিজের নম্বরে দোকানে ঢুকতে দিন';

  @override
  String get featPlan => 'কোন প্ল্যানে কী আছে, SMS কেনা';

  @override
  String profitPer100(String amount) {
    return '১০০ টাকায় $amount টাকা';
  }

  @override
  String get stillToCollect => 'এখনো পাবেন';

  @override
  String get moreFigures => 'আরও হিসাব';

  @override
  String get priceFor => 'দাম কোন এককের';

  @override
  String equalsPerUnit(String price, String unit) {
    return '= প্রতি $unit $price';
  }

  @override
  String get installmentOver => 'কতদিনে শোধ হবে';

  @override
  String get installmentHowOften => 'কতদিন পর পর কিস্তি';

  @override
  String monthsCount(String count) {
    return '$count মাস';
  }

  @override
  String get oneMonth => '১ মাস';

  @override
  String yearsCount(String count) {
    return '$count বছর';
  }

  @override
  String get oneYear => '১ বছর';

  @override
  String everyNDays(String days) {
    return '$days দিন পর পর';
  }

  @override
  String installmentEachN(String amount, String days) {
    return '$days দিন পর পর $amount';
  }

  @override
  String installmentSum(String count, String each) {
    return '$count কিস্তি × $each';
  }

  @override
  String installmentLastDay(String date) {
    return 'শেষ কিস্তি $date';
  }

  @override
  String installmentTotal(String total) {
    return 'মোট $total';
  }

  @override
  String installmentTotalMore(String total, String extra) {
    return 'মোট $total, নগদের চেয়ে $extra বেশি';
  }

  @override
  String get installmentSettingsTitle => 'কিস্তি সেটিংস';

  @override
  String get installmentSettingsHint => 'কতদিন পর পর কিস্তি, কতদিনে শোধ';

  @override
  String get installmentKindsHelp =>
      'যেগুলো চালু, কিস্তিতে বিক্রির সময় সেগুলো থেকে বেছে নেবেন। চলতি কিস্তি বদলাবে না।';

  @override
  String get installmentAddKind => 'নিজের নিয়ম যোগ করুন';

  @override
  String get installmentAddKindHelp =>
      'কতদিন পর পর কিস্তি নেবেন? যেমন ১০ বা ১৫ দিন।';

  @override
  String get installmentDaysLabel => 'কত দিন পর পর';

  @override
  String installmentDaysRange(String min, String max) {
    return '$min থেকে $max দিনের মধ্যে দিন';
  }

  @override
  String get installmentKindTaken => 'এটা তালিকায় আগে থেকেই আছে';

  @override
  String get installmentKeepOne => 'অন্তত একটা চালু রাখুন';

  @override
  String get installmentMonthsHelp =>
      'বিক্রির সময় এই মেয়াদগুলো থেকে বেছে নিলেই কয় কিস্তি আর কত করে, নিজে হিসাব হয়ে যাবে।';

  @override
  String get installmentReminderRow => 'কিস্তি মনে করানোর SMS';

  @override
  String get installmentOther => 'অন্য';

  @override
  String get smsEventSaleInstallment => 'কিস্তিতে বিক্রি';

  @override
  String get smsPlaceholderPayDate => 'কবে দেবে';

  @override
  String get smsPlaceholderCount => 'কয় কিস্তি';

  @override
  String get smsPlaceholderEach => 'কিস্তির টাকা';

  @override
  String get navPurchases => 'কেনা';

  @override
  String get payCustomer => 'কাস্টমারকে পরিশোধ';

  @override
  String owedToCustomer(String amount) {
    return 'কাস্টমারের $amount পাওনা থাকবে';
  }

  @override
  String changeBackFromCustomer(String amount) {
    return 'কাস্টমার $amount ফেরত দেবেন';
  }

  @override
  String get tapToChooseSupplier => 'মহাজন বেছে নিতে ট্যাপ করুন';

  @override
  String get homeTilesTitle => 'হোমের বাটন সাজান';

  @override
  String get homeTilesHint => 'কোন বাটন থাকবে, কোনটা আগে';

  @override
  String get homeTilesHelp =>
      'চেপে ধরে টেনে আগে-পরে সাজান। অন্যদের হোমে কিছু বদলাবে না।';

  @override
  String get homeTilesHelpMouse =>
      'মাউসে টেনে আগে-পরে সাজান। অন্যদের হোমে কিছু বদলাবে না।';

  @override
  String homeTilesLeft(String count, String left) {
    return 'হোমে $countটা বাটন, আরও $leftটা দেওয়া যায়';
  }

  @override
  String homeTilesFull(String count) {
    return '$countটা বাটন হয়ে গেছে। নতুন দিতে আগে একটা সরান।';
  }

  @override
  String get homeTilesReset => 'আগের মতো';

  @override
  String get homeTilesMove => 'সরান';

  @override
  String get homeTilesKeepOne => 'অন্তত একটা বাটন রাখুন';

  @override
  String get billPartiesTitle => 'কার তালিকা আগে দেখাবে';

  @override
  String get billPartiesHint =>
      'বিক্রি বা কেনার সময় উপরের সুইচ থেকে যেকোনোটা বাছা যায়; এটা শুধু শুরুটা।';

  @override
  String get billPartySale => 'নতুন বিক্রিতে';

  @override
  String get billPartyPurchase => 'নতুন কেনায়';

  @override
  String get findSettingOrFeature => 'সেটিং বা ফিচার খুঁজুন';

  @override
  String noSettingOrFeature(String query) {
    return '\"$query\" নামে কোনো সেটিং বা ফিচার নেই';
  }

  @override
  String get foundSetting => 'সেটিং';

  @override
  String get foundFeature => 'ফিচার';

  @override
  String get helpAppLock =>
      'অ্যাপ খুলতে পিন বা আঙুলের ছাপ লাগবে। ফোন অন্যের হাতে গেলেও দোকানের হিসাব কেউ দেখতে পারবে না।';

  @override
  String get helpHideCost =>
      'এই ফোনে পণ্যের কেনা দাম আর লাভ দেখা যাবে না। কাস্টমারের সামনে ফোন খুলে দাম দেখানোর সময় কাজে লাগে। অন্য ফোনে কিছু বদলাবে না।';

  @override
  String get helpAppearance =>
      'অ্যাপ সাদা না কালো রঙে দেখাবে তা এখানে বাছুন। \"সিস্টেম\" দিলে ফোনের সেটিং যেমন, অ্যাপও তেমন থাকবে। রাতে কালোটা চোখে আরাম দেয়।';

  @override
  String get helpLanguage =>
      'অ্যাপের সব লেখা বাংলায় না ইংরেজিতে দেখাবে। শুধু এই ফোনে বদলায়; মেমো আর SMS-এর ভাষা আলাদা সেটিংয়ে।';

  @override
  String get helpInvoiceFormat =>
      'এই ফোন থেকে মেমো ছাপলে বা পাঠালে কোন মাপে হবে: A4, A5, না রসিদের রোল। \"প্রতিবার জিজ্ঞেস\" রাখলে প্রতিবার বেছে নিতে পারবেন।';

  @override
  String get helpBeepOnScan =>
      'বারকোড বা সিরিয়াল ঠিকমতো পড়া হলে একটা শব্দ হবে। স্ক্রিনের দিকে না তাকিয়েও বুঝবেন পণ্যটা উঠেছে।';

  @override
  String get helpVibrateOnScan =>
      'বারকোড পড়া হলে ফোন একটু কাঁপবে। দোকানে শব্দ বেশি থাকলে কাজে লাগে।';

  @override
  String get helpAutoZoomOnScan =>
      'ছোট বা দূরের বারকোড পড়তে ক্যামেরা নিজে থেকে কাছে-দূরে করবে। আপনাকে ফোন নাড়াতে হবে না।';

  @override
  String get helpVoiceInputSetting =>
      'খোঁজা আর নাম লেখার ঘরে মাইকের বোতাম আসবে। টাইপ না করে মুখে বললেই লেখা হয়ে যাবে।';

  @override
  String get helpSyncCatalogNow =>
      'সার্ভার থেকে সব পণ্যের নতুন তালিকা এখনই এই ফোনে নামাবে। অন্য কেউ পণ্য বা দাম বদলেছে কিন্তু এখানে দেখা যাচ্ছে না, তখন চাপুন।';

  @override
  String get helpUpdateCheck =>
      'অ্যাপের নতুন ভার্সন এসেছে কিনা দেখবে, আর এলে এখান থেকেই নিতে পারবেন। আপডেটে আপনার কোনো তথ্য মোছে না।';

  @override
  String get helpHomeTilesTitle =>
      'হোম পাতায় কোন বোতাম থাকবে আর কোনটা আগে, তা নিজের মতো সাজান। যেটা বেশি লাগে সেটা সামনে রাখুন। শুধু এই ফোনে বদলায়।';

  @override
  String get helpBluetoothPrinter =>
      'ব্লুটুথ রসিদ প্রিন্টার এখানে একবার যুক্ত করলে বিক্রির পর এক চাপে মেমো ছাপা যাবে।';

  @override
  String get helpPrinterAutoPrint =>
      'বিক্রি সেভ হলেই এক কপি মেমো নিজে থেকে ছাপা হবে, আলাদা করে চাপতে হবে না। প্রতি বিক্রিতে মেমো দিলে চালু রাখুন।';

  @override
  String get helpName =>
      'আপনার নাম। আপনি যে মেমো বা হিসাব লেখেন, দোকানের অন্যরা সেখানে এই নাম দেখবে।';

  @override
  String get helpMobileNumber =>
      'এই নম্বর দিয়ে অ্যাপে ঢোকা যায়। নম্বর বদলালে নতুন নম্বরে কোড পাঠিয়ে মিলিয়ে নেওয়া হবে।';

  @override
  String get helpPasswordLabel =>
      'কোডের জন্য অপেক্ষা না করে পাসওয়ার্ড দিয়েও ঢোকা যায়। কাউকে বলবেন না।';

  @override
  String get helpSignedInDevices =>
      'কোন কোন ফোন বা কম্পিউটারে আপনার অ্যাকাউন্ট খোলা আছে তার তালিকা। ফোন হারালে বা অচেনা কিছু দেখলে এখান থেকে বের করে দিন।';

  @override
  String get helpEmail =>
      'ইমেইল ঠিকানা। মেমো বা হিসাব ইমেইলে পাঠাতে আর দরকারে যোগাযোগ করতে কাজে লাগে।';

  @override
  String get helpBillPartiesTitle =>
      'নতুন বিক্রি বা কেনা লেখার সময় আগে কার তালিকা খুলবে: কাস্টমার না মহাজন। যার সাথে বেশি কাজ তাকে আগে রাখুন। বিলের উপরের সুইচ থেকে যেকোনো সময় অন্যটা বাছা যায়।';

  @override
  String get helpPartyFieldFatherName =>
      'কাস্টমারের পিতার নাম লেখার ঘর। একই নামের কয়েকজন থাকলে কে কোনজন বোঝা যায়।';

  @override
  String get helpPartyFieldNid =>
      'জাতীয় পরিচয়পত্রের নম্বর। বাকিতে বা কিস্তিতে দেওয়ার আগে রাখলে টাকা আদায়ে ভরসা থাকে। পুরো নম্বর শুধু মালিক দেখতে পান।';

  @override
  String get helpPartyFieldNidPhoto =>
      'জাতীয় পরিচয়পত্রের দুই পাশের ছবি। ছবি গোপন থাকে, শুধু মালিক খুলতে পারেন।';

  @override
  String get helpPartyFieldGuarantor =>
      'কাস্টমার টাকা না দিলে যার কাছে যাওয়া যাবে, তার নাম আর মোবাইল। বড় বাকি বা কিস্তিতে কাজে লাগে।';

  @override
  String get helpPartyFieldOtherPapers =>
      'চুক্তিপত্র, চেকের ছবি বা অন্য কাগজ জমা রাখার জায়গা। গোপন থাকে, শুধু মালিক খুলতে পারেন।';

  @override
  String get helpInstallmentHowOften =>
      'কাস্টমার কতদিন পর পর কিস্তি দেবে: প্রতিদিন, প্রতি সপ্তাহে, প্রতি মাসে, না নিজের ঠিক করা দিনে। যেগুলো চালু, বিক্রির সময় সেগুলোই দেখাবে।';

  @override
  String get helpInstallmentOver =>
      'কত মাসে পুরো টাকা শোধ হবে। বিক্রির সময় একটা বাছলে কয় কিস্তি আর প্রতিবার কত, অ্যাপ নিজে হিসাব করে দেবে।';

  @override
  String get helpSerialNumberTracking =>
      'প্রতিটা পণ্যের আলাদা সিরিয়াল বা IMEI নম্বর রাখবে। কোন ফোন কাকে, কবে বেচলেন পরে নম্বর দিয়ে খুঁজে পাবেন। মোবাইল, ফ্রিজ, টিভির দোকানে কাজে লাগে।';

  @override
  String get helpMrp =>
      'প্যাকেটের গায়ে লেখা দাম রাখার ঘর। আপনি কম দামে বেচলে কাস্টমার বুঝবে কত ছাড় পেল।';

  @override
  String get helpWholesalePrice =>
      'খুচরার পাশে পাইকারি দাম আর কতটা নিলে পাইকারি, তা রাখার ঘর। বেশি মাল নিলে কম দামে বেচলে চালু করুন।';

  @override
  String get helpTaxRate =>
      'পণ্যের ভ্যাট বা ট্যাক্সের হার লিখে রাখার ঘর। এটা শুধু লেখা থাকে, বিলের দামে নিজে থেকে যোগ হয় না।';

  @override
  String get helpDescription =>
      'পণ্য সম্পর্কে দু-এক কথা লেখার ঘর, যেমন মডেল, মাপ বা কী দিয়ে তৈরি। না লাগলে বন্ধ রাখুন, ফর্ম ছোট থাকবে।';

  @override
  String get helpCategory =>
      'পণ্য ভাগে ভাগে রাখার ঘর, যেমন চাল, তেল, সাবান। পণ্য বেশি হলে খুঁজে পাওয়া আর কোন ভাগে কত বিক্রি দেখা সহজ হয়।';

  @override
  String get helpEnableWarranty =>
      'কোন জিনিসে কতদিনের ওয়ারেন্টি দিলেন অ্যাপ মনে রাখবে, আর ফেরত এলে সার্ভিসের হিসাবও রাখা যাবে। ইলেকট্রনিকস দোকানে কাজে লাগে।';

  @override
  String get helpPrintWarrantyOnInvoice =>
      'মেমোতে পণ্যের নিচে ওয়ারেন্টি কতদিন আর কবে শেষ, তা ছাপা হবে। কাস্টমারকে আলাদা কার্ড দিতে হয় না।';

  @override
  String get helpMemoDesign =>
      'মেমো দেখতে কেমন হবে তা তৈরি করা কয়েকটা নকশা থেকে বাছুন। দোকানের ধরন অনুযায়ী নকশা দেখানো হয়।';

  @override
  String get helpMemoInk =>
      'মেমোর দাগ আর শিরোনামের রং। দোকানের সাইনবোর্ড বা প্যাডের রঙের সাথে মিলিয়ে নিতে পারেন।';

  @override
  String get helpMemoLanguage =>
      'মেমোর লেখা বাংলায় না ইংরেজিতে ছাপা হবে। অ্যাপের ভাষা এতে বদলায় না।';

  @override
  String get helpInvoicePaper =>
      'মেমো কোন মাপের কাগজে ছাপা হবে: A4, A5 না রসিদের রোল। প্রিন্টারে যে কাগজ লাগানো সেটাই দিন, নাহলে লেখা কেটে যায় বা ছোট আসে।';

  @override
  String get helpInvoiceDocumentName =>
      'মেমোর উপরে বড় করে কী লেখা থাকবে, যেমন মেমো, বিল বা ইনভয়েস।';

  @override
  String get helpMemoHeadFirst =>
      'মেমোর মাথায় \"কী কী পাওয়া যায়\" আগে ছাপা হবে, না ঠিকানা আগে। উপরের মেমোতে সাথে সাথে দেখা যায়।';

  @override
  String get helpMemoGoods =>
      'দোকানে কী পাওয়া যায় তার ছোট ছবি মেমোর মাথায় ছাপা হয়, যেমন রাউটার, মোবাইল, ফ্যান। ছাপাখানার মেমো প্যাডের মতো; কাস্টমার এক নজরে বোঝে।';

  @override
  String get helpMemoShowLogo =>
      'মেমোর উপরে দোকানের লোগো ছাপা হবে। কাস্টমার দোকান মনে রাখে, মেমোও আসল মনে হয়।';

  @override
  String get helpShowContactIconsLabel =>
      'দোকানের নম্বরের পাশে ফোন, WhatsApp, বিকাশের মতো ছোট চিহ্ন দেখাবে। কোন নম্বরে কী, কাস্টমার এক নজরে বুঝবে।';

  @override
  String get helpShowCustomerPhoneLabel =>
      'মেমোতে কাস্টমারের নামের নিচে তার মোবাইল নম্বর ছাপা হবে। পরে মেমো দেখেই যোগাযোগ করা যায়।';

  @override
  String get helpShowCustomerAddressLabel =>
      'মেমোতে কাস্টমারের ঠিকানা ছাপা হবে। মাল বাসায় বা দোকানে পৌঁছে দিলে কাজে লাগে।';

  @override
  String get helpShowInvoiceBarcode =>
      'মেমোতে একটা বারকোড থাকবে। কাস্টমার পরে মেমো আনলে স্ক্যান করেই বিক্রিটা খুলে যাবে, ফেরত বা বদল সহজ হয়।';

  @override
  String get helpShowVerifyQrLabel =>
      'মেমোতে একটা QR থাকবে। কাস্টমার ফোনে স্ক্যান করে দেখতে পাবে মেমোটা আসল কিনা। নকল মেমো ঠেকাতে কাজে লাগে।';

  @override
  String get helpShowAmountInWordsLabel =>
      'মোট টাকা অঙ্কের সাথে কথায়ও লেখা থাকবে, যেমন \"এক হাজার দুইশ টাকা মাত্র\"। পরে কেউ অঙ্ক বদলাতে পারবে না।';

  @override
  String get helpShowPaidStamp =>
      'মেমোর পেছনে হালকা করে \"পরিশোধ\" বা \"বাকি\" লেখা সিল থাকবে। এক নজরে বোঝা যায় টাকা পাওয়া গেছে কিনা।';

  @override
  String get helpShowSignatureLines =>
      'মেমোর নিচে বিক্রেতা আর ক্রেতার সই করার জায়গা থাকবে। বাকি বা বড় বিক্রিতে প্রমাণ হিসেবে কাজে লাগে।';

  @override
  String get helpShowTotalQuantityLabel =>
      'মেমোর নিচে মোট কয়টা মাল গেল তা লেখা থাকবে। মাল গুনে মিলিয়ে দেওয়া সহজ হয়।';

  @override
  String get helpInvoiceTermsLabel =>
      'দোকানের নিয়ম, যেমন \"বিক্রীত মাল ৭ দিনের মধ্যে বদলানো যাবে\"। প্রতিটা মেমোর নিচে ছাপা হয়।';

  @override
  String get helpInvoiceFooterLabel =>
      'মেমোর একদম শেষে ছোট একটা কথা, যেমন \"আবার আসবেন, ধন্যবাদ\"।';

  @override
  String get helpSmsEnabledLabel =>
      'কাস্টমারকে SMS পাঠানোর মূল সুইচ। বন্ধ করলে দোকান থেকে কোনো SMS যাবে না, নিচের সুইচগুলো যাই থাকুক।';

  @override
  String get helpSmsDefaultLanguage =>
      'কাস্টমার কোন ভাষায় SMS পাবে। বাংলায় একটা SMS-এ কম অক্ষর ধরে, তাই লম্বা হলে দুটো SMS-এর খরচ হয়।';

  @override
  String get helpSmsEventDueReminder =>
      'যার কাছে টাকা পাবেন, তার পাতা থেকে এক চাপে বাকির কথা মনে করিয়ে SMS পাঠাতে পারবেন।';

  @override
  String get helpSmsEventSaleDue =>
      'বাকিতে বা কিস্তিতে বিক্রির পর কাস্টমারকে জানাবে মোট কত, কত দিল, কত বাকি। কিস্তি হলে পরের কিস্তির তারিখও থাকে।';

  @override
  String get helpSmsEventSalePaid =>
      'পুরো টাকা দিয়ে কিনলে কাস্টমারকে রসিদের মতো একটা SMS পাঠানোর সুযোগ দেবে। প্রতিবার একটা SMS খরচ হয়।';

  @override
  String get helpSmsEventDueToday =>
      'কাস্টমার যেদিন টাকা দেবে বলেছিল, সেদিন নিজে থেকে মনে করিয়ে SMS যাবে। প্রতি বিলে একবারই যায়।';

  @override
  String get helpSmsEventPayment =>
      'কাস্টমারের কাছ থেকে টাকা নেওয়ার পর \"কত পেলাম, কত বাকি\" লিখে SMS পাঠানোর সুযোগ দেবে।';

  @override
  String get helpSmsEventInstallment =>
      'কিস্তির আগের দিন কাস্টমারকে নিজে থেকে মনে করিয়ে দেবে, আর না দিলে আবার জানাবে। আপনাকে ফোন করতে হয় না।';

  @override
  String get helpNotificationsPushToggle =>
      'অ্যাপ বন্ধ থাকলেও জরুরি খবর এই ফোনে চলে আসবে, যেমন টাকা জমা বা স্টক শেষ। বন্ধ করলে শুধু অ্যাপের ঘণ্টায় দেখাবে।';

  @override
  String get helpNotifKindPaymentReminder =>
      'আজ কার টাকা বা কিস্তি দেওয়ার কথা, তা সময়মতো মনে করিয়ে দেবে।';

  @override
  String get helpNotifKindPaymentReceived =>
      'দোকানের কেউ টাকা জমা নিলে আপনাকে জানাবে। দোকানে না থেকেও খবর পাবেন।';

  @override
  String get helpNotifKindLowStock =>
      'কোনো পণ্য ফুরিয়ে এলে জানাবে, যাতে সময়মতো মাল আনতে পারেন।';

  @override
  String get helpNotifKindDailyReport =>
      'দিন শেষে সারাদিনের বিক্রি আর হিসাব ছোট করে জানাবে।';

  @override
  String get helpNotifKindWeeklyReport =>
      'সপ্তাহ শেষে পুরো সপ্তাহের বিক্রি আর হিসাব ছোট করে জানাবে।';

  @override
  String get helpNotifKindMonthlyReport =>
      'মাস শেষে পুরো মাসের বিক্রি আর হিসাব ছোট করে জানাবে।';

  @override
  String get helpNotifKindWarranty =>
      'সার্ভিসে দেওয়া জিনিস ফেরত এলো কিনা, কোনটা আটকে আছে, সেই খবর জানাবে।';

  @override
  String get helpLowStockDelayTitle =>
      'স্টক কমে গেলে সাথে সাথে নয়, এত মিনিট পরে জানাবে। এর মধ্যে মাল ঢুকিয়ে ফেললে অযথা খবর আসবে না।';

  @override
  String get helpNotificationsQuietToggle =>
      'রাতে বা যে সময় ঠিক করবেন, তখন ফোন বাজবে না। টাকা জমা হওয়ার খবর তবু আসবে।';

  @override
  String get helpModuleSerial =>
      'মোবাইল, টিভি, ফ্রিজের মতো জিনিস একটা একটা করে IMEI বা সিরিয়াল নম্বর ধরে কেনা-বেচা যায়। কোনটা কাকে দিলেন, ওয়ারেন্টি আছে কিনা, নম্বর দিলেই বেরিয়ে আসে।';

  @override
  String get helpModuleWarranty =>
      'কোন জিনিসের ওয়ারেন্টি কবে শেষ, আর ফেরত আসা জিনিস কোথায় আছে, সব এক জায়গায় থাকবে।';

  @override
  String get helpModuleMrp =>
      'প্যাকেটের গায়ে লেখা দাম আলাদা রাখা যাবে, আর কত ছাড়ে বেচলেন দেখা যাবে। ফার্মেসি আর মুদি দোকানে কাজে লাগে।';

  @override
  String get helpModuleVariants =>
      'একই পণ্যের রং, সাইজ বা মডেল আলাদা করে স্টক রাখা যাবে। যেমন লাল শার্ট M সাইজ কয়টা আছে। কাপড় আর জুতার দোকানে কাজে লাগে।';

  @override
  String get helpModulePhotoSearch =>
      'নাম মনে না থাকলে পণ্যের ছবি তুলুন, অ্যাপ মিলিয়ে খুঁজে দেবে। আগে পণ্যে ছবি দেওয়া থাকতে হয়।';

  @override
  String get helpModuleDualUnit =>
      'এক পণ্য দুই মাপে কেনা-বেচা যাবে, যেমন বক্স আর পিস, বা মণ আর কেজি। বক্সে কিনে পিসে বেচলে স্টক নিজে হিসাব হয়।';

  @override
  String get helpModuleShopLoan =>
      'দোকানের জন্য ব্যাংক, এনজিও বা কারো কাছ থেকে নেওয়া ঋণের হিসাব। কোন কিস্তি কবে দিতে হবে মনে করিয়ে দেয়।';

  @override
  String get helpModuleSalary =>
      'কর্মচারীর বেতন, অগ্রিম আর ছুটির হিসাব। মাস শেষে কাকে কত দিতে হবে দেখা যায়।';

  @override
  String get helpModuleOnlineStore =>
      'আপনার পণ্য অনলাইনে দেখানো আর সেখান থেকে অর্ডার নেওয়া। নিজের ওয়েবসাইট থাকলে কাজে লাগে।';

  @override
  String get helpModuleApiKeys =>
      'আপনার ওয়েবসাইট বা অন্য সফটওয়্যারকে দোকানের তথ্য পড়তে দেওয়ার চাবি। ডেভেলপার না চাইলে বন্ধ রাখুন।';

  @override
  String get helpModuleCustomRoles =>
      'কর্মচারীদের কে কী দেখতে ও করতে পারবে তা আলাদা করে ঠিক করা যাবে, যেমন কে কেনা দাম দেখবে না। লোক বেশি হলে কাজে লাগে।';

  @override
  String get helpModuleBatch =>
      'কেনার সময় প্রতি লটের ব্যাচ নম্বর রাখা যাবে, আর আগের মাল আগে বিক্রি হবে। ওষুধে সমস্যা হলে কোন ব্যাচ, বের করা যায়।';

  @override
  String get helpModuleExpiry =>
      'মালের মেয়াদ লিখে রাখলে শেষ হওয়ার ৯০ দিন আগে হোমে জানাবে, আর মেয়াদ শেষ মাল বিক্রির সময় লাল দেখাবে।';

  @override
  String get helpModuleGeneric =>
      'ওষুধের জেনেরিক নাম রাখা যাবে। একটা ব্র্যান্ড না থাকলে একই জেনেরিকের অন্য ব্র্যান্ড দেখিয়ে দেবে।';

  @override
  String get helpModuleShelf =>
      'পণ্য কোন তাকে আছে লিখে রাখা যাবে, যেমন A-3। নতুন কর্মচারীও সহজে মাল খুঁজে পাবে।';

  @override
  String get helpModuleLoose =>
      'চাল, ডাল, চিনির মতো খোলা মাল ওজনে বা টাকায় বেচা যাবে। \"৫০ টাকার চিনি\" লিখলে কত গ্রাম, অ্যাপ হিসাব করে।';

  @override
  String get helpModuleQuickSale =>
      'বিক্রির পাতায় সবচেয়ে বেশি চলা ৩টা পণ্যের বোতাম থাকবে, এক চাপে বিলে উঠবে। চেপে ধরলে পছন্দের পণ্য সেখানে আটকে রাখা যায়।';

  @override
  String get helpModuleDailyPrice =>
      'রোজ যেসব মালের দাম ওঠানামা করে, সেগুলোর আজকের বিক্রির দাম এক পাতায় বসানো যাবে। রড, সিমেন্ট, ধান-চালে কাজে লাগে।';

  @override
  String get helpModuleChallan =>
      'মাল পাঠানোর সময় দাম ছাড়া চালান ছাপা যাবে, গাড়ি আর চালকের নামসহ। লরি ভাড়াও হিসাবে রাখা যায়।';

  @override
  String get helpModuleSiteDue =>
      'এক কাস্টমারের কয়েকটা সাইটে মাল গেলে কোন সাইটে কত বাকি আলাদা দেখা যাবে। ঠিকাদারের সাথে কাজে লাগে।';

  @override
  String get helpModuleEmi =>
      'কিছু টাকা এখন নিয়ে বাকিটা দৈনিক, সাপ্তাহিক বা মাসিক কিস্তিতে নেওয়া যাবে। কার কিস্তি আজ, কে দেয়নি, অ্যাপ জানিয়ে দেয়।';

  @override
  String get helpModuleBarcodeLabel =>
      'পণ্যের নাম, দাম আর বারকোডসহ লেবেল ছেপে গায়ে লাগানো যাবে। পরে স্ক্যান করলেই বিলে উঠবে।';

  @override
  String get whatIsThis => 'এটা কী?';

  @override
  String get contactsTitle => 'ফোনের কন্টাক্ট থেকে নিন';

  @override
  String get contactsRefused =>
      'কন্টাক্ট দেখার অনুমতি দেওয়া হয়নি। ফোনের সেটিংসে My Store-কে অনুমতি দিন, অথবা নম্বরটা লিখুন।';

  @override
  String contactsNobody(String name) {
    return 'কন্টাক্টে \"$name\" নামে কেউ নেই। নিচে সবাই:';
  }

  @override
  String get contactsEmpty => 'ফোনে কোনো কন্টাক্ট নেই';

  @override
  String switchToUnit(String unit) {
    return '$unit হিসেবে দিন';
  }

  @override
  String get serviceCharge => 'সার্ভিস চার্জ';

  @override
  String get serviceChargeHelp =>
      'বিক্রির সময় কম-বেশি করা যাবে। ফাঁকা রাখলে তখন লিখবেন।';

  @override
  String get serviceNameHint => 'যেমন: টিভি মেরামত, লেবার, যাতায়াত ভাড়া';

  @override
  String get servicesTotal => 'সার্ভিস থেকে মোট';

  @override
  String serviceTimes(String count) {
    return '$count বার';
  }

  @override
  String get addPurchaseItem => 'কেনা পণ্য যোগ করুন';

  @override
  String get serviceHistory => 'এই সার্ভিসের বিক্রি';

  @override
  String get serviceChargeNeeded => 'চার্জ লিখুন; ফ্রি হলে ০ লিখুন';

  @override
  String get typeServiceCharge => 'চার্জ লিখুন';

  @override
  String get forTheCustomer => 'কাস্টমার পাবে';

  @override
  String get toSendToSupplier => 'মহাজনকে পাঠাতে হবে';

  @override
  String get nobodyWaiting => 'কোনো কাস্টমার অপেক্ষায় নেই';

  @override
  String get nobodyWaitingHint =>
      'কেউ মাল ফেরত আনলে উপরে স্ক্যান করুন বা মেমো খুঁজুন।';

  @override
  String get noUnitsToSend => 'পাঠানোর মতো কিছু নেই';

  @override
  String get noUnitsToSendHint =>
      'স্টক থেকে বদলে দিলে নষ্টটা নিজে থেকেই এখানে আসবে।';

  @override
  String get nothingAtSuppliers => 'কোনো মহাজনের কাছে কিছু নেই';

  @override
  String get claimGoodsIn => 'মাল এসে গেছে';

  @override
  String get claimRepairToday => 'আজ মেরামতে নেওয়া';

  @override
  String claimRepairDays(String count) {
    return '$count দিন ধরে মেরামতে';
  }

  @override
  String get claimWaitsForStock => 'স্টকে নেই, মাল এলে দেবেন';

  @override
  String get claimUndecided => 'জমা আছে, কী করবেন ঠিক হয়নি';

  @override
  String promisedBy(String date) {
    return '$date দেওয়ার কথা';
  }

  @override
  String get giveToCustomer => 'কাস্টমারকে দিয়ে দিন';

  @override
  String get decideNow => 'কী করবেন ঠিক করুন';

  @override
  String get checkWarranty => 'ওয়ারেন্টি দেখুন';

  @override
  String get underWarranty => 'ওয়ারেন্টি আছে';

  @override
  String warrantyDaysLeft(String count) {
    return 'আর $count দিন বাকি';
  }

  @override
  String get warrantyLastDay => 'আজই শেষ দিন';

  @override
  String get warrantyOver => 'ওয়ারেন্টি শেষ';

  @override
  String warrantyEndedAgo(String count) {
    return '$count দিন আগে শেষ হয়েছে';
  }

  @override
  String get boughtOn => 'কেনার তারিখ';

  @override
  String get whatIsWrong => 'কী সমস্যা?';

  @override
  String get fineToSkip => '(না লিখলেও চলে)';

  @override
  String get problemDead => 'চালু হয় না';

  @override
  String get problemWeak => 'ঠিকমতো চলে না';

  @override
  String get problemHot => 'গরম হয়';

  @override
  String get problemCharge => 'চার্জ হয় না';

  @override
  String get problemBroken => 'ভাঙা';

  @override
  String get writeOrPhoto => 'লিখুন বা ছবি দিন';

  @override
  String get whatWillYouDo => 'কী করবেন?';

  @override
  String get swapIt => 'বদলে দিন';

  @override
  String get repairIt => 'মেরামত';

  @override
  String get repairItHint => 'ঠিক করে ফেরত দেবেন';

  @override
  String get giveLater => 'পরে দেবেন';

  @override
  String get giveLaterHint => 'এখন স্টকে নেই';

  @override
  String get otherWays => 'আরও উপায়';

  @override
  String get giveOtherModel => 'অন্য মডেল দিন';

  @override
  String get refuseClaim => 'নেওয়া হবে না';

  @override
  String get keepForNow => 'জমা রাখুন, পরে ঠিক করবেন';

  @override
  String get takeItIn => 'জমা নিন';

  @override
  String get swapWillDo =>
      'আপনার স্টক থেকে কমবে, আর নষ্টটা মহাজনকে পাঠানোর তালিকায় যাবে।';

  @override
  String get newUnitSerial => 'নতুন মালের সিরিয়াল';

  @override
  String get newSerialNeeded => 'নতুন মালের সিরিয়াল স্ক্যান করুন বা বেছে নিন';

  @override
  String serialNotInStock(String serial) {
    return '$serial স্টকে নেই';
  }

  @override
  String get extraFromCustomer => 'কাস্টমারের কাছ থেকে বাড়তি টাকা';

  @override
  String get leaveEmptyIfNone => 'না নিলে ফাঁকা রাখুন';

  @override
  String extraMemoLine(String item) {
    return '$item দিয়ে বদলের বাড়তি টাকা';
  }

  @override
  String repairMemoLine(String item) {
    return 'মেরামত চার্জ: $item';
  }

  @override
  String get howManyCame => 'কয়টা এসেছে?';

  @override
  String alreadyTakenIn(String number) {
    return 'এটা আগেই নেওয়া আছে: $number';
  }

  @override
  String get cameBackBefore => 'আগেও এসেছিল';

  @override
  String get alreadyReturnedUnit => 'এটা আগেই ফেরত নেওয়া হয়েছে';

  @override
  String get doneSwapped => 'বদলে দেওয়া হলো';

  @override
  String get doneSwappedHint => 'নষ্টটা মহাজনকে পাঠানোর তালিকায় রাখা হয়েছে।';

  @override
  String get doneRepair => 'মেরামতে নেওয়া হলো';

  @override
  String get doneRepairHint =>
      'ঠিক হলে ওয়ারেন্টি পাতায় \"মেরামত শেষ\" চাপুন।';

  @override
  String get doneLater => 'অপেক্ষার তালিকায় রাখা হলো';

  @override
  String get doneLaterHint => 'মাল স্টকে ঢুকলেই অ্যাপ জানাবে।';

  @override
  String get doneRefund => 'টাকা ফেরত লেখা হলো';

  @override
  String get doneRefused => 'নেওয়া হয়নি, লিখে রাখা হলো';

  @override
  String get doneKept => 'জমা নেওয়া হলো';

  @override
  String get doneKeptHint => 'ওয়ারেন্টি পাতা থেকে পরে ঠিক করুন।';

  @override
  String moneyOnMemo(String amount, String number) {
    return '$amount নেওয়া হলো, মেমো $number';
  }

  @override
  String get slipForCustomer => 'কাস্টমারকে স্লিপ দিন';

  @override
  String get repairCostYours => 'মেরামতে আপনার খরচ';

  @override
  String get repairCostYoursHint => 'খরচের খাতায় নিজে থেকেই উঠবে';

  @override
  String get takenFromCustomer => 'কাস্টমারের কাছ থেকে নিলেন';

  @override
  String warrantyChipDays(String count) {
    return 'ওয়ারেন্টি: আর $count দিন';
  }

  @override
  String get warrantyChipOver => 'ওয়ারেন্টি শেষ';

  @override
  String stockHas(String count) {
    return 'স্টকে $countটা আছে';
  }

  @override
  String get handOverWillDo =>
      'আপনার স্টক থেকে কমবে, আর মালটা কাস্টমারের হয়ে যাবে।';

  @override
  String sendCountTogether(String count) {
    return '$countটা একসাথে পাঠান';
  }

  @override
  String get supplierNotKnown => 'মহাজন জানা নেই';

  @override
  String get supplierNotKnownHint =>
      'এগুলো কার কাছ থেকে কেনা, অ্যাপে লেখা নেই। কাকে পাঠাবেন বেছে নিন।';

  @override
  String get changeSupplier => 'বদলান';

  @override
  String get supplierSlipNo => 'মহাজনের স্লিপ নম্বর';

  @override
  String sentCountTo(String count, String name) {
    return '$name-এর কাছে $countটা পাঠানো হলো';
  }

  @override
  String get giveListWithGoods =>
      'মালের সাথে এই তালিকাটা দিয়ে দিন, তাহলে কিছু হারাবে না।';

  @override
  String get goodsList => 'মালের তালিকা';

  @override
  String get pdfProblem => 'সমস্যা';

  @override
  String get pdfWarrantyGoods => 'ওয়ারেন্টিতে পাঠানো মাল';

  @override
  String withThemCount(String count) {
    return '$countটা তাদের কাছে';
  }

  @override
  String lateCount(String count) {
    return '$countটা দেরি';
  }

  @override
  String get writeWhatCame => 'কী এসেছে লিখুন';

  @override
  String get whatCameBack => 'মহাজন কী দিয়েছে';

  @override
  String get tickWhatCame => 'যেগুলোর জবাব মহাজন দিয়েছে, সেগুলোতে টিক দিন।';

  @override
  String get whatSupplierDid => 'মহাজন কী করেছে?';

  @override
  String get outcomeReplaced => 'বদলি মাল দিয়েছে';

  @override
  String get outcomeRepaired => 'ঠিক করে দিয়েছে';

  @override
  String get outcomeCredited => 'হিসাবে টাকা কেটেছে';

  @override
  String get outcomeRefused => 'কিছু দেয়নি';

  @override
  String get outcomeReplacedHint => 'নতুন মালটা আপনার স্টকে যোগ হবে।';

  @override
  String get outcomeRepairedHint => 'মালটা আপনার স্টকে ফিরে যাবে।';

  @override
  String outcomeRepairedWaitingHint(String name) {
    return '$name এটার অপেক্ষায় আছে। এটাই তাকে দিয়ে দেবেন।';
  }

  @override
  String get outcomeCreditedHint => 'মহাজনের কাছে আপনার দেনা এত টাকা কমবে।';

  @override
  String get outcomeRefusedHint =>
      'শুধু লেখা থাকবে। স্টক বা টাকার হিসাব বদলাবে না।';

  @override
  String customerStillWaits(String name) {
    return '$name এখনো অপেক্ষায়: কী দেবেন, আবার ঠিক করতে হবে।';
  }

  @override
  String get amountTakenOff => 'কত টাকা কেটেছে?';

  @override
  String get gaveOtherModel => 'অন্য মডেল দিয়েছে';

  @override
  String get supplierCharged => 'বাড়তি টাকা নিয়েছে';

  @override
  String get chargedEach => 'প্রতিটায় কত নিয়েছে';

  @override
  String get supplierChargedHint => 'মহাজনের পাওনার সাথে যোগ হবে।';

  @override
  String get howManyArrived => 'কয়টা এসেছে';

  @override
  String restNotGiven(String count) {
    return 'বাকি $countটা মহাজন দেয়নি বলে লেখা থাকবে।';
  }

  @override
  String get newSerialsNeeded => 'নতুন মালের সিরিয়াল লিখুন';

  @override
  String get supplierMemoNo => 'মহাজনের মেমো নম্বর';

  @override
  String get writeDown => 'লিখে রাখুন';

  @override
  String get emptyIfNoNumber => 'না থাকলে ফাঁকা রাখুন';

  @override
  String writeDownCount(String count) {
    return 'লিখে রাখুন ($countটা)';
  }

  @override
  String get writtenDown => 'লেখা হয়েছে';

  @override
  String writtenDownServed(String count) {
    return 'লেখা হয়েছে। অপেক্ষায় থাকা $count জন কাস্টমারকে এখন দেওয়া যাবে।';
  }

  @override
  String get undoSupplierSaid => 'ভুল লেখা হয়েছে';

  @override
  String get undoSupplierSaidHint =>
      'লেখাটা উঠে যাবে, মালটা আবার মহাজনের কাছে আছে দেখাবে।';

  @override
  String get undoSent => 'আসলে পাঠানো হয়নি';

  @override
  String get undoSentHint => 'মালটা আবার পাঠানোর তালিকায় ফিরে আসবে।';

  @override
  String get takenBack => 'ফেরানো হয়েছে';

  @override
  String get openReplacementPurchase => 'যে কেনায় এসেছে সেটা দেখুন';

  @override
  String get ownUnitBack => 'ঠিক হয়ে ফিরেছে';

  @override
  String get ownUnitBackHint =>
      'মহাজন মালটা ঠিক করে দিয়েছে। কাস্টমারকে দিয়ে দিন।';

  @override
  String get supplierAnswer => 'মহাজন যা করেছে';

  @override
  String get takenOffAccount => 'হিসাব থেকে কাটা';

  @override
  String get warrantyGoods => 'ওয়ারেন্টির মাল';

  @override
  String warrantyGoodsOwed(String count) {
    return 'ওয়ারেন্টির $countটা মাল পাওনা';
  }

  @override
  String get warrantyGoodsOwedHint => 'এই মেমোর সাথে এসেছে? টিক দিয়ে তুলুন।';

  @override
  String get tickOnThisMemo =>
      'এই মেমোর সাথে যেগুলোর বদলি এসেছে, সেগুলোতে টিক দিন।';

  @override
  String get otherAnswersElsewhere =>
      'ঠিক করে দিলে, টাকা কাটলে বা কিছু না দিলে সেটা লিখবেন ওয়ারেন্টি পাতার \"মহাজনের কাছে\" থেকে।';

  @override
  String get addToMemo => 'মেমোতে তুলুন';

  @override
  String addToMemoCount(String count) {
    return 'মেমোতে তুলুন ($countটা)';
  }

  @override
  String get chargeOnMemoHint => 'এই মেমোর টাকার সাথে যোগ হবে।';

  @override
  String get owedAgain => 'মালটা আবার মহাজনের কাছে পাওনা থাকবে।';

  @override
  String get warrantyGoodsTakenOff =>
      'মহাজন বদলেছে, তাই ওয়ারেন্টির মাল সরিয়ে দেওয়া হলো।';

  @override
  String get takeWarrantyOffFirst =>
      'আগে ওয়ারেন্টির মাল সরান, তারপর মহাজন বদলান।';

  @override
  String get draftWithoutWarranty =>
      'খসড়ায় ওয়ারেন্টির মাল থাকে না। মাল বুঝে নেওয়ার সময় আবার টিক দেবেন।';

  @override
  String get warrantyOwedAfterDelete =>
      'এর ওয়ারেন্টির মাল আবার মহাজনের কাছে পাওনা দেখাবে।';

  @override
  String get helpSmsEventWarrantyReady =>
      'কাস্টমার যে ওয়ারেন্টির মালের অপেক্ষায় আছে, সেটা এলে নিজে থেকেই SMS যাবে। দিনের বেলায়, ঘণ্টাখানেকের মধ্যে, একবারই যায়।';

  @override
  String get smsEventWarrantyReady => 'ওয়ারেন্টির মাল তৈরি';

  @override
  String get smsEventWarrantyReadyHelp =>
      'অপেক্ষায় থাকা কাস্টমারের মাল এলে ঘণ্টাখানেকের মধ্যে নিজে থেকেই যায়, দিনের বেলায়। প্রতিটিতে এসএমএস খরচ হবে।';

  @override
  String get smsPlaceholderItem => 'যে মাল তৈরি';

  @override
  String get smsPlaceholderClaim => 'ওয়ারেন্টি ক্লেইম নম্বর';

  @override
  String customerTextedOn(String date) {
    return 'কাস্টমারকে $date এসএমএস গেছে।';
  }

  @override
  String get sitesSearchHint => 'সাইট, কাস্টমার বা ঠিকানা';

  @override
  String get noSitesHint =>
      'বিক্রির সময় কাস্টমারের সাইট বেছে নিন বা নতুন যোগ করুন। সেখানে যা যা যাবে সব এখানে দেখাবে।';

  @override
  String get noSiteFound => 'মিলছে এমন সাইট নেই';

  @override
  String get siteNothingSent => 'এখনো কিছু যায়নি';

  @override
  String get sitesDueInAll => 'সব সাইটে মোট বাকি';

  @override
  String siteLastSale(String date) {
    return 'শেষ বিক্রি $date';
  }

  @override
  String get siteBilled => 'মোট বিল';

  @override
  String get siteReturned => 'ফেরত';

  @override
  String siteCredit(String amount) {
    return 'এখানে $amount বেশি জমা আছে। সেটা কাস্টমারের হিসাবে ধরা আছে।';
  }

  @override
  String siteWholeDue(String amount) {
    return 'সব সময় মিলিয়ে বাকি: $amount';
  }

  @override
  String get sitePaymentsTab => 'জমা';

  @override
  String get noSitePayments => 'এখনো কোনো টাকা জমা হয়নি';

  @override
  String get sitePaidAtSale => 'বিক্রির সময়';

  @override
  String get siteCashBack => 'ফেরতের টাকা দেওয়া';

  @override
  String siteReturnOf(String name) {
    return 'ফেরত: $name';
  }

  @override
  String siteSentAndBack(String sent, String returned) {
    return 'গেছে $sent, ফেরত $returned';
  }

  @override
  String get pdfSiteTitle => 'সাইটের হিসাব';

  @override
  String pdfSiteDates(String from, String to) {
    return 'তারিখ: $from থেকে $to';
  }

  @override
  String get pdfSiteProducts => 'প্রতি পণ্যের মোট';

  @override
  String get pdfSitePayments => 'জমার তালিকা';

  @override
  String get wontSend => 'পাঠাব না';

  @override
  String wontSendTitle(String count) {
    return '$countটি তালিকা থেকে সরাবেন?';
  }

  @override
  String get wontSendHint =>
      'এগুলো মহাজনকে আর পাঠানো হবে না। কোনোটা ফেরাতে চাইলে তার ক্লেইমের পাতায় যান।';

  @override
  String get wontSendDone => 'তালিকা থেকে সরানো হয়েছে';

  @override
  String wontBeSentSince(String date) {
    return 'মহাজনকে পাঠানো হবে না। লেখা হয়েছে $date।';
  }

  @override
  String get putBackToSend => 'পাঠানোর তালিকায় ফেরান';

  @override
  String get stockValueTotal => 'মোট স্টক ভ্যালু';

  @override
  String get stockValueAtCostHint => 'স্টকে থাকা মালের কেনা দাম';

  @override
  String atMostAtOnce(String count) {
    return 'একবারে সর্বোচ্চ $countটি। আগে এগুলো লিখুন, তারপর বাকিগুলো।';
  }

  @override
  String get forAnotherNoMoney =>
      'বদলি পাওয়ার জন্য। মহাজনের হিসাবে কোনো টাকা বদলাবে না।';

  @override
  String siteMemoOver(String amount) {
    return '$amount বেশি জমা';
  }

  @override
  String get siteNotChosen => 'সাইট বাছা হয়নি';

  @override
  String get pickSite => 'সাইট বাছুন';

  @override
  String get changeSite => 'বদলান';

  @override
  String get notForASite => 'কোনো সাইটের না';

  @override
  String get featureSupplierLogin => 'মহাজনের লগইন';

  @override
  String get supplierStockTitle => 'অ্যাপে স্টক দেখতে দিন';

  @override
  String get supplierStockIntro =>
      'মহাজন নিজের মোবাইল নম্বর দিয়ে এই অ্যাপে ঢুকবেন। শুধু তাঁর পণ্য কত আছে দেখবেন; দাম, লাভ বা কাস্টমার নয়।';

  @override
  String get supplierLetIn => 'দেখতে দিন';

  @override
  String get supplierLoginNumber => 'যে মোবাইল নম্বর দিয়ে ঢুকবেন';

  @override
  String get supplierLoginOn => 'অ্যাপে আপনার স্টক দেখেন';

  @override
  String get supplierNotIn => 'এখনো অ্যাপে ঢোকেননি';

  @override
  String supplierLooked(String when) {
    return 'শেষ দেখেছেন: $when';
  }

  @override
  String get supplierNotLooked => 'ঢুকেছেন, স্টক এখনো দেখেননি';

  @override
  String supplierSees(String count) {
    return 'যা দেখেন: $countটি পণ্য';
  }

  @override
  String get supplierItemsHint =>
      'তাঁর কাছ থেকে কেনা সব পণ্য আছে। যেটা দেখাতে চান না সেটা বন্ধ করুন।';

  @override
  String get supplierNoItems => 'তাঁর কাছ থেকে এখনো কিছু কেনা হয়নি';

  @override
  String get supplierNoItemsHint =>
      'তাঁর কাছ থেকে যা কিনবেন তা নিজে থেকেই এখানে আসবে। চাইলে পণ্য যোগও করতে পারেন।';

  @override
  String get supplierTell => 'জানিয়ে দিন';

  @override
  String supplierInvite(String shop, String phone, String link) {
    return '$shop আপনাকে My Store অ্যাপে আপনার পণ্যের স্টক দেখতে দিয়েছে। অ্যাপ নামিয়ে $phone নম্বর দিয়ে ঢুকুন: $link';
  }

  @override
  String get supplierChangeNumber => 'নম্বর বদলান';

  @override
  String get supplierChangeNumberHint =>
      'আগের নম্বরের মানুষ আর আপনার স্টক দেখতে পারবেন না।';

  @override
  String get supplierStop => 'দেখানো বন্ধ করুন';

  @override
  String supplierStopBody(String name) {
    return '$name আর আপনার স্টক দেখতে পারবেন না। আগে যা চেয়েছেন তা তালিকায় থাকবে।';
  }

  @override
  String supplierNumberInUse(String name) {
    return 'এই নম্বর দিয়ে $name আগে থেকেই ঢোকেন।';
  }

  @override
  String get askForGoods => 'মাল চান';

  @override
  String get goodsRequests => 'মাল চাওয়া';

  @override
  String get goodsRequestsHint => 'মহাজনের কাছে অ্যাপে মাল চান, উত্তর দেখুন';

  @override
  String get noGoodsRequests => 'এখনো মাল চাওয়া হয়নি';

  @override
  String get noGoodsRequestsHint =>
      'খাতা থেকে একজন মহাজন খুলে তাঁকে অ্যাপে স্টক দেখতে দিন। তারপর এখান থেকে মাল চাইতে পারবেন।';

  @override
  String get requestSent => 'উত্তর আসেনি';

  @override
  String get requestAccepted => 'মাল দেবেন';

  @override
  String get requestPartial => 'কিছু দেবেন';

  @override
  String get requestDeclined => 'দিতে পারবেন না';

  @override
  String get requestReceived => 'মাল এসেছে';

  @override
  String get requestsOpen => 'চলছে';

  @override
  String get requestsDone => 'শেষ';

  @override
  String get requestPickHint => 'যা কমে গেছে তা আগে। কতটা চান লিখুন।';

  @override
  String requestReview(String name) {
    return '$name-কে পাঠাবেন?';
  }

  @override
  String get requestNote => 'নোট (থাকলে)';

  @override
  String get requestNoteHint => 'শুক্রবারের মধ্যে লাগবে';

  @override
  String get requestWasSent => 'তাঁর অ্যাপে পাঠানো হয়েছে';

  @override
  String get requestNotSignedIn =>
      'তিনি এখনো অ্যাপে ঢোকেননি। ঢুকলে এটা দেখতে পাবেন।';

  @override
  String get requestAsked => 'চাওয়া';

  @override
  String get requestWillSend => 'দেবেন';

  @override
  String requestProducts(String count) {
    return '$countটি পণ্য';
  }

  @override
  String get goodsArrived => 'মাল এসেছে, স্টকে তুলুন';

  @override
  String get goodsAlreadyIn => 'স্টকে তোলা আছে, শেষ করুন';

  @override
  String get cancelRequest => 'আর লাগবে না';

  @override
  String get cancelRequestBody => 'তাঁকে জানানো হবে যে মালগুলো আর লাগবে না।';

  @override
  String stockCountNow(String count) {
    return 'স্টকে $count';
  }

  @override
  String get shopsISupply => 'যেসব দোকানে মাল দেন';

  @override
  String get asSupplier => 'সাপ্লায়ার হিসেবে';

  @override
  String get supplierHomeHint => 'আপনার পণ্যের স্টক আর দোকানের কী লাগবে দেখুন।';

  @override
  String get newGoodsRequests => 'আপনার উত্তরের অপেক্ষায়';

  @override
  String get noNewRequests => 'কোনো দোকান উত্তরের অপেক্ষায় নেই';

  @override
  String get shopNotSharing => 'দোকানটি এখন স্টক দেখাচ্ছে না';

  @override
  String get shopNotSharingHint => 'আবার চালু করলে এখানেই দেখতে পাবেন।';

  @override
  String get shopNoItems => 'এই দোকানে এখনো আপনার কোনো পণ্য নেই';

  @override
  String get onlyRunningOut => 'কমে গেছে';

  @override
  String get nothingRunningOut => 'কিছুই কমে যায়নি';

  @override
  String leaveShopTitle(String shop) {
    return '$shop তালিকা থেকে বাদ দেবেন?';
  }

  @override
  String get leaveShopBody =>
      'এই দোকান আর দেখতে পাবেন না। দোকান চাইলে আবার যোগ করতে পারবে।';

  @override
  String get leaveShop => 'দোকানটি বাদ দিন';

  @override
  String shopAsked(String shop) {
    return '$shop-এর লাগবে';
  }

  @override
  String get howManyWillYouSend => 'কতটা দেবেন?';

  @override
  String get sendAllOfIt => 'সব দেব';

  @override
  String get sendThisMuch => 'এত দেব';

  @override
  String get cannotSend => 'পারব না';

  @override
  String get cannotSendTitle => 'দিতে পারবেন না জানাবেন?';

  @override
  String get answerNote => 'দোকানকে কিছু বলার থাকলে';

  @override
  String get answerNoteHint => 'কাল সকালে পৌঁছে যাবে';

  @override
  String get answerSent => 'দোকানকে জানানো হয়েছে';

  @override
  String get changeAnswer => 'উত্তর বদলান';

  @override
  String get yourAnswer => 'আপনার উত্তর';

  @override
  String get youWillSend => 'আপনি দেবেন';

  @override
  String get youWillSendPart => 'আপনি কিছু দেবেন';

  @override
  String get youCannotSend => 'আপনি দিতে পারবেন না';

  @override
  String get shopGotGoods => 'দোকান মাল পেয়েছে';

  @override
  String get shopCalledOff => 'দোকানের আর লাগবে না';

  @override
  String get openYourShop => 'নিজের দোকানের হিসাবও রাখুন';

  @override
  String get showOlder => 'আগেরগুলো দেখুন';

  @override
  String get noProductFound => 'এই নামে পণ্য নেই';

  @override
  String get suppliedShops => 'দোকান';

  @override
  String get addAnotherProduct => 'অন্য পণ্য যোগ করুন';

  @override
  String get yourNote => 'আপনার নোট';

  @override
  String get sendRequest => 'পাঠান';

  @override
  String get requestNotOpen => 'এই চাওয়াটা আগেই শেষ হয়েছে।';

  @override
  String get liveStarting => 'ক্যামেরা প্রস্তুত হচ্ছে…';

  @override
  String get livePointAt => 'পণ্যটা চৌকো ঘরের ভেতরে ধরুন';

  @override
  String get liveTooDark => 'অন্ধকার লাগছে। আলো জ্বালান।';

  @override
  String get liveHoldSteady => 'একটু স্থির করে ধরুন';

  @override
  String liveKnows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countটি পণ্য চেনে',
    );
    return '$_temp0';
  }

  @override
  String get liveKnowsNone =>
      'এখনো কোনো পণ্য চেনে না। একটা পণ্য দেখান, তারপর একবার নাম বেছে দিন।';

  @override
  String get liveWhich => 'এর মধ্যে কোনটা?';

  @override
  String get liveUnknown => 'কোন পণ্য, চেনা গেল না';

  @override
  String get liveUnknownTeach =>
      'একবার নাম দিয়ে বেছে দিন, পরের বার ক্যামেরা নিজেই চিনবে।';

  @override
  String get liveUnknownPick => 'নাম দিয়ে বাছুন, বা বারকোড স্ক্যান করুন।';

  @override
  String get livePickByName => 'নাম দিয়ে বাছুন';

  @override
  String get liveNotThis => 'এটা নয়';

  @override
  String get liveNoneOfThese => 'এগুলোর কোনোটা নয়';

  @override
  String get liveThisOne => 'এটাই';

  @override
  String get liveAddToBill => 'বিলে দিন';

  @override
  String liveAdded(String name) {
    return '$name যোগ হয়েছে';
  }

  @override
  String liveAddedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countটি যোগ হয়েছে',
      zero: 'এখনো কিছু যোগ হয়নি',
    );
    return '$_temp0';
  }

  @override
  String get liveTeachTitle => 'ক্যামেরাকে চিনিয়ে দিন';

  @override
  String liveTeachBody(String name) {
    return 'এটা মনে রাখলে পরের বার ক্যামেরা নিজেই $name চিনবে, এই দোকানের সব ফোনে।';
  }

  @override
  String get liveRemember => 'মনে রাখুন';

  @override
  String get liveJustPick => 'শুধু বাছুন';

  @override
  String liveRemembered(String name) {
    return 'ক্যামেরা এখন $name চেনে';
  }

  @override
  String get liveOpen => 'লাইভ ক্যামেরা';

  @override
  String get liveOpenBlurb => 'পণ্যের দিকে ধরলেই ক্যামেরা বলে দেবে কোন পণ্য।';

  @override
  String get liveForget => 'ক্যামেরাকে চেনানো চেহারা মুছুন';

  @override
  String liveForgetConfirm(String name) {
    return 'এরপর ক্যামেরা $name চিনবে শুধু পণ্যের নিজের ছবি দেখে।';
  }

  @override
  String get liveForgotten => 'মুছে ফেলা হয়েছে';

  @override
  String get liveTaught => 'ক্যামেরাকে এই পণ্য চেনানো আছে';

  @override
  String liveTaughtViews(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count রকম চেহারা মনে আছে',
    );
    return '$_temp0';
  }

  @override
  String get liveMaybe => 'মনে হচ্ছে এটা';

  @override
  String get catHousehold => 'বাসার বাজার';

  @override
  String get catHomeBills => 'বাসা ভাড়া, বিল';

  @override
  String get catEducation => 'পড়াশোনা';

  @override
  String get catMedical => 'চিকিৎসা';

  @override
  String get catOwnerCash => 'নগদ নিলাম';

  @override
  String get shopExpense => 'দোকানের খরচ';

  @override
  String get personalExpense => 'নিজের খরচ';

  @override
  String get personalExpenseHint =>
      'ক্যাশ থেকে কমবে, কিন্তু দোকানের লাভ কমাবে না।';

  @override
  String get loanExpenseHint =>
      'ঋণ শোধ করলে লাভ কমে না। হিসাবে আলাদা লাইনে দেখাবে।';

  @override
  String get howMuchSpent => 'কত টাকা?';

  @override
  String get pickExpenseKind => 'কীসের খরচ, সেটা বাছুন';

  @override
  String get whatKindOfExpense => 'কীসের খরচ?';

  @override
  String get moreCategories => 'আরও';

  @override
  String get writeNewCategory => 'নতুন ধরন লিখুন';

  @override
  String get newCategoryHint => 'জেনারেটরের তেল, মসজিদে দান…';

  @override
  String get newPersonalCategoryHint => 'ঈদের কেনাকাটা, উপহার…';

  @override
  String get expenseNoteOptional => 'কী বাবদ (না লিখলেও চলে)';

  @override
  String get expenseNoteHint => 'চকবাজার যাওয়ার ভ্যান ভাড়া';

  @override
  String get personalNoteHint => 'ডিসেম্বরের স্কুলের বেতন';

  @override
  String get moreDetails => 'আরও তথ্য';

  @override
  String get moreExpenseDetailsHint => 'রসিদের ছবি, কাকে দিলেন, বিল নম্বর, নোট';

  @override
  String get saveAndAddAnother => 'সেভ করে আরেকটা লিখুন';

  @override
  String onlyThis(String name) {
    return 'শুধু $name';
  }

  @override
  String allKinds(String count) {
    return 'সব $countটা ধরন দেখুন';
  }

  @override
  String get showLess => 'কম দেখুন';

  @override
  String dayTotal(String amount) {
    return 'মোট $amount';
  }

  @override
  String get notInProfit => 'দোকানের লাভ থেকে বাদ যায় না';

  @override
  String monthAccount(String month) {
    return '$month মাসের হিসাব';
  }

  @override
  String accountOf(String range) {
    return 'হিসাব: $range';
  }

  @override
  String get realProfit => 'আসল লাভ';

  @override
  String get realLoss => 'লোকসান';

  @override
  String get afterExpenses => 'খরচ বাদ দিয়ে';

  @override
  String get profitFromSales => 'বিক্রি থেকে লাভ';

  @override
  String get goodsCost => 'পণ্যের কেনা দাম';

  @override
  String get uncostedSales => 'কেনা দাম লেখা নেই';

  @override
  String get uncostedSalesHelp =>
      'এই পণ্যগুলো বিলে হাতে লেখা হয়েছে, তাই কত দিয়ে কেনা তা অ্যাপ জানে না। পুরোটা লাভ না ধরে হিসাবের বাইরে রাখা হয়েছে। কেনা দামসহ পণ্য হিসেবে যোগ করলে এগুলোও লাভের হিসাবে আসবে।';

  @override
  String get leftAfterAll => 'সব বাদ দিয়ে রইল';

  @override
  String get leftAfterAllHelp =>
      'আসল লাভ থেকে নিজের খরচ আর শোধ করা ঋণ বাদ দিলে যা থাকে। এটা ক্যাশ বাক্সের টাকা না: কাস্টমারের কাছে বাকি আর নতুন কেনা মালের টাকা এতে ধরা নেই।';

  @override
  String get windowSearchHint => 'পণ্য, মেমো, কাস্টমার বা সেটিং খুঁজুন';

  @override
  String get onlineNow => 'অনলাইন';

  @override
  String get offlineNow => 'অফলাইন';

  @override
  String get toLightTheme => 'লাইট মোড করুন';

  @override
  String get toDarkTheme => 'ডার্ক মোড করুন';

  @override
  String get windowMinimize => 'নামিয়ে রাখুন';

  @override
  String get windowMaximize => 'বড় করুন';

  @override
  String get windowRestore => 'আগের মাপে আনুন';

  @override
  String get sellThisItem => 'এটা দিয়ে নতুন বিক্রি';

  @override
  String get codeColumn => 'কোড';

  @override
  String get mobileColumn => 'মোবাইল';

  @override
  String get toCollectOrAdvance => 'পাবেন / অগ্রিম';

  @override
  String get toPayOrAdvance => 'দেবেন / অগ্রিম';

  @override
  String get homeWhoOwes => 'কার কত বাকি';

  @override
  String homeOwingCount(String count) {
    return '$count জন কাস্টমারের কাছে বাকি';
  }
}
