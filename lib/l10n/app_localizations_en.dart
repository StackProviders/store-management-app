// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'My Store';

  @override
  String get ok => 'OK';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get save => 'Save';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get retry => 'Retry';

  @override
  String get tryAgain => 'Try again';

  @override
  String get discard => 'Discard';

  @override
  String get done => 'Done';

  @override
  String get add => 'Add';

  @override
  String get apply => 'Apply';

  @override
  String get search => 'Search';

  @override
  String get clear => 'Clear';

  @override
  String get scan => 'Scan';

  @override
  String get share => 'Share';

  @override
  String get print => 'Print';

  @override
  String get call => 'Call';

  @override
  String get later => 'Later';

  @override
  String get update => 'Update';

  @override
  String get signOut => 'Sign out';

  @override
  String get any => 'Any';

  @override
  String get all => 'All';

  @override
  String get view => 'View';

  @override
  String get details => 'Details';

  @override
  String get sell => 'Sell';

  @override
  String get fabHoldForMore => 'Hold for everything you can add';

  @override
  String get errorCantConnect => 'Can\'t connect';

  @override
  String get errorNoAccess => 'No access';

  @override
  String get errorNotFound => 'Not found';

  @override
  String get errorGeneric => 'Something went wrong';

  @override
  String get nothingHereYet => 'Nothing here yet';

  @override
  String get discardChangesTitle => 'Discard changes?';

  @override
  String get discardChangesMessage => 'Your changes haven\'t been saved.';

  @override
  String get offlineBanner => 'You\'re offline · showing saved data';

  @override
  String get findByPhoto => 'Find by photo';

  @override
  String get takePhoto => 'Take a photo';

  @override
  String get chooseFromGallery => 'Choose from gallery';

  @override
  String get similarItems => 'Similar items';

  @override
  String get noSimilarItems =>
      'No similar items found. Try another angle or better light.';

  @override
  String percentMatch(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% match';
  }

  @override
  String get dateRange => 'Date range';

  @override
  String get customRange => 'Custom range…';

  @override
  String get rangeAllTime => 'All time';

  @override
  String get rangeToday => 'Today';

  @override
  String get rangeYesterday => 'Yesterday';

  @override
  String get rangeLast7Days => 'Last 7 days';

  @override
  String get rangeLast30Days => 'Last 30 days';

  @override
  String get rangeThisMonth => 'This month';

  @override
  String get rangeLastMonth => 'Last month';

  @override
  String get rangeThisYear => 'This year';

  @override
  String get statusPaid => 'Paid';

  @override
  String get statusPartial => 'Partial';

  @override
  String get statusUnpaid => 'Unpaid';

  @override
  String get statusDraft => 'Draft';

  @override
  String get statusCompleted => 'Completed';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusConfirmed => 'Confirmed';

  @override
  String get statusProcessing => 'Processing';

  @override
  String get statusShipped => 'Shipped';

  @override
  String get statusDelivered => 'Delivered';

  @override
  String get statusActive => 'Active';

  @override
  String get statusInactive => 'Inactive';

  @override
  String get statusApproved => 'Approved';

  @override
  String get statusRejected => 'Rejected';

  @override
  String get statusReceived => 'Received';

  @override
  String get statusOverdue => 'Overdue';

  @override
  String get statusExpired => 'Expired';

  @override
  String get statusExpiringSoon => 'Expiring soon';

  @override
  String get statusResellable => 'Resellable';

  @override
  String get statusDamaged => 'Damaged';

  @override
  String get statusDefective => 'Defective';

  @override
  String get statusLow => 'Low';

  @override
  String get statusOut => 'Out';

  @override
  String get outOfStock => 'Out of stock';

  @override
  String get methodCash => 'Cash';

  @override
  String get methodBkash => 'bKash';

  @override
  String get methodNagad => 'Nagad';

  @override
  String get methodCard => 'Card';

  @override
  String get methodBank => 'Bank / Card';

  @override
  String get methodRocket => 'Rocket';

  @override
  String get methodOther => 'Other';

  @override
  String get navHome => 'Home';

  @override
  String get navSales => 'Sales';

  @override
  String get navItems => 'Items';

  @override
  String get navParties => 'Parties';

  @override
  String get navMore => 'More';

  @override
  String get create => 'Create';

  @override
  String get notifications => 'Notifications';

  @override
  String get account => 'Account';

  @override
  String get qaNewSale => 'New sale';

  @override
  String get qaScanSell => 'Scan & sell';

  @override
  String get qaPaymentIn => 'Payment in';

  @override
  String get qaPaymentOut => 'Payment out';

  @override
  String get qaAddExpense => 'Add expense';

  @override
  String get qaNewPurchase => 'New purchase';

  @override
  String get qaAddItem => 'Add item';

  @override
  String get qaAddParty => 'Add party';

  @override
  String get qaPriceCheck => 'Price checker';

  @override
  String get groupTransactions => 'Transactions';

  @override
  String get groupTools => 'Tools';

  @override
  String get groupOnlineStore => 'Online store';

  @override
  String get groupWorkspace => 'Workspace';

  @override
  String get groupStore => 'Store';

  @override
  String get groupYou => 'You';

  @override
  String get groupBusiness => 'Business';

  @override
  String get groupToolsTeam => 'Tools and team';

  @override
  String get groupSettings => 'Settings';

  @override
  String get storeSettingsHint => 'Profile, members, invoice, SMS';

  @override
  String get appSettingsHint => 'Lock, theme, language, alerts';

  @override
  String get accountHint => 'Name, email, sign-in, devices';

  @override
  String get themeSystemShort => 'System';

  @override
  String get editStoreProfile => 'Edit store profile';

  @override
  String get storeTeam => 'Team';

  @override
  String get invoicesAndMessages => 'Invoices and messages';

  @override
  String get notificationSettingsHint => 'What to be told about, quiet hours';

  @override
  String get purchases => 'Purchases';

  @override
  String get salesReturns => 'Sales returns';

  @override
  String get purchaseReturns => 'Purchase returns';

  @override
  String get paymentsIn => 'Payments in';

  @override
  String get paymentsOut => 'Payments out';

  @override
  String get expenses => 'Expenses';

  @override
  String get loans => 'Loans';

  @override
  String get priceChecker => 'Price checker';

  @override
  String get warrantyChecker => 'Warranty checker';

  @override
  String get onlineOrders => 'Online orders';

  @override
  String get staff => 'Staff';

  @override
  String get leaves => 'Leaves';

  @override
  String get reports => 'Reports';

  @override
  String get storeSettings => 'Store settings';

  @override
  String get members => 'Members';

  @override
  String get categories => 'Categories';

  @override
  String get units => 'Units';

  @override
  String get itemSettings => 'Item settings';

  @override
  String get signedInDevices => 'Signed-in devices';

  @override
  String get appSettings => 'App settings';

  @override
  String get switchStore => 'Switch';

  @override
  String get welcomeTitle => 'Welcome to\nMy Store';

  @override
  String get welcomeSubtitle =>
      'Sell, stock and track your shop from your phone. Sign in once and stay signed in.';

  @override
  String get email => 'Email';

  @override
  String get enterYourEmail => 'Enter your email';

  @override
  String get invalidEmail => 'Enter a valid email';

  @override
  String get sendSignInCode => 'Email me a sign-in code';

  @override
  String get or => 'or';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get termsNote =>
      'By continuing you agree to the store owner’s terms of use.';

  @override
  String get checkYourEmail => 'Check your email';

  @override
  String get codeSentTo => 'We sent a 6-digit code to ';

  @override
  String get enterSixDigitCode => 'Enter the 6-digit code';

  @override
  String get verifyAndSignIn => 'Verify and sign in';

  @override
  String resendCodeIn(int seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return 'Resend code in ${secondsString}s';
  }

  @override
  String get resendCode => 'Resend code';

  @override
  String get newCodeSent => 'New code sent';

  @override
  String get appLocked => 'My Store is locked';

  @override
  String get wrongPin => 'Wrong PIN';

  @override
  String get forgotPinSignOut => 'Forgot PIN? Sign out';

  @override
  String get signOutQuestion => 'Sign out?';

  @override
  String get tooManyPinAttempts =>
      'Too many wrong attempts. Sign out and sign in again with your email.';

  @override
  String get signInAgainNote =>
      'You will need to sign in again with your email.';

  @override
  String get setAppPin => 'Set an app PIN';

  @override
  String get setAppPinHelp =>
      'Used when fingerprint or face unlock is unavailable.';

  @override
  String get fourDigitPin => '4-digit PIN';

  @override
  String get repeatPin => 'Repeat PIN';

  @override
  String get enterFourDigits => 'Enter 4 digits';

  @override
  String get pinsDontMatch => 'PINs don\'t match';

  @override
  String get savePin => 'Save PIN';

  @override
  String get unlockReason => 'Unlock My Store';

  @override
  String get chooseStore => 'Choose a store';

  @override
  String get switchStoreTitle => 'Switch store';

  @override
  String signedInAs(String email) {
    return 'Signed in as $email';
  }

  @override
  String get noStoresTitle => 'No stores yet';

  @override
  String get noStoresMessage =>
      'Create your first store, or ask a store owner to invite your email.';

  @override
  String get noStoresMessagePhone =>
      'Create your first store, or ask a store owner to invite your mobile number.';

  @override
  String get createNewStore => 'Create a new store';

  @override
  String get invitations => 'Invitations';

  @override
  String invitationFrom(String role, String name) {
    return '$role · from $name';
  }

  @override
  String get join => 'Join';

  @override
  String get decline => 'Decline';

  @override
  String joinedStore(String store) {
    return 'Joined $store';
  }

  @override
  String get invitationDeclined => 'Invitation declined';

  @override
  String get invitation => 'Invitation';

  @override
  String get invitedToJoin => 'You\'ve been invited to join a store.';

  @override
  String get invitationNotFound => 'Invitation not found';

  @override
  String get invitationNotFoundMessage =>
      'It may have been accepted, declined, cancelled or sent to another email.';

  @override
  String get yourStores => 'Your stores';

  @override
  String get newStore => 'New store';

  @override
  String get storeName => 'Store name';

  @override
  String get storeUrlName => 'Store URL name';

  @override
  String get storeUrlHelp => 'Lowercase letters, numbers and dashes';

  @override
  String get atLeastTwoChars => 'Enter at least 2 characters';

  @override
  String get createStore => 'Create store';

  @override
  String get storeCreated => 'Store created';

  @override
  String get updateRequired => 'Update required';

  @override
  String get updateRequiredBody =>
      'This version of My Store is no longer supported. Update to keep selling — your data is safe on the server.';

  @override
  String get backSoon => 'Back soon';

  @override
  String get maintenanceBody =>
      'We are doing some maintenance. Please try again in a few minutes.';

  @override
  String get accountSuspended => 'Account suspended';

  @override
  String get accountSuspendedBody =>
      'This account has been suspended. Contact support if you think this is a mistake.';

  @override
  String installedVersion(String installed) {
    return 'Installed $installed';
  }

  @override
  String needsVersion(String version) {
    return 'needs $version';
  }

  @override
  String get updateNow => 'Update now';

  @override
  String get updateFromStore => 'Update from your app store';

  @override
  String updateBannerTitle(String version) {
    return 'My Store $version is ready';
  }

  @override
  String get updateBannerBody => 'Tap to see what\'s new';

  @override
  String get goodMorning => 'Good morning';

  @override
  String get goodAfternoon => 'Good afternoon';

  @override
  String get goodEvening => 'Good evening';

  @override
  String greetingWithName(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String get kpiToday => 'Today';

  @override
  String get kpiThisMonth => 'This month';

  @override
  String get homeOverview => 'Overview';

  @override
  String get salesMonth => 'Sales (month)';

  @override
  String get vsLastMonthPlain => 'vs last month';

  @override
  String profitAmount(String amount) {
    return 'Profit $amount';
  }

  @override
  String vsLastMonth(String percent) {
    return '$percent vs last month';
  }

  @override
  String get cashInHand => 'Cash in hand';

  @override
  String get customersOwe => 'Customers owe';

  @override
  String get expensesMonth => 'Expenses (month)';

  @override
  String get purchasesMonth => 'Purchases (month)';

  @override
  String get profitMonth => 'Profit (month)';

  @override
  String get stockValue => 'Stock value';

  @override
  String get salesLast30Days => 'Sales — last 30 days';

  @override
  String get salesPurchasesExpenses => 'Sales · purchases · expenses';

  @override
  String get revenueByPaymentStatus => 'Revenue by payment status';

  @override
  String get lowStock => 'Low stock';

  @override
  String get stockLowOrOut => 'Low or out of stock';

  @override
  String stockLowOrOutCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items low or out of stock',
      one: '1 item low or out of stock',
    );
    return '$_temp0';
  }

  @override
  String stockOutCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString out of stock',
      one: '1 out of stock',
    );
    return '$_temp0';
  }

  @override
  String stockLowCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString running low',
      one: '1 running low',
    );
    return '$_temp0';
  }

  @override
  String get stockFullList => 'See the full list';

  @override
  String get allItems => 'All items';

  @override
  String get stockLooksGood => 'Stock levels look good';

  @override
  String get recentSales => 'Recent sales';

  @override
  String get allSales => 'All sales';

  @override
  String get noSalesYet => 'No sales yet';

  @override
  String get noSalesLast30Days => 'No sales in the last 30 days';

  @override
  String dueAmount(String amount) {
    return 'Due $amount';
  }

  @override
  String leftInStock(String count) {
    return '$count left';
  }

  @override
  String get mySalesToday => 'My sales today';

  @override
  String invoicesReceived(int count, String amount) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString invoices · $amount received';
  }

  @override
  String get myRecentSales => 'My recent sales';

  @override
  String get noSalesToday => 'No sales yet today';

  @override
  String get legendSales => 'Sales';

  @override
  String get legendPurchases => 'Purchases';

  @override
  String get legendExpenses => 'Expenses';

  @override
  String get searchHint => 'Items, customers, memos, features…';

  @override
  String get searchEverything => 'Search everything';

  @override
  String get searchEverythingHelp =>
      'Find items by name or barcode, customers and suppliers, and sales by memo, customer, item or serial number. Type \"installments\" or \"memo settings\" to open that page.';

  @override
  String nothingMatches(String query) {
    return 'Nothing matches \"$query\"';
  }

  @override
  String searchShowingFirst(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Showing the first $shownString of $totalString. Type more to narrow it down.';
  }

  @override
  String get scanToSearch => 'Scan to search';

  @override
  String get security => 'Security';

  @override
  String get appLock => 'App lock';

  @override
  String get appLockBiometric =>
      'Fingerprint / face or PIN when opening the app';

  @override
  String get appLockPin => 'PIN when opening the app';

  @override
  String get lockAfter => 'Lock after';

  @override
  String get lockImmediately => 'Immediately';

  @override
  String lockAfterMinutes(int minutes) {
    final intl.NumberFormat minutesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return '$minutesString minutes in the background';
  }

  @override
  String minutesCount(int minutes) {
    final intl.NumberFormat minutesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return '$minutesString minutes';
  }

  @override
  String get changePin => 'Change PIN';

  @override
  String get pinChanged => 'PIN changed';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'Use system setting';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get usePhoneLanguage => 'Use phone language';

  @override
  String get invoicesAndScanning => 'Invoices and scanning';

  @override
  String get invoiceFormat => 'Invoice format';

  @override
  String get invoiceFormatTitle => 'Share and print invoices as';

  @override
  String get askEveryTime => 'Ask every time';

  @override
  String get a4Invoice => 'A4 invoice';

  @override
  String get a5Invoice => 'A5 invoice (medium)';

  @override
  String get receipt80mm => '80 mm receipt';

  @override
  String get receipt80mmPrinter => '80 mm receipt (thermal printer)';

  @override
  String get receipt58mm => '58 mm receipt';

  @override
  String get receipt58mmPrinter => '58 mm receipt (thermal printer)';

  @override
  String get beepOnScan => 'Beep on scan';

  @override
  String get vibrateOnScan => 'Vibrate on scan';

  @override
  String get autoZoomOnScan => 'Auto zoom while scanning';

  @override
  String get autoZoomOnScanHint =>
      'Zooms in and out on its own until a code is read. Useful for small or out-of-reach labels.';

  @override
  String get data => 'Data';

  @override
  String get syncCatalogNow => 'Sync catalog now';

  @override
  String itemsSavedOnDevice(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString items saved on this device';
  }

  @override
  String get about => 'About';

  @override
  String get version => 'Version';

  @override
  String get server => 'Server';

  @override
  String get newSale => 'New sale';

  @override
  String editSaleTitle(String invoice) {
    return 'Edit $invoice';
  }

  @override
  String get saveDraft => 'Save draft';

  @override
  String get searchOrAddItem => 'Search or add item';

  @override
  String get cartEmpty => 'Cart is empty';

  @override
  String get cartEmptyHelp =>
      'Search, scan a barcode, or take a photo to add items.';

  @override
  String get cartEmptyHelpNoScan => 'Search or take a photo to add items.';

  @override
  String get subtotal => 'Subtotal';

  @override
  String get discount => 'Discount';

  @override
  String get discountInTaka => 'Discount in taka';

  @override
  String get discountInPercent => 'Discount in percent';

  @override
  String get total => 'Total';

  @override
  String itemCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get collect => 'Collect';

  @override
  String get walkInCustomer => 'Walk-in customer';

  @override
  String get tapToChooseCustomer => 'Tap to choose a customer';

  @override
  String get customer => 'Customer';

  @override
  String get customerName => 'Customer name';

  @override
  String get phone => 'Phone';

  @override
  String get address => 'Address';

  @override
  String get removeCustomer => 'Remove customer';

  @override
  String get walkInDetails => 'Walk-in details';

  @override
  String get pickSerial => 'Pick serial';

  @override
  String serialCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString serials',
      one: '1 serial',
    );
    return '$_temp0';
  }

  @override
  String onlyInStock(String count) {
    return 'Only $count in stock';
  }

  @override
  String warrantyWithLabel(String label) {
    return 'Warranty $label';
  }

  @override
  String pricePer(String unit) {
    return 'Price per $unit';
  }

  @override
  String maxPrice(String amount) {
    return 'Max $amount';
  }

  @override
  String priceAboveMax(String amount) {
    return 'Price can’t be above $amount';
  }

  @override
  String get warranty => 'Warranty';

  @override
  String get quantity => 'Quantity';

  @override
  String get unit => 'unit';

  @override
  String get collectPayment => 'Collect payment';

  @override
  String get amountReceived => 'Amount received';

  @override
  String get exact => 'Exact';

  @override
  String giveChange(String amount) {
    return 'Give change $amount';
  }

  @override
  String willBeDue(String amount) {
    return '$amount will be due';
  }

  @override
  String addCustomerToTrackDue(String amount) {
    return '$amount will be due (add a customer to track it)';
  }

  @override
  String get noteOptional => 'Note (optional)';

  @override
  String get attachPhotoOptional => 'Attach photo (optional)';

  @override
  String get noteAndPhotoOptional => 'Note & photo (optional)';

  @override
  String get completeSale => 'Complete sale';

  @override
  String get saleCompleted => 'Sale completed';

  @override
  String get draftSaved => 'Draft saved';

  @override
  String get shareInvoice => 'Share invoice';

  @override
  String get viewSale => 'View sale';

  @override
  String get restoredCart => 'Restored your unsaved cart';

  @override
  String get startOver => 'Start over';

  @override
  String get leaveSaleTitle => 'Leave this sale?';

  @override
  String get leaveSaleBody =>
      'The cart is saved on this phone. Open New sale again to continue.';

  @override
  String get keepCartForLater => 'Keep cart for later';

  @override
  String get discardSale => 'Discard sale';

  @override
  String get stay => 'Stay';

  @override
  String noItemForCode(String code) {
    return 'No item found for $code';
  }

  @override
  String get createItem => 'Create item';

  @override
  String get addAtLeastOneItem => 'Add at least one item';

  @override
  String pickSerialsFor(int count, String name) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pick $countString serial numbers for $name',
      one: 'Pick 1 serial number for $name',
    );
    return '$_temp0';
  }

  @override
  String serialAlreadySold(String serial) {
    return 'Serial $serial is already sold';
  }

  @override
  String get roundDown => 'Round down';

  @override
  String get discountAmount => 'Discount amount';

  @override
  String removedItem(String name) {
    return 'Removed $name';
  }

  @override
  String get undo => 'Undo';

  @override
  String get saleUpdated => 'Sale updated';

  @override
  String get noAccessSales => 'Your role can\'t create sales.';

  @override
  String get editSale => 'Edit sale';

  @override
  String get discardSaleChanges => 'Your changes to this sale won\'t be saved.';

  @override
  String serialNumbersFor(String name) {
    return 'Serial numbers · $name';
  }

  @override
  String get filter => 'Filter';

  @override
  String get noSerialsInStock => 'No serials in stock';

  @override
  String get receiveSerialsFirst => 'Receive stock with serial numbers first.';

  @override
  String useSerials(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Use $countString serials',
      one: 'Use 1 serial',
    );
    return '$_temp0';
  }

  @override
  String get scanItems => 'Scan items';

  @override
  String get scanItemsHint => 'Scan barcodes or serial numbers';

  @override
  String get scanSerials => 'Scan serials';

  @override
  String get removeLine => 'Remove';

  @override
  String get sales => 'Sales';

  @override
  String get searchSalesHint => 'Invoice, customer, item or serial';

  @override
  String get payment => 'Payment';

  @override
  String get status => 'Status';

  @override
  String get totalSales => 'Total sales';

  @override
  String get received => 'Received';

  @override
  String get due => 'Due';

  @override
  String get profit => 'Profit';

  @override
  String invoicesCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString invoices',
      one: '1 invoice',
    );
    return '$_temp0';
  }

  @override
  String get noSalesMatch => 'No sales match';

  @override
  String get firstSaleHint => 'Tap + to make your first sale.';

  @override
  String collectAmount(String amount) {
    return 'Collect $amount';
  }

  @override
  String get returnItems => 'Return items';

  @override
  String get callCustomer => 'Call customer';

  @override
  String deleteSaleTitle(String invoice) {
    return 'Delete $invoice?';
  }

  @override
  String get deleteSaleBody =>
      'Stock and serial numbers are restored and the customer balance is adjusted. This cannot be undone.';

  @override
  String get deleteSale => 'Delete sale';

  @override
  String get saleDeleted => 'Sale deleted';

  @override
  String get method => 'Method';

  @override
  String get notes => 'Notes';

  @override
  String get attachment => 'Attachment';

  @override
  String addressLine(String address) {
    return 'Address: $address';
  }

  @override
  String get printAs => 'Print as';

  @override
  String get shareAs => 'Share as';

  @override
  String get sale => 'Sale';

  @override
  String noItemWithCode(String code) {
    return 'No item with code $code';
  }

  @override
  String get products => 'Products';

  @override
  String get services => 'Services';

  @override
  String get searchNameOrCode => 'Search name or code';

  @override
  String get findItem => 'Find item';

  @override
  String get stock => 'Stock';

  @override
  String get category => 'Category';

  @override
  String get inStock => 'In stock';

  @override
  String showingSavedItems(String error) {
    return 'Showing saved items. $error';
  }

  @override
  String get noProductsYet => 'No products yet';

  @override
  String get noServicesYet => 'No services yet';

  @override
  String get noMatch => 'No match';

  @override
  String get addFirstProduct => 'Tap + to add your first product.';

  @override
  String get addFirstService => 'Tap + to add your first service.';

  @override
  String productsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString products',
      one: '1 product',
    );
    return '$_temp0';
  }

  @override
  String servicesCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString services',
      one: '1 service',
    );
    return '$_temp0';
  }

  @override
  String syncedAgo(String ago) {
    return 'synced $ago';
  }

  @override
  String quantityInStock(String quantity) {
    return '$quantity in stock';
  }

  @override
  String costAmount(String amount) {
    return 'Cost $amount';
  }

  @override
  String get item => 'Item';

  @override
  String deleteItemTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get deleteItemBody =>
      'Items used in sales or purchases can\'t be deleted — set them inactive instead.';

  @override
  String get itemDeleted => 'Item deleted';

  @override
  String get adjustStock => 'Adjust stock';

  @override
  String codeLabel(String code) {
    return 'Code $code';
  }

  @override
  String get salePrice => 'Sale price';

  @override
  String pricePerUnit(String price, String unit) {
    return '$price per $unit';
  }

  @override
  String perUnit(String unit) {
    return 'per $unit';
  }

  @override
  String alertAt(String count) {
    return 'Alert at $count';
  }

  @override
  String get pricing => 'Pricing';

  @override
  String get purchasePrice => 'Purchase price';

  @override
  String get belowCost => 'This price is below what the item cost';

  @override
  String stockOnHand(String count) {
    return '$count in stock';
  }

  @override
  String profitOnCost(String percent) {
    return '$percent on cost';
  }

  @override
  String get mrp => 'MRP';

  @override
  String get wholesale => 'Wholesale';

  @override
  String wholesaleWithMin(String price, num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$price (min $countString)';
  }

  @override
  String get maxSalePrice => 'Max sale price';

  @override
  String get tax => 'Tax';

  @override
  String get showInOnlineStore => 'Show in online store';

  @override
  String get publishesToStorefront =>
      'Publishes this item to your storefront API';

  @override
  String get publishedOnline => 'Published online';

  @override
  String get removedFromOnlineStore => 'Removed from online store';

  @override
  String serialNumbersInStock(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Serial numbers ($countString in stock)';
  }

  @override
  String get noSerialNumbersYet => 'No serial numbers yet';

  @override
  String get description => 'Description';

  @override
  String get stockHistory => 'Stock history';

  @override
  String get noMovementsYet => 'No movements yet';

  @override
  String nowInStock(String name, String count) {
    return '$name · now $count';
  }

  @override
  String get addStock => 'Add';

  @override
  String get reduceStock => 'Reduce';

  @override
  String get scanNewSerials => 'Scan new serials';

  @override
  String get scanSerialsToRemove => 'Scan serials to remove';

  @override
  String serialsEqualQuantity(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString serial(s) = quantity';
  }

  @override
  String get serialsToRemove => 'Serials to remove';

  @override
  String get chooseSerials => 'Choose serials';

  @override
  String chooseFromStock(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Choose from $countString in stock';
  }

  @override
  String removeSerialsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remove $countString serials',
      one: 'Remove 1 serial',
      zero: 'Remove serials',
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

    return '$selectedString of $totalString selected';
  }

  @override
  String selectAllCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Select all ($countString)';
  }

  @override
  String get pickUnitsLeavingShelf => 'Pick the units leaving the shelf.';

  @override
  String get pickSerialsToAdjust => 'Pick at least one serial';

  @override
  String allCount(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'All ($countString)';
  }

  @override
  String get tracking => 'Tracking';

  @override
  String get serialTracked => 'Serial numbers';

  @override
  String get quantityTracked => 'Quantity only';

  @override
  String get serialTag => 'Serial';

  @override
  String get costPerUnit => 'Cost per unit';

  @override
  String get reason => 'Reason';

  @override
  String get addStockReasonHint => 'e.g. Opening stock, found';

  @override
  String get reduceStockReasonHint => 'e.g. Damaged, lost';

  @override
  String get enterQuantity => 'Enter a quantity';

  @override
  String get stockUpdated => 'Stock updated';

  @override
  String get addStockAction => 'Add stock';

  @override
  String get reduceStockAction => 'Reduce stock';

  @override
  String get flash => 'Flash';

  @override
  String get switchCamera => 'Switch camera';

  @override
  String get pointCameraHint => 'Point the camera at a barcode or QR code';

  @override
  String get scanNotFound => 'Not found';

  @override
  String get scanAlreadySold => 'Already sold';

  @override
  String get scanAlreadyAdded => 'Already added';

  @override
  String get scanNotForThisItem => 'Not this item\'s serial';

  @override
  String get scanLookupFailed => 'Could not check this code';

  @override
  String serialAlreadyAdded(String serial) {
    return 'Serial $serial is already on the list';
  }

  @override
  String serialNotForThisItem(String serial) {
    return 'Serial $serial is not one of this item\'s';
  }

  @override
  String get scannedItemsAppearHere => 'Scanned items appear here';

  @override
  String lastScanned(String code) {
    return 'Last: $code';
  }

  @override
  String get required => 'Required';

  @override
  String get selectDate => 'Select date';

  @override
  String get photos => 'Photos';

  @override
  String get addPhoto => 'Add photo';

  @override
  String get cover => 'Cover';

  @override
  String get customers => 'Customers';

  @override
  String get suppliers => 'Suppliers';

  @override
  String get supplier => 'Supplier';

  @override
  String get party => 'Party';

  @override
  String get searchByName => 'Search by name';

  @override
  String get searchNameOrPhone => 'Search name, phone or area';

  @override
  String get partyFilterToCollect => 'To collect';

  @override
  String get partyFilterToPay => 'To pay';

  @override
  String get partyFilterAdvance => 'Advance';

  @override
  String get partySortNewest => 'Newest first';

  @override
  String get partySortName => 'Name A–Z';

  @override
  String get partySortBalance => 'Biggest balance first';

  @override
  String get partyTotalToCollect => 'Total to collect';

  @override
  String get partyTotalToPay => 'Total to pay';

  @override
  String get partyTotalAdvance => 'Paid in advance';

  @override
  String get partyNobodyOwes => 'Nobody owes you anything';

  @override
  String get partyOweNobody => 'You owe no supplier anything';

  @override
  String partyCustomersCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString customers',
      one: '1 customer',
    );
    return '$_temp0';
  }

  @override
  String partySuppliersCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString suppliers',
      one: '1 supplier',
    );
    return '$_temp0';
  }

  @override
  String get noCustomersYet => 'No customers yet';

  @override
  String get noSuppliersYet => 'No suppliers yet';

  @override
  String get addCustomer => 'Add customer';

  @override
  String get addSupplier => 'Add supplier';

  @override
  String get whatsapp => 'WhatsApp';

  @override
  String callNumber(String phone) {
    return 'Call $phone';
  }

  @override
  String get makePayment => 'Make payment';

  @override
  String get pay => 'Pay';

  @override
  String get toCollect => 'to collect';

  @override
  String get toPay => 'to pay';

  @override
  String get advance => 'advance';

  @override
  String get shareStatement => 'Share statement';

  @override
  String get deletePartyBody =>
      'Parties with sales, purchases or payments can\'t be deleted.';

  @override
  String get partyDeleted => 'Party deleted';

  @override
  String get allSettled => 'All settled';

  @override
  String get youWillCollect => 'You will collect';

  @override
  String get youWillPay => 'You will pay';

  @override
  String get advanceBalance => 'Advance balance';

  @override
  String dueReminder(String name, String amount) {
    return 'Hello $name, your due balance is $amount. Thank you!';
  }

  @override
  String get contact => 'Contact';

  @override
  String get activity => 'Activity';

  @override
  String get noTransactionsYet => 'No transactions yet';

  @override
  String get purchase => 'Purchase';

  @override
  String get expense => 'Expense';

  @override
  String get saved => 'Saved';

  @override
  String partyAdded(String name) {
    return '$name added';
  }

  @override
  String get editParty => 'Edit party';

  @override
  String get newParty => 'New party';

  @override
  String get photo => 'Photo';

  @override
  String get name => 'Name';

  @override
  String get nameRequired => 'Name is required';

  @override
  String get balance => 'Balance';

  @override
  String get openingBalance => 'Opening balance';

  @override
  String get customerBalanceHelp => 'Positive = customer owes you';

  @override
  String get supplierBalanceHelp => 'Positive = you owe the supplier';

  @override
  String get wholeNumber => 'Whole number';

  @override
  String get addParty => 'Add party';

  @override
  String get payments => 'Payments';

  @override
  String get paidOut => 'Paid';

  @override
  String get noPaymentsYet => 'No payments yet';

  @override
  String get totalReceived => 'Total received';

  @override
  String get totalPaid => 'Total paid';

  @override
  String paymentsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString payments',
      one: '1 payment',
    );
    return '$_temp0';
  }

  @override
  String get shareReceipt => 'Share receipt';

  @override
  String get deletePaymentTitle => 'Delete this payment?';

  @override
  String get deletePaymentBody => 'The party balance is restored.';

  @override
  String get paymentDeleted => 'Payment deleted';

  @override
  String receivedFrom(String name) {
    return 'Received from $name';
  }

  @override
  String paidTo(String name) {
    return 'Paid to $name';
  }

  @override
  String get date => 'Date';

  @override
  String get receiptNo => 'Receipt no.';

  @override
  String get reference => 'Reference';

  @override
  String get note => 'Note';

  @override
  String get openParty => 'Open party';

  @override
  String get chooseParty => 'Choose a party';

  @override
  String get enterAmount => 'Enter an amount';

  @override
  String get paymentReceived => 'Payment received';

  @override
  String get paymentRecorded => 'Payment recorded';

  @override
  String get editPayment => 'Edit payment';

  @override
  String get chooseCustomer => 'Choose customer';

  @override
  String get chooseSupplier => 'Choose supplier';

  @override
  String get noBalance => 'No balance';

  @override
  String balanceAmount(String amount) {
    return 'Balance $amount';
  }

  @override
  String get amount => 'Amount';

  @override
  String fullBalance(String amount) {
    return 'Full balance $amount';
  }

  @override
  String get applyToInvoices => 'Apply to invoices';

  @override
  String get auto => 'Auto';

  @override
  String invoiceDue(String invoice, String amount) {
    return '$invoice · due $amount';
  }

  @override
  String applying(String amount) {
    return 'applying $amount';
  }

  @override
  String get allocatedTooMuch => 'Allocated more than the amount';

  @override
  String get detailsSection => 'Details';

  @override
  String get referenceTrxId => 'Reference / TrxID';

  @override
  String get receiptPhoto => 'Receipt photo';

  @override
  String saveAmount(String amount) {
    return 'Save $amount';
  }

  @override
  String get savePayment => 'Save payment';

  @override
  String get catRent => 'Shop rent';

  @override
  String get catUtilities => 'Power, water, gas';

  @override
  String get catSalaries => 'Salaries';

  @override
  String get catTransportation => 'Transport';

  @override
  String get catSupplies => 'Shop supplies';

  @override
  String get catMarketing => 'Marketing';

  @override
  String get catMaintenance => 'Repairs';

  @override
  String get catInsurance => 'Insurance';

  @override
  String get catTaxes => 'Tax & licence';

  @override
  String get catTeaCigarette => 'Tea & snacks';

  @override
  String get catInstallment => 'Loan installment';

  @override
  String get catOther => 'Other';

  @override
  String get noExpensesInPeriod => 'No expenses in this period';

  @override
  String get firstPageTotal => 'First page total';

  @override
  String totalForRange(String range) {
    return 'Total ($range)';
  }

  @override
  String get deleteExpenseTitle => 'Delete this expense?';

  @override
  String get expenseDeleted => 'Expense deleted';

  @override
  String get paidToLabel => 'Paid to';

  @override
  String get expenseSaved => 'Expense saved';

  @override
  String get editExpense => 'Edit expense';

  @override
  String get whatWasItFor => 'What was it for?';

  @override
  String get paidWith => 'Paid with';

  @override
  String get paidToOptional => 'Paid to (optional)';

  @override
  String get linkPartyOptional => 'Link a party (optional)';

  @override
  String get referenceBillOptional => 'Reference / bill no. (optional)';

  @override
  String get receipts => 'Receipts';

  @override
  String get saveExpense => 'Save expense';

  @override
  String get newLoan => 'New loan';

  @override
  String get noLoans => 'No loans';

  @override
  String get noLoansMessage =>
      'Track installment, cot and bank loans and never miss a payment.';

  @override
  String get outstanding => 'Outstanding';

  @override
  String get activeLoans => 'Active loans';

  @override
  String get loanInstallment => 'Installment';

  @override
  String get loanCot => 'Cot';

  @override
  String get loanBank => 'Bank';

  @override
  String get freqDaily => 'Daily';

  @override
  String get freqWeekly => 'Weekly';

  @override
  String get freqMonthly => 'Monthly';

  @override
  String get freqYearly => 'Yearly';

  @override
  String paidOfTotal(int paid, int total) {
    final intl.NumberFormat paidNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String paidString = paidNumberFormat.format(paid);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$paidString/$totalString paid';
  }

  @override
  String nextDue(String amount, String date) {
    return 'Next $amount · $date';
  }

  @override
  String overdueDue(String amount, String date) {
    return 'Overdue $amount · $date';
  }

  @override
  String get installmentPaid => 'Installment paid — added to expenses';

  @override
  String get deleteLoanTitle => 'Delete this loan?';

  @override
  String get deleteLoanBody =>
      'Its installments and the expenses they created are removed.';

  @override
  String get loanDeleted => 'Loan deleted';

  @override
  String get principal => 'Principal';

  @override
  String get interestPaid => 'Interest paid';

  @override
  String get remaining => 'Remaining';

  @override
  String get principalRepaid => 'Principal repaid';

  @override
  String get principalOutstanding => 'Principal outstanding';

  @override
  String repaidOn(String date) {
    return 'Repaid $date';
  }

  @override
  String get repayingClosesLoan => 'Repaying the principal closes the loan';

  @override
  String get undoPrincipalTitle => 'Undo principal repayment?';

  @override
  String repayPrincipalTitle(String amount) {
    return 'Repay $amount principal?';
  }

  @override
  String get repayPrincipalBody =>
      'An expense is recorded and the loan is closed.';

  @override
  String get repay => 'Repay';

  @override
  String get schedule => 'Schedule';

  @override
  String paidOn(String date) {
    return 'Paid $date';
  }

  @override
  String dueOn(String date) {
    return 'Due $date';
  }

  @override
  String get calendar => 'Calendar';

  @override
  String get documents => 'Documents';

  @override
  String get previousMonth => 'Previous month';

  @override
  String get nextMonth => 'Next month';

  @override
  String get upcoming => 'Upcoming';

  @override
  String get loanFormMissing => 'Enter a title, amount and number of payments';

  @override
  String get loanAdded => 'Loan added';

  @override
  String get title => 'Title';

  @override
  String get loanTitleHint => 'e.g. Bank loan — DBBL';

  @override
  String get type => 'Type';

  @override
  String get interestOnlyHelp =>
      'Interest-only: pay interest each period, repay the principal to close.';

  @override
  String get scheduledHelp => 'Repay the amount in scheduled payments.';

  @override
  String get loanAmount => 'Loan amount';

  @override
  String get numberOfPayments => 'Number of payments';

  @override
  String get every => 'Every';

  @override
  String get interestPerPeriod => 'Interest per period';

  @override
  String get fixedPaymentOptional => 'Fixed payment per period (optional)';

  @override
  String get splitEquallyHelp => 'Leave empty to split the amount equally';

  @override
  String get firstPaymentDate => 'First payment date';

  @override
  String schedulePreview(String amount) {
    return 'Schedule preview · $amount total';
  }

  @override
  String andMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '…and $countString more';
  }

  @override
  String get addLoan => 'Add loan';

  @override
  String get markAllRead => 'Mark all read';

  @override
  String get allCaughtUp => 'You\'re all caught up';

  @override
  String get notificationsEmptyHelp =>
      'Alerts about stock, loans and orders show up here.';

  @override
  String get priceCheck => 'Price check';

  @override
  String get scanBarcodeOrSerial => 'Scan a barcode or serial';

  @override
  String noExactMatch(String code) {
    return 'No exact match for $code';
  }

  @override
  String get searchItem => 'Search item';

  @override
  String get scanToCheckPrice => 'Scan to check a price';

  @override
  String get worksOffline => 'Works offline from your saved catalog.';

  @override
  String get cost => 'Cost';

  @override
  String get warrantySearchHint => 'Serial, invoice, phone or name';

  @override
  String get scanSerialImei => 'Scan serial / IMEI';

  @override
  String get noWarrantyFound => 'No warranty found';

  @override
  String get checkSerialOrInvoice => 'Check the serial or invoice number.';

  @override
  String serialNo(String serial) {
    return 'S/N $serial';
  }

  @override
  String get invoice => 'Invoice';

  @override
  String get sold => 'Sold';

  @override
  String get expires => 'Expires';

  @override
  String daysCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString days';
  }

  @override
  String daysLeft(String date, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$date ($countString days left)';
  }

  @override
  String get openInvoice => 'Open invoice';

  @override
  String get orderSearchHint => 'Order no., name or phone';

  @override
  String get noOrdersHere => 'No orders here';

  @override
  String get ordersEmptyHelp => 'Orders from your storefront appear here.';

  @override
  String get orderUpdated => 'Order updated';

  @override
  String get deleteOrderTitle => 'Delete this order?';

  @override
  String get orderDeleted => 'Order deleted';

  @override
  String noteLine(String note) {
    return 'Note: $note';
  }

  @override
  String orderWhatsapp(String name, String order) {
    return 'Hello $name, about your order $order…';
  }

  @override
  String get map => 'Map';

  @override
  String get delivery => 'Delivery';

  @override
  String get updateStatus => 'Update status';

  @override
  String get markedAsPaid => 'Marked as paid';

  @override
  String get order => 'Order';

  @override
  String get referenceOrSupplier => 'Reference or supplier';

  @override
  String get searchPurchasesHint => 'Reference, supplier, item or serial';

  @override
  String get noPurchasesYet => 'No purchases yet';

  @override
  String get noPurchasesMatch => 'No purchases match';

  @override
  String get purchased => 'Purchased';

  @override
  String billsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString bills',
      one: '1 bill',
    );
    return '$_temp0';
  }

  @override
  String get payable => 'Payable';

  @override
  String get deletePurchaseTitle => 'Delete this purchase?';

  @override
  String get deletePurchaseBody =>
      'Received stock is removed and the supplier balance adjusted.';

  @override
  String get purchaseDeleted => 'Purchase deleted';

  @override
  String payAmount(String amount) {
    return 'Pay $amount';
  }

  @override
  String receiveSerialsFor(String name) {
    return 'Receive serials · $name';
  }

  @override
  String get scanEachUnitSerial => 'Scan each unit’s serial / IMEI';

  @override
  String serialAlreadyExists(String serial) {
    return 'Serial $serial already exists';
  }

  @override
  String get addSerialNumber => 'Add serial number';

  @override
  String get serialImei => 'Serial / IMEI';

  @override
  String get addItemsWithQuantity =>
      'Add items with a quantity (scan serials for tracked items)';

  @override
  String get purchaseUpdated => 'Purchase updated';

  @override
  String get purchaseSaved => 'Purchase saved';

  @override
  String get editPurchase => 'Edit purchase';

  @override
  String get billReferenceNo => 'Bill / reference no.';

  @override
  String get addItem => 'Add item';

  @override
  String costPer(String unit) {
    return 'Cost / $unit';
  }

  @override
  String get typeIn => 'Type';

  @override
  String lineTotal(String amount) {
    return 'Line total $amount';
  }

  @override
  String get paidNow => 'Paid now';

  @override
  String get paidInFull => 'Paid in full';

  @override
  String get receiveStock => 'Receive stock';

  @override
  String get paySupplier => 'Pay supplier';

  @override
  String owedToSupplier(String amount) {
    return '$amount will be owed to the supplier';
  }

  @override
  String addSupplierToTrackDue(String amount) {
    return '$amount will be owed (add a supplier to track it)';
  }

  @override
  String changeBackFromSupplier(String amount) {
    return '$amount back from the supplier';
  }

  @override
  String get newReturn => 'New return';

  @override
  String get invoiceOrCustomer => 'Invoice or customer';

  @override
  String get noReturnsYet => 'No returns yet';

  @override
  String get refunded => 'Refunded';

  @override
  String get returnsLabel => 'Returns';

  @override
  String get returnTitle => 'Return';

  @override
  String get deleteReturnTitle => 'Delete this return?';

  @override
  String get deleteReturnBody =>
      'Stock and balances changed by this return are reversed.';

  @override
  String get returnDeleted => 'Return deleted';

  @override
  String get refundedLower => 'refunded';

  @override
  String reasonLine(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get chooseItemToReturn => 'Choose at least one item to return';

  @override
  String get returnRecorded => 'Return recorded';

  @override
  String get newSalesReturn => 'New sales return';

  @override
  String get newPurchaseReturn => 'New purchase return';

  @override
  String get invoiceNumberOrSerial => 'Invoice number or serial';

  @override
  String get referenceNumberOrSerial => 'Reference number or serial';

  @override
  String get scanInvoiceOrSerial => 'Scan invoice or serial';

  @override
  String get find => 'Find';

  @override
  String get itemsToReturn => 'Items to return';

  @override
  String get reasonOptional => 'Reason (optional)';

  @override
  String get refund => 'Refund';

  @override
  String get recordReturn => 'Record return';

  @override
  String get alreadyFullyReturned => 'Already fully returned';

  @override
  String canReturnOf(String quantity, num total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Can return $quantity of $totalString';
  }

  @override
  String get addStaff => 'Add staff';

  @override
  String get activeStaff => 'Active staff';

  @override
  String get monthlySalary => 'Monthly salary';

  @override
  String get paidThisMonth => 'Paid this month';

  @override
  String get onLeaveToday => 'On leave today';

  @override
  String get pendingLeaves => 'Pending leaves';

  @override
  String get noStaffYet => 'No staff yet';

  @override
  String get noStaffHelp =>
      'Invite members to the store first, then add them as staff.';

  @override
  String get removeStaffTitle => 'Remove staff record?';

  @override
  String get removeStaffBody =>
      'Salary history and leaves for this person are deleted. Their store membership is kept.';

  @override
  String get remove => 'Remove';

  @override
  String get staffRemoved => 'Staff removed';

  @override
  String get salary => 'Salary';

  @override
  String get joined => 'Joined';

  @override
  String get salaryPayments => 'Salary payments';

  @override
  String get paySalary => 'Pay salary';

  @override
  String get noSalaryPaymentsYet => 'No salary payments yet';

  @override
  String get deleteSalaryPaymentBody => 'The linked expense is removed too.';

  @override
  String get addLeave => 'Add leave';

  @override
  String get noLeavesRecorded => 'No leaves recorded';

  @override
  String paySalaryFor(String name) {
    return 'Pay salary · $name';
  }

  @override
  String get forPeriod => 'For period';

  @override
  String get salaryPaid => 'Salary paid — added to expenses';

  @override
  String get recordPayment => 'Record payment';

  @override
  String leaveDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get paidLower => 'paid';

  @override
  String get unpaidLower => 'unpaid';

  @override
  String get reject => 'Reject';

  @override
  String get approve => 'Approve';

  @override
  String get deleteLeaveTitle => 'Delete this leave?';

  @override
  String get leaveApproved => 'Leave approved';

  @override
  String get leaveRejected => 'Leave rejected';

  @override
  String get staffMember => 'Staff member';

  @override
  String get leaveCasual => 'Casual';

  @override
  String get leaveSick => 'Sick';

  @override
  String get leaveAnnual => 'Annual';

  @override
  String get leaveUnpaid => 'Unpaid';

  @override
  String get leaveOther => 'Other';

  @override
  String get from => 'From';

  @override
  String get to => 'To';

  @override
  String get paidLeave => 'Paid leave';

  @override
  String get leaveAdded => 'Leave added';

  @override
  String get saveLeave => 'Save leave';

  @override
  String get noLeaves => 'No leaves';

  @override
  String get chooseStoreMember => 'Choose a store member';

  @override
  String editName(String name) {
    return 'Edit $name';
  }

  @override
  String get everyMemberHasStaff =>
      'Every store member already has a staff record. Invite new members from Store settings → Members.';

  @override
  String get storeMember => 'Store member';

  @override
  String get designation => 'Designation';

  @override
  String get designationHint => 'Cashier, Manager…';

  @override
  String get per => 'Per';

  @override
  String get joinDate => 'Join date';

  @override
  String get exportCsv => 'Export CSV';

  @override
  String get group => 'Group';

  @override
  String get byDay => 'By day';

  @override
  String get byWeek => 'By week';

  @override
  String get byMonth => 'By month';

  @override
  String vsPrevious(String percent) {
    return '$percent vs previous';
  }

  @override
  String get revenue => 'Sales';

  @override
  String marginPercent(String percent) {
    return '$percent% margin';
  }

  @override
  String get orders => 'Memos';

  @override
  String get avgOrder => 'Average memo';

  @override
  String get itemsSold => 'Items sold';

  @override
  String returnsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString returns',
      one: '1 return',
    );
    return '$_temp0';
  }

  @override
  String get netRevenue => 'Sales after returns';

  @override
  String get trend => 'Sales over time';

  @override
  String get detailedReport => 'Detailed report';

  @override
  String get noMatchingRows => 'Nothing matches that';

  @override
  String get noDataYet => 'Nothing in this period';

  @override
  String get sortBy => 'Sort by';

  @override
  String get sortNameAsc => 'Name (A–Z)';

  @override
  String get sortNameDesc => 'Name (Z–A)';

  @override
  String get sortNewest => 'Newest added';

  @override
  String get sortOldest => 'Oldest added';

  @override
  String get sortRecentlyUpdated => 'Recently updated';

  @override
  String get sortPriceLow => 'Price: low to high';

  @override
  String get sortPriceHigh => 'Price: high to low';

  @override
  String get sortStockLow => 'Stock: low to high';

  @override
  String get sortStockHigh => 'Stock: high to low';

  @override
  String shareOfSales(String percent) {
    return '$percent% of sales';
  }

  @override
  String orderCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString memos',
      one: '1 memo',
    );
    return '$_temp0';
  }

  @override
  String rowsShown(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString rows',
      one: '1 row',
    );
    return '$_temp0';
  }

  @override
  String get dueApportionedNote =>
      'Due is shared across a sale\'s items in proportion to what each earned: a part payment is taken against the whole sale, not against the lines inside it.';

  @override
  String get byCategory => 'By category';

  @override
  String get byPaymentMethod => 'By payment method';

  @override
  String get topProducts => 'Top products';

  @override
  String get topCustomers => 'Top customers';

  @override
  String productStats(num quantity, int orders) {
    final intl.NumberFormat quantityNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String quantityString = quantityNumberFormat.format(quantity);
    final intl.NumberFormat ordersNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String ordersString = ordersNumberFormat.format(orders);

    return '$quantityString sold · $ordersString memos';
  }

  @override
  String ordersCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString memos',
      one: '1 memo',
    );
    return '$_temp0';
  }

  @override
  String get roleOwner => 'Owner';

  @override
  String get roleManager => 'Manager';

  @override
  String get roleSeller => 'Staff';

  @override
  String get roleViewer => 'Viewer';

  @override
  String get roleOwnerHelp => 'Everything, including deleting the shop';

  @override
  String get roleManagerHelp => 'Everything except deleting the store';

  @override
  String get roleSellerHelp =>
      'Sells and makes memos; sees only their own sales';

  @override
  String get roleViewerHelp => 'Read-only access';

  @override
  String get profile => 'Profile';

  @override
  String get logo => 'Logo';

  @override
  String get storeUpdated => 'Store updated';

  @override
  String get membersAndInvitations => 'Members & invitations';

  @override
  String get apiKeys => 'API keys';

  @override
  String get forOnlineStorefront => 'For your online storefront';

  @override
  String get dangerZone => 'Danger zone';

  @override
  String get leaveThisStore => 'Leave this store';

  @override
  String leaveStoreTitle(String store) {
    return 'Leave $store?';
  }

  @override
  String get leaveStoreBody =>
      'You\'ll lose access until you\'re invited again.';

  @override
  String get leave => 'Leave';

  @override
  String get deleteThisStore => 'Delete this store';

  @override
  String get deleteStoreHelp =>
      'All sales, items and records are deleted permanently';

  @override
  String get deleteStoreBody =>
      'This permanently deletes the store and all of its data. Type the store name to confirm.';

  @override
  String get storeDeleted => 'Store deleted';

  @override
  String get invite => 'Invite';

  @override
  String you(String name) {
    return '$name (you)';
  }

  @override
  String get pendingInvitations => 'Pending invitations';

  @override
  String roleExpires(String role, String date) {
    return '$role · expires $date';
  }

  @override
  String get cancelInvitation => 'Cancel invitation';

  @override
  String get invitationCancelled => 'Invitation cancelled';

  @override
  String get removeFromStore => 'Remove from store';

  @override
  String makeRole(String role) {
    return 'Make $role';
  }

  @override
  String removeMemberTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get memberRemoved => 'Member removed';

  @override
  String get roleUpdated => 'Role updated';

  @override
  String get rolesAndPermissions => 'Roles & permissions';

  @override
  String get rolesAndPermissionsHelp => 'What each role can do';

  @override
  String get rolesIntro =>
      'Choose what each role can do in this store. “Own” means only the records that member created.';

  @override
  String get rolesOwnerOnly => 'Only the store\'s owner can change roles.';

  @override
  String get roleLockedHelp =>
      'The owner always has every permission, so nobody can lock the store\'s owner out.';

  @override
  String get roleCustomized => 'Customized';

  @override
  String get roleDefault => 'Default';

  @override
  String roleMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
      zero: 'No members',
    );
    return '$_temp0';
  }

  @override
  String rolePermissionsTitle(String role) {
    return '$role permissions';
  }

  @override
  String get rolePermView => 'View';

  @override
  String get rolePermAdd => 'Add';

  @override
  String get rolePermEdit => 'Edit';

  @override
  String get rolePermDelete => 'Delete';

  @override
  String get scopeNone => 'None';

  @override
  String get scopeOwn => 'Own';

  @override
  String get scopeAll => 'All';

  @override
  String get scopeLegend =>
      'Own: only what this member created. All: everyone\'s.';

  @override
  String get seeCostPrices => 'See cost prices and profit';

  @override
  String get seeCostPricesHelp => 'Purchase prices, profit and stock value';

  @override
  String get seeCostPricesRequired => 'Needed to add or edit purchases';

  @override
  String get featureSalesHint => 'Includes sales returns';

  @override
  String get featurePurchaseHint => 'Includes purchase returns';

  @override
  String get featureExpensesAndLoans => 'Expenses & loans';

  @override
  String get resetToDefault => 'Reset to default';

  @override
  String resetRoleTitle(String role) {
    return 'Reset $role to default?';
  }

  @override
  String get resetRoleBody =>
      'Every change made to this role is undone, and its members get the default permissions again.';

  @override
  String get rolePermissionsSaved => 'Permissions saved';

  @override
  String inviteTo(String store) {
    return 'Invite to $store';
  }

  @override
  String get invitationSent => 'Invitation sent';

  @override
  String get sendInvitation => 'Send invitation';

  @override
  String get newKey => 'New key';

  @override
  String get noApiKeys => 'No API keys';

  @override
  String get noApiKeysHelp => 'Create a key to connect your online storefront.';

  @override
  String get neverExpires => 'never expires';

  @override
  String expiresOn(String date) {
    return 'expires $date';
  }

  @override
  String get deleteKeyTitle => 'Delete this key?';

  @override
  String get deleteKeyBody => 'Apps using it stop working immediately.';

  @override
  String get newApiKey => 'New API key';

  @override
  String get copyKeyNow => 'Copy your key now';

  @override
  String get copyKeyBody =>
      'This is the only time the full key is shown. Store it somewhere safe.';

  @override
  String get copy => 'Copy';

  @override
  String get copied => 'Copied';

  @override
  String get yourName => 'Your name';

  @override
  String get profileUpdated => 'Profile updated';

  @override
  String get changeEmail => 'Change email';

  @override
  String get changeEmailHelp =>
      'We will email a confirmation link to your current address.';

  @override
  String get newEmail => 'New email';

  @override
  String get sendLink => 'Send link';

  @override
  String get checkEmailToConfirm => 'Check your email to confirm';

  @override
  String get deleteAccountTitle => 'Delete your account?';

  @override
  String get deleteAccountBody =>
      'We will email you a link. Your account is deleted only after you open it. Stores you own should be transferred or deleted first.';

  @override
  String deleteAccountBodyPhone(String phone) {
    return 'We will send a code by SMS to $phone. Your account is deleted once you enter it. Stores you own should be transferred or deleted first.';
  }

  @override
  String get verifyAndDelete => 'Verify and delete';

  @override
  String get accountDeleted => 'Your account has been deleted.';

  @override
  String get emailMeTheLink => 'Email me the link';

  @override
  String get confirmationEmailSent => 'Confirmation email sent';

  @override
  String get profilePhoto => 'Profile photo';

  @override
  String get usePhoto => 'Use photo';

  @override
  String get signInMethods => 'Sign-in methods';

  @override
  String get signOutThisDevice => 'Sign out of this device?';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get emailAndPassword => 'Email and password';

  @override
  String get emailSignInCode => 'Email sign-in code';

  @override
  String get emailCodeAlwaysAvailable =>
      'Always available for your account email';

  @override
  String linkedOn(String date) {
    return 'Linked $date';
  }

  @override
  String unlinkTitle(String provider) {
    return 'Unlink $provider?';
  }

  @override
  String get unlinkBody =>
      'You can still sign in with a code sent to your phone or email.';

  @override
  String get unlink => 'Unlink';

  @override
  String unlinked(String provider) {
    return '$provider unlinked';
  }

  @override
  String get devicesHelp =>
      'Phones and computers signed in to the app stay signed in until you sign them out here or from the web dashboard.';

  @override
  String thisDevice(String name) {
    return '$name (this device)';
  }

  @override
  String appVersionShort(String version) {
    return 'app $version';
  }

  @override
  String activeAgo(String ago) {
    return 'active $ago';
  }

  @override
  String signOutDeviceTitle(String name) {
    return 'Sign out $name?';
  }

  @override
  String get thisDeviceLower => 'this device';

  @override
  String get deviceSignedOut => 'Device signed out';

  @override
  String get noCategoriesYet => 'No categories yet';

  @override
  String get categoryCreated => 'Category added';

  @override
  String get noCategoryMatches => 'No category by that name';

  @override
  String get searchCategories => 'Search categories';

  @override
  String categoriesSelectedCount(String count) {
    return '$count selected';
  }

  @override
  String moreCount(String count) {
    return '$count more';
  }

  @override
  String itemsCountPlain(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get showItems => 'Show items';

  @override
  String get rename => 'Rename';

  @override
  String get noItemsInCategory => 'No items in this category';

  @override
  String get deleteCategoryBody =>
      'Categories still used by items can\'t be deleted.';

  @override
  String get categoryDeleted => 'Category deleted';

  @override
  String get newCategory => 'New category';

  @override
  String get renameCategory => 'Rename category';

  @override
  String get noUnitsYet => 'No units yet';

  @override
  String get noUnitsHelp => 'Add units like Pieces (pcs), Box, Kilogram (kg).';

  @override
  String unitUsage(String short, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$short · used by $countString items';
  }

  @override
  String get unitDeleted => 'Unit deleted';

  @override
  String get newUnit => 'New unit';

  @override
  String get editUnit => 'Edit unit';

  @override
  String get fullName => 'Full name';

  @override
  String get unitFullHint => 'Pieces';

  @override
  String get shortName => 'Short name';

  @override
  String get max10Chars => 'Max 10 characters';

  @override
  String get itemFormFields => 'Item form fields';

  @override
  String get serialNumberTracking => 'Serial number tracking';

  @override
  String get wholesalePrice => 'Wholesale price';

  @override
  String get taxRate => 'Tax rate';

  @override
  String get enableWarranty => 'Enable warranty';

  @override
  String get printWarrantyOnInvoice => 'Print warranty on invoice';

  @override
  String get customPeriod => 'Custom period';

  @override
  String customFieldsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Custom fields ($countString/8)';
  }

  @override
  String get newCustomField => 'New custom field';

  @override
  String get editCustomField => 'Edit custom field';

  @override
  String get customFieldType => 'Type';

  @override
  String get fieldTypeText => 'Text';

  @override
  String get fieldTypeNumber => 'Number';

  @override
  String get fieldTypeOption => 'Option';

  @override
  String get fieldOptions => 'Options';

  @override
  String get addOption => 'Add option';

  @override
  String get optionsHint => 'e.g. Green, Red, White, Black';

  @override
  String get optionNeeded => 'Add at least one option';

  @override
  String removeOption(String option) {
    return 'Remove $option';
  }

  @override
  String notAnOption(String value) {
    return 'Was \"$value\", which is not one of the options';
  }

  @override
  String get enterNumber => 'Enter a number';

  @override
  String get fieldName => 'Field name';

  @override
  String get fieldNameHint => 'e.g. Color, Model';

  @override
  String get fieldNamesUnique => 'Field names must be unique';

  @override
  String get printedOnInvoice => 'Printed on invoice';

  @override
  String get notPrinted => 'Not printed';

  @override
  String get max3Printed => 'At most 3 fields can be printed on invoices';

  @override
  String get settingsSaved => 'Settings saved';

  @override
  String get invoiceSettingsTitle => 'Invoice settings';

  @override
  String get invoiceSettingsHelp =>
      'How your invoices print. The web and the app read the same settings, so a sale looks the same from either.';

  @override
  String get invoicePaper => 'Paper';

  @override
  String get invoiceDocumentName => 'Document name';

  @override
  String get docTitleInvoice => 'Invoice';

  @override
  String get docTitleCashMemo => 'Cash memo';

  @override
  String get docTitleBoth => 'Invoice / Cash memo';

  @override
  String get storeContactSection => 'Store contact';

  @override
  String get storeContactHelp =>
      'Printed under your store name. Leave empty to print nothing.';

  @override
  String get invoiceShowsSection => 'Show on the invoice';

  @override
  String get showStoreLogo => 'Store logo';

  @override
  String get showCustomerPhoneLabel => 'Customer phone';

  @override
  String get showCustomerAddressLabel => 'Customer address';

  @override
  String get showInvoiceBarcode => 'Invoice barcode';

  @override
  String get showAmountInWordsLabel => 'Amount in words';

  @override
  String get showPaidStamp => 'Paid / unpaid stamp';

  @override
  String get showSignatureLines => 'Signature lines';

  @override
  String get showTotalQuantityLabel => 'Total quantity';

  @override
  String get invoiceNotesSection => 'Printed on every invoice';

  @override
  String get invoiceTermsLabel => 'Terms';

  @override
  String get invoiceTermsHint => 'Goods once sold are not returnable.';

  @override
  String get invoiceFooterLabel => 'Footer note';

  @override
  String get invoiceFooterHint => 'Thank you for your business.';

  @override
  String get previewInvoice => 'Preview';

  @override
  String get addUsualUnits => 'Add the usual units';

  @override
  String get addUsualUnitsHelp =>
      'Adds the units most shops keep: pieces, boxes, kilograms, litres, metres and the rest.';

  @override
  String unitsAdded(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString units added',
      one: '1 unit added',
    );
    return '$_temp0';
  }

  @override
  String get unitsAlreadyThere => 'You already have those units';

  @override
  String get additionalItem => 'Additional item';

  @override
  String get editAdditionalItem => 'Edit additional item';

  @override
  String get additionalItemHelp =>
      'For anything that isn\'t in your Items, like a repair charge or a delivery fee. It goes on this bill only and moves no stock.';

  @override
  String get additionalItemAdd => 'Add to cart';

  @override
  String get additionalItemBadge => 'Additional';

  @override
  String get enterPrice => 'Enter a price';

  @override
  String get saveToItems => 'Save to Items';

  @override
  String get saveToItemsHelp =>
      'Keep it in your Items to sell it again and track its stock.';

  @override
  String addTypedToCart(String name) {
    return 'Add \"$name\" to the cart';
  }

  @override
  String get addTypedToCartHelp =>
      'As an additional item, without saving it to your Items';

  @override
  String savedToItemsLinked(String name) {
    return '$name is in your Items now, and this sale uses it';
  }

  @override
  String get alreadyInItems => 'Already in your Items';

  @override
  String get useItem => 'Use';

  @override
  String useItemHint(String name) {
    return 'Put $name in the cart instead';
  }

  @override
  String get saveSettings => 'Save settings';

  @override
  String get customWarranty => 'Custom warranty';

  @override
  String get label => 'Label';

  @override
  String get customWarrantyHint => '18 Months';

  @override
  String get days => 'Days';

  @override
  String get customFields => 'Custom fields';

  @override
  String get codeInUse => 'Code already in use';

  @override
  String get scanSerialNumbers => 'Scan serial numbers';

  @override
  String get serialExists => 'Serial already exists';

  @override
  String get enterConversion =>
      'Enter how many secondary units make one primary unit';

  @override
  String get itemUpdated => 'Item updated';

  @override
  String get itemCreated => 'Item created';

  @override
  String get editItem => 'Edit item';

  @override
  String get newProduct => 'New product';

  @override
  String get newService => 'New service';

  @override
  String get product => 'Product';

  @override
  String get service => 'Service';

  @override
  String get itemNameRequired => 'Item name is required';

  @override
  String get itemCodeBarcode => 'Item code / barcode';

  @override
  String get scanBarcode => 'Scan barcode';

  @override
  String get minQty => 'Min qty';

  @override
  String get unitField => 'Unit';

  @override
  String get none => 'None';

  @override
  String get secondaryUnit => 'Secondary unit';

  @override
  String conversionQuestion(String primary, String secondary) {
    return '1 $primary = how many $secondary?';
  }

  @override
  String get manageUnits => 'Manage units';

  @override
  String get newLabel => 'New';

  @override
  String get trackStock => 'Track stock';

  @override
  String get trackSerialNumbers => 'Track serial numbers';

  @override
  String get trackSerialHelp =>
      'IMEI / serial per unit; stock = serials in hand';

  @override
  String get openingStock => 'Opening stock';

  @override
  String get openingStockHelp => 'Changing this shifts current stock';

  @override
  String get lowStockAlertAt => 'Low stock alert at';

  @override
  String get enterStockIn => 'Enter stock in';

  @override
  String serialsInStockCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Serial numbers in stock ($countString)';
  }

  @override
  String get scanOrTypeSerials => 'Scan or type each unit’s serial number.';

  @override
  String soldSerialsKept(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString sold serial(s) are kept automatically.';
  }

  @override
  String get defaultWarranty => 'Default warranty';

  @override
  String get visibility => 'Visibility';

  @override
  String get errTimeout =>
      'The server took too long to respond. Check your connection and try again.';

  @override
  String get errOffline => 'You\'re offline or the server can\'t be reached.';

  @override
  String get errCancelled => 'Request cancelled';

  @override
  String get errSecureConnection => 'Secure connection failed.';

  @override
  String get errServer => 'Server error. Please try again.';

  @override
  String get errSignInAgain => 'Please sign in again.';

  @override
  String get errUploadFailed => 'Upload failed. Try again.';

  @override
  String get selectParty => 'Select party';

  @override
  String get selectItem => 'Select item';

  @override
  String get noPartiesFound => 'No parties found';

  @override
  String get scanItem => 'Scan item';

  @override
  String get nameOrCode => 'Name or code';

  @override
  String get noItemsYet => 'No items yet';

  @override
  String noMatchFor(String query) {
    return 'No match for \"$query\"';
  }

  @override
  String stockQuantity(String quantity) {
    return 'Stock $quantity';
  }

  @override
  String get pageNotFound => 'Page not found';

  @override
  String get todaysSales => 'Today\'s sales';

  @override
  String get seeAll => 'See all';

  @override
  String get liveStatus => 'Live';

  @override
  String get quickActionsTitle => 'Quick actions';

  @override
  String get settled => 'Settled';

  @override
  String get featureFastPos => 'Sell in seconds';

  @override
  String get featureOffline => 'Works offline';

  @override
  String get featureLive => 'Live on every device';

  @override
  String serverUnreachable(String ago) {
    return 'Can\'t reach the server · showing data from $ago';
  }

  @override
  String get updateCheck => 'Check for updates';

  @override
  String get updateChecking => 'Checking for updates…';

  @override
  String get updateUpToDate => 'You\'re up to date';

  @override
  String updateUpToDateBody(String version) {
    return 'My Store $version is the latest version.';
  }

  @override
  String updateVersionSize(String version, String size) {
    return 'Version $version · $size';
  }

  @override
  String get updateWhatsNew => 'What\'s new';

  @override
  String get updateDownloadInstall => 'Download and install';

  @override
  String get updateDownloading => 'Downloading update…';

  @override
  String updateProgress(String done, String total) {
    return '$done of $total';
  }

  @override
  String get updateResume => 'Resume download';

  @override
  String get updateVerifying => 'Checking the download…';

  @override
  String get updateInstall => 'Install update';

  @override
  String get updateInstallHint =>
      'Android will ask you to confirm. Your data stays safe on the server.';

  @override
  String get updateReady => 'Ready to install';

  @override
  String get updateInstallSteps =>
      'Android asks you to confirm: tap Update, then Open when it says the app is installed. Your data stays safe on the server.';

  @override
  String get updateNewVersion => 'New version';

  @override
  String get updateStepDownload => 'Download';

  @override
  String get updateStepCheck => 'Check';

  @override
  String get updateStepInstall => 'Install';

  @override
  String get close => 'Close';

  @override
  String get updateInstalling => 'Finish the update in the Android installer.';

  @override
  String get updatePermissionTitle => 'Allow My Store to install updates';

  @override
  String get updatePermissionBody =>
      'Android needs your OK once: turn on \"Allow from this source\" for My Store, then come back here.';

  @override
  String get updateOpenSettings => 'Open settings';

  @override
  String get updateFailedNetwork =>
      'The download stopped. Check your internet connection and try again.';

  @override
  String get updateFailedServer =>
      'Couldn\'t reach the update server. Try again in a little while.';

  @override
  String get updateFailedStorage =>
      'Not enough free space on this phone for the update.';

  @override
  String get updateFailedCorrupted =>
      'The downloaded file was damaged and has been deleted. Try again.';

  @override
  String get updateFailedUntrusted =>
      'This update isn\'t signed by My Store, so it was deleted instead of installed.';

  @override
  String get updateFailedInstaller => 'Couldn\'t open the Android installer.';

  @override
  String get updateManagedByStore =>
      'This copy of My Store gets its updates from Google Play.';

  @override
  String get updateInstallStepsWindows =>
      'My Store closes, installs the update and opens again by itself. Your data stays safe on the server.';

  @override
  String get updateInstallingWindows =>
      'Installing the update. My Store opens again in a moment.';

  @override
  String get updateFailedInstallerWindows =>
      'Couldn\'t start the Windows installer.';

  @override
  String get updateFailedStorageWindows =>
      'Not enough free space on this PC for the update.';

  @override
  String get updateDownloadInstaller => 'Download the installer instead';

  @override
  String get updateRequiredShort => 'Required update';

  @override
  String get googleSignInNotConfigured =>
      'Google sign-in isn\'t set up for this version of the app yet. Sign in with the email code instead.';

  @override
  String get pasteCode => 'Paste code';

  @override
  String get noCodeOnClipboard =>
      'No 6-digit code on the clipboard. Copy the code from the email first.';

  @override
  String get scanFromPhoto => 'Scan from photo';

  @override
  String get noBarcodeInPhoto =>
      'No barcode found in that photo. Try a sharper photo, closer to the label.';

  @override
  String get photoScanUnsupported =>
      'This device can\'t read codes from photos.';

  @override
  String codesInPhoto(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString codes found — pick one';
  }

  @override
  String get readingPhoto => 'Reading photo…';

  @override
  String get scannerGesturesHint => 'Tap to focus · pinch to zoom';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get autoZoom => 'Auto';

  @override
  String get resetZoom => 'Reset';

  @override
  String get cameraPermissionDenied =>
      'Camera access is off. Allow it in Settings, or scan from a photo.';

  @override
  String get cameraUnavailable =>
      'The camera couldn\'t start. You can scan from a photo instead.';

  @override
  String allSalesLoaded(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'All $countString sales shown';
  }

  @override
  String noSalesInRange(String range) {
    return 'No sales · $range';
  }

  @override
  String get showAllTime => 'Show all time';

  @override
  String get methodBanglaQr => 'Bangla QR';

  @override
  String get transactionId => 'Transaction ID';

  @override
  String transactionIdFor(String method) {
    return '$method transaction ID';
  }

  @override
  String get transactionIdHint => 'e.g. 9JH4K2L1MN';

  @override
  String get payForSales => 'Which sales is this for?';

  @override
  String get payForPurchases => 'Which purchases is this for?';

  @override
  String payAllDue(String amount) {
    return 'All due · $amount';
  }

  @override
  String allocationSummary(String amount, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$amount on $countString invoices';
  }

  @override
  String advanceRemainder(String amount) {
    return '$amount stays as advance';
  }

  @override
  String invoiceTotalPaid(String total, String paid) {
    return 'Total $total · paid $paid';
  }

  @override
  String get raiseAmountToApply => 'Raise the amount to apply it here';

  @override
  String get appliedTo => 'Applied to';

  @override
  String get advanceNotApplied => 'Advance (not on an invoice)';

  @override
  String get paymentHistory => 'Payment history';

  @override
  String get paidAtSale => 'At sale';

  @override
  String get paidAtPurchase => 'At purchase';

  @override
  String get noPaymentYet => 'No payment yet';

  @override
  String ofPaymentAmount(String amount) {
    return 'of $amount';
  }

  @override
  String get scanWithReaderHint =>
      'Scan with a USB or Bluetooth barcode reader, or type the code and press Enter.';

  @override
  String get typeOrScanCode => 'Barcode, serial or IMEI';

  @override
  String get useCode => 'Use code';

  @override
  String get pdfInvoiceTitle => 'INVOICE';

  @override
  String get pdfCashMemoTitle => 'CASH MEMO';

  @override
  String get pdfTerms => 'Terms';

  @override
  String get pdfPurchaseTitle => 'PURCHASE BILL';

  @override
  String get pdfSalesReturnTitle => 'SALES RETURN';

  @override
  String get pdfPurchaseReturnTitle => 'PURCHASE RETURN';

  @override
  String get pdfInvoiceNo => 'Invoice no.';

  @override
  String get pdfDueDate => 'Due date';

  @override
  String get pdfDescription => 'Description';

  @override
  String get pdfQty => 'Qty';

  @override
  String get pdfRate => 'Rate';

  @override
  String get pdfLineAmount => 'Amount';

  @override
  String get pdfGrandTotal => 'Total';

  @override
  String get pdfReceivedAmount => 'Received';

  @override
  String get pdfPaidAmount => 'Paid';

  @override
  String get pdfInWords => 'In words';

  @override
  String pdfTakaOnly(String words) {
    return '$words taka only';
  }

  @override
  String pdfTakaPaisaOnly(String taka, String paisa) {
    return '$taka taka and $paisa paisa only';
  }

  @override
  String get pdfPaymentMethod => 'Payment method';

  @override
  String get pdfSerialNo => 'S/N';

  @override
  String get pdfTotalQty => 'Total qty';

  @override
  String get pdfCustomerSignature => 'Customer\'s signature';

  @override
  String get pdfSupplierSignature => 'Supplier\'s signature';

  @override
  String get pdfAuthorizedSignature => 'Authorized signature';

  @override
  String get pdfThanksShopping => 'Thank you for shopping with us!';

  @override
  String get pdfThanks => 'Thank you!';

  @override
  String pdfPageOf(String page, String pages) {
    return 'Page $page of $pages';
  }

  @override
  String get pdfMemoNo => 'No.';

  @override
  String get pdfSl => 'Sl.';

  @override
  String get pdfPaisa => 'Ps.';

  @override
  String get pdfItemAndSerial => 'Item & IMEI / serial';

  @override
  String pdfValidUntil(String date) {
    return 'until $date';
  }

  @override
  String get pdfWarrantyCard => 'Warranty card';

  @override
  String get pdfCutAndKeep => 'Cut and keep';

  @override
  String get pdfScanToCheck => 'Scan to check this memo';

  @override
  String pdfProprietor(String name) {
    return 'Prop. $name';
  }

  @override
  String get pdfMoneyReceipt => 'MONEY RECEIPT';

  @override
  String get pdfPaymentVoucher => 'PAYMENT VOUCHER';

  @override
  String get pdfReceivedFrom => 'Received from';

  @override
  String get pdfPaidTo => 'Paid to';

  @override
  String get pdfAccountStatement => 'ACCOUNT STATEMENT';

  @override
  String get pdfBalanceDueToUs => 'Balance due to us';

  @override
  String get pdfBalanceWeOwe => 'Balance we owe';

  @override
  String get pdfAdvanceBalance => 'Advance balance';

  @override
  String pdfStatementNote(String time) {
    return 'Shows the most recent activity. The balance is as of $time.';
  }

  @override
  String get pdfReturn => 'Return';

  @override
  String get warrantyService => 'Warranty service';

  @override
  String get warrantyClaims => 'Warranty claims';

  @override
  String get newClaim => 'New claim';

  @override
  String get startClaim => 'Start claim';

  @override
  String claimRef(String number) {
    return 'Claim $number';
  }

  @override
  String get noClaimsYet => 'No warranty claims yet';

  @override
  String get claimsEmptyHint =>
      'Scan a serial to check a unit\'s warranty and start a claim.';

  @override
  String claimOpened(String number) {
    return 'Claim $number opened';
  }

  @override
  String get claimsDisabled =>
      'Warranty claims are turned off in item settings.';

  @override
  String get warrantyOff => 'Warranty is turned off';

  @override
  String get warrantyOffHelp =>
      'Turn on warranty in Item settings to check warranties, take claims and track warranty stock.';

  @override
  String get filterOpen => 'Open';

  @override
  String get filterAwaitingStock => 'Awaiting stock';

  @override
  String get filterReady => 'Ready';

  @override
  String get filterWithSupplier => 'With supplier';

  @override
  String get filterClosed => 'Closed';

  @override
  String get statusOpen => 'Open';

  @override
  String get statusInRepair => 'In repair';

  @override
  String get statusAwaitingStock => 'Awaiting stock';

  @override
  String get statusWithSupplier => 'With supplier';

  @override
  String get statusReadyForHandover => 'Ready to hand over';

  @override
  String get statusResolved => 'Resolved';

  @override
  String get statusReplaced => 'Replaced';

  @override
  String get statusRepaired => 'Repaired';

  @override
  String get statusRefunded => 'Refunded';

  @override
  String get statusReturned => 'Returned';

  @override
  String get statusPartlyReturned => 'Partly returned';

  @override
  String get statusExchanged => 'Exchanged';

  @override
  String get statusPartlyExchanged => 'Partly exchanged';

  @override
  String returnedAmount(String amount) {
    return 'Returned $amount';
  }

  @override
  String get coverage => 'Coverage';

  @override
  String get coverageInWarranty => 'In warranty';

  @override
  String get coverageOutOfWarranty => 'Out of warranty';

  @override
  String get coverageNone => 'No warranty';

  @override
  String coveredDaysLeft(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString days of warranty left';
  }

  @override
  String warrantyEndedDaysAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Warranty ended $countString days ago';
  }

  @override
  String get soldWithoutWarranty => 'Sold without a warranty';

  @override
  String get findTheUnit => 'Find the unit';

  @override
  String get claimLookupHint => 'Serial, invoice, phone or name';

  @override
  String get unitNotFound =>
      'Nothing found for that serial, invoice, phone or name.';

  @override
  String get selectTheUnit => 'Select the unit';

  @override
  String get theUnit => 'The unit';

  @override
  String get problemReported => 'Problem the customer reported (optional)';

  @override
  String get problemHint => 'No power after 2 months';

  @override
  String get accessories => 'Accessories brought in';

  @override
  String get accessoriesHint => 'Box, charger, cable';

  @override
  String get priorityLabel => 'Priority';

  @override
  String get priorityNormal => 'Normal';

  @override
  String get priorityHigh => 'High';

  @override
  String get acceptOutsideWarranty => 'Accept outside warranty';

  @override
  String get overrideReason => 'Why are you accepting it?';

  @override
  String get overrideManagerOnly =>
      'Only an owner or manager can accept a claim outside warranty.';

  @override
  String get openClaimAction => 'Open claim';

  @override
  String get replaceNow => 'Replace now';

  @override
  String get queueForStock => 'Wait for stock';

  @override
  String get handOverNow => 'Hand over now';

  @override
  String get sendToSupplier => 'Send to supplier';

  @override
  String get startRepair => 'Send for repair';

  @override
  String get completeRepair => 'Repair done';

  @override
  String get refundClaim => 'Refund';

  @override
  String get rejectClaim => 'Reject';

  @override
  String get cancelClaim => 'Cancel claim';

  @override
  String get deleteClaim => 'Delete claim';

  @override
  String get claimActions => 'Claim actions';

  @override
  String get replacement => 'Replacement';

  @override
  String get replacementUnit => 'Replacement unit';

  @override
  String get anyUnit => 'Any unit';

  @override
  String availableNow(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString available now';
  }

  @override
  String reservedForClaims(String count) {
    return '$count reserved for claims';
  }

  @override
  String waitingAhead(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString claims waiting ahead';
  }

  @override
  String get noStockQueueInstead =>
      'No free stock. The claim waits, and the shop is told the moment stock arrives.';

  @override
  String get stockArrivedHandOver => 'Stock arrived — hand it to the customer.';

  @override
  String get promisedDate => 'Promised date';

  @override
  String promisedOn(String date) {
    return 'Promised $date';
  }

  @override
  String get handedOver => 'Handed over';

  @override
  String replacedWith(String item) {
    return 'Replaced with $item';
  }

  @override
  String replacementWarrantyLeft(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'The replacement carries $countString days of warranty';
  }

  @override
  String get supplierClaimRef => 'Supplier claim reference';

  @override
  String get expectedBack => 'Expected back';

  @override
  String sentToSupplierOn(String date) {
    return 'Sent to the supplier on $date';
  }

  @override
  String get pickSupplier => 'Pick the supplier';

  @override
  String get repairCost => 'Repair cost';

  @override
  String get claimTimeline => 'Timeline';

  @override
  String get addNote => 'Add a note';

  @override
  String get noteAdded => 'Note added';

  @override
  String get rejectReasonLabel => 'Reason for the customer';

  @override
  String get refundAmountLabel => 'Refund amount';

  @override
  String get refundAsCredit => 'Keep as credit';

  @override
  String get refundInCash => 'Pay cash';

  @override
  String get claimResolved => 'Claim resolved';

  @override
  String get claimQueued => 'The claim is waiting for stock';

  @override
  String get claimSentToSupplier => 'Sent to the supplier';

  @override
  String get claimRejectedMsg => 'Claim rejected';

  @override
  String get claimCancelledMsg => 'Claim cancelled';

  @override
  String get replacementHandedOver => 'Replacement handed over';

  @override
  String get readyToHandOver => 'Ready to hand over';

  @override
  String get overdueLabel => 'Overdue';

  @override
  String claimsReadyCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ready to hand over';
  }

  @override
  String claimsAwaitingCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString waiting for stock';
  }

  @override
  String get warrantyQueueCard => 'Warranty service';

  @override
  String openClaimsFor(String item) {
    return 'Open claims for $item';
  }

  @override
  String get deleteClaimConfirm => 'Delete this claim?';

  @override
  String get deleteClaimWarning =>
      'Everything it did is undone: a replacement it handed out goes back into stock and a refund it made is charged back. The timeline goes with it.';

  @override
  String get refresh => 'Refresh';

  @override
  String get claimDeleted => 'Claim deleted';

  @override
  String get refundOnly => 'Refund';

  @override
  String get exchangeInstead => 'Exchange';

  @override
  String get itemsTakenInstead => 'Items taken instead';

  @override
  String get addExchangeItem => 'Add an item';

  @override
  String get creditForReturn => 'Credit for returned goods';

  @override
  String get newGoods => 'New goods';

  @override
  String get customerPays => 'Customer pays';

  @override
  String get storeOwes => 'Store owes';

  @override
  String get collectedNow => 'Collected now';

  @override
  String get recordExchange => 'Record exchange';

  @override
  String get exchangeRecorded => 'Exchange recorded';

  @override
  String get exchangeNeedsItems =>
      'Add at least one item the customer takes instead.';

  @override
  String get howIsRefundPaid => 'How is the refund settled?';

  @override
  String get exchangeInvoice => 'Exchange invoice';

  @override
  String get afterSales => 'Returns, exchanges & claims';

  @override
  String get returnTypeRefund => 'Refund';

  @override
  String get returnTypeExchange => 'Exchange';

  @override
  String get returnTypeWarranty => 'Warranty';

  @override
  String get priceLabel => 'Price';

  @override
  String openClaimRow(String number) {
    return 'Claim $number';
  }

  @override
  String get startClaimForLine => 'Warranty claim';

  @override
  String get replacementFromSupplier => 'Replacement';

  @override
  String get receiveReplacement => 'Receive replacement';

  @override
  String get replacementReceived => 'Replacement received';

  @override
  String get unitsReceived => 'Units received';

  @override
  String get awaitingReplacement => 'Waiting for the supplier';

  @override
  String get replacementPurchase => 'Replacement purchase';

  @override
  String get sentToSupplier => 'Sent to the supplier';

  @override
  String get freeReplacementHint =>
      'A free replacement costs nothing; set a cost only if the supplier charged.';

  @override
  String get noSerialsYet => 'No serials yet';

  @override
  String get editSerial => 'Edit serial';

  @override
  String get serialNumbersLabel => 'Serial numbers';

  @override
  String get overrideReasonNeeded =>
      'Say why you are accepting it outside warranty.';

  @override
  String get claimNextStep => 'What happens next?';

  @override
  String get decideLater => 'Decide later';

  @override
  String get refundAmountHint =>
      'Leave empty to refund what was paid for the unit.';

  @override
  String get claimSlip => 'Claim slip';

  @override
  String get pdfClaimSlipTitle => 'WARRANTY CLAIM';

  @override
  String get pdfHandoverSlipTitle => 'WARRANTY REPLACEMENT';

  @override
  String get pdfUnitReceived => 'Unit received';

  @override
  String get pdfUnitHandedOver => 'Unit handed over';

  @override
  String get pdfWarrantyUntil => 'Warranty until';

  @override
  String get pdfClaimSlipNote =>
      'Keep this slip and bring it when you collect your unit.';

  @override
  String get pdfHandoverNote =>
      'The replacement is under warranty until the date above. Keep this slip with your invoice.';

  @override
  String get pdfExchangeSlipTitle => 'EXCHANGE SLIP';

  @override
  String get pdfOriginalInvoice => 'Original invoice';

  @override
  String get pdfItemsReturned => 'Items returned';

  @override
  String get pdfItemsTaken => 'Items taken instead';

  @override
  String get pdfEvenExchange => 'Even exchange';

  @override
  String get exchangeDifferenceLabel => 'Difference';

  @override
  String get pdfLeftOnAccount => 'Left on account';

  @override
  String get pdfKeptAsCredit =>
      'The difference is kept as credit on the customer\'s account.';

  @override
  String get pdfExchangeSlipNote =>
      'Returned goods were credited at the amounts above. Keep this slip with your new invoice.';

  @override
  String get exchangeSlip => 'Exchange slip';

  @override
  String get openWarrantyClaims => 'Open warranty claims';

  @override
  String openClaimsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString open claims',
      one: '1 open claim',
    );
    return '$_temp0';
  }

  @override
  String get returnsAndClaims => 'Returns & claims';

  @override
  String get noReturnsOrClaims => 'No returns or warranty claims yet.';

  @override
  String tookInstead(String items) {
    return 'Took $items';
  }

  @override
  String olderNotShown(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString older not shown';
  }

  @override
  String get withThisSupplier => 'With this supplier';

  @override
  String get unitsAtSupplier => 'At the supplier';

  @override
  String get recoveryRate => 'Recovery rate';

  @override
  String recoveredOfDue(String recovered, String due) {
    return '$recovered of $due units due back have come back';
  }

  @override
  String get nothingDueBackYet => 'Nothing is due back yet';

  @override
  String get nothingWithSupplier => 'Nothing is with this supplier right now';

  @override
  String sentOn(String date) {
    return 'Sent $date';
  }

  @override
  String expectedOn(String date) {
    return 'Expected $date';
  }

  @override
  String get noExpectedDate => 'No date given';

  @override
  String daysLate(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days late',
      one: '1 day late',
    );
    return '$_temp0';
  }

  @override
  String get statusAwaitingReplacement => 'Awaiting replacement';

  @override
  String get noReturnsAwaitingReplacement =>
      'Nothing is waiting for a supplier';

  @override
  String deleteSaleReturnsToo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Its $countString returns are reversed too: restocked units leave stock again and refunds are charged back.',
      one: 'Its return is reversed too: the restocked unit leaves stock again and the refund is charged back.',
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
          'Its $countString warranty claims are deleted too: replacements they handed out go back into stock and refunds they made are charged back.',
      one: 'Its warranty claim is deleted too: a replacement it handed out goes back into stock and a refund it made is charged back.',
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
          '$countString units have gone to a supplier, so they do not come back into stock — their replacements are what you hold, and they stay on their own purchases.',
      one: 'One unit has gone to a supplier, so it does not come back into stock — their replacement is what you hold, and it stays on its own purchase.',
    );
    return '$_temp0';
  }

  @override
  String get warrantyStock => 'Warranty stock';

  @override
  String get warrantyStockSubtitle => 'Units at a supplier to be exchanged';

  @override
  String get warrantyStockSearchHint =>
      'Item, supplier, serial, claim or purchase';

  @override
  String get noWarrantyStock => 'No warranty units to track';

  @override
  String get warrantyStockEmptyHint =>
      'Replace a customer\'s unit from your stock and the one they hand back lands here as pending. Send it to its supplier, and their replacement goes straight into your stock.';

  @override
  String get filterPending => 'Pending';

  @override
  String get filterCompleted => 'Completed';

  @override
  String get atTheSupplier => 'At the supplier';

  @override
  String get supplierTicket => 'Supplier ticket';

  @override
  String get turnaround => 'Turnaround';

  @override
  String get waitingCustomer => 'Waiting customer';

  @override
  String get openReturn => 'Open the return';

  @override
  String waitingFor(String name) {
    return 'For $name';
  }

  @override
  String supplierRecoveryRate(String rate, String suppliers) {
    return '$rate% of units due back have come back · $suppliers supplier(s) holding stock now';
  }

  @override
  String openClaim(String claimNumber) {
    return 'Open $claimNumber';
  }

  @override
  String get filterAtSupplier => 'At supplier';

  @override
  String get inYourShop => 'In your shop';

  @override
  String get whereIsIt => 'Where it is';

  @override
  String get inHandSince => 'In hand since';

  @override
  String get sendToSupplierHint =>
      'Send this unit to its supplier to be exchanged. The replacement they send back is added to your stock.';

  @override
  String get stepPendingHint =>
      'This unit is on your shelf. Send it to its supplier to be exchanged.';

  @override
  String get stepSentHint =>
      'The supplier has it. Receive their replacement when it arrives.';

  @override
  String get stepCompletedHint =>
      'Done — the supplier\'s replacement is in your stock.';

  @override
  String get newSerialNumbers => 'New serial numbers';

  @override
  String get receiveAddsToStock => 'These units are added to your stock.';

  @override
  String get unitLeftBehindHint =>
      'The unit this customer handed back is with you. Send it to its supplier to be exchanged, and their replacement goes into your stock.';

  @override
  String get openWarrantyStock => 'Open warranty stock';

  @override
  String get allSerialNumbers => 'All serial numbers';

  @override
  String get serialInStock => 'In stock';

  @override
  String get serialSold => 'Sold';

  @override
  String get serialDefective => 'Defective';

  @override
  String get serialReplaced => 'Replaced';

  @override
  String get serialScrapped => 'Written off';

  @override
  String get costOptional => 'Cost (optional)';

  @override
  String soldOn(String date) {
    return 'Sold $date';
  }

  @override
  String allSerialsWithOthers(String total, String others) {
    return 'All $total serial numbers · $others not in stock';
  }

  @override
  String get stockDoesNotMatchSerials =>
      'Stock count does not match the serials';

  @override
  String get recountStock => 'Recount stock';

  @override
  String get stockCorrected => 'Stock corrected';

  @override
  String stockMismatchDetail(String stock, String serials) {
    return 'The card says $stock, but only $serials unit(s) have a serial you can hand out. One serial is one unit, so $serials is what you can actually sell.';
  }

  @override
  String setStockTo(String count) {
    return 'Set stock to $count';
  }

  @override
  String recountStockBody(String stock, String serials) {
    return 'Stock goes from $stock to $serials, counted from the serial numbers. The change is recorded in this item\'s stock history.';
  }

  @override
  String get warrantyReplacement => 'Warranty replacement';

  @override
  String get aiVisualSearch => 'AI visual search';

  @override
  String get aiVisualSearchBlurb =>
      'Find products by taking a photo. Search works offline after setup.';

  @override
  String aiModelDownloadSize(String size) {
    return 'Downloads $size once';
  }

  @override
  String get aiModelNeedsInternet =>
      'Needs internet for the download. After that, searching works offline.';

  @override
  String get aiDownloadModel => 'Download AI model';

  @override
  String get aiResumeDownload => 'Resume download';

  @override
  String get aiStatusNotInstalled => 'Not installed';

  @override
  String get aiStatusChecking => 'Checking…';

  @override
  String get aiStatusDownloading => 'Downloading';

  @override
  String get aiStatusVerifying => 'Verifying';

  @override
  String get aiStatusInstalling => 'Installing';

  @override
  String get aiStatusStarting => 'Starting up';

  @override
  String get aiStatusIndexing => 'Indexing products';

  @override
  String get aiStatusReady => 'Ready';

  @override
  String get aiStatusUpdateAvailable => 'Update available';

  @override
  String get aiStatusFailed => 'Failed';

  @override
  String aiDownloadProgress(String received, String total) {
    return '$received of $total';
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

    return '$doneString of $totalString photos';
  }

  @override
  String aiIndexedPhotos(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString product photos indexed';
  }

  @override
  String aiIndexRemaining(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString left';
  }

  @override
  String aiIndexFailedPhotos(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString couldn\'t be read';
  }

  @override
  String get aiKeepUsing => 'You can keep using the app while this runs.';

  @override
  String get aiIndexDataNote =>
      'Product photos are downloaded once, at a small size.';

  @override
  String get aiSearchOnline => 'Search on the server instead';

  @override
  String get aiSearchOnDevice => 'Search on this device';

  @override
  String get aiNoMatchTitle => 'No matching product';

  @override
  String get aiNoMatchBody =>
      'Nothing in this shop looked close enough. Try another angle, or search by name or code.';

  @override
  String get aiNothingIndexed => 'No product photos indexed yet';

  @override
  String get aiNothingIndexedBody =>
      'Add photos to your products, index them, and photo search will find them.';

  @override
  String get aiIndexForOffline =>
      'Photo search works now. Index photos on this device to use it without internet too.';

  @override
  String get aiIndexNow => 'Index product photos';

  @override
  String get aiPauseIndexing => 'Pause';

  @override
  String get aiRebuildIndex => 'Rebuild index';

  @override
  String get aiUpdateModel => 'Update AI model';

  @override
  String get aiRemoveModel => 'Remove AI model';

  @override
  String get aiRemoveModelConfirm =>
      'Remove the AI model? Photo search will go back to the server, and you can download it again later.';

  @override
  String aiModelVersion(String version, String size) {
    return 'Version $version · $size';
  }

  @override
  String get aiFailedNetwork =>
      'The download stopped. Check your connection and try again.';

  @override
  String get aiFailedServer =>
      'The AI model couldn\'t be fetched. Try again later.';

  @override
  String get aiFailedManifest =>
      'The AI model settings for this app couldn\'t be read.';

  @override
  String get aiFailedStorage =>
      'Not enough free space on this device for the AI model.';

  @override
  String get aiFailedCorrupted =>
      'The download didn\'t match its checksum, so it was discarded. Try again.';

  @override
  String get aiFailedRuntime => 'This device can\'t run the AI model.';

  @override
  String get aiFailedPhoto =>
      'That photo couldn\'t be read. Try taking it again.';

  @override
  String get aiFailedSearch => 'The search didn\'t finish. Try again.';

  @override
  String get aiSearching => 'Looking for matches…';

  @override
  String get stockByOption => 'Stock by option';

  @override
  String get countStockByOption => 'Count stock by option';

  @override
  String get countStockByOptionHelp =>
      'Keep a stock count per colour, size and the like. Pick the option fields, then the choices this item comes in.';

  @override
  String get needOptionFieldFirst =>
      'Add an option custom field, like Color, in item settings first.';

  @override
  String optionsItemComesIn(String field) {
    return '$field this item comes in';
  }

  @override
  String combinationsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString combinations',
      one: '1 combination',
    );
    return '$_temp0';
  }

  @override
  String chooseCombination(String fields) {
    return 'Choose $fields';
  }

  @override
  String useCombination(String label) {
    return 'Use $label';
  }

  @override
  String get combinationLabel => 'Combination';

  @override
  String get chooseCombinationFirst => 'Choose the combination first';

  @override
  String shareOutStock(num total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Share out all $totalString in stock across the combinations.';
  }

  @override
  String stockLeftToPlace(num left) {
    final intl.NumberFormat leftNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String leftString = leftNumberFormat.format(left);

    return '$leftString still to place';
  }

  @override
  String stockOverPlaced(num over) {
    final intl.NumberFormat overNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String overString = overNumberFormat.format(over);

    return '$overString more than this item holds';
  }

  @override
  String get allStockPlaced => 'All stock placed';

  @override
  String get serialCombinationsTitle => 'Which combination is each unit?';

  @override
  String serialsNeedCombination(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString serials still need a combination',
      one: '1 serial still needs a combination',
    );
    return '$_temp0';
  }

  @override
  String unassignedStockNote(num count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString on hand are not under any combination yet — adjust stock to place them.';
  }

  @override
  String onlyCombinationInStock(String amount, String label) {
    return 'Only $amount of $label in stock';
  }

  @override
  String combinationOutOfStock(String label) {
    return '$label is out of stock';
  }

  @override
  String serialIsCombination(String serial, String label) {
    return '$serial is $label';
  }

  @override
  String oneLinePerCombination(String fields) {
    return 'One line per combination. Add another line for a different $fields.';
  }

  @override
  String combinationPicked(String label) {
    return '$label picked';
  }

  @override
  String get smsSendTitle => 'Send due reminder';

  @override
  String get smsSendButton => 'Send SMS';

  @override
  String get smsMessageLabel => 'Message';

  @override
  String smsTo(String phone) {
    return 'To $phone';
  }

  @override
  String smsDueLine(String amount) {
    return 'Due $amount';
  }

  @override
  String smsCharacterCount(int count, int perPart) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat perPartNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String perPartString = perPartNumberFormat.format(perPart);

    return '$countString / $perPartString characters';
  }

  @override
  String smsPartCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString SMS',
      one: '1 SMS',
      zero: 'No SMS',
    );
    return '$_temp0';
  }

  @override
  String get smsUnicodeBadge => 'Unicode';

  @override
  String smsUnicodeBecause(String character) {
    return '“$character” makes this a unicode message, so each part holds 70 characters instead of 160.';
  }

  @override
  String get smsBlockedPhoneMissing =>
      'This customer has no phone number saved.';

  @override
  String get smsBlockedPhoneInvalid =>
      'This phone number is not a valid Bangladeshi mobile number.';

  @override
  String get smsBlockedNoDue =>
      'There is nothing due to tell this customer about.';

  @override
  String get smsBlockedNotCustomer =>
      'These messages are only sent to customers.';

  @override
  String get smsBlockedDisabled => 'Customer SMS is turned off for this store.';

  @override
  String get smsBlockedNotConfigured =>
      'SMS sending is not set up on the server yet.';

  @override
  String get smsAddPhoneAction => 'Add a phone number';

  @override
  String get smsOpenSettingsAction => 'Open SMS settings';

  @override
  String get smsSettingsTitle => 'Customer SMS';

  @override
  String get smsSettingsHelp =>
      'What your customers are told about their bills, their payments and what they owe. The store name, their name and the amounts are filled in as each message is sent.';

  @override
  String get smsNotConfiguredTitle => 'Not set up yet';

  @override
  String get smsNotConfiguredBody =>
      'The SMS gateway key is missing on the server, so nothing can be sent. Your wording is still saved.';

  @override
  String get smsEnabledLabel => 'Send customer SMS';

  @override
  String get smsEnabledHelp =>
      'The master switch. Off sends nothing at all, whatever is set below.';

  @override
  String get smsDefaultLanguage => 'Default language';

  @override
  String smsTemplateFor(String language) {
    return '$language message';
  }

  @override
  String get smsInsertHint => 'Tap to insert:';

  @override
  String get smsExampleLabel => 'Example';

  @override
  String smsTooLong(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Keep the message under $maxString characters.';
  }

  @override
  String get smsPlaceholderStore => 'Your store\'s name';

  @override
  String get smsPlaceholderName => 'The customer\'s name';

  @override
  String get smsPlaceholderDue => 'What they owe, with the currency';

  @override
  String get smsPlaceholderDate => 'Today\'s date';

  @override
  String get smsPlaceholderStorePhone =>
      'Your store phone from invoice settings';

  @override
  String get smsDueReminderSection => 'Due reminder';

  @override
  String get smsNeverSent => 'No reminder sent yet';

  @override
  String smsLastSent(String when) {
    return 'Last sent $when';
  }

  @override
  String smsLastFailed(String when) {
    return 'Last attempt $when failed';
  }

  @override
  String smsHistoryLink(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString reminders sent',
      one: '1 reminder sent',
    );
    return '$_temp0';
  }

  @override
  String get smsHistoryTitle => 'Sent reminders';

  @override
  String get smsStatusSent => 'Sent';

  @override
  String get smsStatusSimulated => 'Test';

  @override
  String get smsStatusFailed => 'Failed';

  @override
  String get smsSent => 'Reminder sent';

  @override
  String get smsSimulated => 'Test mode: nothing was actually sent';

  @override
  String get smsSaleTitle => 'Tell the customer about this bill';

  @override
  String get smsPaymentTitle => 'Tell the customer about this payment';

  @override
  String get smsTellCustomer => 'Text the customer';

  @override
  String get smsPaidLine => 'Paid in full';

  @override
  String get smsEventsSection => 'Which messages to send';

  @override
  String get smsEventsDisabledNote =>
      'Turn on Send customer SMS above to use these.';

  @override
  String get smsEventDueReminder => 'Due reminder';

  @override
  String get smsEventDueReminderHelp =>
      'Sent when you tap it on a customer who owes you.';

  @override
  String get smsEventSaleDue => 'Sale with a due';

  @override
  String get smsEventSaleDueHelp =>
      'Offered after a sale that left a balance: total, paid, still owing.';

  @override
  String get smsEventSalePaid => 'Paid-in-full receipt';

  @override
  String get smsEventSalePaidHelp =>
      'Offered after a sale with nothing left to pay. Costs an SMS on every such sale.';

  @override
  String get smsEventPayment => 'Payment received';

  @override
  String get smsEventPaymentHelp =>
      'Offered after you collect money: what you took, what is left.';

  @override
  String get smsEditWording => 'Edit the wording';

  @override
  String get smsHideWording => 'Hide the wording';

  @override
  String get smsBlockedEventOff =>
      'This message is turned off in SMS settings.';

  @override
  String get smsPlaceholderTotal => 'The bill total';

  @override
  String get smsPlaceholderReceived => 'What the customer paid';

  @override
  String get smsPlaceholderInvoice => 'The invoice number';

  @override
  String get smsPlaceholderReference => 'The receipt or reference number';

  @override
  String get salePaymentDate => 'Payment date';

  @override
  String get salePaymentDateHelp =>
      'Take a date if the customer will pay later';

  @override
  String salePromisedOn(String when) {
    return 'Promised $when';
  }

  @override
  String get salePromisedToPay => 'Customer promised to pay';

  @override
  String get smsSaleHelp =>
      'Tells them the total, what they paid, and what is left';

  @override
  String get smsSaleWithDateHelp =>
      'Tells them the total, what is left and the day they promised now, and texts them again on that day';

  @override
  String get smsPaymentHelp =>
      'Tells them what you took and what is still owed';

  @override
  String get smsEventSaleDueDated => 'With a payment date';

  @override
  String get notificationTitle => 'Notification';

  @override
  String get notificationGone => 'This notification is no longer here';

  @override
  String get notificationOpen => 'Open';

  @override
  String get smsEventDueToday => 'Due today reminder';

  @override
  String get smsEventDueTodayHelp =>
      'Sent automatically on the day a customer promised to pay, once per bill';

  @override
  String get notificationSettingsTitle => 'Notifications';

  @override
  String get notificationsKindsSection => 'What to tell me about';

  @override
  String get notificationsQuietSection => 'Quiet hours';

  @override
  String get notificationsPushToggle => 'Notify my phone';

  @override
  String get notificationsPushHelp =>
      'Alerts arrive even when the app is closed.';

  @override
  String get notificationsKindOffForStore => 'Turned off for the whole store';

  @override
  String get notificationsQuietToggle => 'Hold alerts overnight';

  @override
  String get notificationsQuietHelp =>
      'Nothing buzzes between these times. Money arriving still does.';

  @override
  String get notificationsQuietFrom => 'From';

  @override
  String get notificationsQuietTo => 'Until';

  @override
  String get notificationsPushAskTitle => 'Turn on notifications';

  @override
  String get notificationsPushAskBody =>
      'Be told when a customer owes you money today, an order comes in, or stock runs low.';

  @override
  String get notificationsPushEnable => 'Turn on';

  @override
  String get notificationsPushOnTitle => 'Notifications are on';

  @override
  String get notificationsPushOnBody =>
      'This phone is registered and will receive alerts.';

  @override
  String get notificationsPushConnecting => 'Connecting this phone…';

  @override
  String get notificationsPushDeniedTitle => 'Notifications are blocked';

  @override
  String get notificationsPushDeniedBody =>
      'Turn them back on for My Store in your phone\'s Settings, under Notifications.';

  @override
  String get notificationsPushUnavailableTitle =>
      'Notifications are not available';

  @override
  String get notificationsPushNotSetUp =>
      'This build has no notification service set up, so alerts only appear inside the app.';

  @override
  String get notificationsPushNoPlatform =>
      'This device cannot receive push notifications.';

  @override
  String get notificationsStoreOffTitle => 'Turned off for this store';

  @override
  String get notificationsStoreOffBody =>
      'The owner has turned notifications off for the whole store, so nothing is sent.';

  @override
  String get notificationsNoSchedulerTitle => 'Reminders are not running';

  @override
  String get notificationsNoSchedulerBody =>
      'This server has no scheduler set up yet, so reminders and daily summaries will not arrive.';

  @override
  String get notifKindPaymentReminder => 'Payments due';

  @override
  String get notifKindPaymentReceived => 'Payments received';

  @override
  String get notifKindOrderStatus => 'Online orders';

  @override
  String get notifKindLowStock => 'Low stock';

  @override
  String get notifKindSubscription => 'Subscription';

  @override
  String get notifKindDailyReport => 'Daily summary';

  @override
  String get notifKindWeeklyReport => 'Weekly summary';

  @override
  String get notifKindMonthlyReport => 'Monthly summary';

  @override
  String get notifKindWarranty => 'Warranty and service';

  @override
  String get notifKindBroadcast => 'Notices from the shop';

  @override
  String get notifKindCustom => 'Other reminders';

  @override
  String get notifKindSystem => 'Problems the app notices';

  @override
  String get adminConsole => 'Admin console';

  @override
  String get adminConsoleHelp =>
      'Every store, user and device on this platform';

  @override
  String get adminPlatform => 'Platform';

  @override
  String get adminOverview => 'Overview';

  @override
  String get adminStores => 'Stores';

  @override
  String get adminUsers => 'Users';

  @override
  String get adminAudit => 'Audit log';

  @override
  String get adminAuditHelp => 'What administrators changed, and when';

  @override
  String get adminSearchStores => 'Search stores';

  @override
  String get adminSearchUsers => 'Name or email';

  @override
  String adminNewThisWeek(String count) {
    return '$count new this week';
  }

  @override
  String get adminSalesToday => 'Sales today';

  @override
  String get adminSalesLast30 => 'Sales, 30 days';

  @override
  String get adminDevicesSignedIn => 'Devices';

  @override
  String adminActiveToday(String count) {
    return '$count active today';
  }

  @override
  String adminSuspendedCount(String count) {
    return '$count suspended';
  }

  @override
  String adminWaitingCount(String count) {
    return '$count waiting';
  }

  @override
  String get adminOpenStore => 'Open this store';

  @override
  String get adminOpenStoreHelp => 'Work inside it with an owner\'s access';

  @override
  String adminOpenStoreTitle(String store) {
    return 'Open $store as an administrator?';
  }

  @override
  String get adminOpenStoreBody =>
      'You are not a member of this shop. Everything you change there is their real data, and it is recorded.';

  @override
  String adminAccessBanner(String store) {
    return 'Admin access: $store';
  }

  @override
  String get adminAccessBannerHelp => 'You are not a member of this store';

  @override
  String get adminExitStore => 'Leave';

  @override
  String get adminLeftStore => 'Left the store';

  @override
  String get adminOwnerLabel => 'Owner';

  @override
  String get adminNoOwner => 'No owner';

  @override
  String get adminEditStore => 'Edit store';

  @override
  String get adminStoreUpdated => 'Store updated';

  @override
  String get adminDeleteStore => 'Delete this store';

  @override
  String get adminDeleteStoreBody =>
      'Items, invoices, parties, reports and members all go with it. This cannot be undone.';

  @override
  String get adminStoreDeleted => 'Store deleted';

  @override
  String adminLastSale(String date) {
    return 'Last sale $date';
  }

  @override
  String get adminNoSales => 'No sales yet';

  @override
  String adminCreatedOn(String date) {
    return 'Created $date';
  }

  @override
  String adminStoresCount(String count) {
    return '$count stores';
  }

  @override
  String get adminStatMembers => 'Members';

  @override
  String get adminStatProducts => 'Products';

  @override
  String get adminStatParties => 'Parties';

  @override
  String get adminStatInvoices => 'Invoices';

  @override
  String get adminStatRevenue => 'Revenue';

  @override
  String get adminStatApiKeys => 'API keys';

  @override
  String get adminPlatformAdmin => 'Administrator';

  @override
  String get adminShopUser => 'Shop user';

  @override
  String get adminMakeAdmin => 'Make administrator';

  @override
  String adminMakeAdminBody(String name) {
    return '$name will be able to open, change and delete every store on this platform.';
  }

  @override
  String get adminRemoveAdmin => 'Remove administrator';

  @override
  String get adminRoleUpdated => 'Role updated';

  @override
  String get adminSuspend => 'Suspend account';

  @override
  String get adminSuspendBody =>
      'They are signed out everywhere and cannot sign in again until you restore the account.';

  @override
  String get adminSuspendReason => 'Reason (optional)';

  @override
  String get adminSuspendDays => 'Days (empty = no end date)';

  @override
  String get adminSuspended => 'Account suspended';

  @override
  String get adminRestore => 'Restore account';

  @override
  String get adminRestored => 'Account restored';

  @override
  String adminSuspendedUntil(String date) {
    return 'Suspended until $date';
  }

  @override
  String get adminSuspendedLabel => 'Suspended';

  @override
  String get adminSignOutEverywhere => 'Sign out everywhere';

  @override
  String get adminSignOutEverywhereBody =>
      'Ends every web session and app device for this account.';

  @override
  String get adminSignedOutEverywhere => 'Signed out everywhere';

  @override
  String adminSessionsActive(String count) {
    return '$count active sessions';
  }

  @override
  String adminJoinedOn(String date) {
    return 'Joined $date';
  }

  @override
  String get adminFilterAdmins => 'Admins';

  @override
  String get adminFilterSuspended => 'Suspended';

  @override
  String get adminSortNewest => 'Newest';

  @override
  String get adminSortName => 'Name';

  @override
  String get adminSortMembers => 'Members';

  @override
  String get adminNoStoresFound => 'No stores found';

  @override
  String get adminNoUsersFound => 'No users found';

  @override
  String get adminNoEvents => 'Nothing recorded yet';

  @override
  String get adminEmailNotVerified => 'Email not verified';

  @override
  String get adminEventsAdmin => 'Admin';

  @override
  String get adminEventsSecurity => 'Security';

  @override
  String get adminThisIsYou => 'This is you';

  @override
  String get purchaseSupplierHint => 'Optional · keeps track of what you owe';

  @override
  String get addBillNo => 'Add bill no.';

  @override
  String billNoValue(String number) {
    return 'Bill $number';
  }

  @override
  String get purchaseEmpty => 'No items yet';

  @override
  String get purchaseEmptyHelp => 'Search or scan the items you’re buying.';

  @override
  String get purchaseEmptyHelpNoScan => 'Search for the items you’re buying.';

  @override
  String get addCost => 'Add cost';

  @override
  String itemsNeedSerials(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items still need serial numbers',
      one: '1 item still needs serial numbers',
    );
    return '$_temp0';
  }

  @override
  String itemsNeedQuantity(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items have no quantity',
      one: '1 item has no quantity',
    );
    return '$_temp0';
  }

  @override
  String get discountAndNotes => 'Discount and notes';

  @override
  String get scanItemBarcodes => 'Scan item barcodes';

  @override
  String scanSerialsOnBill(String name) {
    return '$name added. Scan its serials on the bill.';
  }

  @override
  String get planAndBilling => 'Plan & billing';

  @override
  String get planFree => 'Free';

  @override
  String get planBasic => 'Basic';

  @override
  String get planBusiness => 'Business';

  @override
  String get planPro => 'Pro';

  @override
  String get planUnlimited => 'Unlimited';

  @override
  String get featureReturns => 'Sales and purchase returns';

  @override
  String get featureFullReports => 'Full report history';

  @override
  String get featureCustomBranding => 'Your logo on memos';

  @override
  String get featureAdvancedPricing => 'MRP, wholesale price and tax';

  @override
  String get featureSms => 'SMS to customers';

  @override
  String get featureSerials => 'Serial number tracking';

  @override
  String get featureVariants => 'Stock by size, colour and other options';

  @override
  String get featureCustomFields => 'Custom item fields';

  @override
  String get featureVisualSearch => 'Find items by photo';

  @override
  String get featureWarranty => 'Warranty and service claims';

  @override
  String get featureLoans => 'Loans';

  @override
  String get featureStaff => 'Staff and attendance';

  @override
  String get featureCustomRoles => 'Custom roles';

  @override
  String get featureDuePromises => 'Told on the day a customer promised to pay';

  @override
  String get featureReportDigests => 'Weekly and monthly report notifications';

  @override
  String get featureOnlineStore => 'Online store';

  @override
  String get featureApiKeys => 'API keys';

  @override
  String featureNeedsPlan(String feature, String plan) {
    return '$feature needs the $plan plan';
  }

  @override
  String get billingStatusTrial => 'Trial';

  @override
  String get billingStatusActive => 'Active';

  @override
  String get billingStatusGrace => 'Grace days';

  @override
  String get billingStatusEnded => 'Ended';

  @override
  String get billingStatusCancelled => 'Cancelled';

  @override
  String get cycleMonthly => 'Monthly';

  @override
  String get cycleYearly => 'Yearly';

  @override
  String get cycleThreeYears => '3 years';

  @override
  String get cycleNoEnd => 'No end';

  @override
  String get cycleCustom => 'Custom';

  @override
  String get paymentStatusPending => 'Waiting';

  @override
  String get paymentStatusPaid => 'Paid';

  @override
  String get paymentStatusReview => 'Checking';

  @override
  String get paymentStatusFailed => 'Failed';

  @override
  String get paymentStatusCancelled => 'Cancelled';

  @override
  String get paymentStatusExpired => 'Expired';

  @override
  String get paymentStatusRefunded => 'Refunded';

  @override
  String smsPackName(String count) {
    return '$count SMS';
  }

  @override
  String planWithCycle(String plan, String cycle) {
    return '$plan, $cycle';
  }

  @override
  String get unlimitedLimit => 'Unlimited';

  @override
  String get planUpgradeTitle => 'Upgrade your plan';

  @override
  String get planUpgradeBody =>
      'Upgrade the plan to use it. Everything you already have stays.';

  @override
  String get seePlans => 'See plans';

  @override
  String get askOwnerToUpgrade => 'Ask the store owner to upgrade the plan.';

  @override
  String get planEndedTitle => 'Your plan has ended';

  @override
  String get planEndedBody =>
      'Paid features are locked; your data is safe. Renew to unlock them.';

  @override
  String planGraceTitle(String days) {
    return 'Plan ended: $days days to renew';
  }

  @override
  String get planGraceBody => 'Pay now to keep every feature';

  @override
  String trialDaysLeft(String plan, String days) {
    return '$plan trial: $days days left';
  }

  @override
  String get trialBannerBody =>
      'Choose a plan to keep everything after the trial';

  @override
  String planEndsInDays(String plan, String days) {
    return '$plan ends in $days days';
  }

  @override
  String get planRenewBody => 'Renew now so nothing stops';

  @override
  String get choosePlan => 'Choose a plan';

  @override
  String get yearlySaving => '2 months free';

  @override
  String get threeYearSaving => 'About 11 months free';

  @override
  String get bkashUnavailable =>
      'bKash payments are not available right now. Contact support to pay.';

  @override
  String get smsPacks => 'SMS packs';

  @override
  String get smsPackHint => 'Extra SMS, used after the monthly ones';

  @override
  String get noBillingPayments => 'No payments yet';

  @override
  String get unlimitedPlanBody =>
      'Every feature is on, with no limits and no end date.';

  @override
  String get currentPlan => 'Current plan';

  @override
  String get planNeverEnds => 'Never expires';

  @override
  String planLapsedLine(String plan) {
    return '$plan ended. Paid features are locked.';
  }

  @override
  String trialEndsOn(String date, String days) {
    return 'Trial ends $date ($days days left)';
  }

  @override
  String graceEndsOn(String date, String days) {
    return 'Paid features stay on until $date ($days days)';
  }

  @override
  String planActiveUntil(String date, String days) {
    return 'Active until $date ($days days left)';
  }

  @override
  String discountPercentOff(String percent) {
    return '$percent% off';
  }

  @override
  String discountAmountOff(String amount) {
    return '$amount off';
  }

  @override
  String get planUsage => 'Usage';

  @override
  String get smsThisMonth => 'SMS this month';

  @override
  String smsCreditsLeft(String count) {
    return '$count extra SMS left';
  }

  @override
  String usedOfLimit(String used, String limit) {
    return '$used of $limit';
  }

  @override
  String usedOfUnlimited(String used) {
    return '$used · no limit';
  }

  @override
  String get renewPlan => 'Renew';

  @override
  String choosePlanAction(String plan) {
    return 'Choose $plan';
  }

  @override
  String switchToPlan(String plan) {
    return 'Switch to $plan';
  }

  @override
  String perMonthEquivalent(String amount) {
    return '$amount a month';
  }

  @override
  String limitMembers(String count) {
    return '$count members';
  }

  @override
  String limitProducts(String count) {
    return '$count products';
  }

  @override
  String limitSms(String count) {
    return '$count SMS a month';
  }

  @override
  String everythingInPlus(String plan) {
    return 'Everything in $plan, plus:';
  }

  @override
  String get recommended => 'Recommended';

  @override
  String get bkashTrxId => 'bKash TrxID';

  @override
  String get bkashWallet => 'bKash wallet';

  @override
  String get coversUntil => 'Covers until';

  @override
  String get payWithBkash => 'Pay with bKash';

  @override
  String payWithBkashTitle(String amount) {
    return 'Pay $amount?';
  }

  @override
  String payWithBkashBody(String item) {
    return '$item. bKash opens to take the payment; come back here when it\'s done.';
  }

  @override
  String get planActivated => 'Plan activated';

  @override
  String get couldNotOpenBkash => 'Couldn\'t open bKash. Try again.';

  @override
  String get paymentReceivedBody => 'Thank you. Your plan is updated.';

  @override
  String get paymentInReview => 'We\'re checking this payment';

  @override
  String get paymentInReviewBody =>
      'bKash took the payment but something didn\'t match. We\'ll check it and apply it; there\'s nothing more to do.';

  @override
  String get paymentFailed => 'Payment didn\'t go through';

  @override
  String get paymentNotCharged => 'No money was taken. You can try again.';

  @override
  String get paymentStillWaiting => 'Still waiting for bKash';

  @override
  String get paymentStillWaitingBody =>
      'If you paid, your plan updates on its own within a few minutes. You can close this.';

  @override
  String get waitingForBkash => 'Waiting for bKash';

  @override
  String get waitingForBkashBody =>
      'Finish the payment in bKash. This updates on its own.';

  @override
  String bkashTrxIdValue(String trxId) {
    return 'TrxID: $trxId';
  }

  @override
  String get openBkashAgain => 'Open bKash again';

  @override
  String get checkAgain => 'Check again';

  @override
  String get adminBilling => 'Billing';

  @override
  String get adminBillingHelp => 'Plans, payments and bKash checks';

  @override
  String get adminBillingStoreHelp => 'Plan, discounts, SMS and payments';

  @override
  String get adminPayments => 'Payments';

  @override
  String get adminPaymentsToReview => 'To review';

  @override
  String get adminPaymentsToReviewHelp =>
      'bKash payments that didn\'t match; check them in the merchant portal';

  @override
  String get adminAllPayments => 'All payments';

  @override
  String adminPaymentsWaiting(String count) {
    return '$count waiting for bKash';
  }

  @override
  String get adminStoresByPlan => 'Stores by plan';

  @override
  String get adminNotStarted => 'Not opened yet';

  @override
  String get adminNotStartedHelp =>
      'Not opened since billing started; the trial starts on the first visit';

  @override
  String get adminRecentPayments => 'Recent payments';

  @override
  String get adminMonthlyRevenue => 'Monthly revenue';

  @override
  String get adminMonthlyRevenueHelp => 'Paid plans, per month';

  @override
  String get adminRevenue30 => 'Paid, last 30 days';

  @override
  String adminPaymentsCount(String count) {
    return '$count payments';
  }

  @override
  String adminPayingAndTrials(String paying, String trials) {
    return '$paying paying · $trials on trial';
  }

  @override
  String get adminEndingSoon => 'Ending in 7 days';

  @override
  String get adminEndingSoonHelp => 'Trials and paid plans';

  @override
  String get adminSearchPayments => 'Store, invoice or TrxID';

  @override
  String get adminVerifyWithBkash => 'Check with bKash';

  @override
  String get adminPaymentVerified => 'Checked with bKash';

  @override
  String get adminApprovePayment => 'Approve and apply';

  @override
  String adminApprovePaymentTitle(String amount) {
    return 'Approve $amount?';
  }

  @override
  String get adminApprovePaymentBody =>
      'Approve only after you have found this transaction, for the same amount, in the bKash merchant portal. The plan or SMS is applied at once.';

  @override
  String get adminPaymentApproved => 'Payment approved and applied';

  @override
  String get adminRefund => 'Refund';

  @override
  String adminRefundTitle(String amount) {
    return 'Refund of $amount';
  }

  @override
  String get adminRefundBkashHelp =>
      'The money goes back to the payer\'s bKash wallet. The plan doesn\'t change; change it separately if needed.';

  @override
  String get adminRefundManualHelp =>
      'Marks the payment refunded. Give the money back yourself; the plan doesn\'t change.';

  @override
  String get adminRefundAmountInvalid => 'Enter an amount up to what was paid';

  @override
  String get adminReasonRequired => 'Write a reason';

  @override
  String get adminRefunded => 'Refunded';

  @override
  String get adminOpenStoreBilling => 'Open the store\'s plan';

  @override
  String get adminPlanControls => 'Manage';

  @override
  String get adminChangePlan => 'Change plan';

  @override
  String get adminChangePlanHelp => 'Any plan, for any length, or a trial';

  @override
  String get adminMakeUnlimited => 'Make unlimited';

  @override
  String get adminMakeUnlimitedHelp =>
      'Every feature, no limits, never expires';

  @override
  String get adminMakeUnlimitedTitle => 'Give this store Unlimited?';

  @override
  String get adminMakeUnlimitedBody =>
      'Every feature unlocks, with no limits and no end date, until an administrator changes it.';

  @override
  String get adminExtend => 'Add days';

  @override
  String adminEndsOn(String date) {
    return 'Ends $date';
  }

  @override
  String get adminDiscount => 'Discount';

  @override
  String get adminNoDiscount => 'None';

  @override
  String get adminUntilRemoved => 'until removed';

  @override
  String adminUntilDate(String date) {
    return 'until $date';
  }

  @override
  String get adminSmsCredits => 'SMS credits';

  @override
  String get adminExtraSeats => 'Extra members';

  @override
  String adminExtraSeatsValue(String count) {
    return '$count on top of the plan';
  }

  @override
  String get adminExtraSeatsHelp =>
      'Members allowed on top of the plan\'s limit';

  @override
  String get adminRecordPayment => 'Record a payment';

  @override
  String get adminRecordPaymentHelp =>
      'Cash, bank or bKash taken by hand; applied at once';

  @override
  String get adminNote => 'Note';

  @override
  String get adminNoNote => 'Only administrators see it';

  @override
  String get adminNoteHelp =>
      'For administrators only; the store never sees it';

  @override
  String get adminBillingHistory => 'Plan history';

  @override
  String get adminNoBillingHistory => 'No changes yet';

  @override
  String get adminPlanUpdated => 'Plan updated';

  @override
  String get adminDays => 'Days';

  @override
  String adminDaysCount(String count) {
    return '$count days';
  }

  @override
  String get adminDaysHelp => 'A minus number takes days away';

  @override
  String get adminDaysInvalid => 'Enter a number of days (up to 3650)';

  @override
  String get adminDiscountRemoved => 'Discount removed';

  @override
  String get adminDiscountSaved => 'Discount saved';

  @override
  String get adminSmsInvalid => 'Enter a number of SMS';

  @override
  String get adminSmsToAdd => 'SMS to add';

  @override
  String get adminSmsToAddHelp => 'A minus number takes credits away';

  @override
  String get adminSmsCreditsSaved => 'SMS credits updated';

  @override
  String get adminSeatsInvalid => 'Enter 0 to 500';

  @override
  String get adminPaymentRecorded => 'Payment recorded';

  @override
  String get adminChooseEndDate => 'Choose the end date';

  @override
  String get adminUnlimitedHelp =>
      'Every feature, no limits, and it never expires.';

  @override
  String get adminFreeHelp =>
      'Free never ends. Paid features lock; nothing is deleted.';

  @override
  String get adminAsTrial => 'As a trial';

  @override
  String get adminAsTrialHelp =>
      'The store sees a trial that ends on the date you choose';

  @override
  String get adminOneCycle => 'One cycle';

  @override
  String get adminUntilADate => 'Until a date';

  @override
  String get adminEndDate => 'End date';

  @override
  String get adminNoEndHelp =>
      'The plan stays until an administrator changes it.';

  @override
  String get adminDiscountInvalid =>
      'Enter a discount (a percentage up to 100)';

  @override
  String get adminDiscountHelp =>
      'Taken off every plan price this store sees, until it ends or you remove it.';

  @override
  String get adminPercentOff => 'Percent off';

  @override
  String get adminAmountOff => 'Amount off';

  @override
  String get adminPercent => 'Percent';

  @override
  String get adminAmountOffEachPayment => 'Amount off each payment';

  @override
  String get adminDiscountEnds => 'Discount ends (optional)';

  @override
  String get adminRemoveDiscount => 'Remove discount';

  @override
  String get adminAmountInvalid => 'Enter the amount received';

  @override
  String get adminTrxRequired => 'Enter the bKash TrxID';

  @override
  String get adminForPlan => 'Plan';

  @override
  String get adminAmountReceived => 'Amount received';

  @override
  String get adminMethodBank => 'Bank';

  @override
  String get adminMethodOther => 'Other';

  @override
  String get adminReference => 'Reference (optional)';

  @override
  String eventPlanChanged(String plan) {
    return 'Plan set to $plan';
  }

  @override
  String eventTrialStarted(String plan) {
    return '$plan trial started';
  }

  @override
  String eventPaymentCompleted(String amount) {
    return 'Paid $amount';
  }

  @override
  String eventSmsPack(String amount) {
    return 'SMS pack bought for $amount';
  }

  @override
  String eventPeriodExtended(String days) {
    return '$days days added';
  }

  @override
  String get eventDiscountSet => 'Discount set';

  @override
  String get eventDiscountCleared => 'Discount removed';

  @override
  String eventSmsCredits(String count) {
    return 'SMS credits changed by $count';
  }

  @override
  String eventSeatsChanged(String count) {
    return 'Extra members set to $count';
  }

  @override
  String get eventPaymentReview => 'Payment held for review';

  @override
  String get eventPaymentFailed => 'Payment failed';

  @override
  String eventRefunded(String amount) {
    return 'Refunded $amount';
  }

  @override
  String eventExpired(String plan) {
    return '$plan ended';
  }

  @override
  String get branches => 'Branches';

  @override
  String get branchesHint => 'Your shops in other places';

  @override
  String get mainStore => 'Main store';

  @override
  String get branchLabel => 'Branch';

  @override
  String branchOf(String store) {
    return 'Branch of $store';
  }

  @override
  String get addBranch => 'Add branch';

  @override
  String get linkStore => 'Link a store';

  @override
  String get linkStoreHelp =>
      'Make a store you already run a branch of this one';

  @override
  String get branchName => 'Branch name';

  @override
  String get branchCode => 'Short code';

  @override
  String get branchCodeHelp => '2 to 6 letters or digits, like MIR';

  @override
  String get branchCodeInvalid => 'Use 2 to 6 letters or digits';

  @override
  String get copyFromMain => 'Start with the main store\'s';

  @override
  String get copyItems => 'Items and prices';

  @override
  String get copySettings => 'Item, invoice and SMS settings';

  @override
  String get branchStockStartsZero =>
      'Stock starts at 0. Fill it with a purchase or opening stock.';

  @override
  String get createBranch => 'Create branch';

  @override
  String branchCreated(String store) {
    return '$store is ready';
  }

  @override
  String branchCopiedItems(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items copied',
      one: '1 item copied',
      zero: 'No items copied',
    );
    return '$_temp0';
  }

  @override
  String get openStore => 'Open';

  @override
  String get editBranch => 'Edit branch';

  @override
  String get branchUpdated => 'Branch updated';

  @override
  String get unlinkBranch => 'Unlink';

  @override
  String unlinkBranchTitle(String store) {
    return 'Unlink $store?';
  }

  @override
  String get unlinkBranchBody =>
      'It becomes a separate store again and keeps all its sales, stock and staff. It will need a plan of its own.';

  @override
  String get branchUnlinked => 'Branch unlinked';

  @override
  String storeLinked(int matched, int unmatched) {
    final intl.NumberFormat matchedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String matchedString = matchedNumberFormat.format(matched);
    final intl.NumberFormat unmatchedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String unmatchedString = unmatchedNumberFormat.format(unmatched);

    return 'Linked. $matchedString items matched the main store\'s, $unmatchedString didn\'t.';
  }

  @override
  String get pickStoreToLink => 'Store to link';

  @override
  String get noStoresToLink => 'You don\'t own another separate store to link.';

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

    return '$usedString of $maxString branches on your plan';
  }

  @override
  String get branchesNoLimit => 'No limit on branches with your plan';

  @override
  String get noBranchesTitle => 'No branches yet';

  @override
  String get noBranchesMessage =>
      'Opened a shop somewhere else? Add it as a branch: one sign-in for every shop, each with its own stock and cash.';

  @override
  String branchPlanNote(String store) {
    return 'Uses the plan of $store';
  }

  @override
  String get notAMember => 'Not a member';

  @override
  String get openNow => 'Open now';

  @override
  String get branchesOwnerOnly =>
      'Only the main store\'s owner can add or change branches.';

  @override
  String get branchesNeedPlan =>
      'Your plan doesn\'t include branches. Upgrade to add one.';

  @override
  String get linkThisStore => 'Link';

  @override
  String get shopTypeElectronics => 'Electronics & mobile';

  @override
  String get shopTypeElectronicsExamples => 'Mobiles, TVs, fridges, fans';

  @override
  String get shopTypeGrocery => 'Grocery';

  @override
  String get shopTypeGroceryExamples => 'Rice, lentils, oil, soap';

  @override
  String get shopTypePharmacy => 'Pharmacy';

  @override
  String get shopTypePharmacyExamples => 'Tablets, syrups, surgical';

  @override
  String get shopTypeConstruction => 'Rod & cement';

  @override
  String get shopTypeConstructionExamples => 'Rod, cement, sand, bricks';

  @override
  String get shopTypeClothing => 'Clothes & shoes';

  @override
  String get shopTypeClothingExamples => 'Shirts, saris, trousers, shoes';

  @override
  String get shopTypeOther => 'Other shop';

  @override
  String get shopTypeOtherExamples => 'Stationery, cosmetics, hardware';

  @override
  String get moduleSerial => 'IMEI & serial numbers';

  @override
  String get moduleSerialDesc => 'Buy and sell each phone or set by its number';

  @override
  String get moduleWarranty => 'Warranty';

  @override
  String get moduleWarrantyDesc =>
      'When each warranty ends, and claims in one place';

  @override
  String get moduleMrp => 'MRP (printed price)';

  @override
  String get moduleMrpDesc => 'Keep the price printed on the pack apart';

  @override
  String get moduleWholesale => 'Wholesale price';

  @override
  String get moduleWholesaleDesc => 'Two prices: retail and wholesale';

  @override
  String get moduleVariants => 'Colour, size or model';

  @override
  String get moduleVariantsDesc =>
      'Separate stock for each colour and size of one product';

  @override
  String get modulePhotoSearch => 'Find products by photo';

  @override
  String get modulePhotoSearchDesc =>
      'Take a photo of a product and it finds it';

  @override
  String get moduleDualUnit => 'Two units';

  @override
  String get moduleDualUnitDesc =>
      'A big and a small unit, like box and strip or tonne and kg';

  @override
  String get moduleShopLoan => 'Shop loans & instalments';

  @override
  String get moduleShopLoanDesc =>
      'Loans from a bank, NGO or person, and their instalment days';

  @override
  String get moduleSalary => 'Staff salary & leave';

  @override
  String get moduleSalaryDesc =>
      'Who earns what, what was paid, who is on leave';

  @override
  String get moduleOnlineStore => 'Online orders';

  @override
  String get moduleOnlineStoreDesc => 'Put products online and take orders';

  @override
  String get moduleApiKeys => 'API keys';

  @override
  String get moduleApiKeysDesc =>
      'For your own website or software to read the shop\'s data';

  @override
  String get moduleCustomRoles => 'Detailed permissions';

  @override
  String get moduleCustomRolesDesc =>
      'Manager and viewer roles, and changing what each may do';

  @override
  String setupStepOf(int step, int total) {
    final intl.NumberFormat stepNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String stepString = stepNumberFormat.format(step);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Step $stepString of $totalString';
  }

  @override
  String get setupNameTitle => 'What is your shop called?';

  @override
  String get setupNameHelp => 'The name printed on your memos';

  @override
  String get shopName => 'Shop name';

  @override
  String get shopPhone => 'Shop mobile number';

  @override
  String get shopPhoneHelp =>
      'Printed on the memo. You can leave it for later.';

  @override
  String get invalidBdMobile => 'Enter an 11-digit number starting 01';

  @override
  String get nextStep => 'Next';

  @override
  String get setupTypeTitle => 'What kind of shop?';

  @override
  String get setupTypeHelp =>
      'What your kind of shop needs comes switched on. You can change it later.';

  @override
  String get setupReadyTitle => 'Ready to open';

  @override
  String get setupReadyModules => 'Switched on for your shop';

  @override
  String get setupReadyNone =>
      'Nothing extra is on. Switch anything on from More features when you need it.';

  @override
  String get setupLaterHint =>
      'All of this can be changed later in More features.';

  @override
  String get openShop => 'Open the shop';

  @override
  String get changeShopTypeLink => 'Pick another kind of shop';

  @override
  String get shopOpened => 'Your shop is open';

  @override
  String get pickTypeTitle => 'What kind of shop is this?';

  @override
  String get pickTypeBody =>
      'Pick once and the app shows what your shop needs. All your records stay as they are.';

  @override
  String get pickTypeSaved => 'Shop type saved';

  @override
  String get moreFeatures => 'More features';

  @override
  String get moreFeaturesHint => 'Kind of shop, and what is switched on';

  @override
  String get shopTypeLabel => 'Kind of shop';

  @override
  String get changeAction => 'Change';

  @override
  String get modulesOn => 'Switched on';

  @override
  String get modulesOff => 'Can be switched on';

  @override
  String get modulesAdvanced => 'For bigger shops';

  @override
  String get modulesOwnerOnly => 'Only the owner can switch these.';

  @override
  String get moduleNotInPlan => 'Not in your plan';

  @override
  String moduleOnSaved(String name) {
    return '$name is on';
  }

  @override
  String moduleOffSaved(String name) {
    return '$name is off';
  }

  @override
  String changeTypeTitle(String type) {
    return 'Change to $type?';
  }

  @override
  String get changeTypeBody =>
      'What this kind of shop needs is switched on. What you switched on yourself stays on, and none of your records change.';

  @override
  String get branchTypeFromMain =>
      'A branch is the same kind of shop as its main store.';

  @override
  String get tilePurchase => 'Buy stock';

  @override
  String get tileKhata => 'Dues book';

  @override
  String get tileStock => 'Stock';

  @override
  String get tileMemo => 'Memos';

  @override
  String get tileExpense => 'Expenses';

  @override
  String get tileReport => 'Accounts';

  @override
  String get tileReturns => 'Returns';

  @override
  String get tileSerial => 'Find IMEI';

  @override
  String get tileWarranty => 'Warranty';

  @override
  String get tileMore => 'More';

  @override
  String get homeCashIn => 'Cash in';

  @override
  String get homeOnCredit => 'On credit';

  @override
  String get homeMyCashIn => 'You took';

  @override
  String get homeMyOnCredit => 'You gave on credit';

  @override
  String get homeLastMemos => 'Latest memos';

  @override
  String get homeNoMemos => 'No memos yet. Tap New sale for the first one.';

  @override
  String get itemMoreInfo => 'More details';

  @override
  String get itemMoreInfoHint =>
      'Photo, barcode, cost, unit, category and the rest. All optional.';

  @override
  String partyMoreInfoHint(String fields) {
    return 'Address, opening balance, $fields. All optional.';
  }

  @override
  String get partyMoreInfoHintPlain =>
      'Address, opening balance, email, photo. All optional.';

  @override
  String get partyFieldFatherName => 'Father\'s name';

  @override
  String get partyFieldNid => 'NID number';

  @override
  String get partyFieldNidPhoto => 'NID photo';

  @override
  String get partyFieldGuarantor => 'Guarantor';

  @override
  String get partyFieldOtherPapers => 'Other papers';

  @override
  String get guarantorName => 'Guarantor\'s name';

  @override
  String get guarantorPhone => 'Guarantor\'s mobile';

  @override
  String get guarantorRelation => 'Relation';

  @override
  String get guarantorRelationHint => 'e.g. Brother';

  @override
  String get nidHelp => '10, 13 or 17 digits';

  @override
  String get nidInvalid => 'An NID number has 10, 13 or 17 digits';

  @override
  String get nidSavedOwnerOnly => 'Only the owner can change a saved NID';

  @override
  String get nidChange => 'Change';

  @override
  String get nidWillBeRemoved => 'Will be removed when you save';

  @override
  String get nidFront => 'Front';

  @override
  String get nidBack => 'Back';

  @override
  String get paperSaved => 'Saved';

  @override
  String get paperOwnerReplaces => 'Only the owner can replace it';

  @override
  String get paperNew => 'New, goes up when you save';

  @override
  String get addPaper => 'Add paper';

  @override
  String get paperPdf => 'PDF file';

  @override
  String get paperName => 'Name of the paper';

  @override
  String get paperNameHint => 'e.g. Trade licence';

  @override
  String get paperTooLarge => 'A file must be under 5 MB';

  @override
  String get papersMax => 'A party can keep up to 10 papers';

  @override
  String papersUploadFailed(int count) {
    return '$count papers didn\'t go up. Add them again from the party\'s page.';
  }

  @override
  String get nidInUseTitle => 'Same NID on another party';

  @override
  String nidInUseBody(String name) {
    return '$name has this NID number too. Save anyway?';
  }

  @override
  String get saveAnyway => 'Save anyway';

  @override
  String get partyPapers => 'Papers';

  @override
  String get showNid => 'Show';

  @override
  String get nidRevealLogged => 'This look is kept in the log.';

  @override
  String get paperOwnerOnly => 'Only the owner can open papers';

  @override
  String get openInBrowser => 'Open in browser';

  @override
  String get deletePaperBody => 'The file is deleted for good.';

  @override
  String get paperDeleted => 'Paper deleted';

  @override
  String get paperAdded => 'Paper added';

  @override
  String get accessLog => 'Who opened them';

  @override
  String get accessLogEmpty => 'Nobody has opened the NID or papers yet.';

  @override
  String get accessLogNid => 'saw the NID number';

  @override
  String accessLogDocument(String name) {
    return 'opened $name';
  }

  @override
  String neededForCreditMissing(String fields) {
    return 'Needed before credit: $fields';
  }

  @override
  String get partyInfoNeededTitle => 'Details needed for credit';

  @override
  String partyInfoNeededBody(String name, String fields) {
    return 'Before selling on credit to $name, fill in: $fields.';
  }

  @override
  String get partyInfoNeededNoEdit =>
      'Ask the owner or a manager to fill them in.';

  @override
  String get fillDetails => 'Fill in';

  @override
  String get partySettingsTitle => 'Party details';

  @override
  String get partySettingsHint =>
      'What customers and suppliers carry beyond name and mobile';

  @override
  String get partyFieldShown => 'Show in the form';

  @override
  String get partyFieldNeededForCredit => 'Needed before credit';

  @override
  String get partyFieldNeededForCreditHint =>
      'A sale on credit or installment waits until it is filled';

  @override
  String get partyFieldPrint => 'Print on memo and statement';

  @override
  String get partyFieldNeverPrints => 'The NID and papers never print';

  @override
  String get partyFieldOff => 'Off';

  @override
  String partyCustomFieldsCount(int count) {
    return 'Your own fields ($count/10)';
  }

  @override
  String get partyBuiltInFields => 'Ready-made fields';

  @override
  String get fieldTypeDate => 'Date';

  @override
  String get fieldTypeFile => 'Photo or paper';

  @override
  String get fieldNamePartyHint => 'e.g. Shop name, Area';

  @override
  String get searchPartyHint => 'Name, mobile, NID or father\'s name';

  @override
  String partyEditFieldTitle(String name) {
    return 'Field: $name';
  }

  @override
  String get mobileNumber => 'Mobile number';

  @override
  String get enterMobileNumber => 'Enter your mobile number';

  @override
  String get invalidMobileNumber =>
      'Enter a Bangladeshi mobile number (11 digits, starting 01)';

  @override
  String get sendSmsCode => 'Send code by SMS';

  @override
  String get signInWithEmail => 'Sign in with email';

  @override
  String get signInWithMobile => 'Sign in with mobile number';

  @override
  String get checkYourSms => 'Check your SMS';

  @override
  String get codeSentToNumber => 'We sent a 6-digit code to ';

  @override
  String get verifyAndSave => 'Verify and save';

  @override
  String get yourNameTitle => 'What\'s your name?';

  @override
  String get yourNameHelp =>
      'It shows on memos and in the staff list. You can change it later.';

  @override
  String get enterYourName => 'Enter your name';

  @override
  String get addMobileTitle => 'Add your mobile number';

  @override
  String get changeMobileTitle => 'Change mobile number';

  @override
  String get addMobileHelp =>
      'Then you can also sign in with it, and shop invitations reach you by it.';

  @override
  String get mobileNumberSaved => 'Mobile number saved';

  @override
  String get noMobileNumber => 'Not added';

  @override
  String get smsSignInCode => 'SMS code to your number';

  @override
  String get errWrongCode =>
      'That code doesn\'t match. Check it and try again.';

  @override
  String get errCodeExpired => 'This code has expired. Ask for a new one.';

  @override
  String get errTooManyTries => 'Too many wrong tries. Ask for a new code.';

  @override
  String get errSmsFailed =>
      'The code couldn\'t be sent. Try again in a minute.';

  @override
  String get errPhoneInUse =>
      'This number already signs in to another account.';

  @override
  String get errAlreadyMember =>
      'Someone with this number is already in the shop.';

  @override
  String get errTryLater => 'Too many tries. Wait a little and try again.';

  @override
  String get inviteByMobileHelp =>
      'They sign in to My Store with this number and accept. No SMS is sent: tell them yourself.';

  @override
  String get inviteByMobileInstead => 'Invite by mobile number';

  @override
  String get inviteByEmailInstead => 'Invite by email instead';

  @override
  String get invitationReadyByMobile =>
      'Invitation ready. Ask them to sign in with this number.';

  @override
  String get creditCustomerTitle => 'Who owes this?';

  @override
  String get creditCustomerHelp =>
      'A sale on credit needs the customer\'s name and mobile number.';

  @override
  String get creditNameNeeded => 'Write the customer\'s name';

  @override
  String get sendDueSms => 'Text the customer';

  @override
  String errBelowCost(String items) {
    return '$items: this price is below cost. Give less discount.';
  }

  @override
  String get errSaleCancelled => 'This memo is cancelled.';

  @override
  String get errSharedPartyCredit =>
      'This person is from another branch. You may not sell or buy on credit with them.';

  @override
  String get cancelSale => 'Cancel memo';

  @override
  String cancelSaleTitle(String invoice) {
    return 'Cancel $invoice?';
  }

  @override
  String get cancelSaleBody =>
      'The memo stays in the list, marked cancelled. Its goods and serial numbers go back into stock and the customer\'s balance is put right.';

  @override
  String get cancelReasonOptional => 'Why? (optional)';

  @override
  String get keepSale => 'Keep the memo';

  @override
  String get saleCancelled => 'Memo cancelled';

  @override
  String get memoHistory => 'Memo history';

  @override
  String historyCreated(String name) {
    return '$name made it';
  }

  @override
  String historyEdited(String name) {
    return '$name changed it';
  }

  @override
  String historyCancelled(String name) {
    return '$name cancelled it';
  }

  @override
  String get historySomeone => 'Someone';

  @override
  String historyItemAdded(String item) {
    return 'Added $item';
  }

  @override
  String historyItemRemoved(String item) {
    return 'Removed $item';
  }

  @override
  String get keptOnPhone => 'Saved on this phone';

  @override
  String get keptOnPhoneBody =>
      'No internet now. It goes to the shop\'s account by itself when the internet is back.';

  @override
  String unsentBar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count memos or payments are on this phone',
      one: '1 memo or payment is on this phone',
    );
    return '$_temp0 — they go when the internet is back';
  }

  @override
  String unsentStuckBar(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count could not go to the shop\'s account',
      one: '1 could not go to the shop\'s account',
    );
    return '$_temp0 — tap to see';
  }

  @override
  String get unsentTitle => 'Not sent yet';

  @override
  String get notSent => 'Not sent';

  @override
  String get couldNotGo => 'Could not go';

  @override
  String get waitingForInternet => 'Waiting for the internet';

  @override
  String get sendNow => 'Send now';

  @override
  String get sentAll => 'Everything has gone to the shop\'s account';

  @override
  String get stillNoInternet => 'No internet yet — it goes by itself later';

  @override
  String get numberComesLater => 'Number comes later';

  @override
  String get makeAgain => 'Fix it in a new sale';

  @override
  String get makeAgainHelp =>
      'Opens the sale again with the same items and number. Change what was wrong and complete it.';

  @override
  String get removeFromPhone => 'Remove from this phone';

  @override
  String removeUnsentTitle(String invoice) {
    return 'Remove $invoice from this phone?';
  }

  @override
  String get removeUnsentBody =>
      'It never reached the shop\'s account. Remove it only if this sale did not really happen.';

  @override
  String get unsentRemoved => 'Removed from this phone';

  @override
  String unsentPayment(String name) {
    return 'Payment from $name';
  }

  @override
  String get paymentKeptOnPhone =>
      'Payment saved on this phone — it goes when the internet is back';

  @override
  String madeAt(String time) {
    return 'Made $time';
  }

  @override
  String get signOutUnsentTitle => 'Send these first';

  @override
  String signOutUnsentBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count memos or payments on this phone have',
      one: '1 memo or payment on this phone has',
    );
    return '$_temp0 not reached the shop\'s account yet. Turn the internet on and send them before signing out.';
  }

  @override
  String errSerialSold(String serials) {
    return '$serials: this unit was sold on another memo. Pick another unit.';
  }

  @override
  String get smsAfterSending => 'The customer gets the SMS once it is sent';

  @override
  String get finishOpenSaleFirst =>
      'Finish or clear the sale that is open now first';

  @override
  String get unsentSending => 'Sending…';

  @override
  String get cashClose => 'Cash close';

  @override
  String get cashCloseHome => 'Close your cash';

  @override
  String get cashCountAction => 'Count cash';

  @override
  String get cashYourDrawer => 'Your drawer';

  @override
  String get cashSinceStartOfDay => 'Since the start of today';

  @override
  String cashSince(String time) {
    return 'Since $time';
  }

  @override
  String get cashBlindHint =>
      'Count your drawer first. Whether it matches shows once you save the count.';

  @override
  String get cashFirstOpeningQuestion =>
      'How much was in the drawer when the day started?';

  @override
  String get cashFirstOpeningHint =>
      'Asked once, on your first count. After that, what you leave in the drawer is the start.';

  @override
  String cashLastClosed(String time) {
    return 'Last counted $time';
  }

  @override
  String get cashNotClosedYet => 'Not counted yet';

  @override
  String cashShouldHave(String amount) {
    return 'Should be in the drawer: $amount';
  }

  @override
  String get cashEveryone => 'Everyone\'s cash';

  @override
  String get cashEveryoneTotal => 'Should be with everyone now';

  @override
  String get cashSomeone => 'A member';

  @override
  String get cashPastCloses => 'Past counts';

  @override
  String cashClosesOf(String name) {
    return '$name\'s counts';
  }

  @override
  String get cashNoCloses => 'No cash counted yet';

  @override
  String get cashOpening => 'At the start';

  @override
  String get cashSales => 'Cash sales';

  @override
  String get cashReceived => 'Due collected';

  @override
  String get cashExpenses => 'Expenses';

  @override
  String get cashRefunds => 'Paid back';

  @override
  String get cashSuppliers => 'Paid to suppliers';

  @override
  String get cashExpected => 'Should be there';

  @override
  String get cashCounted => 'Counted';

  @override
  String get cashKept => 'Left in the drawer';

  @override
  String get cashHandedOver => 'Given to the owner';

  @override
  String get cashOtherMethods => 'Not in the drawer (other ways of paying)';

  @override
  String cashMethodIn(String amount) {
    return 'In $amount';
  }

  @override
  String cashMethodOut(String amount) {
    return 'Out $amount';
  }

  @override
  String get cashMatched => 'Matched';

  @override
  String cashShort(String amount) {
    return '$amount short';
  }

  @override
  String cashOver(String amount) {
    return '$amount over';
  }

  @override
  String cashExpectedCounted(String expected, String counted) {
    return 'Should be $expected, counted $counted';
  }

  @override
  String get cashOwnerTold => 'The owner has been told.';

  @override
  String get cashHowItAddsUp => 'How it adds up';

  @override
  String get cashNotesCounted => 'Notes counted';

  @override
  String get cashCountTitle => 'Count the drawer';

  @override
  String get cashByNotes => 'Note by note';

  @override
  String get cashByTotal => 'Type the total';

  @override
  String get cashTotalCounted => 'Total counted';

  @override
  String get cashKeptQuestion => 'How much are you leaving in the drawer?';

  @override
  String cashGivingOwner(String amount) {
    return 'Giving the owner $amount';
  }

  @override
  String cashTakingOut(String amount) {
    return 'Taking out $amount';
  }

  @override
  String get cashKeptTooMuch => 'You can\'t leave more than you counted';

  @override
  String get cashSave => 'Save the count';

  @override
  String get cashSaveFinal => 'A saved count can\'t be changed.';

  @override
  String get cashNeedsInternet => 'Counting the cash needs the internet';

  @override
  String get cashSendUnsentFirst =>
      'Memos or payments are still on this phone. Send them first, so they are in this count.';

  @override
  String cancelMoneyQuestion(String amount) {
    return '$amount was taken on this memo. Did you pay it back?';
  }

  @override
  String get cancelRefundedYes => 'Yes, paid back';

  @override
  String get cancelRefundedYesHint =>
      'It comes out of your cash at the cash count';

  @override
  String get cancelRefundedNo => 'No, the customer leaves it with the shop';

  @override
  String get cancelRefundedNoHint => 'It stays on their account as an advance';

  @override
  String cancelWalkInRefund(String amount) {
    return '$amount was taken on this memo. A walk-in customer has no account to keep it on, so pay it back: it comes out of your cash at the cash count.';
  }

  @override
  String get cancelPaidBack => 'Paid back on cancel';

  @override
  String get cancelKeptAsAdvance => 'Kept as the customer\'s advance';

  @override
  String get errNoAccountForAdvance =>
      'A walk-in customer has no account, so the money has to be paid back.';

  @override
  String get errNotesDoNotAddUp =>
      'The notes don\'t add up to the amount. Count again.';

  @override
  String get errOpeningNeeded =>
      'Say how much was in the drawer when the day started.';

  @override
  String get printer => 'Printer';

  @override
  String get bluetoothPrinter => 'Bluetooth printer';

  @override
  String get printerNotChosen =>
      'Not chosen · Print uses the phone\'s print menu';

  @override
  String get printerPaper => 'Paper';

  @override
  String get paper58 => '58 mm';

  @override
  String get paper80 => '80 mm';

  @override
  String get printerPaired => 'Paired with this phone';

  @override
  String get printerNonePaired => 'No device is paired with this phone yet.';

  @override
  String get printerPairNew => 'Pair a new printer';

  @override
  String get printerPairHint =>
      'Turn the printer on and pair it in the phone\'s Bluetooth settings (the PIN is usually 0000 or 1234). Then come back here and choose it.';

  @override
  String get printerAutoPrint => 'Print each memo after the sale';

  @override
  String get printerAutoPrintHint => 'One copy, as soon as the memo is saved';

  @override
  String get printerTest => 'Test print';

  @override
  String get printerTestTitle => 'Test print';

  @override
  String get printerTestBangla => 'Bangla check: আমার দোকান, ধন্যবাদ';

  @override
  String get printerForget => 'Stop using this printer';

  @override
  String get printerPermissionNeeded =>
      'Allow \"Nearby devices\" so the app can reach the printer.';

  @override
  String get printerAllow => 'Allow';

  @override
  String get printerBluetoothOff => 'Bluetooth is off on this phone.';

  @override
  String get printerOpenBluetooth => 'Bluetooth settings';

  @override
  String get printerNoBluetooth => 'This phone has no Bluetooth.';

  @override
  String get printSent => 'Sent to the printer';

  @override
  String get printFailedTitle => 'Didn\'t print';

  @override
  String get printOtherWay => 'Print another way';

  @override
  String get printErrBtOff => 'Bluetooth is off. Turn it on and try again.';

  @override
  String get printErrPermission =>
      'The app may not use Bluetooth. In the phone\'s settings, allow \"Nearby devices\" for My Store.';

  @override
  String get printErrConnect =>
      'Couldn\'t reach the printer. Check that it is on, has paper and is near the phone.';

  @override
  String get printErrWrite => 'The printer was lost while printing. Try again.';

  @override
  String get printErrRender => 'Couldn\'t make the receipt for the printer.';

  @override
  String get printErrNoPrinter =>
      'No printer is chosen. Choose one in App settings → Printer.';

  @override
  String get printing => 'Printing…';

  @override
  String get printDone => 'Printed';

  @override
  String get printNotDone => 'Didn\'t print. Tap Print to try again.';

  @override
  String get printReceipt => 'Print receipt';

  @override
  String get sendOnWhatsApp => 'Send on WhatsApp';

  @override
  String get whatsApp => 'WhatsApp';

  @override
  String get whatsAppBusiness => 'WhatsApp Business';

  @override
  String get whatsAppPick => 'Send with';

  @override
  String get whatsAppNotOpened => 'Couldn\'t open WhatsApp.';

  @override
  String get hideCost => 'Hide cost prices';

  @override
  String get hideCostHelp =>
      'On this device, no cost price, profit or stock value shows, except on purchase screens';

  @override
  String get costHiddenNote => 'Cost prices are hidden on this device';

  @override
  String get showCostTitle => 'Show cost prices again';

  @override
  String get showCostHelp =>
      'Enter the app lock PIN to show cost prices on this device.';

  @override
  String get useFingerprint => 'Use fingerprint or face';

  @override
  String get showCostAction => 'Show';

  @override
  String get allShops => 'All branches';

  @override
  String get allShopsToday => 'All branches · today';

  @override
  String get shopMoneyIn => 'Money in';

  @override
  String get withDueCollected => 'with due collected';

  @override
  String get shopNewDue => 'New due';

  @override
  String get allShopsTotal => 'All branches together';

  @override
  String get mainShopTag => 'Main';

  @override
  String get allShopsAccounts => 'Accounts';

  @override
  String get allShopsCash => 'Cash count';

  @override
  String drawersShouldHave(String amount) {
    return 'In the drawers now: $amount';
  }

  @override
  String get notCountedToday => 'Not counted today';

  @override
  String lowStockLine(String stock, String min) {
    return '$stock left · alert at $min';
  }

  @override
  String get nothingLow => 'Nothing is low';

  @override
  String moreItems(String count) {
    return '$count more';
  }

  @override
  String get allShopsStockValue => 'Stock value at cost';

  @override
  String get allShopsDues => 'Customers\' dues';

  @override
  String get noOneOwes => 'No one owes anything';

  @override
  String morePeople(String count) {
    return '$count more people';
  }

  @override
  String get noNumber => 'No number';

  @override
  String get dueInAllShops => 'Due in all branches';

  @override
  String get transfers => 'Stock transfers';

  @override
  String get newTransfer => 'New challan';

  @override
  String get challan => 'Challan';

  @override
  String get transferOnTheWay => 'On the way';

  @override
  String get transferShort => 'Arrived short';

  @override
  String get transferReceived => 'Received';

  @override
  String get transferCanceled => 'Cancelled';

  @override
  String get transfersBoxAll => 'All';

  @override
  String get transfersBoxIn => 'Coming in';

  @override
  String get transfersBoxOut => 'Sent';

  @override
  String get noTransfers => 'No challans yet';

  @override
  String get noTransfersHint => 'Goods sent between your shops show here.';

  @override
  String onTheWaySummary(String count, String value) {
    return 'Challans on the way: $count · $value';
  }

  @override
  String onTheWayCount(String count) {
    return 'Challans on the way: $count';
  }

  @override
  String get nothingOnTheWay => 'Nothing on the way';

  @override
  String get earlierTransfers => 'Earlier challans';

  @override
  String transferProductsQty(String products, String quantity) {
    return 'Products: $products · in all: $quantity';
  }

  @override
  String transferPendingQty(String quantity) {
    return '$quantity still on the way';
  }

  @override
  String get printChallan => 'Print challan';

  @override
  String get shareChallan => 'Share challan';

  @override
  String get transferFrom => 'From';

  @override
  String get transferTo => 'To';

  @override
  String get transferSentOn => 'Sent';

  @override
  String get transferReceivedOn => 'Received';

  @override
  String get transferCanceledOn => 'Cancelled';

  @override
  String get transferSentQty => 'Sent';

  @override
  String get transferArrivedQty => 'Arrived';

  @override
  String get transferReturnedQty => 'Sent back';

  @override
  String get transferLostQty => 'Lost';

  @override
  String transferNewProduct(String shop) {
    return 'Added to $shop as a new product';
  }

  @override
  String get transferValue => 'Value at cost';

  @override
  String get transferLossValue => 'Loss at cost';

  @override
  String get cancelTransfer => 'Cancel challan';

  @override
  String cancelTransferTitle(String number) {
    return 'Cancel $number?';
  }

  @override
  String cancelTransferBody(String shop) {
    return 'Everything goes back into $shop\'s stock. The challan stays, marked cancelled.';
  }

  @override
  String get transferCanceledMsg => 'Challan cancelled';

  @override
  String get settleRest => 'What didn\'t arrive';

  @override
  String settleRestTitle(String count) {
    return '$count didn\'t arrive';
  }

  @override
  String get settleLater => 'Arrived later';

  @override
  String settleLaterHint(String shop) {
    return '$shop counts them in with “Got them”.';
  }

  @override
  String settleReturn(String shop) {
    return 'Back to $shop';
  }

  @override
  String settleReturnTitle(String count, String shop) {
    return 'Take the $count back into $shop?';
  }

  @override
  String get settleReturnHint => 'They go back into the sending shop\'s stock.';

  @override
  String get settleLost => 'Lost';

  @override
  String settleLostTitle(String count) {
    return 'Write off the $count as lost?';
  }

  @override
  String settleLostHint(String shop) {
    return 'Written off in $shop at cost. This can’t be undone.';
  }

  @override
  String get settledReturn => 'Sent back';

  @override
  String get settledLost => 'Written off as lost';

  @override
  String get receiveGoods => 'Count them in';

  @override
  String get receiveHint =>
      'The challan’s counts are filled in. Change one if fewer arrived.';

  @override
  String get receiveAll => 'Got them all';

  @override
  String receiveSome(String count) {
    return 'Got $count';
  }

  @override
  String receiveOfSent(String arrived, String sent) {
    return '$arrived of $sent';
  }

  @override
  String get receiveNothing => 'Count at least one in';

  @override
  String get receiveShortTitle => 'Fewer than sent?';

  @override
  String receiveShortBody(String count) {
    return '$count didn\'t arrive. They stay on the way until the owner decides.';
  }

  @override
  String get receivedMsg => 'Goods received';

  @override
  String get tickSerials => 'Scan the units that arrived';

  @override
  String serialNotOnTransfer(String serial) {
    return '$serial isn\'t on this challan';
  }

  @override
  String cantSendNoStock(String name) {
    return '$name doesn\'t keep stock, so it can\'t be sent';
  }

  @override
  String outOfStockCantSend(String name) {
    return '$name is out of stock';
  }

  @override
  String inStockNow(String count) {
    return 'In stock: $count';
  }

  @override
  String get pickShopToSend => 'Pick the shop to send to';

  @override
  String get nothingToSend => 'Add the products to send';

  @override
  String sendingFrom(String shop) {
    return 'Sending from $shop';
  }

  @override
  String get sendTo => 'Send to';

  @override
  String sendProducts(String count) {
    return 'Send (products: $count)';
  }

  @override
  String transferSentMsg(String number) {
    return '$number sent';
  }

  @override
  String get challanTotalCount => 'Total count';

  @override
  String get challanSentBy => 'Sent by';

  @override
  String get challanReceivedBy => 'Received by';

  @override
  String goodsComing(String count) {
    return 'Goods coming ($count)';
  }

  @override
  String goodsComingFrom(String shop, String number) {
    return '$number from $shop';
  }

  @override
  String get receivedToday => 'Received today';

  @override
  String get sentToday => 'Sent today';

  @override
  String receivedTodayCount(String count) {
    return 'Received today: $count';
  }

  @override
  String sentTodayCount(String count) {
    return 'Sent today: $count';
  }

  @override
  String get nothingToday => 'Nothing yet today';

  @override
  String get stockInShops => 'Stock in every shop';

  @override
  String get sendGoods => 'Send goods';

  @override
  String get buyGoods => 'Buy goods';

  @override
  String get thisShop => 'This shop';

  @override
  String get notInShop => 'Not in this shop';

  @override
  String get godown => 'Godown';

  @override
  String get godownToday => 'Godown · today';

  @override
  String get keepAsGodown => 'Run as a godown';

  @override
  String get keepAsGodownHint =>
      'Buys, keeps and sends goods. No sales or customers. Old sales stay.';

  @override
  String get movementTransferOut => 'Sent to a shop';

  @override
  String get movementTransferIn => 'From a shop';

  @override
  String get movementTransferBack => 'Back from a challan';

  @override
  String get movementAdjustIn => 'Stock added';

  @override
  String get movementAdjustOut => 'Stock reduced';

  @override
  String get movementMemoEdited => 'Memo edited';

  @override
  String get movementExchangeOut => 'Given in exchange';

  @override
  String get movementExchangeIn => 'Back from an exchange';

  @override
  String get movementWarrantyOut => 'Given under warranty';

  @override
  String get movementWarrantyIn => 'Came in under warranty';

  @override
  String get movementWarrantyCancel => 'Warranty claim cancelled';

  @override
  String get errTransferStock =>
      'Some products have less in stock than that. See the marked lines.';

  @override
  String get errGodownNoSales => 'A godown doesn\'t sell. Sell from a shop.';

  @override
  String get errTransferNotCancellable =>
      'This challan can\'t be cancelled any more.';

  @override
  String get errTransferNotOnTheWay =>
      'Nothing on this challan is on the way any more.';

  @override
  String get errTransferItemGone =>
      'A product on this challan was deleted in this shop. Add it again, then count it in.';

  @override
  String get errMoreThanSent => 'That\'s more than is on the way.';

  @override
  String errSerialsNotOnTheWay(String serials) {
    return 'Not on the way any more: $serials';
  }

  @override
  String errSerialsNotInStock(String serials) {
    return 'Not in stock here: $serials';
  }

  @override
  String errSerialOnTheWay(String serials) {
    return 'On the way to another shop: $serials';
  }

  @override
  String get roleBranchManager => 'Branch manager';

  @override
  String get pushToBranchesNew => 'Add to the branches too';

  @override
  String get pushToBranchesNewHelp =>
      'Every branch and godown gets it, with stock 0.';

  @override
  String get pushToBranchesEdit => 'Change in the branches too';

  @override
  String get pushToBranchesEditHelp =>
      'Name, code, prices, category, unit, VAT, photos and more go to every branch. Stock, cost and the low-stock alert stay each shop\'s own.';

  @override
  String branchPricesDiffered(String count) {
    return 'Branches with a different price: $count';
  }

  @override
  String get mainPriceWins =>
      'The main store\'s price will be set in every branch.';

  @override
  String get matchBranchPrices => 'Match prices in branches';

  @override
  String get matchBranchPricesShort =>
      'Products whose price differs, or that a branch lacks';

  @override
  String get matchBranchPricesHelp =>
      'Only products whose price differs in a branch, or that a branch doesn\'t have yet. Tick and send: the main store\'s price goes to every branch.';

  @override
  String get branchPricesMatch => 'Prices match in every branch';

  @override
  String get branchPricesMatchHelp =>
      'Every product has the main store\'s price in every branch.';

  @override
  String pushToBranchesCount(String count) {
    return 'Send $count to the branches';
  }

  @override
  String pushedToBranches(String updated, String created) {
    return '$updated changed, $created added in the branches';
  }

  @override
  String get wholesaleShort => 'Wholesale';

  @override
  String inStockCount(String count) {
    return '$count in stock';
  }

  @override
  String branchOwnItems(String count) {
    return 'Branches\' own products ($count)';
  }

  @override
  String get branchOwnItemsTitle => 'Branches\' own products';

  @override
  String get branchOwnItemsHelp =>
      'Products a branch added itself. Bring them into the main store\'s list and every other shop.';

  @override
  String get noBranchOwnItems => 'No branch has its own products';

  @override
  String get promoteToAllShops => 'Bring into the main store and all branches';

  @override
  String promoteJoins(String shop, String name) {
    return 'Joins $name in $shop';
  }

  @override
  String promoteMakes(String shops) {
    return 'Added new in: $shops';
  }

  @override
  String get promoteConfirm => 'Bring in';

  @override
  String promoted(String count) {
    return 'Now in every shop: $count';
  }

  @override
  String get peopleInShops => 'People in the shops';

  @override
  String get addPerson => 'Add a person';

  @override
  String get addPersonHelp =>
      'Their mobile number, the shops they work in, and their role in each.';

  @override
  String get invitedByMobile => 'Invited by mobile';

  @override
  String get pickAShop => 'Tick at least one shop';

  @override
  String get managerSeesCost => 'Manager sees cost prices';

  @override
  String get managerSeesCostHelp =>
      'Off: this shop\'s manager sees no cost or profit, except on purchase screens.';

  @override
  String get inOtherShops => 'In other branches';

  @override
  String get inStockHere => 'In stock there';

  @override
  String get collectAllDues => 'Take dues from all branches';

  @override
  String get collectAllDuesHelp =>
      'One payment pays this shop\'s due first, then each branch\'s.';

  @override
  String get collectAllDuesDrawer =>
      'Each shop records its own payment, in its own cash.';

  @override
  String moreThanAllDues(String amount) {
    return '$amount is more than all the dues and won\'t be taken';
  }

  @override
  String collectedAcross(String count) {
    return 'Shops with a payment recorded: $count';
  }

  @override
  String get branchClosed => 'Closed';

  @override
  String get closeBranch => 'Close branch';

  @override
  String get reopenBranch => 'Open again';

  @override
  String closeBranchTitle(String name) {
    return 'Close $name?';
  }

  @override
  String reopenBranchTitle(String name) {
    return 'Open $name again?';
  }

  @override
  String closeStockLine(String products, String quantity) {
    return 'Stock: $products products, $quantity in all';
  }

  @override
  String closeDuesLine(String count, String amount) {
    return 'Customers owe: $count, $amount';
  }

  @override
  String closePayablesLine(String count, String amount) {
    return 'Owed to suppliers: $count, $amount';
  }

  @override
  String get closeSendGoodsFirst =>
      'Better send its goods to another branch first.';

  @override
  String get closeBranchEffect =>
      'Its staff can\'t enter once it\'s closed; you can still look. Nothing is deleted.';

  @override
  String get errStoreClosed => 'This branch is closed.';

  @override
  String get moduleBatch => 'Batch numbers';

  @override
  String get moduleBatchDesc =>
      'Batch number per lot at purchase; the oldest goes first.';

  @override
  String get moduleExpiry => 'Expiry dates';

  @override
  String get moduleExpiryDesc =>
      'Expiry per lot, a Home warning 90 days ahead, and red on expired goods at the till.';

  @override
  String get moduleGeneric => 'Generic names';

  @override
  String get moduleGenericDesc =>
      'A medicine\'s generic name, searchable, with other brands of the same generic.';

  @override
  String get moduleShelf => 'Shelf';

  @override
  String get moduleShelfDesc =>
      'Where it sits (A-3), shown beside the name when selling and searching.';

  @override
  String get moduleLoose => 'Loose goods';

  @override
  String get moduleLooseDesc =>
      'Sell by taka, or 250 g / 500 g / 1 kg in one tap.';

  @override
  String get moduleQuickSale => 'Quick sale';

  @override
  String get moduleQuickSaleDesc =>
      'Buttons for the 3 best sellers on the sale page; long-press to pin.';

  @override
  String get moduleDailyPrice => 'Today\'s price';

  @override
  String get moduleDailyPriceDesc =>
      'Set today\'s prices on one page, with yesterday\'s beside each and the history.';

  @override
  String get tileExpiry => 'Expiry';

  @override
  String get tileGeneric => 'Generic';

  @override
  String expiringSoon(String count) {
    return 'Expiring soon ($count)';
  }

  @override
  String expiringWithExpired(String count, String expired) {
    return 'Expiring soon ($count) · $expired expired';
  }

  @override
  String get expiryTitle => 'Expiry';

  @override
  String get nothingExpiring => 'Nothing expires in the next 90 days';

  @override
  String get batch => 'Batch';

  @override
  String get noBatch => 'No batch';

  @override
  String expiredOn(String date) {
    return 'Expired $date';
  }

  @override
  String get batchesAndExpiry => 'Batches and expiry';

  @override
  String get expiryDate => 'Expiry date';

  @override
  String get expiredWarning => 'Expired: check before selling';

  @override
  String get genericName => 'Generic name';

  @override
  String get shelf => 'Shelf';

  @override
  String sameGeneric(String name) {
    return 'Same generic: $name';
  }

  @override
  String get noSameGeneric => 'No other medicine with this generic';

  @override
  String get looseSale => 'Loose';

  @override
  String get byTaka => 'By taka';

  @override
  String get byTakaShort => 'By taka';

  @override
  String looseQtyFor(String qty, String unit, String price) {
    return '$qty $unit at $price';
  }

  @override
  String get looseNeedsPrice => 'Set a price first';

  @override
  String get dailyPriceTitle => 'Today\'s price';

  @override
  String yesterdayPrice(String price) {
    return 'Yesterday $price';
  }

  @override
  String get today => 'Today';

  @override
  String savePricesCount(String count) {
    return 'Save prices ($count)';
  }

  @override
  String pricesSaved(String count) {
    return 'Prices changed: $count';
  }

  @override
  String get priceHistory => 'Price history';

  @override
  String get noPriceChanges => 'No changes yet';

  @override
  String get moduleChallan => 'Delivery challan';

  @override
  String get moduleChallanDesc =>
      'A challan for a memo\'s goods (vehicle, driver, address, no prices), and the lorry fare.';

  @override
  String get moduleSiteDue => 'Customer sites';

  @override
  String get moduleSiteDueDesc =>
      'A customer\'s building sites on memos and payments; dues and statements by site.';

  @override
  String get moduleEmi => 'Installments';

  @override
  String get moduleEmiDesc =>
      'Sell on daily, weekly or monthly installments: down payment, extra price, reminders, late ones first.';

  @override
  String get moduleBarcodeLabel => 'Barcode labels';

  @override
  String get moduleBarcodeLabelDesc =>
      'Print price labels with a barcode on an A4 sheet or a Bluetooth printer.';

  @override
  String get tileChallan => 'Challan';

  @override
  String get deliveryChallan => 'Delivery challan';

  @override
  String get vehicleNumber => 'Vehicle';

  @override
  String get driverName => 'Driver';

  @override
  String get driverPhone => 'Driver\'s phone';

  @override
  String get deliveryAddress => 'Delivery address';

  @override
  String get lorryFare => 'Lorry fare';

  @override
  String get farePaidByCustomer => 'Customer pays (on the memo)';

  @override
  String get farePaidByShop => 'Shop\'s expense';

  @override
  String fareRecorded(String amount, String who) {
    return 'Fare $amount: $who';
  }

  @override
  String get challanSaved => 'Challan saved';

  @override
  String get serviceChargeLine => 'Installment service charge';

  @override
  String get site => 'Site';

  @override
  String get sites => 'Sites';

  @override
  String get newSite => 'New site';

  @override
  String get siteName => 'Site name';

  @override
  String get noSites => 'No sites yet';

  @override
  String siteMemos(String count, String amount) {
    return 'Memos: $count · $amount';
  }

  @override
  String get noSiteMemos => 'No memos for this site yet';

  @override
  String get onInstallments => 'On installments';

  @override
  String get downPayment => 'Down payment';

  @override
  String get installmentMonths => 'How many installments';

  @override
  String firstInstallment(String date) {
    return 'First: $date';
  }

  @override
  String get serviceChargeOptional => 'Extra on installments (optional)';

  @override
  String get startInstallments => 'Start installments';

  @override
  String get installmentsStarted => 'Installments started';

  @override
  String get warnNoNid => 'The customer has no NID number';

  @override
  String get warnNoGuarantor => 'No guarantor';

  @override
  String get installments => 'Installments';

  @override
  String get noInstallments => 'No sales on installments';

  @override
  String installmentProgress(String paid, String months, String monthly) {
    return '$paid/$months paid · $monthly';
  }

  @override
  String lateAmount(String amount) {
    return '$amount late';
  }

  @override
  String nextOn(String date) {
    return 'Next $date';
  }

  @override
  String installmentLeft(String amount) {
    return '$amount left';
  }

  @override
  String get takeInstallment => 'Take installment';

  @override
  String get installmentTaken => 'Installment received';

  @override
  String get labelsTitle => 'Barcode labels';

  @override
  String get labelsHelp =>
      'Labels to print wait here, from everyone\'s phone in the shop. Printed together, many products fill a sheet and no paper is wasted.';

  @override
  String get labelsAddItem => 'Add a product';

  @override
  String get labelsPickItems => 'Tick the products';

  @override
  String labelsAddItems(String count) {
    return 'Add products ($count)';
  }

  @override
  String get labelsFromPurchase => 'From a purchase';

  @override
  String get labelsTyped => 'Type one';

  @override
  String get labelsTypedHelp =>
      'For something that is not in your product list';

  @override
  String get labelsCodeHint => 'Leave empty for a new barcode';

  @override
  String get labelsCodeBad => 'English letters and digits only, up to 40';

  @override
  String get labelsHowMany => 'How many labels';

  @override
  String labelForEach(String unit) {
    return 'Each $unit';
  }

  @override
  String labelsAdd(String count) {
    return 'Add to labels ($count)';
  }

  @override
  String labelsAdded(String count) {
    return '$count labels are waiting to be printed';
  }

  @override
  String get labelsOpen => 'See';

  @override
  String get labelsPrintNow => 'Print now';

  @override
  String get labelsAddHelp =>
      'Keep them and print all products together later, so no paper is wasted.';

  @override
  String get labelsNoPurchase => 'No purchased goods to label';

  @override
  String get labelsNoCode => 'No barcode yet';

  @override
  String get labelsCodeTooLong =>
      'May not scan at this size; pick a bigger label';

  @override
  String get labelsEmpty => 'No labels waiting';

  @override
  String get labelsEmptyBody =>
      'Add a product, or send them here after buying goods.';

  @override
  String get labelsEmptyList => 'Empty the list';

  @override
  String get labelsEmptyConfirm =>
      'Every waiting label goes, on everyone\'s phone. The products stay as they are.';

  @override
  String get labelsPrintedTitle => 'Did they print well?';

  @override
  String get labelsPrintedBody =>
      'If so, take them off the list. If not, leave them and print again.';

  @override
  String get labelsPaperSection => 'Label paper';

  @override
  String get labelsPaper => 'Label size';

  @override
  String labelsPaperA4(String count) {
    return 'A4, $count to a page';
  }

  @override
  String labelsPaperA4Small(String count) {
    return 'A4, $count to a page (small)';
  }

  @override
  String get labelsPaperCustom => 'A4, your own grid';

  @override
  String labelsPaperRoll(String size) {
    return 'Label printer roll, $size mm';
  }

  @override
  String get labelsColumns => 'Across';

  @override
  String get labelsRows => 'Down';

  @override
  String get labelsCutLines => 'Lines to cut along';

  @override
  String get labelsFrom => 'Start at place number';

  @override
  String get labelsShows => 'What a label shows';

  @override
  String get labelsShowShop => 'Shop name';

  @override
  String get labelsShowName => 'Product name';

  @override
  String get labelsShowVariant => 'Size and colour';

  @override
  String get labelsShowPrice => 'Price';

  @override
  String get labelsShowNumber => 'Number under the barcode';

  @override
  String get labelsShowDate => 'Date the goods came in';

  @override
  String labelsTotal(String count) {
    return '$count labels';
  }

  @override
  String labelsPages(String count) {
    return 'Pages: $count';
  }

  @override
  String labelsPlacesEmpty(String count) {
    return '$count places empty';
  }

  @override
  String get labelsNoneEmpty => 'no place empty';

  @override
  String get labelsFillPage => 'Fill the page';

  @override
  String get labelsPdf => 'Get the PDF';

  @override
  String get labelsPreview => 'The sheet as it will print';

  @override
  String get helpLabelsPaper =>
      'How many labels go on a page: 24 are big, 65 small. With ready-cut stickers, pick the number your sheet has.';

  @override
  String get helpLabelsCutLines =>
      'Light dashed lines round each label to cut along. Turn off on ready-cut stickers.';

  @override
  String get helpLabelsFrom =>
      'If the first stickers of the sheet are used, give the number of the first free place, counting left to right.';

  @override
  String get helpLabelsShowDate =>
      'Tells from the label when the goods came in, so older stock can be sold first.';

  @override
  String get helpLabelsShowNumber =>
      'Without a scanner the product can be found by typing this number.';

  @override
  String get labelsBluetooth => 'Label printer';

  @override
  String get smsReminder => 'SMS';

  @override
  String get setupStepItems => 'Add your products';

  @override
  String get setupStepSale => 'Make the first sale';

  @override
  String get setupStepStaff => 'Add a staff member';

  @override
  String get setupStepPrinter => 'Connect a printer';

  @override
  String get setupStepCredit => 'Sell on credit once';

  @override
  String get gotIt => 'Got it';

  @override
  String get tipPresets =>
      'Tick what your shop sells; set prices and stock later on each product.';

  @override
  String get tipItemForm =>
      'Only the name and the selling price are a must; stock and the rest can come later.';

  @override
  String get tipPurchaseForm =>
      'Pick the supplier, add what came in; stock goes up when you save.';

  @override
  String get tipPaymentForm =>
      'Pick the customer and the amount; it comes off their due.';

  @override
  String get tipExpenseForm =>
      'Rent, bills, tea: every taka spent here keeps the profit true.';

  @override
  String get tipPos =>
      'Type a name or scan a barcode, then take the money and save.';

  @override
  String get tipItems =>
      'Tap a product for its stock and history; + adds a new one.';

  @override
  String get tipSales =>
      'Every memo is here; tap one to print, share or take a return.';

  @override
  String get tipParties =>
      'Customers and suppliers with what each owes; tap to take money.';

  @override
  String get tipPurchases =>
      'Stock you bought; record each delivery so stock stays right.';

  @override
  String get tipExpenses => 'Money spent on the shop, by day and kind.';

  @override
  String get tipReports => 'Sales, profit and dues for any day or month.';

  @override
  String get tipPayments => 'Money taken from customers and paid to suppliers.';

  @override
  String get tipCashClose =>
      'Count the drawer at day\'s end; the app shows what should be there.';

  @override
  String get presetTitle => 'Ready-made list';

  @override
  String get presetHint =>
      'Popular products for your kind of shop. Tick to add; prices and stock you set later.';

  @override
  String get presetFromList => 'Add from ready-made list';

  @override
  String get presetAlreadyAdded => 'Already in your products';

  @override
  String presetAddCount(String count) {
    return 'Add products ($count)';
  }

  @override
  String presetAdded(String count) {
    return 'Products added: $count. Set their prices next.';
  }

  @override
  String get tickAll => 'Tick all';

  @override
  String get voiceSearch => 'Search by voice';

  @override
  String get voiceSpeakNow => 'Speak now…';

  @override
  String get voiceUnavailable => 'Voice search isn\'t available on this phone';

  @override
  String get voiceNotHeard =>
      'Couldn\'t hear you. Check that the app may use the microphone, then try again.';

  @override
  String get voiceTryAgain => 'Try again';

  @override
  String get loginNext => 'Next';

  @override
  String get passwordLabel => 'Password';

  @override
  String get enterPasswordTitle => 'Enter your password';

  @override
  String get signInButton => 'Sign in';

  @override
  String get useCodeInstead => 'Sign in with a code instead';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get errWrongPassword => 'Wrong password';

  @override
  String get errPasswordLocked =>
      'Too many wrong passwords. Sign in with a code, or try again in 15 minutes.';

  @override
  String get passwordMin8 => 'Use at least 8 characters';

  @override
  String get newPasswordLabel => 'New password';

  @override
  String get currentPasswordLabel => 'Current password';

  @override
  String get enterCurrentPassword => 'Enter your current password';

  @override
  String get setPasswordTitle => 'Set a password';

  @override
  String get setPasswordBody =>
      'Next time you can sign in with it, without waiting for a code.';

  @override
  String get changePasswordBody =>
      'Changing it signs you out on every other phone.';

  @override
  String get setPasswordLater => 'Later';

  @override
  String get changePasswordTitle => 'Change password';

  @override
  String get passwordSaved => 'Password saved';

  @override
  String get passwordChanged =>
      'Password changed. Other phones were signed out.';

  @override
  String get resetPasswordTitle => 'Set a new password';

  @override
  String get resetCodeLabel => 'Code';

  @override
  String get resetAndSignIn => 'Save and sign in';

  @override
  String get passwordNotSet => 'Not set';

  @override
  String get passwordIsSet => 'Set';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get sharePartiesTitle => 'Customers and suppliers';

  @override
  String get sharePartiesHelp =>
      'One list across the shops. Dues stay with the shop that sold or bought.';

  @override
  String get shareWithAll => 'All branches';

  @override
  String get shareWithMain => 'Main store only';

  @override
  String get shareOff => 'Off';

  @override
  String get featureSharedParties => 'Other branches\' customers and suppliers';

  @override
  String get featureSharedPartiesHint =>
      'People added in another shop of the group';

  @override
  String get rolePermTradeOnCredit => 'Sell and buy on credit';

  @override
  String get rolePermEditNamePhone => 'Change name and phone';

  @override
  String get feedback => 'Report a problem or idea';

  @override
  String get feedbackHint => 'Something wrong, or something you need';

  @override
  String get feedbackTypeBug => 'Problem';

  @override
  String get feedbackTypeFeature => 'Want something new';

  @override
  String get feedbackTypeOther => 'Something else';

  @override
  String get feedbackTitle => 'Title';

  @override
  String get feedbackTitleHint =>
      'In one line: what happened, or what you want';

  @override
  String get feedbackDescription => 'Details';

  @override
  String get feedbackDescriptionHint =>
      'What were you doing, what should have happened, and what happened instead?';

  @override
  String get feedbackPhotos => 'Screenshots (up to 3)';

  @override
  String get feedbackWhatGoes =>
      'Your name, phone number and the app\'s details go with it, so we can find the problem.';

  @override
  String get feedbackSend => 'Send';

  @override
  String feedbackSent(String number) {
    return 'Sent, thank you. Number #$number';
  }

  @override
  String get feedbackTitleTooShort => 'Write at least 5 letters';

  @override
  String get feedbackNeedsInternet =>
      'Sending needs the internet. What you wrote stays here; send it when you are online.';

  @override
  String get errFeedbackOff =>
      'Reports can\'t be sent right now. Try again later.';

  @override
  String get addMoreItems => 'Add more items';

  @override
  String get duplicateItem => 'Duplicate';

  @override
  String copyOfName(String name) {
    return '$name (copy)';
  }

  @override
  String copiedValue(String value) {
    return 'Copied: $value';
  }

  @override
  String advanceAvailable(String amount) {
    return 'Advance on account: $amount';
  }

  @override
  String get payFromAdvance => 'Pay this bill from the advance';

  @override
  String fromAdvanceHelp(String used, String left) {
    return '$used comes off the advance, $left stays';
  }

  @override
  String errNotEnoughAdvance(String amount) {
    return 'Only $amount of the advance can be used now. Try again.';
  }

  @override
  String get goodNoon => 'Good afternoon';

  @override
  String get goodNight => 'Good evening';

  @override
  String get halfAmount => 'Half';

  @override
  String get voiceInputSetting => 'Voice input';

  @override
  String get voiceInputSettingHint => 'Show the mic on search and name boxes';

  @override
  String get sameItemTitle => 'This item is already in your Items';

  @override
  String get sameItemHelp =>
      'Use it instead of a new one, so its stock and sales stay in one place.';

  @override
  String get useThisItem => 'Use this item';

  @override
  String get createAnyway => 'Create a new one anyway';

  @override
  String get newItemQuickSave =>
      'New item. Add its cost and it is saved to your Items too';

  @override
  String get saveAndAddToCart => 'Save and add to cart';

  @override
  String get saveWithMoreDetails => 'Save with more details';

  @override
  String get pressBackAgainToLeave => 'Press back again to leave';

  @override
  String invoiceFormatRemembered(String format) {
    return 'This phone will use $format from now on. Change it in App settings → Invoice format.';
  }

  @override
  String get memoDesign => 'Memo design';

  @override
  String get memoDesignHelp =>
      'How the memo looks on A5 and A4 paper. A receipt printer always prints the receipt.';

  @override
  String get memoDesignRecommended => 'For your kind of shop';

  @override
  String get memoDesignOffline =>
      'Connect to the internet to see the other designs.';

  @override
  String get memoPreview => 'See the memo';

  @override
  String get memoPreviewHelp =>
      'A sample sale with your settings as they are now, saved or not.';

  @override
  String get memoPreviewCustomer => 'Karim Mia';

  @override
  String get memoPreviewAddress => 'Station Road';

  @override
  String get memoPreviewItem1 => 'Samsung Galaxy A15 (8/256)';

  @override
  String get memoPreviewItem2 => '33W charger';

  @override
  String get memoPreviewItem3 => 'Ceiling fan 56\"';

  @override
  String get memoPreviewWarranty => '1 year';

  @override
  String get memoLanguage => 'Memo language';

  @override
  String get memoLanguageApp => 'The printing phone\'s app language';

  @override
  String get memoLanguageHelp =>
      'Only the memo\'s own words, dates and amounts change. Names, products and numbers print as they were typed.';

  @override
  String get memoInk => 'Ink colour';

  @override
  String get memoInkTemplate => 'The design\'s own';

  @override
  String get memoInkCustom => 'Own colour code';

  @override
  String get memoInkInvalid => 'Use a colour code like #1D4F91';

  @override
  String get memoInkHelp =>
      'A dark ink prints well on black-and-white printers too.';

  @override
  String get memoHeaderSection => 'Memo heading';

  @override
  String get memoHeaderHelp =>
      'What prints above the items. A box left empty prints nothing.';

  @override
  String get memoTopLine => 'Line above the name';

  @override
  String get memoTopLineHint => 'e.g. Bismillahir Rahmanir Rahim';

  @override
  String get memoProprietor => 'Proprietor';

  @override
  String get memoTagline => 'What the shop sells';

  @override
  String get memoTaglineHint => 'e.g. TV, fridge, AC and all electric goods';

  @override
  String get memoLineBreakHelp =>
      'Press Enter in these two boxes where the memo should start a new line.';

  @override
  String get memoHeadFirst => 'Which goes on top';

  @override
  String get memoGoods => 'What you sell, in pictures';

  @override
  String get memoGoodsHelp =>
      'Small pictures with names, printed in one row under your name and address, in the memo\'s own ink. Change a name, or drag by the arrows on the right to reorder. Not printed on a receipt printer.';

  @override
  String get memoGoodsPick => 'Choose pictures';

  @override
  String memoGoodsCount(String count, String max) {
    return '$count of $max';
  }

  @override
  String memoGoodsFull(String max) {
    return 'You can have up to $max. Take one off to add another.';
  }

  @override
  String get memoGoodsNone => 'No picture by that name';

  @override
  String get memoPhones => 'Numbers on the memo';

  @override
  String get memoPhonesHelp =>
      'Tick what each number has; its logos print beside it.';

  @override
  String get memoAddPhone => 'Add a number';

  @override
  String get memoFacebook => 'Facebook page';

  @override
  String get memoFacebookHint => 'facebook.com/yourshop';

  @override
  String get memoWebsite => 'Website';

  @override
  String get showContactIconsLabel => 'Logos beside the numbers';

  @override
  String get showVerifyQrLabel => 'QR to check the memo';

  @override
  String get showVerifyQrHelp =>
      'The customer scans it to see the memo is real.';

  @override
  String get showPaidStampHelp => 'A light watermark behind the new designs.';

  @override
  String get adminTemplates => 'Memo templates';

  @override
  String get adminTemplatesHelp => 'Designs shops can pick, by kind of shop';

  @override
  String get adminTemplateUpload => 'Upload a template';

  @override
  String get adminTemplateBuiltIn => 'Built in';

  @override
  String get adminTemplateUploaded => 'Uploaded';

  @override
  String get adminTemplateHidden => 'Hidden';

  @override
  String adminTemplateStoresUsing(String count) {
    return '$count shops use it';
  }

  @override
  String get adminTemplateShopTypes => 'Kinds of shop that see it';

  @override
  String get adminTemplateDefaultFor =>
      'New shops of these kinds start with it';

  @override
  String get adminTemplateDefaultHelp =>
      'Each kind has one; ticking it here takes it from the other template. Shops that exist keep their design.';

  @override
  String get adminTemplateHide => 'Hide from shops';

  @override
  String get adminTemplateHideHelp =>
      'Not offered any more; shops already using it keep it.';

  @override
  String get adminTemplateFile => 'Template file';

  @override
  String get adminTemplateFileHelp =>
      'Paste the file\'s text. The format: docs/mobile-api/INVOICE_TEMPLATES.md in the server.';

  @override
  String get adminTemplatePaste => 'Paste';

  @override
  String get adminTemplateCheck => 'Check and preview';

  @override
  String get adminTemplateNotJson =>
      'This isn\'t a template file (it doesn\'t read as JSON).';

  @override
  String get adminTemplateNotDrawable =>
      'This app can\'t draw every part of this file: check the blocks and styles, or update the app.';

  @override
  String get adminTemplateReplace => 'Replace the file';

  @override
  String get adminTemplateReplaceHelp =>
      'Every shop using it prints the new version.';

  @override
  String get adminTemplateUploaded1 => 'Template uploaded';

  @override
  String get keyboardShortcuts => 'Keyboard shortcuts';

  @override
  String get shortcutSave => 'Save (the page\'s main button)';

  @override
  String get shortcutBack => 'Back from a page';

  @override
  String get shortcutHelp => 'This list';

  @override
  String get memoLogoSection => 'Logo';

  @override
  String get memoLogoHelp =>
      'The shop\'s logo on every memo. Changing it here changes the shop\'s logo too.';

  @override
  String get memoShowLogo => 'Show the logo on memos';

  @override
  String get memoLogoPosition => 'Where the logo sits';

  @override
  String get memoLogoLeft => 'Left';

  @override
  String get memoLogoCenter => 'Above the name';

  @override
  String get memoLogoRight => 'Right';

  @override
  String get memoLivePreviewHint =>
      'A sample sale with your settings as they are now. Tap it to see it full size.';

  @override
  String get roleLowStockAlerts => 'Low-stock alerts';

  @override
  String get roleLowStockAlertsHelp =>
      'Told when an item falls to its reorder level. The owner always is.';

  @override
  String get lowStockDelayTitle => 'Tell me about low stock after';

  @override
  String buyShortItems(String count) {
    return 'Buy these items ($count)';
  }

  @override
  String advanceGoesBack(String amount) {
    return '$amount paid from the advance goes back to the advance.';
  }

  @override
  String get paidFromAdvanceLabel => 'Paid from the advance';

  @override
  String get loginTagline => 'Your whole shop in one place';

  @override
  String get shopTypePaddy => 'Paddy & rice';

  @override
  String get shopTypePaddyExamples =>
      'Buying and selling paddy and rice, by the maund and kilo';

  @override
  String get paddyKg => 'kg';

  @override
  String paddyMaundKg(String maunds, String kg) {
    return '$maunds maund $kg kg';
  }

  @override
  String paddyMaundsOnly(String maunds) {
    return '$maunds maund';
  }

  @override
  String paddyKgOnly(String kg) {
    return '$kg kg';
  }

  @override
  String get paddyWeighTitle => 'Weight and rate';

  @override
  String get paddyGrossWeight => 'Gross weight';

  @override
  String get paddyBags => 'Bags';

  @override
  String get paddyBagDeduct => 'Off per bag';

  @override
  String get paddyMaundDeduct => 'Off per maund (dholta)';

  @override
  String get paddyPercentDeduct => 'Off by percent';

  @override
  String get paddyRatePerMaund => 'Rate per maund';

  @override
  String get paddyDeduction => 'Deducted';

  @override
  String get paddyNetWeight => 'Net weight';

  @override
  String get paddyAmount => 'Amount';

  @override
  String paddyDeductBags(String kg) {
    return 'bags $kg';
  }

  @override
  String paddyDeductMaund(String kg) {
    return 'dholta $kg';
  }

  @override
  String paddyDeductPercent(String kg) {
    return 'percent $kg';
  }

  @override
  String paddyBagsCount(String count) {
    return '$count bags';
  }

  @override
  String get paddyAddWeight => 'Add the weight';

  @override
  String get paddyNothingLeft => 'Nothing is left of the weight after the cuts';

  @override
  String get duePaidQuestion => 'Did the money come?';

  @override
  String duePaidFull(String amount) {
    return 'Got $amount';
  }

  @override
  String get duePaidPart => 'Got part of it';

  @override
  String get dueNewDate => 'No, a new date';

  @override
  String get dueNewDateTitle => 'New payment date';

  @override
  String get dueNewDateSaved => 'New date saved';

  @override
  String get dueNewDateSms => 'Text the customer on that day';

  @override
  String get dueNewDatePast => 'Pick a time that is still to come';

  @override
  String get buySms => 'Buy SMS';

  @override
  String get installmentSwitch => 'On installments';

  @override
  String get installmentSwitchHelp => 'The rest is paid a part at a time';

  @override
  String installmentCountRange(String max) {
    return 'Between 1 and $max installments';
  }

  @override
  String get itemEmiAllowed => 'Can be sold on installments';

  @override
  String get itemEmiAllowedHelp => 'Installments are offered when you sell it';

  @override
  String get installmentsLate => 'Late';

  @override
  String get noInstallmentsToday => 'No installments today';

  @override
  String get noInstallmentsLate => 'Nobody is late';

  @override
  String takeAmount(String amount) {
    return 'Took $amount';
  }

  @override
  String get takeOther => 'Other amount';

  @override
  String installmentEachDay(String amount) {
    return '$amount a day';
  }

  @override
  String installmentEachWeek(String amount) {
    return '$amount a week';
  }

  @override
  String installmentEachMonth(String amount) {
    return '$amount a month';
  }

  @override
  String get installmentCard => 'Installment card';

  @override
  String installmentPaidOn(String date) {
    return 'Paid $date';
  }

  @override
  String installmentPartPaid(String amount) {
    return '$amount paid';
  }

  @override
  String get installmentPaidOff => 'Paid off';

  @override
  String get installmentClosed => 'Closed';

  @override
  String get smsEventInstallment => 'Installment reminder';

  @override
  String get smsEventInstallmentHelp =>
      'Goes by itself the day before an installment, and again if it is missed';

  @override
  String get featureMemoTemplates => 'Choice of memo designs';

  @override
  String get featureMemoDesign => 'Your own memo style, without our line';

  @override
  String get featureDueAutoSms =>
      'Automatic SMS to the customer on the promised day';

  @override
  String get featureLowStockSoon => 'Low-stock alerts within minutes';

  @override
  String get featureDailyReport => 'Daily report notification';

  @override
  String get memoMadeWithTitle => 'Line at the memo\'s foot';

  @override
  String get lowStockNightly => 'Once a day, at night';

  @override
  String get smsSaleWithDateNow =>
      'Tells them the total, what is left and the day they promised, now';

  @override
  String installmentLast(String amount) {
    return 'the last one $amount';
  }

  @override
  String get addSecondUnit => 'Secondary unit (1 box = 12 pcs)';

  @override
  String get pickUnitFirst => 'Pick the first unit above';

  @override
  String setupStepsLeft(String count) {
    return 'Steps left: $count';
  }

  @override
  String setupStepsDone(String done, String total) {
    return '$done of $total';
  }

  @override
  String get moduleGroupItems => 'Items and stock';

  @override
  String get moduleGroupMoney => 'Money and expenses';

  @override
  String get moduleGroupTeam => 'Team and bigger shops';

  @override
  String get findFeature => 'Find a feature: installments, expiry…';

  @override
  String noFeatureMatches(String query) {
    return 'No feature matches \"$query\"';
  }

  @override
  String get whatYouCanDo => 'What you can do';

  @override
  String get whatYouCanDoHint => 'Every feature in one line, one tap to open';

  @override
  String get searchPages => 'Pages and features';

  @override
  String get openFeature => 'Open';

  @override
  String get turnOnFeature => 'Turn on';

  @override
  String get featureOff => 'Off';

  @override
  String get featNewSale => 'Make a memo, take the money, print or send it';

  @override
  String get featMemos => 'Every memo: see, print, fix or cancel it';

  @override
  String get featSalesReturns =>
      'A customer brings goods back: stock and money are put right';

  @override
  String get featPriceChecker => 'Scan a barcode to see its price';

  @override
  String get featNewItem =>
      'A name and a price will do; unit, photo and barcode can wait';

  @override
  String get featPresets =>
      'Tick the goods your kind of shop sells and add them together';

  @override
  String get featStock => 'How much of each item you have';

  @override
  String get featRestockTitle => 'Running low';

  @override
  String get featRestock => 'What is running out, and buying it from here';

  @override
  String get featPurchase =>
      'Buying adds to stock; what you owe goes to the supplier';

  @override
  String get featPurchaseReturns => 'Goods you send back to a supplier';

  @override
  String get featTransfers => 'Goods from one branch to another';

  @override
  String get featCategories => 'Sort your items into groups';

  @override
  String get featUnits => 'Piece, box, kilo: make your own units';

  @override
  String get featPayments => 'Take money from customers, pay suppliers';

  @override
  String get featExpenses => 'Rent, bills, tea: where the money went';

  @override
  String get featCashClose => 'Count the drawer at the end of the day';

  @override
  String get featReports => 'How much you sold and made, and what sells most';

  @override
  String get featAllShops => 'Every branch on one page';

  @override
  String get featKhata => 'Who owes you, and whom you owe';

  @override
  String get featSms => 'Tell customers about sales, dues and dates by SMS';

  @override
  String get featLeaves => 'Staff ask for leave, you approve it';

  @override
  String get featMemoSettings =>
      'The memo\'s design, logo, language and paper size';

  @override
  String get featPrinter =>
      'Pair a Bluetooth printer, print by itself after a sale';

  @override
  String get featMembers => 'Let staff into the shop with their own number';

  @override
  String get featPlan => 'What each plan has, and buying SMS';

  @override
  String profitPer100(String amount) {
    return '$amount taka in every 100';
  }

  @override
  String get stillToCollect => 'Still to collect';

  @override
  String get moreFigures => 'More figures';

  @override
  String get priceFor => 'Price is for one';

  @override
  String equalsPerUnit(String price, String unit) {
    return '= $price per $unit';
  }

  @override
  String get installmentOver => 'Paid off in';

  @override
  String get installmentHowOften => 'An installment every';

  @override
  String monthsCount(String count) {
    return '$count months';
  }

  @override
  String get oneMonth => '1 month';

  @override
  String yearsCount(String count) {
    return '$count years';
  }

  @override
  String get oneYear => '1 year';

  @override
  String everyNDays(String days) {
    return 'Every $days days';
  }

  @override
  String installmentEachN(String amount, String days) {
    return '$amount every $days days';
  }

  @override
  String installmentSum(String count, String each) {
    return '$count installments × $each';
  }

  @override
  String installmentLastDay(String date) {
    return 'last one on $date';
  }

  @override
  String installmentTotal(String total) {
    return '$total in all';
  }

  @override
  String installmentTotalMore(String total, String extra) {
    return '$total in all, $extra more than cash';
  }

  @override
  String get installmentSettingsTitle => 'Installment settings';

  @override
  String get installmentSettingsHint => 'How often, and over how long';

  @override
  String get installmentKindsHelp =>
      'The ones that are on are offered when you sell on installments. Plans already running do not change.';

  @override
  String get installmentAddKind => 'Add your own';

  @override
  String get installmentAddKindHelp =>
      'How many days apart? 10 or 15, for example.';

  @override
  String get installmentDaysLabel => 'Days between installments';

  @override
  String installmentDaysRange(String min, String max) {
    return 'Between $min and $max days';
  }

  @override
  String get installmentKindTaken => 'That one is already in the list';

  @override
  String get installmentKeepOne => 'Keep at least one on';

  @override
  String get installmentMonthsHelp =>
      'Pick one of these when selling, and how many installments and how much each is worked out for you.';

  @override
  String get installmentReminderRow => 'SMS to remind them of an installment';

  @override
  String get installmentOther => 'Other';

  @override
  String get smsEventSaleInstallment => 'Sale on installments';

  @override
  String get smsPlaceholderPayDate => 'Pay date';

  @override
  String get smsPlaceholderCount => 'Installments left';

  @override
  String get smsPlaceholderEach => 'Installment amount';

  @override
  String get navPurchases => 'Purchases';

  @override
  String get payCustomer => 'Pay the customer';

  @override
  String owedToCustomer(String amount) {
    return '$amount will be owed to the customer';
  }

  @override
  String changeBackFromCustomer(String amount) {
    return '$amount back from the customer';
  }

  @override
  String get tapToChooseSupplier => 'Tap to choose a supplier';

  @override
  String get homeTilesTitle => 'Arrange Home\'s buttons';

  @override
  String get homeTilesHint => 'Which ones show, and in what order';

  @override
  String get homeTilesHelp =>
      'Hold a button and drag it to its place. Nobody else\'s Home changes.';

  @override
  String get homeTilesHelpMouse =>
      'Drag a button to its place. Nobody else\'s Home changes.';

  @override
  String homeTilesLeft(String count, String left) {
    return '$count on Home, room for $left more';
  }

  @override
  String homeTilesFull(String count) {
    return '$count is the most Home holds. Take one off to add another.';
  }

  @override
  String get homeTilesReset => 'Reset';

  @override
  String get homeTilesMove => 'Move';

  @override
  String get homeTilesKeepOne => 'Keep at least one button';

  @override
  String get billPartiesTitle => 'Whose list opens first';

  @override
  String get billPartiesHint =>
      'Either can be picked while selling or buying, from the switch at the top. This is only where it starts.';

  @override
  String get billPartySale => 'On a new sale';

  @override
  String get billPartyPurchase => 'On a new purchase';

  @override
  String get findSettingOrFeature => 'Find a setting or a feature';

  @override
  String noSettingOrFeature(String query) {
    return 'No setting or feature called \"$query\"';
  }

  @override
  String get foundSetting => 'Setting';

  @override
  String get foundFeature => 'Feature';

  @override
  String get helpAppLock =>
      'Opening the app needs a PIN or a fingerprint, so nobody else holding your phone can see the shop\'s accounts.';

  @override
  String get helpHideCost =>
      'Cost prices and profit stay out of sight on this phone. Useful when a customer can see your screen. Other phones are not affected.';

  @override
  String get helpAppearance =>
      'Choose whether the app is light or dark. \"System\" follows your phone. Dark is easier on the eyes at night.';

  @override
  String get helpLanguage =>
      'Whether the app itself reads in Bangla or English, on this phone only. Memos and SMS have their own language settings.';

  @override
  String get helpInvoiceFormat =>
      'The size a memo is printed or shared in from this phone: A4, A5 or a receipt roll. \"Ask every time\" lets you pick each time.';

  @override
  String get helpBeepOnScan =>
      'Plays a short sound when a barcode or serial is read, so you know it worked without looking at the screen.';

  @override
  String get helpVibrateOnScan =>
      'The phone buzzes when a barcode is read. Handy in a noisy shop.';

  @override
  String get helpAutoZoomOnScan =>
      'The camera zooms in and out by itself to read a small or far barcode, so you need not move the phone.';

  @override
  String get helpVoiceInputSetting =>
      'Shows a mic button in search and name boxes. Say it instead of typing it.';

  @override
  String get helpSyncCatalogNow =>
      'Brings the latest list of products to this phone now. Press it when someone changed an item or a price and it does not show here yet.';

  @override
  String get helpUpdateCheck =>
      'Looks for a newer version of the app and lets you get it here. Updating never removes your data.';

  @override
  String get helpHomeTilesTitle =>
      'Choose which buttons Home shows and in what order. Put what you use most first. Changes this phone only.';

  @override
  String get helpBluetoothPrinter =>
      'Pair a Bluetooth receipt printer once, and memos print with one tap after a sale.';

  @override
  String get helpPrinterAutoPrint =>
      'A copy prints by itself as soon as a sale is saved. Turn it on if every customer gets a memo.';

  @override
  String get helpName =>
      'Your name. Others in the shop see it on the memos and entries you make.';

  @override
  String get helpMobileNumber =>
      'The number you sign in with. Changing it sends a code to the new number to check it.';

  @override
  String get helpPasswordLabel =>
      'Lets you sign in with a password instead of waiting for a code. Never share it.';

  @override
  String get helpSignedInDevices =>
      'Every phone and computer your account is open on. If you lose a phone or see one you do not know, sign it out here.';

  @override
  String get helpEmail =>
      'An email address, for sending memos and statements and for getting in touch.';

  @override
  String get helpBillPartiesTitle =>
      'Whose list opens first on a new sale or purchase: customers or suppliers. Put first the ones you deal with most. The switch at the top of the bill picks the other at any time.';

  @override
  String get helpPartyFieldFatherName =>
      'A box for the father\'s name. It tells apart people who share a name.';

  @override
  String get helpPartyFieldNid =>
      'The national ID number. Worth keeping before you sell on credit or installments. Only the owner sees the whole number.';

  @override
  String get helpPartyFieldNidPhoto =>
      'Photos of both sides of the national ID. They are private; only the owner can open them.';

  @override
  String get helpPartyFieldGuarantor =>
      'The person to turn to if the customer does not pay: their name and mobile. Useful for large dues and installments.';

  @override
  String get helpPartyFieldOtherPapers =>
      'A place for agreements, cheque photos and other papers. They are private; only the owner can open them.';

  @override
  String get helpInstallmentHowOften =>
      'How often a customer pays: daily, weekly, monthly or every so many days of your own. The ones that are on are offered when you sell.';

  @override
  String get helpInstallmentOver =>
      'Over how many months the whole amount is paid. Pick one when selling and the app works out how many installments and how much each.';

  @override
  String get helpSerialNumberTracking =>
      'Keeps each piece\'s own serial or IMEI, so you can find later which one went to whom and when. For phones, fridges, TVs and the like.';

  @override
  String get helpMrp =>
      'A box for the price printed on the pack. When you sell below it, the customer sees what they save.';

  @override
  String get helpWholesalePrice =>
      'Keeps a wholesale price beside the retail one, and from how many it applies. Turn it on if you sell cheaper in bulk.';

  @override
  String get helpTaxRate =>
      'A box to note an item\'s VAT or tax rate. It is only a note; it is not added to the bill by itself.';

  @override
  String get helpDescription =>
      'A box for a few words about an item: model, size, what it is made of. Leave it off to keep the form short.';

  @override
  String get helpCategory =>
      'Groups items, such as rice, oil and soap. It makes a long list easier to search and shows what each group sells.';

  @override
  String get helpEnableWarranty =>
      'The app remembers how long each thing you sold is covered, and follows it when it comes back for service. For electronics shops.';

  @override
  String get helpPrintWarrantyOnInvoice =>
      'Prints how long the warranty is and when it ends under the item on the memo, so no separate card is needed.';

  @override
  String get helpMemoDesign =>
      'Pick how your memo looks from the ready designs made for your kind of shop.';

  @override
  String get helpMemoInk =>
      'The colour of the memo\'s lines and headings. Match it to your signboard or pad.';

  @override
  String get helpMemoLanguage =>
      'Whether memos print in Bangla or English. The app\'s own language does not change.';

  @override
  String get helpInvoicePaper =>
      'The paper a memo prints on: A4, A5 or a receipt roll. Pick what is in your printer, or the text is cut off or comes out small.';

  @override
  String get helpInvoiceDocumentName =>
      'What the top of the memo is called, such as memo, bill or invoice.';

  @override
  String get helpMemoHeadFirst =>
      'Whether \"What the shop sells\" or the address prints first in the memo\'s heading. The memo above shows it at once.';

  @override
  String get helpMemoGoods =>
      'Prints small pictures of what you sell in the memo\'s heading, such as a router, a mobile or a fan, like a printed memo pad. Customers see at a glance what the shop has.';

  @override
  String get helpMemoShowLogo =>
      'Prints your logo at the top of the memo, so customers remember the shop.';

  @override
  String get helpShowContactIconsLabel =>
      'Small marks beside your numbers (phone, WhatsApp, bKash), so a customer sees at a glance which is which.';

  @override
  String get helpShowCustomerPhoneLabel =>
      'Prints the customer\'s mobile number under their name, so you can reach them from the memo.';

  @override
  String get helpShowCustomerAddressLabel =>
      'Prints the customer\'s address on the memo. Useful when you deliver.';

  @override
  String get helpShowInvoiceBarcode =>
      'Puts a barcode on the memo. Scan it when the customer comes back and that sale opens, ready for a return or exchange.';

  @override
  String get helpShowVerifyQrLabel =>
      'Puts a QR on the memo. A customer scans it to see whether the memo is genuine, which stops forged ones.';

  @override
  String get helpShowAmountInWordsLabel =>
      'Writes the total in words as well as figures, so nobody can alter the figure later.';

  @override
  String get helpShowPaidStamp =>
      'A light \"Paid\" or \"Due\" stamp behind the memo, so it is clear at a glance whether it was paid.';

  @override
  String get helpShowSignatureLines =>
      'Leaves room at the bottom for the seller and the buyer to sign. Good proof for credit and large sales.';

  @override
  String get helpShowTotalQuantityLabel =>
      'Prints how many pieces went in all, which makes counting the goods easy.';

  @override
  String get helpInvoiceTermsLabel =>
      'Your shop\'s rules, such as \"Exchange within 7 days\". Printed at the bottom of every memo.';

  @override
  String get helpInvoiceFooterLabel =>
      'A short line at the very end of the memo, such as \"Thank you, come again\".';

  @override
  String get helpSmsEnabledLabel =>
      'The main switch for texting customers. Off, the shop sends none, whatever the switches below say.';

  @override
  String get helpSmsDefaultLanguage =>
      'The language customers are texted in. A Bangla SMS holds fewer letters, so a long one can cost two.';

  @override
  String get helpSmsEventDueReminder =>
      'Lets you text someone who owes you, from their page, with one tap.';

  @override
  String get helpSmsEventSaleDue =>
      'After a sale on credit or installments, tells the customer the total, what they paid and what is left, with the next installment\'s date if there is one.';

  @override
  String get helpSmsEventSalePaid =>
      'Offers a receipt by SMS when a customer pays in full. Each one costs an SMS.';

  @override
  String get helpSmsEventDueToday =>
      'Texts the customer by itself on the day they promised to pay. Once for each bill.';

  @override
  String get helpSmsEventPayment =>
      'After you take money, offers to text the customer how much you received and what is left.';

  @override
  String get helpSmsEventInstallment =>
      'Reminds the customer by itself the day before an installment, and again if they miss it, so you need not call.';

  @override
  String get helpNotificationsPushToggle =>
      'Important news reaches this phone even when the app is closed. Off, it shows only under the bell in the app.';

  @override
  String get helpNotifKindPaymentReminder =>
      'Reminds you whose payment or installment is due today.';

  @override
  String get helpNotifKindPaymentReceived =>
      'Tells you when someone in the shop takes a payment, even if you are not there.';

  @override
  String get helpNotifKindLowStock =>
      'Tells you when an item is running out, in time to order more.';

  @override
  String get helpNotifKindDailyReport =>
      'A short summary of the day\'s sales and money, at the end of each day.';

  @override
  String get helpNotifKindWeeklyReport =>
      'A short summary of the week\'s sales and money.';

  @override
  String get helpNotifKindMonthlyReport =>
      'A short summary of the month\'s sales and money.';

  @override
  String get helpNotifKindWarranty =>
      'News of things sent for service: what is back and what is still waiting.';

  @override
  String get helpLowStockDelayTitle =>
      'Waits this many minutes after an item runs low before telling you, so stock you are just adding raises no alarm.';

  @override
  String get helpNotificationsQuietToggle =>
      'Keeps the phone silent at night, or in the hours you set. News of a payment still comes.';

  @override
  String get helpModuleSerial =>
      'Buy and sell phones, TVs and fridges one by one by IMEI or serial. Enter a number to see who has it and whether it is under warranty.';

  @override
  String get helpModuleWarranty =>
      'When each warranty ends and where a returned item is now, in one place.';

  @override
  String get helpModuleMrp =>
      'Keeps the price printed on the pack apart, so the discount shows. For pharmacies and groceries.';

  @override
  String get helpModuleVariants =>
      'Counts each colour, size or model of a product apart, such as how many red shirts in M. For clothes and shoes.';

  @override
  String get helpModulePhotoSearch =>
      'Forgot the name? Take a photo and the app finds the product. The product needs a picture first.';

  @override
  String get helpModuleDualUnit =>
      'Buy and sell one product in two units, such as box and piece or maund and kilo. Buy a box, sell pieces, and the stock works itself out.';

  @override
  String get helpModuleShopLoan =>
      'Keeps the loans you took for the shop from a bank, an NGO or a person, and reminds you when each instalment is due.';

  @override
  String get helpModuleSalary =>
      'Staff salaries, advances and leave. At month end you see what each is owed.';

  @override
  String get helpModuleOnlineStore =>
      'Shows your products online and takes orders from there. For a shop with its own website.';

  @override
  String get helpModuleApiKeys =>
      'A key that lets your website or other software read the shop\'s data. Leave it off unless a developer asks for it.';

  @override
  String get helpModuleCustomRoles =>
      'Decides what each staff member may see and do, such as who cannot see cost prices. For shops with more people.';

  @override
  String get helpModuleBatch =>
      'Notes the batch number of each lot you buy and sells the oldest first. If a medicine is recalled you can find the batch.';

  @override
  String get helpModuleExpiry =>
      'Keep expiry dates and Home warns you 90 days ahead; expired goods show red when you sell.';

  @override
  String get helpModuleGeneric =>
      'Keeps a medicine\'s generic name. When one brand is out, it shows the others with the same generic.';

  @override
  String get helpModuleShelf =>
      'Notes which shelf an item is on, such as A-3, so even a new helper finds it.';

  @override
  String get helpModuleLoose =>
      'Sell rice, lentils and sugar by weight or by taka. Enter \"50 taka of sugar\" and the app works out the grams.';

  @override
  String get helpModuleQuickSale =>
      'Puts your 3 best sellers on the sale page as buttons; one tap adds one to the bill. Hold one to keep it there.';

  @override
  String get helpModuleDailyPrice =>
      'Sets today\'s sale prices on one page for goods whose price moves daily: rod, cement, paddy and rice.';

  @override
  String get helpModuleChallan =>
      'Prints a delivery challan without prices, with the vehicle and driver, and keeps the lorry fare.';

  @override
  String get helpModuleSiteDue =>
      'When one customer takes goods to several sites, shows what is due for each. For working with contractors.';

  @override
  String get helpModuleEmi =>
      'Take part now and the rest in daily, weekly or monthly installments. The app tells you whose is due and who missed one.';

  @override
  String get helpModuleBarcodeLabel =>
      'Prints labels with the name, price and barcode to stick on your goods. Scan them later to add to a bill.';

  @override
  String get whatIsThis => 'What is this?';

  @override
  String get contactsTitle => 'From the phone\'s contacts';

  @override
  String get contactsRefused =>
      'The app may not see your contacts. Allow it in the phone\'s settings, or type the number.';

  @override
  String contactsNobody(String name) {
    return 'Nobody called \"$name\" in your contacts. Everyone is below:';
  }

  @override
  String get contactsEmpty => 'No contacts on this phone';

  @override
  String switchToUnit(String unit) {
    return 'Switch to $unit';
  }

  @override
  String get serviceCharge => 'Service charge';

  @override
  String get serviceChargeHelp =>
      'You can change it when selling. Left empty, you type it then.';

  @override
  String get serviceNameHint => 'Such as TV repair, labour, transport';

  @override
  String get servicesTotal => 'From services in all';

  @override
  String serviceTimes(String count) {
    return '$count times';
  }

  @override
  String get addPurchaseItem => 'Add purchased item';

  @override
  String get serviceHistory => 'Sales of this service';

  @override
  String get serviceChargeNeeded => 'Type the charge, or 0 if it is free';

  @override
  String get typeServiceCharge => 'Type the charge';

  @override
  String get forTheCustomer => 'For the customer';

  @override
  String get toSendToSupplier => 'To send to the supplier';

  @override
  String get nobodyWaiting => 'No customer is waiting';

  @override
  String get nobodyWaitingHint =>
      'When something comes back, scan it or find its memo above.';

  @override
  String get noUnitsToSend => 'Nothing to send';

  @override
  String get noUnitsToSendHint =>
      'When you replace an item from stock, the faulty one comes here by itself.';

  @override
  String get nothingAtSuppliers => 'Nothing is at a supplier';

  @override
  String get claimGoodsIn => 'The goods are in';

  @override
  String get claimRepairToday => 'Taken for repair today';

  @override
  String claimRepairDays(String count) {
    return 'In repair for $count days';
  }

  @override
  String get claimWaitsForStock => 'Not in stock, give it when it comes';

  @override
  String get claimUndecided => 'Taken in, not decided yet';

  @override
  String promisedBy(String date) {
    return 'promised $date';
  }

  @override
  String get giveToCustomer => 'Hand it to the customer';

  @override
  String get decideNow => 'Decide what to do';

  @override
  String get checkWarranty => 'Check a warranty';

  @override
  String get underWarranty => 'Under warranty';

  @override
  String warrantyDaysLeft(String count) {
    return '$count days left';
  }

  @override
  String get warrantyLastDay => 'Today is the last day';

  @override
  String get warrantyOver => 'Warranty is over';

  @override
  String warrantyEndedAgo(String count) {
    return 'It ended $count days ago';
  }

  @override
  String get boughtOn => 'Bought on';

  @override
  String get whatIsWrong => 'What is wrong?';

  @override
  String get fineToSkip => '(fine to skip)';

  @override
  String get problemDead => 'Won\'t turn on';

  @override
  String get problemWeak => 'Doesn\'t work right';

  @override
  String get problemHot => 'Gets hot';

  @override
  String get problemCharge => 'Won\'t charge';

  @override
  String get problemBroken => 'Broken';

  @override
  String get writeOrPhoto => 'Write, or add a photo';

  @override
  String get whatWillYouDo => 'What will you do?';

  @override
  String get swapIt => 'Replace it';

  @override
  String get repairIt => 'Repair';

  @override
  String get repairItHint => 'Fix it and give it back';

  @override
  String get giveLater => 'Give later';

  @override
  String get giveLaterHint => 'Not in stock now';

  @override
  String get otherWays => 'Other ways';

  @override
  String get giveOtherModel => 'Give another model';

  @override
  String get refuseClaim => 'Refuse it';

  @override
  String get keepForNow => 'Take it in, decide later';

  @override
  String get takeItIn => 'Take it in';

  @override
  String get swapWillDo =>
      'It leaves your stock, and the faulty one goes on the list to send to the supplier.';

  @override
  String get newUnitSerial => 'Serial of the new one';

  @override
  String get newSerialNeeded => 'Scan or choose the new one\'s serial';

  @override
  String serialNotInStock(String serial) {
    return '$serial is not in stock';
  }

  @override
  String get extraFromCustomer => 'Extra money from the customer';

  @override
  String get leaveEmptyIfNone => 'Leave empty if you take none';

  @override
  String extraMemoLine(String item) {
    return 'Difference for $item';
  }

  @override
  String repairMemoLine(String item) {
    return 'Repair charge: $item';
  }

  @override
  String get howManyCame => 'How many came back?';

  @override
  String alreadyTakenIn(String number) {
    return 'Already taken in as $number';
  }

  @override
  String get cameBackBefore => 'Came back before';

  @override
  String get alreadyReturnedUnit => 'This one was already returned';

  @override
  String get doneSwapped => 'Replaced';

  @override
  String get doneSwappedHint =>
      'The faulty one is on the list to send to the supplier.';

  @override
  String get doneRepair => 'Taken in for repair';

  @override
  String get doneRepairHint =>
      'When it is fixed, tap Repair done on the Warranty page.';

  @override
  String get doneLater => 'On the waiting list';

  @override
  String get doneLaterHint => 'The app tells you as soon as it is in stock.';

  @override
  String get doneRefund => 'The money back is written';

  @override
  String get doneRefused => 'Not taken, and written down';

  @override
  String get doneKept => 'Taken in';

  @override
  String get doneKeptHint => 'Decide later from the Warranty page.';

  @override
  String moneyOnMemo(String amount, String number) {
    return '$amount taken on memo $number';
  }

  @override
  String get slipForCustomer => 'Slip for the customer';

  @override
  String get repairCostYours => 'What the repair cost you';

  @override
  String get repairCostYoursHint => 'Goes into Expenses by itself';

  @override
  String get takenFromCustomer => 'Taken from the customer';

  @override
  String warrantyChipDays(String count) {
    return 'Warranty: $count days left';
  }

  @override
  String get warrantyChipOver => 'Warranty over';

  @override
  String stockHas(String count) {
    return '$count in stock';
  }

  @override
  String get handOverWillDo =>
      'It leaves your stock and is the customer\'s from now on.';

  @override
  String sendCountTogether(String count) {
    return 'Send $count together';
  }

  @override
  String get supplierNotKnown => 'Supplier not known';

  @override
  String get supplierNotKnownHint =>
      'No purchase of these is in the app. Choose who to send them to.';

  @override
  String get changeSupplier => 'Change';

  @override
  String get supplierSlipNo => 'Supplier\'s slip number';

  @override
  String sentCountTo(String count, String name) {
    return '$count sent to $name';
  }

  @override
  String get giveListWithGoods =>
      'Give this list with the goods, so nothing goes missing.';

  @override
  String get goodsList => 'List of the goods';

  @override
  String get pdfProblem => 'Problem';

  @override
  String get pdfWarrantyGoods => 'Goods sent for warranty';

  @override
  String withThemCount(String count) {
    return '$count with them';
  }

  @override
  String lateCount(String count) {
    return '$count late';
  }

  @override
  String get writeWhatCame => 'Write what came';

  @override
  String get whatCameBack => 'What came back';

  @override
  String get tickWhatCame => 'Tick the ones the supplier has answered for.';

  @override
  String get whatSupplierDid => 'What did the supplier do?';

  @override
  String get outcomeReplaced => 'Gave another';

  @override
  String get outcomeRepaired => 'Repaired it';

  @override
  String get outcomeCredited => 'Took it off the account';

  @override
  String get outcomeRefused => 'Gave nothing';

  @override
  String get outcomeReplacedHint => 'The new unit goes into your stock.';

  @override
  String get outcomeRepairedHint => 'It goes back into your stock.';

  @override
  String outcomeRepairedWaitingHint(String name) {
    return '$name is waiting for it. It is theirs to collect.';
  }

  @override
  String get outcomeCreditedHint => 'You will owe the supplier this much less.';

  @override
  String get outcomeRefusedHint =>
      'It is only written down. No stock or money moves.';

  @override
  String customerStillWaits(String name) {
    return '$name is still waiting: decide again what to give.';
  }

  @override
  String get amountTakenOff => 'How much did they take off?';

  @override
  String get gaveOtherModel => 'Another model';

  @override
  String get supplierCharged => 'They charged extra';

  @override
  String get chargedEach => 'Charged for each';

  @override
  String get supplierChargedHint => 'It is added to what you owe them.';

  @override
  String get howManyArrived => 'How many came';

  @override
  String restNotGiven(String count) {
    return 'The other $count will be written as not given.';
  }

  @override
  String get newSerialsNeeded => 'Write the new serial';

  @override
  String get supplierMemoNo => 'Supplier\'s memo number';

  @override
  String get writeDown => 'Write down';

  @override
  String get emptyIfNoNumber => 'Leave empty if there is none';

  @override
  String writeDownCount(String count) {
    return 'Write down ($count)';
  }

  @override
  String get writtenDown => 'Written down';

  @override
  String writtenDownServed(String count) {
    return 'Written down. $count waiting customers can have theirs now.';
  }

  @override
  String get undoSupplierSaid => 'This was a mistake';

  @override
  String get undoSupplierSaidHint =>
      'What was written is taken back, and the unit shows as still with the supplier.';

  @override
  String get undoSent => 'It was not sent';

  @override
  String get undoSentHint => 'The unit goes back among those to send.';

  @override
  String get takenBack => 'Taken back';

  @override
  String get openReplacementPurchase => 'Open the purchase it came on';

  @override
  String get ownUnitBack => 'Repaired and back';

  @override
  String get ownUnitBackHint =>
      'The supplier repaired it. Give it back to the customer.';

  @override
  String get supplierAnswer => 'What the supplier did';

  @override
  String get takenOffAccount => 'Taken off the account';

  @override
  String get warrantyGoods => 'Warranty goods';

  @override
  String warrantyGoodsOwed(String count) {
    return '$count warranty units owed to you';
  }

  @override
  String get warrantyGoodsOwedHint => 'Came with this memo? Tick them in.';

  @override
  String get tickOnThisMemo =>
      'Tick the ones whose replacement came with this memo.';

  @override
  String get otherAnswersElsewhere =>
      'Repaired, money taken off, or nothing given? Write that from Warranty, under At the supplier.';

  @override
  String get addToMemo => 'Add to the memo';

  @override
  String addToMemoCount(String count) {
    return 'Add to the memo ($count)';
  }

  @override
  String get chargeOnMemoHint => 'It is added to this memo.';

  @override
  String get owedAgain => 'The supplier owes it again.';

  @override
  String get warrantyGoodsTakenOff =>
      'Another supplier, so the warranty goods were taken off.';

  @override
  String get takeWarrantyOffFirst =>
      'Take the warranty goods off first, then change the supplier.';

  @override
  String get draftWithoutWarranty =>
      'A draft does not keep warranty goods. Tick them again when you receive the stock.';

  @override
  String get warrantyOwedAfterDelete =>
      'The supplier owes the warranty goods on it again.';

  @override
  String get helpSmsEventWarrantyReady =>
      'Texts a customer who is waiting, by itself, once their warranty item can be collected. It goes once, in the daytime, about an hour after the goods come in.';

  @override
  String get smsEventWarrantyReady => 'Warranty item is ready';

  @override
  String get smsEventWarrantyReadyHelp =>
      'Goes by itself, in the daytime, about an hour after a waiting customer\'s item comes in. Each one costs an SMS.';

  @override
  String get smsPlaceholderItem => 'The item that is ready';

  @override
  String get smsPlaceholderClaim => 'The warranty claim number';

  @override
  String customerTextedOn(String date) {
    return 'The customer was texted on $date.';
  }

  @override
  String get sitesSearchHint => 'Site, customer or address';

  @override
  String get noSitesHint =>
      'While selling, pick the customer\'s site (or add one). It shows here with everything sent there.';

  @override
  String get noSiteFound => 'No site matches';

  @override
  String get siteNothingSent => 'Nothing sent yet';

  @override
  String get sitesDueInAll => 'Due on all sites';

  @override
  String siteLastSale(String date) {
    return 'Last sale $date';
  }

  @override
  String get siteBilled => 'Billed';

  @override
  String get siteReturned => 'Returned';

  @override
  String siteCredit(String amount) {
    return '$amount more came in than is owed here. It is on the customer\'s account.';
  }

  @override
  String siteWholeDue(String amount) {
    return 'Due over all dates: $amount';
  }

  @override
  String get sitePaymentsTab => 'Received';

  @override
  String get noSitePayments => 'Nothing received yet';

  @override
  String get sitePaidAtSale => 'With the sale';

  @override
  String get siteCashBack => 'Paid back for a return';

  @override
  String siteReturnOf(String name) {
    return 'Returned: $name';
  }

  @override
  String siteSentAndBack(String sent, String returned) {
    return 'Sent $sent, returned $returned';
  }

  @override
  String get pdfSiteTitle => 'Site account';

  @override
  String pdfSiteDates(String from, String to) {
    return 'Dates: $from to $to';
  }

  @override
  String get pdfSiteProducts => 'Total of each product';

  @override
  String get pdfSitePayments => 'Money received';

  @override
  String get wontSend => 'Will not send';

  @override
  String wontSendTitle(String count) {
    return 'Take $count off this list?';
  }

  @override
  String get wontSendHint =>
      'They will not be sent to a supplier. To bring one back, open its claim.';

  @override
  String get wontSendDone => 'Taken off the list';

  @override
  String wontBeSentSince(String date) {
    return 'Will not be sent to a supplier. Written down on $date.';
  }

  @override
  String get putBackToSend => 'Put back on the list to send';

  @override
  String get stockValueTotal => 'Total stock value';

  @override
  String get stockValueAtCostHint => 'What the goods in stock cost you';

  @override
  String atMostAtOnce(String count) {
    return 'At most $count at a time. Write these down first, then the rest.';
  }

  @override
  String get forAnotherNoMoney =>
      'For another unit. The supplier\'s account does not change.';

  @override
  String siteMemoOver(String amount) {
    return '$amount over';
  }

  @override
  String get siteNotChosen => 'No site chosen';

  @override
  String get pickSite => 'Choose site';

  @override
  String get changeSite => 'Change';

  @override
  String get notForASite => 'Not for a site';

  @override
  String get featureSupplierLogin => 'Login for suppliers';

  @override
  String get supplierStockTitle => 'Let them see your stock';

  @override
  String get supplierStockIntro =>
      'They sign in to this app with their own mobile number and see only how much of their products you have. No prices, no profit, no customers.';

  @override
  String get supplierLetIn => 'Give them a login';

  @override
  String get supplierLoginNumber => 'The mobile number they sign in with';

  @override
  String get supplierLoginOn => 'Sees your stock in the app';

  @override
  String get supplierNotIn => 'Has not signed in yet';

  @override
  String supplierLooked(String when) {
    return 'Last looked: $when';
  }

  @override
  String get supplierNotLooked => 'Signed in, has not looked at the stock yet';

  @override
  String supplierSees(String count) {
    return 'What they see: $count products';
  }

  @override
  String get supplierItemsHint =>
      'Everything you bought from them is here. Turn off what they should not see.';

  @override
  String get supplierNoItems => 'Nothing bought from them yet';

  @override
  String get supplierNoItemsHint =>
      'What you buy from them shows up here by itself. You can also add a product.';

  @override
  String get supplierTell => 'Tell them';

  @override
  String supplierInvite(String shop, String phone, String link) {
    return '$shop lets you see the stock of your products in the My Store app. Install it and sign in with $phone: $link';
  }

  @override
  String get supplierChangeNumber => 'Change the number';

  @override
  String get supplierChangeNumberHint =>
      'Whoever had the old number can no longer see your stock.';

  @override
  String get supplierStop => 'Stop showing';

  @override
  String supplierStopBody(String name) {
    return '$name will no longer see your stock. What you asked them for stays in your list.';
  }

  @override
  String supplierNumberInUse(String name) {
    return '$name already signs in with this number.';
  }

  @override
  String get askForGoods => 'Ask for goods';

  @override
  String get goodsRequests => 'Goods asked for';

  @override
  String get goodsRequestsHint =>
      'Ask a supplier for goods in the app and see their answer';

  @override
  String get noGoodsRequests => 'Nothing asked for yet';

  @override
  String get noGoodsRequestsHint =>
      'Open a supplier in the ledger and give them a login. Then you can ask them for goods here.';

  @override
  String get requestSent => 'No answer yet';

  @override
  String get requestAccepted => 'Will send';

  @override
  String get requestPartial => 'Will send part';

  @override
  String get requestDeclined => 'Can\'t send';

  @override
  String get requestReceived => 'Goods are in';

  @override
  String get requestsOpen => 'Going on';

  @override
  String get requestsDone => 'Finished';

  @override
  String get requestPickHint =>
      'What is running out comes first. Say how many you want.';

  @override
  String requestReview(String name) {
    return 'Send to $name?';
  }

  @override
  String get requestNote => 'Note (if any)';

  @override
  String get requestNoteHint => 'Needed by Friday';

  @override
  String get requestWasSent => 'Sent to their app';

  @override
  String get requestNotSignedIn =>
      'They have not signed in to the app yet. They will see this when they do.';

  @override
  String get requestAsked => 'Asked';

  @override
  String get requestWillSend => 'Will send';

  @override
  String requestProducts(String count) {
    return '$count products';
  }

  @override
  String get goodsArrived => 'Goods are in: add to stock';

  @override
  String get goodsAlreadyIn => 'Already in stock, close it';

  @override
  String get cancelRequest => 'No longer needed';

  @override
  String get cancelRequestBody =>
      'They will be told you no longer need these goods.';

  @override
  String stockCountNow(String count) {
    return '$count in stock';
  }

  @override
  String get shopsISupply => 'Shops you supply';

  @override
  String get asSupplier => 'As a supplier';

  @override
  String get supplierHomeHint =>
      'See the stock of your products, and what the shops need.';

  @override
  String get newGoodsRequests => 'Waiting for your answer';

  @override
  String get noNewRequests => 'No shop is waiting for an answer';

  @override
  String get shopNotSharing => 'This shop is not showing its stock now';

  @override
  String get shopNotSharingHint =>
      'You will see it here again when they turn it back on.';

  @override
  String get shopNoItems => 'This shop has none of your products yet';

  @override
  String get onlyRunningOut => 'Running out';

  @override
  String get nothingRunningOut => 'Nothing is running out';

  @override
  String leaveShopTitle(String shop) {
    return 'Stop supplying $shop here?';
  }

  @override
  String get leaveShopBody =>
      'You will not see this shop any more. They can add you again.';

  @override
  String get leaveShop => 'Remove this shop';

  @override
  String shopAsked(String shop) {
    return '$shop needs';
  }

  @override
  String get howManyWillYouSend => 'How many will you send?';

  @override
  String get sendAllOfIt => 'Will send all';

  @override
  String get sendThisMuch => 'Will send this much';

  @override
  String get cannotSend => 'Can\'t send';

  @override
  String get cannotSendTitle => 'Tell them you can\'t send it?';

  @override
  String get answerNote => 'A word to the shop (if any)';

  @override
  String get answerNoteHint => 'Will reach you tomorrow morning';

  @override
  String get answerSent => 'The shop has been told';

  @override
  String get changeAnswer => 'Change the answer';

  @override
  String get yourAnswer => 'Your answer';

  @override
  String get youWillSend => 'You will send';

  @override
  String get youWillSendPart => 'You will send part';

  @override
  String get youCannotSend => 'You can\'t send';

  @override
  String get shopGotGoods => 'The shop got the goods';

  @override
  String get shopCalledOff => 'The shop no longer needs it';

  @override
  String get openYourShop => 'Keep your own shop here too';

  @override
  String get showOlder => 'Show older';

  @override
  String get noProductFound => 'No product matches';

  @override
  String get suppliedShops => 'Shops';

  @override
  String get addAnotherProduct => 'Add another product';

  @override
  String get yourNote => 'Your note';

  @override
  String get sendRequest => 'Send';

  @override
  String get requestNotOpen => 'This request is finished already.';

  @override
  String get liveStarting => 'Getting the camera ready…';

  @override
  String get livePointAt => 'Hold the product inside the square';

  @override
  String get liveTooDark => 'It\'s too dark. Turn on the light.';

  @override
  String get liveHoldSteady => 'Hold it steady for a moment';

  @override
  String liveKnows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Knows $count products',
      one: 'Knows 1 product',
    );
    return '$_temp0';
  }

  @override
  String get liveKnowsNone =>
      'It knows no product yet. Show it one, and pick its name once.';

  @override
  String get liveWhich => 'Which one is it?';

  @override
  String get liveUnknown => 'Can\'t tell which product this is';

  @override
  String get liveUnknownTeach =>
      'Pick it by name once, and the camera will know it next time.';

  @override
  String get liveUnknownPick => 'Pick it by name, or scan its barcode.';

  @override
  String get livePickByName => 'Pick by name';

  @override
  String get liveNotThis => 'Not this';

  @override
  String get liveNoneOfThese => 'None of these';

  @override
  String get liveThisOne => 'This one';

  @override
  String get liveAddToBill => 'Add to bill';

  @override
  String liveAdded(String name) {
    return '$name added';
  }

  @override
  String liveAddedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count added',
      one: '1 added',
      zero: 'Nothing added yet',
    );
    return '$_temp0';
  }

  @override
  String get liveTeachTitle => 'Teach the camera';

  @override
  String liveTeachBody(String name) {
    return 'If it remembers this, the camera will know $name by itself next time, on every phone of this shop.';
  }

  @override
  String get liveRemember => 'Remember it';

  @override
  String get liveJustPick => 'Just pick it';

  @override
  String liveRemembered(String name) {
    return 'The camera now knows $name';
  }

  @override
  String get liveOpen => 'Live camera';

  @override
  String get liveOpenBlurb =>
      'Point the camera at a product and it tells you which one it is.';

  @override
  String get liveForget => 'Forget what the camera was taught';

  @override
  String liveForgetConfirm(String name) {
    return 'The camera will then know $name only by its own photos.';
  }

  @override
  String get liveForgotten => 'Forgotten';

  @override
  String get liveTaught => 'The camera was taught this item';

  @override
  String liveTaughtViews(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remembers $count looks of it',
      one: 'Remembers 1 look of it',
    );
    return '$_temp0';
  }

  @override
  String get liveMaybe => 'It looks like this one';

  @override
  String get catHousehold => 'Groceries';

  @override
  String get catHomeBills => 'Home rent & bills';

  @override
  String get catEducation => 'Education';

  @override
  String get catMedical => 'Medical';

  @override
  String get catOwnerCash => 'Cash taken';

  @override
  String get shopExpense => 'Shop expenses';

  @override
  String get personalExpense => 'Personal';

  @override
  String get personalExpenseHint =>
      'Leaves the cash, but does not lower the shop\'s profit.';

  @override
  String get loanExpenseHint =>
      'Paying back a loan does not lower the profit. It shows on its own line.';

  @override
  String get howMuchSpent => 'How much?';

  @override
  String get pickExpenseKind => 'Pick what it was for';

  @override
  String get whatKindOfExpense => 'What was it for?';

  @override
  String get moreCategories => 'More';

  @override
  String get writeNewCategory => 'Write a new kind';

  @override
  String get newCategoryHint => 'Generator oil, mosque donation…';

  @override
  String get newPersonalCategoryHint => 'Eid shopping, gift…';

  @override
  String get expenseNoteOptional => 'Note (optional)';

  @override
  String get expenseNoteHint => 'Van fare to Chawkbazar';

  @override
  String get personalNoteHint => 'School fees for December';

  @override
  String get moreDetails => 'More details';

  @override
  String get moreExpenseDetailsHint =>
      'Receipt photo, paid to, bill no., notes';

  @override
  String get saveAndAddAnother => 'Save and add another';

  @override
  String onlyThis(String name) {
    return 'Only $name';
  }

  @override
  String allKinds(String count) {
    return 'All $count kinds';
  }

  @override
  String get showLess => 'Show less';

  @override
  String dayTotal(String amount) {
    return 'Total $amount';
  }

  @override
  String get notInProfit => 'Not taken off the shop\'s profit';

  @override
  String monthAccount(String month) {
    return '$month so far';
  }

  @override
  String accountOf(String range) {
    return 'Account: $range';
  }

  @override
  String get realProfit => 'Real profit';

  @override
  String get realLoss => 'Loss';

  @override
  String get afterExpenses => 'After expenses';

  @override
  String get profitFromSales => 'Profit from sales';

  @override
  String get goodsCost => 'What the goods cost';

  @override
  String get uncostedSales => 'Sold with no cost price';

  @override
  String get uncostedSalesHelp =>
      'These were typed onto the bill by hand, so the app does not know what they cost you. They are left out of the profit rather than counted as all profit. Add them as items with a cost price, and they will count.';

  @override
  String get leftAfterAll => 'Left after all this';

  @override
  String get leftAfterAllHelp =>
      'The real profit, less your personal spending and the loan you paid back. It is not the cash in the drawer: money still due from customers and stock you bought are not in it.';

  @override
  String get windowSearchHint =>
      'Search products, bills, customers or settings';

  @override
  String get onlineNow => 'Online';

  @override
  String get offlineNow => 'Offline';

  @override
  String get toLightTheme => 'Switch to light';

  @override
  String get toDarkTheme => 'Switch to dark';

  @override
  String get windowMinimize => 'Minimize';

  @override
  String get windowMaximize => 'Maximize';

  @override
  String get windowRestore => 'Restore';

  @override
  String get sellThisItem => 'Sell this';

  @override
  String get codeColumn => 'Code';

  @override
  String get mobileColumn => 'Mobile';

  @override
  String get toCollectOrAdvance => 'To collect / advance';

  @override
  String get toPayOrAdvance => 'To pay / advance';

  @override
  String get homeWhoOwes => 'Who owes you';

  @override
  String homeOwingCount(String count) {
    return 'Customers who owe: $count';
  }
}
