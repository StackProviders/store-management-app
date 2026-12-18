import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_bn.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('bn'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'My Store'**
  String get appTitle;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @scan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get scan;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @print.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get print;

  /// No description provided for @call.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get call;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @update.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get update;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @any.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get any;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @view.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get view;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @sell.
  ///
  /// In en, this message translates to:
  /// **'Sell'**
  String get sell;

  /// No description provided for @fabHoldForMore.
  ///
  /// In en, this message translates to:
  /// **'Hold for everything you can add'**
  String get fabHoldForMore;

  /// No description provided for @errorCantConnect.
  ///
  /// In en, this message translates to:
  /// **'Can\'t connect'**
  String get errorCantConnect;

  /// No description provided for @errorNoAccess.
  ///
  /// In en, this message translates to:
  /// **'No access'**
  String get errorNoAccess;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'Not found'**
  String get errorNotFound;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorGeneric;

  /// No description provided for @nothingHereYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get nothingHereYet;

  /// No description provided for @discardChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardChangesTitle;

  /// No description provided for @discardChangesMessage.
  ///
  /// In en, this message translates to:
  /// **'Your changes haven\'t been saved.'**
  String get discardChangesMessage;

  /// No description provided for @offlineBanner.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline · showing saved data'**
  String get offlineBanner;

  /// No description provided for @findByPhoto.
  ///
  /// In en, this message translates to:
  /// **'Find by photo'**
  String get findByPhoto;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get takePhoto;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get chooseFromGallery;

  /// No description provided for @similarItems.
  ///
  /// In en, this message translates to:
  /// **'Similar items'**
  String get similarItems;

  /// No description provided for @noSimilarItems.
  ///
  /// In en, this message translates to:
  /// **'No similar items found. Try another angle or better light.'**
  String get noSimilarItems;

  /// No description provided for @percentMatch.
  ///
  /// In en, this message translates to:
  /// **'{percent}% match'**
  String percentMatch(int percent);

  /// No description provided for @dateRange.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get dateRange;

  /// No description provided for @customRange.
  ///
  /// In en, this message translates to:
  /// **'Custom range…'**
  String get customRange;

  /// No description provided for @rangeAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get rangeAllTime;

  /// No description provided for @rangeToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get rangeToday;

  /// No description provided for @rangeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get rangeYesterday;

  /// No description provided for @rangeLast7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get rangeLast7Days;

  /// No description provided for @rangeLast30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get rangeLast30Days;

  /// No description provided for @rangeThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get rangeThisMonth;

  /// No description provided for @rangeLastMonth.
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get rangeLastMonth;

  /// No description provided for @rangeThisYear.
  ///
  /// In en, this message translates to:
  /// **'This year'**
  String get rangeThisYear;

  /// No description provided for @statusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get statusPaid;

  /// No description provided for @statusPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial'**
  String get statusPartial;

  /// No description provided for @statusUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get statusUnpaid;

  /// No description provided for @statusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusDraft;

  /// No description provided for @statusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get statusCompleted;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get statusConfirmed;

  /// No description provided for @statusProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get statusProcessing;

  /// No description provided for @statusShipped.
  ///
  /// In en, this message translates to:
  /// **'Shipped'**
  String get statusShipped;

  /// No description provided for @statusDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get statusDelivered;

  /// No description provided for @statusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusActive;

  /// No description provided for @statusInactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get statusInactive;

  /// No description provided for @statusApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get statusApproved;

  /// No description provided for @statusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get statusRejected;

  /// No description provided for @statusReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get statusReceived;

  /// No description provided for @statusOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get statusOverdue;

  /// No description provided for @statusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get statusExpired;

  /// No description provided for @statusExpiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Expiring soon'**
  String get statusExpiringSoon;

  /// No description provided for @statusResellable.
  ///
  /// In en, this message translates to:
  /// **'Resellable'**
  String get statusResellable;

  /// No description provided for @statusDamaged.
  ///
  /// In en, this message translates to:
  /// **'Damaged'**
  String get statusDamaged;

  /// No description provided for @statusDefective.
  ///
  /// In en, this message translates to:
  /// **'Defective'**
  String get statusDefective;

  /// No description provided for @statusLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get statusLow;

  /// No description provided for @statusOut.
  ///
  /// In en, this message translates to:
  /// **'Out'**
  String get statusOut;

  /// No description provided for @outOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get outOfStock;

  /// No description provided for @methodCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get methodCash;

  /// No description provided for @methodBkash.
  ///
  /// In en, this message translates to:
  /// **'bKash'**
  String get methodBkash;

  /// No description provided for @methodNagad.
  ///
  /// In en, this message translates to:
  /// **'Nagad'**
  String get methodNagad;

  /// No description provided for @methodCard.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get methodCard;

  /// No description provided for @methodBank.
  ///
  /// In en, this message translates to:
  /// **'Bank / Card'**
  String get methodBank;

  /// No description provided for @methodRocket.
  ///
  /// In en, this message translates to:
  /// **'Rocket'**
  String get methodRocket;

  /// No description provided for @methodOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get methodOther;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get navSales;

  /// No description provided for @navItems.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get navItems;

  /// No description provided for @navParties.
  ///
  /// In en, this message translates to:
  /// **'Parties'**
  String get navParties;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @qaNewSale.
  ///
  /// In en, this message translates to:
  /// **'New sale'**
  String get qaNewSale;

  /// No description provided for @qaScanSell.
  ///
  /// In en, this message translates to:
  /// **'Scan & sell'**
  String get qaScanSell;

  /// No description provided for @qaPaymentIn.
  ///
  /// In en, this message translates to:
  /// **'Payment in'**
  String get qaPaymentIn;

  /// No description provided for @qaPaymentOut.
  ///
  /// In en, this message translates to:
  /// **'Payment out'**
  String get qaPaymentOut;

  /// No description provided for @qaAddExpense.
  ///
  /// In en, this message translates to:
  /// **'Add expense'**
  String get qaAddExpense;

  /// No description provided for @qaNewPurchase.
  ///
  /// In en, this message translates to:
  /// **'New purchase'**
  String get qaNewPurchase;

  /// No description provided for @qaAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get qaAddItem;

  /// No description provided for @qaAddParty.
  ///
  /// In en, this message translates to:
  /// **'Add party'**
  String get qaAddParty;

  /// No description provided for @qaPriceCheck.
  ///
  /// In en, this message translates to:
  /// **'Price checker'**
  String get qaPriceCheck;

  /// No description provided for @groupTransactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get groupTransactions;

  /// No description provided for @groupTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get groupTools;

  /// No description provided for @groupOnlineStore.
  ///
  /// In en, this message translates to:
  /// **'Online store'**
  String get groupOnlineStore;

  /// No description provided for @groupWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Workspace'**
  String get groupWorkspace;

  /// No description provided for @groupStore.
  ///
  /// In en, this message translates to:
  /// **'Store'**
  String get groupStore;

  /// No description provided for @groupYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get groupYou;

  /// No description provided for @groupBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get groupBusiness;

  /// No description provided for @groupToolsTeam.
  ///
  /// In en, this message translates to:
  /// **'Tools and team'**
  String get groupToolsTeam;

  /// No description provided for @groupSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get groupSettings;

  /// No description provided for @storeSettingsHint.
  ///
  /// In en, this message translates to:
  /// **'Profile, members, invoice, SMS'**
  String get storeSettingsHint;

  /// No description provided for @appSettingsHint.
  ///
  /// In en, this message translates to:
  /// **'Lock, theme, language, alerts'**
  String get appSettingsHint;

  /// No description provided for @accountHint.
  ///
  /// In en, this message translates to:
  /// **'Name, email, sign-in, devices'**
  String get accountHint;

  /// No description provided for @themeSystemShort.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystemShort;

  /// No description provided for @editStoreProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit store profile'**
  String get editStoreProfile;

  /// No description provided for @storeTeam.
  ///
  /// In en, this message translates to:
  /// **'Team'**
  String get storeTeam;

  /// No description provided for @invoicesAndMessages.
  ///
  /// In en, this message translates to:
  /// **'Invoices and messages'**
  String get invoicesAndMessages;

  /// No description provided for @notificationSettingsHint.
  ///
  /// In en, this message translates to:
  /// **'What to be told about, quiet hours'**
  String get notificationSettingsHint;

  /// No description provided for @purchases.
  ///
  /// In en, this message translates to:
  /// **'Purchases'**
  String get purchases;

  /// No description provided for @salesReturns.
  ///
  /// In en, this message translates to:
  /// **'Sales returns'**
  String get salesReturns;

  /// No description provided for @purchaseReturns.
  ///
  /// In en, this message translates to:
  /// **'Purchase returns'**
  String get purchaseReturns;

  /// No description provided for @paymentsIn.
  ///
  /// In en, this message translates to:
  /// **'Payments in'**
  String get paymentsIn;

  /// No description provided for @paymentsOut.
  ///
  /// In en, this message translates to:
  /// **'Payments out'**
  String get paymentsOut;

  /// No description provided for @expenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get expenses;

  /// No description provided for @loans.
  ///
  /// In en, this message translates to:
  /// **'Loans'**
  String get loans;

  /// No description provided for @priceChecker.
  ///
  /// In en, this message translates to:
  /// **'Price checker'**
  String get priceChecker;

  /// No description provided for @warrantyChecker.
  ///
  /// In en, this message translates to:
  /// **'Warranty checker'**
  String get warrantyChecker;

  /// No description provided for @onlineOrders.
  ///
  /// In en, this message translates to:
  /// **'Online orders'**
  String get onlineOrders;

  /// No description provided for @staff.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get staff;

  /// No description provided for @leaves.
  ///
  /// In en, this message translates to:
  /// **'Leaves'**
  String get leaves;

  /// No description provided for @reports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reports;

  /// No description provided for @storeSettings.
  ///
  /// In en, this message translates to:
  /// **'Store settings'**
  String get storeSettings;

  /// No description provided for @members.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get members;

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @units.
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get units;

  /// No description provided for @itemSettings.
  ///
  /// In en, this message translates to:
  /// **'Item settings'**
  String get itemSettings;

  /// No description provided for @signedInDevices.
  ///
  /// In en, this message translates to:
  /// **'Signed-in devices'**
  String get signedInDevices;

  /// No description provided for @appSettings.
  ///
  /// In en, this message translates to:
  /// **'App settings'**
  String get appSettings;

  /// No description provided for @switchStore.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get switchStore;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to\nMy Store'**
  String get welcomeTitle;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sell, stock and track your shop from your phone. Sign in once and stay signed in.'**
  String get welcomeSubtitle;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @enterYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get enterYourEmail;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get invalidEmail;

  /// No description provided for @sendSignInCode.
  ///
  /// In en, this message translates to:
  /// **'Email me a sign-in code'**
  String get sendSignInCode;

  /// No description provided for @or.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get or;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @termsNote.
  ///
  /// In en, this message translates to:
  /// **'By continuing you agree to the store owner’s terms of use.'**
  String get termsNote;

  /// No description provided for @checkYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Check your email'**
  String get checkYourEmail;

  /// No description provided for @codeSentTo.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to '**
  String get codeSentTo;

  /// No description provided for @enterSixDigitCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code'**
  String get enterSixDigitCode;

  /// No description provided for @verifyAndSignIn.
  ///
  /// In en, this message translates to:
  /// **'Verify and sign in'**
  String get verifyAndSignIn;

  /// No description provided for @resendCodeIn.
  ///
  /// In en, this message translates to:
  /// **'Resend code in {seconds}s'**
  String resendCodeIn(int seconds);

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get resendCode;

  /// No description provided for @newCodeSent.
  ///
  /// In en, this message translates to:
  /// **'New code sent'**
  String get newCodeSent;

  /// No description provided for @appLocked.
  ///
  /// In en, this message translates to:
  /// **'My Store is locked'**
  String get appLocked;

  /// No description provided for @wrongPin.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN'**
  String get wrongPin;

  /// No description provided for @forgotPinSignOut.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN? Sign out'**
  String get forgotPinSignOut;

  /// No description provided for @signOutQuestion.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutQuestion;

  /// No description provided for @tooManyPinAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong attempts. Sign out and sign in again with your email.'**
  String get tooManyPinAttempts;

  /// No description provided for @signInAgainNote.
  ///
  /// In en, this message translates to:
  /// **'You will need to sign in again with your email.'**
  String get signInAgainNote;

  /// No description provided for @setAppPin.
  ///
  /// In en, this message translates to:
  /// **'Set an app PIN'**
  String get setAppPin;

  /// No description provided for @setAppPinHelp.
  ///
  /// In en, this message translates to:
  /// **'Used when fingerprint or face unlock is unavailable.'**
  String get setAppPinHelp;

  /// No description provided for @fourDigitPin.
  ///
  /// In en, this message translates to:
  /// **'4-digit PIN'**
  String get fourDigitPin;

  /// No description provided for @repeatPin.
  ///
  /// In en, this message translates to:
  /// **'Repeat PIN'**
  String get repeatPin;

  /// No description provided for @enterFourDigits.
  ///
  /// In en, this message translates to:
  /// **'Enter 4 digits'**
  String get enterFourDigits;

  /// No description provided for @pinsDontMatch.
  ///
  /// In en, this message translates to:
  /// **'PINs don\'t match'**
  String get pinsDontMatch;

  /// No description provided for @savePin.
  ///
  /// In en, this message translates to:
  /// **'Save PIN'**
  String get savePin;

  /// No description provided for @unlockReason.
  ///
  /// In en, this message translates to:
  /// **'Unlock My Store'**
  String get unlockReason;

  /// No description provided for @chooseStore.
  ///
  /// In en, this message translates to:
  /// **'Choose a store'**
  String get chooseStore;

  /// No description provided for @switchStoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch store'**
  String get switchStoreTitle;

  /// No description provided for @signedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {email}'**
  String signedInAs(String email);

  /// No description provided for @noStoresTitle.
  ///
  /// In en, this message translates to:
  /// **'No stores yet'**
  String get noStoresTitle;

  /// No description provided for @noStoresMessage.
  ///
  /// In en, this message translates to:
  /// **'Create your first store, or ask a store owner to invite your email.'**
  String get noStoresMessage;

  /// No description provided for @noStoresMessagePhone.
  ///
  /// In en, this message translates to:
  /// **'Create your first store, or ask a store owner to invite your mobile number.'**
  String get noStoresMessagePhone;

  /// No description provided for @createNewStore.
  ///
  /// In en, this message translates to:
  /// **'Create a new store'**
  String get createNewStore;

  /// No description provided for @invitations.
  ///
  /// In en, this message translates to:
  /// **'Invitations'**
  String get invitations;

  /// No description provided for @invitationFrom.
  ///
  /// In en, this message translates to:
  /// **'{role} · from {name}'**
  String invitationFrom(String role, String name);

  /// No description provided for @join.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get join;

  /// No description provided for @decline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get decline;

  /// No description provided for @joinedStore.
  ///
  /// In en, this message translates to:
  /// **'Joined {store}'**
  String joinedStore(String store);

  /// No description provided for @invitationDeclined.
  ///
  /// In en, this message translates to:
  /// **'Invitation declined'**
  String get invitationDeclined;

  /// No description provided for @invitation.
  ///
  /// In en, this message translates to:
  /// **'Invitation'**
  String get invitation;

  /// No description provided for @invitedToJoin.
  ///
  /// In en, this message translates to:
  /// **'You\'ve been invited to join a store.'**
  String get invitedToJoin;

  /// No description provided for @invitationNotFound.
  ///
  /// In en, this message translates to:
  /// **'Invitation not found'**
  String get invitationNotFound;

  /// No description provided for @invitationNotFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'It may have been accepted, declined, cancelled or sent to another email.'**
  String get invitationNotFoundMessage;

  /// No description provided for @yourStores.
  ///
  /// In en, this message translates to:
  /// **'Your stores'**
  String get yourStores;

  /// No description provided for @newStore.
  ///
  /// In en, this message translates to:
  /// **'New store'**
  String get newStore;

  /// No description provided for @storeName.
  ///
  /// In en, this message translates to:
  /// **'Store name'**
  String get storeName;

  /// No description provided for @storeUrlName.
  ///
  /// In en, this message translates to:
  /// **'Store URL name'**
  String get storeUrlName;

  /// No description provided for @storeUrlHelp.
  ///
  /// In en, this message translates to:
  /// **'Lowercase letters, numbers and dashes'**
  String get storeUrlHelp;

  /// No description provided for @atLeastTwoChars.
  ///
  /// In en, this message translates to:
  /// **'Enter at least 2 characters'**
  String get atLeastTwoChars;

  /// No description provided for @createStore.
  ///
  /// In en, this message translates to:
  /// **'Create store'**
  String get createStore;

  /// No description provided for @storeCreated.
  ///
  /// In en, this message translates to:
  /// **'Store created'**
  String get storeCreated;

  /// No description provided for @updateRequired.
  ///
  /// In en, this message translates to:
  /// **'Update required'**
  String get updateRequired;

  /// No description provided for @updateRequiredBody.
  ///
  /// In en, this message translates to:
  /// **'This version of My Store is no longer supported. Update to keep selling — your data is safe on the server.'**
  String get updateRequiredBody;

  /// No description provided for @backSoon.
  ///
  /// In en, this message translates to:
  /// **'Back soon'**
  String get backSoon;

  /// No description provided for @maintenanceBody.
  ///
  /// In en, this message translates to:
  /// **'We are doing some maintenance. Please try again in a few minutes.'**
  String get maintenanceBody;

  /// No description provided for @accountSuspended.
  ///
  /// In en, this message translates to:
  /// **'Account suspended'**
  String get accountSuspended;

  /// No description provided for @accountSuspendedBody.
  ///
  /// In en, this message translates to:
  /// **'This account has been suspended. Contact support if you think this is a mistake.'**
  String get accountSuspendedBody;

  /// No description provided for @installedVersion.
  ///
  /// In en, this message translates to:
  /// **'Installed {installed}'**
  String installedVersion(String installed);

  /// No description provided for @needsVersion.
  ///
  /// In en, this message translates to:
  /// **'needs {version}'**
  String needsVersion(String version);

  /// No description provided for @updateNow.
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get updateNow;

  /// No description provided for @updateFromStore.
  ///
  /// In en, this message translates to:
  /// **'Update from your app store'**
  String get updateFromStore;

  /// No description provided for @updateBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'My Store {version} is ready'**
  String updateBannerTitle(String version);

  /// No description provided for @updateBannerBody.
  ///
  /// In en, this message translates to:
  /// **'Tap to see what\'s new'**
  String get updateBannerBody;

  /// No description provided for @goodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get goodMorning;

  /// No description provided for @goodAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get goodAfternoon;

  /// No description provided for @goodEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get goodEvening;

  /// No description provided for @greetingWithName.
  ///
  /// In en, this message translates to:
  /// **'{greeting}, {name}'**
  String greetingWithName(String greeting, String name);

  /// No description provided for @kpiToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get kpiToday;

  /// No description provided for @kpiThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get kpiThisMonth;

  /// No description provided for @homeOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get homeOverview;

  /// No description provided for @salesMonth.
  ///
  /// In en, this message translates to:
  /// **'Sales (month)'**
  String get salesMonth;

  /// No description provided for @vsLastMonthPlain.
  ///
  /// In en, this message translates to:
  /// **'vs last month'**
  String get vsLastMonthPlain;

  /// No description provided for @profitAmount.
  ///
  /// In en, this message translates to:
  /// **'Profit {amount}'**
  String profitAmount(String amount);

  /// No description provided for @vsLastMonth.
  ///
  /// In en, this message translates to:
  /// **'{percent} vs last month'**
  String vsLastMonth(String percent);

  /// No description provided for @cashInHand.
  ///
  /// In en, this message translates to:
  /// **'Cash in hand'**
  String get cashInHand;

  /// No description provided for @customersOwe.
  ///
  /// In en, this message translates to:
  /// **'Customers owe'**
  String get customersOwe;

  /// No description provided for @expensesMonth.
  ///
  /// In en, this message translates to:
  /// **'Expenses (month)'**
  String get expensesMonth;

  /// No description provided for @purchasesMonth.
  ///
  /// In en, this message translates to:
  /// **'Purchases (month)'**
  String get purchasesMonth;

  /// No description provided for @profitMonth.
  ///
  /// In en, this message translates to:
  /// **'Profit (month)'**
  String get profitMonth;

  /// No description provided for @stockValue.
  ///
  /// In en, this message translates to:
  /// **'Stock value'**
  String get stockValue;

  /// No description provided for @salesLast30Days.
  ///
  /// In en, this message translates to:
  /// **'Sales — last 30 days'**
  String get salesLast30Days;

  /// No description provided for @salesPurchasesExpenses.
  ///
  /// In en, this message translates to:
  /// **'Sales · purchases · expenses'**
  String get salesPurchasesExpenses;

  /// No description provided for @revenueByPaymentStatus.
  ///
  /// In en, this message translates to:
  /// **'Revenue by payment status'**
  String get revenueByPaymentStatus;

  /// No description provided for @lowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get lowStock;

  /// No description provided for @stockLowOrOut.
  ///
  /// In en, this message translates to:
  /// **'Low or out of stock'**
  String get stockLowOrOut;

  /// No description provided for @stockLowOrOutCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item low or out of stock} other{{count} items low or out of stock}}'**
  String stockLowOrOutCount(int count);

  /// No description provided for @stockOutCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 out of stock} other{{count} out of stock}}'**
  String stockOutCount(int count);

  /// No description provided for @stockLowCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 running low} other{{count} running low}}'**
  String stockLowCount(int count);

  /// No description provided for @stockFullList.
  ///
  /// In en, this message translates to:
  /// **'See the full list'**
  String get stockFullList;

  /// No description provided for @allItems.
  ///
  /// In en, this message translates to:
  /// **'All items'**
  String get allItems;

  /// No description provided for @stockLooksGood.
  ///
  /// In en, this message translates to:
  /// **'Stock levels look good'**
  String get stockLooksGood;

  /// No description provided for @recentSales.
  ///
  /// In en, this message translates to:
  /// **'Recent sales'**
  String get recentSales;

  /// No description provided for @allSales.
  ///
  /// In en, this message translates to:
  /// **'All sales'**
  String get allSales;

  /// No description provided for @noSalesYet.
  ///
  /// In en, this message translates to:
  /// **'No sales yet'**
  String get noSalesYet;

  /// No description provided for @noSalesLast30Days.
  ///
  /// In en, this message translates to:
  /// **'No sales in the last 30 days'**
  String get noSalesLast30Days;

  /// No description provided for @dueAmount.
  ///
  /// In en, this message translates to:
  /// **'Due {amount}'**
  String dueAmount(String amount);

  /// No description provided for @leftInStock.
  ///
  /// In en, this message translates to:
  /// **'{count} left'**
  String leftInStock(String count);

  /// No description provided for @mySalesToday.
  ///
  /// In en, this message translates to:
  /// **'My sales today'**
  String get mySalesToday;

  /// No description provided for @invoicesReceived.
  ///
  /// In en, this message translates to:
  /// **'{count} invoices · {amount} received'**
  String invoicesReceived(int count, String amount);

  /// No description provided for @myRecentSales.
  ///
  /// In en, this message translates to:
  /// **'My recent sales'**
  String get myRecentSales;

  /// No description provided for @noSalesToday.
  ///
  /// In en, this message translates to:
  /// **'No sales yet today'**
  String get noSalesToday;

  /// No description provided for @legendSales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get legendSales;

  /// No description provided for @legendPurchases.
  ///
  /// In en, this message translates to:
  /// **'Purchases'**
  String get legendPurchases;

  /// No description provided for @legendExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get legendExpenses;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Items, customers, memos, features…'**
  String get searchHint;

  /// No description provided for @searchEverything.
  ///
  /// In en, this message translates to:
  /// **'Search everything'**
  String get searchEverything;

  /// No description provided for @searchEverythingHelp.
  ///
  /// In en, this message translates to:
  /// **'Find items by name or barcode, customers and suppliers, and sales by memo, customer, item or serial number. Type \"installments\" or \"memo settings\" to open that page.'**
  String get searchEverythingHelp;

  /// No description provided for @nothingMatches.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches \"{query}\"'**
  String nothingMatches(String query);

  /// No description provided for @searchShowingFirst.
  ///
  /// In en, this message translates to:
  /// **'Showing the first {shown} of {total}. Type more to narrow it down.'**
  String searchShowingFirst(int shown, int total);

  /// No description provided for @scanToSearch.
  ///
  /// In en, this message translates to:
  /// **'Scan to search'**
  String get scanToSearch;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @appLock.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get appLock;

  /// No description provided for @appLockBiometric.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint / face or PIN when opening the app'**
  String get appLockBiometric;

  /// No description provided for @appLockPin.
  ///
  /// In en, this message translates to:
  /// **'PIN when opening the app'**
  String get appLockPin;

  /// No description provided for @lockAfter.
  ///
  /// In en, this message translates to:
  /// **'Lock after'**
  String get lockAfter;

  /// No description provided for @lockImmediately.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get lockImmediately;

  /// No description provided for @lockAfterMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes in the background'**
  String lockAfterMinutes(int minutes);

  /// No description provided for @minutesCount.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String minutesCount(int minutes);

  /// No description provided for @changePin.
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get changePin;

  /// No description provided for @pinChanged.
  ///
  /// In en, this message translates to:
  /// **'PIN changed'**
  String get pinChanged;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Use system setting'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @usePhoneLanguage.
  ///
  /// In en, this message translates to:
  /// **'Use phone language'**
  String get usePhoneLanguage;

  /// No description provided for @invoicesAndScanning.
  ///
  /// In en, this message translates to:
  /// **'Invoices and scanning'**
  String get invoicesAndScanning;

  /// No description provided for @invoiceFormat.
  ///
  /// In en, this message translates to:
  /// **'Invoice format'**
  String get invoiceFormat;

  /// No description provided for @invoiceFormatTitle.
  ///
  /// In en, this message translates to:
  /// **'Share and print invoices as'**
  String get invoiceFormatTitle;

  /// No description provided for @askEveryTime.
  ///
  /// In en, this message translates to:
  /// **'Ask every time'**
  String get askEveryTime;

  /// No description provided for @a4Invoice.
  ///
  /// In en, this message translates to:
  /// **'A4 invoice'**
  String get a4Invoice;

  /// No description provided for @a5Invoice.
  ///
  /// In en, this message translates to:
  /// **'A5 invoice (medium)'**
  String get a5Invoice;

  /// No description provided for @receipt80mm.
  ///
  /// In en, this message translates to:
  /// **'80 mm receipt'**
  String get receipt80mm;

  /// No description provided for @receipt80mmPrinter.
  ///
  /// In en, this message translates to:
  /// **'80 mm receipt (thermal printer)'**
  String get receipt80mmPrinter;

  /// No description provided for @receipt58mm.
  ///
  /// In en, this message translates to:
  /// **'58 mm receipt'**
  String get receipt58mm;

  /// No description provided for @receipt58mmPrinter.
  ///
  /// In en, this message translates to:
  /// **'58 mm receipt (thermal printer)'**
  String get receipt58mmPrinter;

  /// No description provided for @beepOnScan.
  ///
  /// In en, this message translates to:
  /// **'Beep on scan'**
  String get beepOnScan;

  /// No description provided for @vibrateOnScan.
  ///
  /// In en, this message translates to:
  /// **'Vibrate on scan'**
  String get vibrateOnScan;

  /// No description provided for @autoZoomOnScan.
  ///
  /// In en, this message translates to:
  /// **'Auto zoom while scanning'**
  String get autoZoomOnScan;

  /// No description provided for @autoZoomOnScanHint.
  ///
  /// In en, this message translates to:
  /// **'Zooms in and out on its own until a code is read. Useful for small or out-of-reach labels.'**
  String get autoZoomOnScanHint;

  /// No description provided for @data.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get data;

  /// No description provided for @syncCatalogNow.
  ///
  /// In en, this message translates to:
  /// **'Sync catalog now'**
  String get syncCatalogNow;

  /// No description provided for @itemsSavedOnDevice.
  ///
  /// In en, this message translates to:
  /// **'{count} items saved on this device'**
  String itemsSavedOnDevice(int count);

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @server.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get server;

  /// No description provided for @newSale.
  ///
  /// In en, this message translates to:
  /// **'New sale'**
  String get newSale;

  /// No description provided for @editSaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit {invoice}'**
  String editSaleTitle(String invoice);

  /// No description provided for @saveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get saveDraft;

  /// No description provided for @searchOrAddItem.
  ///
  /// In en, this message translates to:
  /// **'Search or add item'**
  String get searchOrAddItem;

  /// No description provided for @cartEmpty.
  ///
  /// In en, this message translates to:
  /// **'Cart is empty'**
  String get cartEmpty;

  /// No description provided for @cartEmptyHelp.
  ///
  /// In en, this message translates to:
  /// **'Search, scan a barcode, or take a photo to add items.'**
  String get cartEmptyHelp;

  /// No description provided for @cartEmptyHelpNoScan.
  ///
  /// In en, this message translates to:
  /// **'Search or take a photo to add items.'**
  String get cartEmptyHelpNoScan;

  /// No description provided for @subtotal.
  ///
  /// In en, this message translates to:
  /// **'Subtotal'**
  String get subtotal;

  /// No description provided for @discount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get discount;

  /// No description provided for @discountInTaka.
  ///
  /// In en, this message translates to:
  /// **'Discount in taka'**
  String get discountInTaka;

  /// No description provided for @discountInPercent.
  ///
  /// In en, this message translates to:
  /// **'Discount in percent'**
  String get discountInPercent;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @itemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String itemCount(int count);

  /// No description provided for @collect.
  ///
  /// In en, this message translates to:
  /// **'Collect'**
  String get collect;

  /// No description provided for @walkInCustomer.
  ///
  /// In en, this message translates to:
  /// **'Walk-in customer'**
  String get walkInCustomer;

  /// No description provided for @tapToChooseCustomer.
  ///
  /// In en, this message translates to:
  /// **'Tap to choose a customer'**
  String get tapToChooseCustomer;

  /// No description provided for @customer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get customer;

  /// No description provided for @customerName.
  ///
  /// In en, this message translates to:
  /// **'Customer name'**
  String get customerName;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @removeCustomer.
  ///
  /// In en, this message translates to:
  /// **'Remove customer'**
  String get removeCustomer;

  /// No description provided for @walkInDetails.
  ///
  /// In en, this message translates to:
  /// **'Walk-in details'**
  String get walkInDetails;

  /// No description provided for @pickSerial.
  ///
  /// In en, this message translates to:
  /// **'Pick serial'**
  String get pickSerial;

  /// No description provided for @serialCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 serial} other{{count} serials}}'**
  String serialCount(int count);

  /// No description provided for @onlyInStock.
  ///
  /// In en, this message translates to:
  /// **'Only {count} in stock'**
  String onlyInStock(String count);

  /// No description provided for @warrantyWithLabel.
  ///
  /// In en, this message translates to:
  /// **'Warranty {label}'**
  String warrantyWithLabel(String label);

  /// No description provided for @pricePer.
  ///
  /// In en, this message translates to:
  /// **'Price per {unit}'**
  String pricePer(String unit);

  /// No description provided for @maxPrice.
  ///
  /// In en, this message translates to:
  /// **'Max {amount}'**
  String maxPrice(String amount);

  /// No description provided for @priceAboveMax.
  ///
  /// In en, this message translates to:
  /// **'Price can’t be above {amount}'**
  String priceAboveMax(String amount);

  /// No description provided for @warranty.
  ///
  /// In en, this message translates to:
  /// **'Warranty'**
  String get warranty;

  /// No description provided for @quantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantity;

  /// No description provided for @unit.
  ///
  /// In en, this message translates to:
  /// **'unit'**
  String get unit;

  /// No description provided for @collectPayment.
  ///
  /// In en, this message translates to:
  /// **'Collect payment'**
  String get collectPayment;

  /// No description provided for @amountReceived.
  ///
  /// In en, this message translates to:
  /// **'Amount received'**
  String get amountReceived;

  /// No description provided for @exact.
  ///
  /// In en, this message translates to:
  /// **'Exact'**
  String get exact;

  /// No description provided for @giveChange.
  ///
  /// In en, this message translates to:
  /// **'Give change {amount}'**
  String giveChange(String amount);

  /// No description provided for @willBeDue.
  ///
  /// In en, this message translates to:
  /// **'{amount} will be due'**
  String willBeDue(String amount);

  /// No description provided for @addCustomerToTrackDue.
  ///
  /// In en, this message translates to:
  /// **'{amount} will be due (add a customer to track it)'**
  String addCustomerToTrackDue(String amount);

  /// No description provided for @noteOptional.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get noteOptional;

  /// No description provided for @attachPhotoOptional.
  ///
  /// In en, this message translates to:
  /// **'Attach photo (optional)'**
  String get attachPhotoOptional;

  /// No description provided for @noteAndPhotoOptional.
  ///
  /// In en, this message translates to:
  /// **'Note & photo (optional)'**
  String get noteAndPhotoOptional;

  /// No description provided for @completeSale.
  ///
  /// In en, this message translates to:
  /// **'Complete sale'**
  String get completeSale;

  /// No description provided for @saleCompleted.
  ///
  /// In en, this message translates to:
  /// **'Sale completed'**
  String get saleCompleted;

  /// No description provided for @draftSaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved'**
  String get draftSaved;

  /// No description provided for @shareInvoice.
  ///
  /// In en, this message translates to:
  /// **'Share invoice'**
  String get shareInvoice;

  /// No description provided for @viewSale.
  ///
  /// In en, this message translates to:
  /// **'View sale'**
  String get viewSale;

  /// No description provided for @restoredCart.
  ///
  /// In en, this message translates to:
  /// **'Restored your unsaved cart'**
  String get restoredCart;

  /// No description provided for @startOver.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get startOver;

  /// No description provided for @leaveSaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave this sale?'**
  String get leaveSaleTitle;

  /// No description provided for @leaveSaleBody.
  ///
  /// In en, this message translates to:
  /// **'The cart is saved on this phone. Open New sale again to continue.'**
  String get leaveSaleBody;

  /// No description provided for @keepCartForLater.
  ///
  /// In en, this message translates to:
  /// **'Keep cart for later'**
  String get keepCartForLater;

  /// No description provided for @discardSale.
  ///
  /// In en, this message translates to:
  /// **'Discard sale'**
  String get discardSale;

  /// No description provided for @stay.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get stay;

  /// No description provided for @noItemForCode.
  ///
  /// In en, this message translates to:
  /// **'No item found for {code}'**
  String noItemForCode(String code);

  /// No description provided for @createItem.
  ///
  /// In en, this message translates to:
  /// **'Create item'**
  String get createItem;

  /// No description provided for @addAtLeastOneItem.
  ///
  /// In en, this message translates to:
  /// **'Add at least one item'**
  String get addAtLeastOneItem;

  /// No description provided for @pickSerialsFor.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Pick 1 serial number for {name}} other{Pick {count} serial numbers for {name}}}'**
  String pickSerialsFor(int count, String name);

  /// No description provided for @serialAlreadySold.
  ///
  /// In en, this message translates to:
  /// **'Serial {serial} is already sold'**
  String serialAlreadySold(String serial);

  /// No description provided for @roundDown.
  ///
  /// In en, this message translates to:
  /// **'Round down'**
  String get roundDown;

  /// No description provided for @discountAmount.
  ///
  /// In en, this message translates to:
  /// **'Discount amount'**
  String get discountAmount;

  /// No description provided for @removedItem.
  ///
  /// In en, this message translates to:
  /// **'Removed {name}'**
  String removedItem(String name);

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @saleUpdated.
  ///
  /// In en, this message translates to:
  /// **'Sale updated'**
  String get saleUpdated;

  /// No description provided for @noAccessSales.
  ///
  /// In en, this message translates to:
  /// **'Your role can\'t create sales.'**
  String get noAccessSales;

  /// No description provided for @editSale.
  ///
  /// In en, this message translates to:
  /// **'Edit sale'**
  String get editSale;

  /// No description provided for @discardSaleChanges.
  ///
  /// In en, this message translates to:
  /// **'Your changes to this sale won\'t be saved.'**
  String get discardSaleChanges;

  /// No description provided for @serialNumbersFor.
  ///
  /// In en, this message translates to:
  /// **'Serial numbers · {name}'**
  String serialNumbersFor(String name);

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @noSerialsInStock.
  ///
  /// In en, this message translates to:
  /// **'No serials in stock'**
  String get noSerialsInStock;

  /// No description provided for @receiveSerialsFirst.
  ///
  /// In en, this message translates to:
  /// **'Receive stock with serial numbers first.'**
  String get receiveSerialsFirst;

  /// No description provided for @useSerials.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Use 1 serial} other{Use {count} serials}}'**
  String useSerials(int count);

  /// No description provided for @scanItems.
  ///
  /// In en, this message translates to:
  /// **'Scan items'**
  String get scanItems;

  /// No description provided for @scanItemsHint.
  ///
  /// In en, this message translates to:
  /// **'Scan barcodes or serial numbers'**
  String get scanItemsHint;

  /// No description provided for @scanSerials.
  ///
  /// In en, this message translates to:
  /// **'Scan serials'**
  String get scanSerials;

  /// No description provided for @removeLine.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeLine;

  /// No description provided for @sales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get sales;

  /// No description provided for @searchSalesHint.
  ///
  /// In en, this message translates to:
  /// **'Invoice, customer, item or serial'**
  String get searchSalesHint;

  /// No description provided for @payment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get payment;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @totalSales.
  ///
  /// In en, this message translates to:
  /// **'Total sales'**
  String get totalSales;

  /// No description provided for @received.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get received;

  /// No description provided for @due.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get due;

  /// No description provided for @profit.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get profit;

  /// No description provided for @invoicesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 invoice} other{{count} invoices}}'**
  String invoicesCount(int count);

  /// No description provided for @noSalesMatch.
  ///
  /// In en, this message translates to:
  /// **'No sales match'**
  String get noSalesMatch;

  /// No description provided for @firstSaleHint.
  ///
  /// In en, this message translates to:
  /// **'Tap + to make your first sale.'**
  String get firstSaleHint;

  /// No description provided for @collectAmount.
  ///
  /// In en, this message translates to:
  /// **'Collect {amount}'**
  String collectAmount(String amount);

  /// No description provided for @returnItems.
  ///
  /// In en, this message translates to:
  /// **'Return items'**
  String get returnItems;

  /// No description provided for @callCustomer.
  ///
  /// In en, this message translates to:
  /// **'Call customer'**
  String get callCustomer;

  /// No description provided for @deleteSaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {invoice}?'**
  String deleteSaleTitle(String invoice);

  /// No description provided for @deleteSaleBody.
  ///
  /// In en, this message translates to:
  /// **'Stock and serial numbers are restored and the customer balance is adjusted. This cannot be undone.'**
  String get deleteSaleBody;

  /// No description provided for @deleteSale.
  ///
  /// In en, this message translates to:
  /// **'Delete sale'**
  String get deleteSale;

  /// No description provided for @saleDeleted.
  ///
  /// In en, this message translates to:
  /// **'Sale deleted'**
  String get saleDeleted;

  /// No description provided for @method.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get method;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @attachment.
  ///
  /// In en, this message translates to:
  /// **'Attachment'**
  String get attachment;

  /// No description provided for @addressLine.
  ///
  /// In en, this message translates to:
  /// **'Address: {address}'**
  String addressLine(String address);

  /// No description provided for @printAs.
  ///
  /// In en, this message translates to:
  /// **'Print as'**
  String get printAs;

  /// No description provided for @shareAs.
  ///
  /// In en, this message translates to:
  /// **'Share as'**
  String get shareAs;

  /// No description provided for @sale.
  ///
  /// In en, this message translates to:
  /// **'Sale'**
  String get sale;

  /// No description provided for @noItemWithCode.
  ///
  /// In en, this message translates to:
  /// **'No item with code {code}'**
  String noItemWithCode(String code);

  /// No description provided for @products.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get products;

  /// No description provided for @services.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get services;

  /// No description provided for @searchNameOrCode.
  ///
  /// In en, this message translates to:
  /// **'Search name or code'**
  String get searchNameOrCode;

  /// No description provided for @findItem.
  ///
  /// In en, this message translates to:
  /// **'Find item'**
  String get findItem;

  /// No description provided for @stock.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get stock;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @inStock.
  ///
  /// In en, this message translates to:
  /// **'In stock'**
  String get inStock;

  /// No description provided for @showingSavedItems.
  ///
  /// In en, this message translates to:
  /// **'Showing saved items. {error}'**
  String showingSavedItems(String error);

  /// No description provided for @noProductsYet.
  ///
  /// In en, this message translates to:
  /// **'No products yet'**
  String get noProductsYet;

  /// No description provided for @noServicesYet.
  ///
  /// In en, this message translates to:
  /// **'No services yet'**
  String get noServicesYet;

  /// No description provided for @noMatch.
  ///
  /// In en, this message translates to:
  /// **'No match'**
  String get noMatch;

  /// No description provided for @addFirstProduct.
  ///
  /// In en, this message translates to:
  /// **'Tap + to add your first product.'**
  String get addFirstProduct;

  /// No description provided for @addFirstService.
  ///
  /// In en, this message translates to:
  /// **'Tap + to add your first service.'**
  String get addFirstService;

  /// No description provided for @productsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 product} other{{count} products}}'**
  String productsCount(int count);

  /// No description provided for @servicesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 service} other{{count} services}}'**
  String servicesCount(int count);

  /// No description provided for @syncedAgo.
  ///
  /// In en, this message translates to:
  /// **'synced {ago}'**
  String syncedAgo(String ago);

  /// No description provided for @quantityInStock.
  ///
  /// In en, this message translates to:
  /// **'{quantity} in stock'**
  String quantityInStock(String quantity);

  /// No description provided for @costAmount.
  ///
  /// In en, this message translates to:
  /// **'Cost {amount}'**
  String costAmount(String amount);

  /// No description provided for @item.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get item;

  /// No description provided for @deleteItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deleteItemTitle(String name);

  /// No description provided for @deleteItemBody.
  ///
  /// In en, this message translates to:
  /// **'Items used in sales or purchases can\'t be deleted — set them inactive instead.'**
  String get deleteItemBody;

  /// No description provided for @itemDeleted.
  ///
  /// In en, this message translates to:
  /// **'Item deleted'**
  String get itemDeleted;

  /// No description provided for @adjustStock.
  ///
  /// In en, this message translates to:
  /// **'Adjust stock'**
  String get adjustStock;

  /// No description provided for @codeLabel.
  ///
  /// In en, this message translates to:
  /// **'Code {code}'**
  String codeLabel(String code);

  /// No description provided for @salePrice.
  ///
  /// In en, this message translates to:
  /// **'Sale price'**
  String get salePrice;

  /// No description provided for @pricePerUnit.
  ///
  /// In en, this message translates to:
  /// **'{price} per {unit}'**
  String pricePerUnit(String price, String unit);

  /// No description provided for @perUnit.
  ///
  /// In en, this message translates to:
  /// **'per {unit}'**
  String perUnit(String unit);

  /// No description provided for @alertAt.
  ///
  /// In en, this message translates to:
  /// **'Alert at {count}'**
  String alertAt(String count);

  /// No description provided for @pricing.
  ///
  /// In en, this message translates to:
  /// **'Pricing'**
  String get pricing;

  /// No description provided for @purchasePrice.
  ///
  /// In en, this message translates to:
  /// **'Purchase price'**
  String get purchasePrice;

  /// No description provided for @belowCost.
  ///
  /// In en, this message translates to:
  /// **'This price is below what the item cost'**
  String get belowCost;

  /// No description provided for @stockOnHand.
  ///
  /// In en, this message translates to:
  /// **'{count} in stock'**
  String stockOnHand(String count);

  /// No description provided for @profitOnCost.
  ///
  /// In en, this message translates to:
  /// **'{percent} on cost'**
  String profitOnCost(String percent);

  /// No description provided for @mrp.
  ///
  /// In en, this message translates to:
  /// **'MRP'**
  String get mrp;

  /// No description provided for @wholesale.
  ///
  /// In en, this message translates to:
  /// **'Wholesale'**
  String get wholesale;

  /// No description provided for @wholesaleWithMin.
  ///
  /// In en, this message translates to:
  /// **'{price} (min {count})'**
  String wholesaleWithMin(String price, num count);

  /// No description provided for @maxSalePrice.
  ///
  /// In en, this message translates to:
  /// **'Max sale price'**
  String get maxSalePrice;

  /// No description provided for @tax.
  ///
  /// In en, this message translates to:
  /// **'Tax'**
  String get tax;

  /// No description provided for @showInOnlineStore.
  ///
  /// In en, this message translates to:
  /// **'Show in online store'**
  String get showInOnlineStore;

  /// No description provided for @publishesToStorefront.
  ///
  /// In en, this message translates to:
  /// **'Publishes this item to your storefront API'**
  String get publishesToStorefront;

  /// No description provided for @publishedOnline.
  ///
  /// In en, this message translates to:
  /// **'Published online'**
  String get publishedOnline;

  /// No description provided for @removedFromOnlineStore.
  ///
  /// In en, this message translates to:
  /// **'Removed from online store'**
  String get removedFromOnlineStore;

  /// No description provided for @serialNumbersInStock.
  ///
  /// In en, this message translates to:
  /// **'Serial numbers ({count} in stock)'**
  String serialNumbersInStock(int count);

  /// No description provided for @noSerialNumbersYet.
  ///
  /// In en, this message translates to:
  /// **'No serial numbers yet'**
  String get noSerialNumbersYet;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @stockHistory.
  ///
  /// In en, this message translates to:
  /// **'Stock history'**
  String get stockHistory;

  /// No description provided for @noMovementsYet.
  ///
  /// In en, this message translates to:
  /// **'No movements yet'**
  String get noMovementsYet;

  /// No description provided for @nowInStock.
  ///
  /// In en, this message translates to:
  /// **'{name} · now {count}'**
  String nowInStock(String name, String count);

  /// No description provided for @addStock.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addStock;

  /// No description provided for @reduceStock.
  ///
  /// In en, this message translates to:
  /// **'Reduce'**
  String get reduceStock;

  /// No description provided for @scanNewSerials.
  ///
  /// In en, this message translates to:
  /// **'Scan new serials'**
  String get scanNewSerials;

  /// No description provided for @scanSerialsToRemove.
  ///
  /// In en, this message translates to:
  /// **'Scan serials to remove'**
  String get scanSerialsToRemove;

  /// No description provided for @serialsEqualQuantity.
  ///
  /// In en, this message translates to:
  /// **'{count} serial(s) = quantity'**
  String serialsEqualQuantity(int count);

  /// No description provided for @serialsToRemove.
  ///
  /// In en, this message translates to:
  /// **'Serials to remove'**
  String get serialsToRemove;

  /// No description provided for @chooseSerials.
  ///
  /// In en, this message translates to:
  /// **'Choose serials'**
  String get chooseSerials;

  /// No description provided for @chooseFromStock.
  ///
  /// In en, this message translates to:
  /// **'Choose from {count} in stock'**
  String chooseFromStock(int count);

  /// No description provided for @removeSerialsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Remove serials} =1{Remove 1 serial} other{Remove {count} serials}}'**
  String removeSerialsCount(int count);

  /// No description provided for @serialsSelectedOf.
  ///
  /// In en, this message translates to:
  /// **'{selected} of {total} selected'**
  String serialsSelectedOf(int selected, int total);

  /// No description provided for @selectAllCount.
  ///
  /// In en, this message translates to:
  /// **'Select all ({count})'**
  String selectAllCount(int count);

  /// No description provided for @pickUnitsLeavingShelf.
  ///
  /// In en, this message translates to:
  /// **'Pick the units leaving the shelf.'**
  String get pickUnitsLeavingShelf;

  /// No description provided for @pickSerialsToAdjust.
  ///
  /// In en, this message translates to:
  /// **'Pick at least one serial'**
  String get pickSerialsToAdjust;

  /// No description provided for @allCount.
  ///
  /// In en, this message translates to:
  /// **'All ({count})'**
  String allCount(num count);

  /// No description provided for @tracking.
  ///
  /// In en, this message translates to:
  /// **'Tracking'**
  String get tracking;

  /// No description provided for @serialTracked.
  ///
  /// In en, this message translates to:
  /// **'Serial numbers'**
  String get serialTracked;

  /// No description provided for @quantityTracked.
  ///
  /// In en, this message translates to:
  /// **'Quantity only'**
  String get quantityTracked;

  /// No description provided for @serialTag.
  ///
  /// In en, this message translates to:
  /// **'Serial'**
  String get serialTag;

  /// No description provided for @costPerUnit.
  ///
  /// In en, this message translates to:
  /// **'Cost per unit'**
  String get costPerUnit;

  /// No description provided for @reason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reason;

  /// No description provided for @addStockReasonHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Opening stock, found'**
  String get addStockReasonHint;

  /// No description provided for @reduceStockReasonHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Damaged, lost'**
  String get reduceStockReasonHint;

  /// No description provided for @enterQuantity.
  ///
  /// In en, this message translates to:
  /// **'Enter a quantity'**
  String get enterQuantity;

  /// No description provided for @stockUpdated.
  ///
  /// In en, this message translates to:
  /// **'Stock updated'**
  String get stockUpdated;

  /// No description provided for @addStockAction.
  ///
  /// In en, this message translates to:
  /// **'Add stock'**
  String get addStockAction;

  /// No description provided for @reduceStockAction.
  ///
  /// In en, this message translates to:
  /// **'Reduce stock'**
  String get reduceStockAction;

  /// No description provided for @flash.
  ///
  /// In en, this message translates to:
  /// **'Flash'**
  String get flash;

  /// No description provided for @switchCamera.
  ///
  /// In en, this message translates to:
  /// **'Switch camera'**
  String get switchCamera;

  /// No description provided for @pointCameraHint.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at a barcode or QR code'**
  String get pointCameraHint;

  /// No description provided for @scanNotFound.
  ///
  /// In en, this message translates to:
  /// **'Not found'**
  String get scanNotFound;

  /// No description provided for @scanAlreadySold.
  ///
  /// In en, this message translates to:
  /// **'Already sold'**
  String get scanAlreadySold;

  /// No description provided for @scanAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'Already added'**
  String get scanAlreadyAdded;

  /// No description provided for @scanNotForThisItem.
  ///
  /// In en, this message translates to:
  /// **'Not this item\'s serial'**
  String get scanNotForThisItem;

  /// No description provided for @scanLookupFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check this code'**
  String get scanLookupFailed;

  /// No description provided for @serialAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'Serial {serial} is already on the list'**
  String serialAlreadyAdded(String serial);

  /// No description provided for @serialNotForThisItem.
  ///
  /// In en, this message translates to:
  /// **'Serial {serial} is not one of this item\'s'**
  String serialNotForThisItem(String serial);

  /// No description provided for @scannedItemsAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Scanned items appear here'**
  String get scannedItemsAppearHere;

  /// No description provided for @lastScanned.
  ///
  /// In en, this message translates to:
  /// **'Last: {code}'**
  String lastScanned(String code);

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @selectDate.
  ///
  /// In en, this message translates to:
  /// **'Select date'**
  String get selectDate;

  /// No description provided for @photos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get photos;

  /// No description provided for @addPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get addPhoto;

  /// No description provided for @cover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get cover;

  /// No description provided for @customers.
  ///
  /// In en, this message translates to:
  /// **'Customers'**
  String get customers;

  /// No description provided for @suppliers.
  ///
  /// In en, this message translates to:
  /// **'Suppliers'**
  String get suppliers;

  /// No description provided for @supplier.
  ///
  /// In en, this message translates to:
  /// **'Supplier'**
  String get supplier;

  /// No description provided for @party.
  ///
  /// In en, this message translates to:
  /// **'Party'**
  String get party;

  /// No description provided for @searchByName.
  ///
  /// In en, this message translates to:
  /// **'Search by name'**
  String get searchByName;

  /// No description provided for @searchNameOrPhone.
  ///
  /// In en, this message translates to:
  /// **'Search name, phone or area'**
  String get searchNameOrPhone;

  /// No description provided for @partyFilterToCollect.
  ///
  /// In en, this message translates to:
  /// **'To collect'**
  String get partyFilterToCollect;

  /// No description provided for @partyFilterToPay.
  ///
  /// In en, this message translates to:
  /// **'To pay'**
  String get partyFilterToPay;

  /// No description provided for @partyFilterAdvance.
  ///
  /// In en, this message translates to:
  /// **'Advance'**
  String get partyFilterAdvance;

  /// No description provided for @partySortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get partySortNewest;

  /// No description provided for @partySortName.
  ///
  /// In en, this message translates to:
  /// **'Name A–Z'**
  String get partySortName;

  /// No description provided for @partySortBalance.
  ///
  /// In en, this message translates to:
  /// **'Biggest balance first'**
  String get partySortBalance;

  /// No description provided for @partyTotalToCollect.
  ///
  /// In en, this message translates to:
  /// **'Total to collect'**
  String get partyTotalToCollect;

  /// No description provided for @partyTotalToPay.
  ///
  /// In en, this message translates to:
  /// **'Total to pay'**
  String get partyTotalToPay;

  /// No description provided for @partyTotalAdvance.
  ///
  /// In en, this message translates to:
  /// **'Paid in advance'**
  String get partyTotalAdvance;

  /// No description provided for @partyNobodyOwes.
  ///
  /// In en, this message translates to:
  /// **'Nobody owes you anything'**
  String get partyNobodyOwes;

  /// No description provided for @partyOweNobody.
  ///
  /// In en, this message translates to:
  /// **'You owe no supplier anything'**
  String get partyOweNobody;

  /// No description provided for @partyCustomersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 customer} other{{count} customers}}'**
  String partyCustomersCount(int count);

  /// No description provided for @partySuppliersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 supplier} other{{count} suppliers}}'**
  String partySuppliersCount(int count);

  /// No description provided for @noCustomersYet.
  ///
  /// In en, this message translates to:
  /// **'No customers yet'**
  String get noCustomersYet;

  /// No description provided for @noSuppliersYet.
  ///
  /// In en, this message translates to:
  /// **'No suppliers yet'**
  String get noSuppliersYet;

  /// No description provided for @addCustomer.
  ///
  /// In en, this message translates to:
  /// **'Add customer'**
  String get addCustomer;

  /// No description provided for @addSupplier.
  ///
  /// In en, this message translates to:
  /// **'Add supplier'**
  String get addSupplier;

  /// No description provided for @whatsapp.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get whatsapp;

  /// No description provided for @callNumber.
  ///
  /// In en, this message translates to:
  /// **'Call {phone}'**
  String callNumber(String phone);

  /// No description provided for @makePayment.
  ///
  /// In en, this message translates to:
  /// **'Make payment'**
  String get makePayment;

  /// No description provided for @pay.
  ///
  /// In en, this message translates to:
  /// **'Pay'**
  String get pay;

  /// No description provided for @toCollect.
  ///
  /// In en, this message translates to:
  /// **'to collect'**
  String get toCollect;

  /// No description provided for @toPay.
  ///
  /// In en, this message translates to:
  /// **'to pay'**
  String get toPay;

  /// No description provided for @advance.
  ///
  /// In en, this message translates to:
  /// **'advance'**
  String get advance;

  /// No description provided for @shareStatement.
  ///
  /// In en, this message translates to:
  /// **'Share statement'**
  String get shareStatement;

  /// No description provided for @deletePartyBody.
  ///
  /// In en, this message translates to:
  /// **'Parties with sales, purchases or payments can\'t be deleted.'**
  String get deletePartyBody;

  /// No description provided for @partyDeleted.
  ///
  /// In en, this message translates to:
  /// **'Party deleted'**
  String get partyDeleted;

  /// No description provided for @allSettled.
  ///
  /// In en, this message translates to:
  /// **'All settled'**
  String get allSettled;

  /// No description provided for @youWillCollect.
  ///
  /// In en, this message translates to:
  /// **'You will collect'**
  String get youWillCollect;

  /// No description provided for @youWillPay.
  ///
  /// In en, this message translates to:
  /// **'You will pay'**
  String get youWillPay;

  /// No description provided for @advanceBalance.
  ///
  /// In en, this message translates to:
  /// **'Advance balance'**
  String get advanceBalance;

  /// No description provided for @dueReminder.
  ///
  /// In en, this message translates to:
  /// **'Hello {name}, your due balance is {amount}. Thank you!'**
  String dueReminder(String name, String amount);

  /// No description provided for @contact.
  ///
  /// In en, this message translates to:
  /// **'Contact'**
  String get contact;

  /// No description provided for @activity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activity;

  /// No description provided for @noTransactionsYet.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet'**
  String get noTransactionsYet;

  /// No description provided for @purchase.
  ///
  /// In en, this message translates to:
  /// **'Purchase'**
  String get purchase;

  /// No description provided for @expense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get expense;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @partyAdded.
  ///
  /// In en, this message translates to:
  /// **'{name} added'**
  String partyAdded(String name);

  /// No description provided for @editParty.
  ///
  /// In en, this message translates to:
  /// **'Edit party'**
  String get editParty;

  /// No description provided for @newParty.
  ///
  /// In en, this message translates to:
  /// **'New party'**
  String get newParty;

  /// No description provided for @photo.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get photo;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @nameRequired.
  ///
  /// In en, this message translates to:
  /// **'Name is required'**
  String get nameRequired;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// No description provided for @openingBalance.
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get openingBalance;

  /// No description provided for @customerBalanceHelp.
  ///
  /// In en, this message translates to:
  /// **'Positive = customer owes you'**
  String get customerBalanceHelp;

  /// No description provided for @supplierBalanceHelp.
  ///
  /// In en, this message translates to:
  /// **'Positive = you owe the supplier'**
  String get supplierBalanceHelp;

  /// No description provided for @wholeNumber.
  ///
  /// In en, this message translates to:
  /// **'Whole number'**
  String get wholeNumber;

  /// No description provided for @addParty.
  ///
  /// In en, this message translates to:
  /// **'Add party'**
  String get addParty;

  /// No description provided for @payments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get payments;

  /// No description provided for @paidOut.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paidOut;

  /// No description provided for @noPaymentsYet.
  ///
  /// In en, this message translates to:
  /// **'No payments yet'**
  String get noPaymentsYet;

  /// No description provided for @totalReceived.
  ///
  /// In en, this message translates to:
  /// **'Total received'**
  String get totalReceived;

  /// No description provided for @totalPaid.
  ///
  /// In en, this message translates to:
  /// **'Total paid'**
  String get totalPaid;

  /// No description provided for @paymentsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments}}'**
  String paymentsCount(int count);

  /// No description provided for @shareReceipt.
  ///
  /// In en, this message translates to:
  /// **'Share receipt'**
  String get shareReceipt;

  /// No description provided for @deletePaymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this payment?'**
  String get deletePaymentTitle;

  /// No description provided for @deletePaymentBody.
  ///
  /// In en, this message translates to:
  /// **'The party balance is restored.'**
  String get deletePaymentBody;

  /// No description provided for @paymentDeleted.
  ///
  /// In en, this message translates to:
  /// **'Payment deleted'**
  String get paymentDeleted;

  /// No description provided for @receivedFrom.
  ///
  /// In en, this message translates to:
  /// **'Received from {name}'**
  String receivedFrom(String name);

  /// No description provided for @paidTo.
  ///
  /// In en, this message translates to:
  /// **'Paid to {name}'**
  String paidTo(String name);

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @receiptNo.
  ///
  /// In en, this message translates to:
  /// **'Receipt no.'**
  String get receiptNo;

  /// No description provided for @reference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get reference;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @openParty.
  ///
  /// In en, this message translates to:
  /// **'Open party'**
  String get openParty;

  /// No description provided for @chooseParty.
  ///
  /// In en, this message translates to:
  /// **'Choose a party'**
  String get chooseParty;

  /// No description provided for @enterAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount'**
  String get enterAmount;

  /// No description provided for @paymentReceived.
  ///
  /// In en, this message translates to:
  /// **'Payment received'**
  String get paymentReceived;

  /// No description provided for @paymentRecorded.
  ///
  /// In en, this message translates to:
  /// **'Payment recorded'**
  String get paymentRecorded;

  /// No description provided for @editPayment.
  ///
  /// In en, this message translates to:
  /// **'Edit payment'**
  String get editPayment;

  /// No description provided for @chooseCustomer.
  ///
  /// In en, this message translates to:
  /// **'Choose customer'**
  String get chooseCustomer;

  /// No description provided for @chooseSupplier.
  ///
  /// In en, this message translates to:
  /// **'Choose supplier'**
  String get chooseSupplier;

  /// No description provided for @noBalance.
  ///
  /// In en, this message translates to:
  /// **'No balance'**
  String get noBalance;

  /// No description provided for @balanceAmount.
  ///
  /// In en, this message translates to:
  /// **'Balance {amount}'**
  String balanceAmount(String amount);

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// No description provided for @fullBalance.
  ///
  /// In en, this message translates to:
  /// **'Full balance {amount}'**
  String fullBalance(String amount);

  /// No description provided for @applyToInvoices.
  ///
  /// In en, this message translates to:
  /// **'Apply to invoices'**
  String get applyToInvoices;

  /// No description provided for @auto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get auto;

  /// No description provided for @invoiceDue.
  ///
  /// In en, this message translates to:
  /// **'{invoice} · due {amount}'**
  String invoiceDue(String invoice, String amount);

  /// No description provided for @applying.
  ///
  /// In en, this message translates to:
  /// **'applying {amount}'**
  String applying(String amount);

  /// No description provided for @allocatedTooMuch.
  ///
  /// In en, this message translates to:
  /// **'Allocated more than the amount'**
  String get allocatedTooMuch;

  /// No description provided for @detailsSection.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get detailsSection;

  /// No description provided for @referenceTrxId.
  ///
  /// In en, this message translates to:
  /// **'Reference / TrxID'**
  String get referenceTrxId;

  /// No description provided for @receiptPhoto.
  ///
  /// In en, this message translates to:
  /// **'Receipt photo'**
  String get receiptPhoto;

  /// No description provided for @saveAmount.
  ///
  /// In en, this message translates to:
  /// **'Save {amount}'**
  String saveAmount(String amount);

  /// No description provided for @savePayment.
  ///
  /// In en, this message translates to:
  /// **'Save payment'**
  String get savePayment;

  /// No description provided for @catRent.
  ///
  /// In en, this message translates to:
  /// **'Shop rent'**
  String get catRent;

  /// No description provided for @catUtilities.
  ///
  /// In en, this message translates to:
  /// **'Power, water, gas'**
  String get catUtilities;

  /// No description provided for @catSalaries.
  ///
  /// In en, this message translates to:
  /// **'Salaries'**
  String get catSalaries;

  /// No description provided for @catTransportation.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get catTransportation;

  /// No description provided for @catSupplies.
  ///
  /// In en, this message translates to:
  /// **'Shop supplies'**
  String get catSupplies;

  /// No description provided for @catMarketing.
  ///
  /// In en, this message translates to:
  /// **'Marketing'**
  String get catMarketing;

  /// No description provided for @catMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Repairs'**
  String get catMaintenance;

  /// No description provided for @catInsurance.
  ///
  /// In en, this message translates to:
  /// **'Insurance'**
  String get catInsurance;

  /// No description provided for @catTaxes.
  ///
  /// In en, this message translates to:
  /// **'Tax & licence'**
  String get catTaxes;

  /// No description provided for @catTeaCigarette.
  ///
  /// In en, this message translates to:
  /// **'Tea & snacks'**
  String get catTeaCigarette;

  /// No description provided for @catInstallment.
  ///
  /// In en, this message translates to:
  /// **'Loan installment'**
  String get catInstallment;

  /// No description provided for @catOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get catOther;

  /// No description provided for @noExpensesInPeriod.
  ///
  /// In en, this message translates to:
  /// **'No expenses in this period'**
  String get noExpensesInPeriod;

  /// No description provided for @firstPageTotal.
  ///
  /// In en, this message translates to:
  /// **'First page total'**
  String get firstPageTotal;

  /// No description provided for @totalForRange.
  ///
  /// In en, this message translates to:
  /// **'Total ({range})'**
  String totalForRange(String range);

  /// No description provided for @deleteExpenseTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this expense?'**
  String get deleteExpenseTitle;

  /// No description provided for @expenseDeleted.
  ///
  /// In en, this message translates to:
  /// **'Expense deleted'**
  String get expenseDeleted;

  /// No description provided for @paidToLabel.
  ///
  /// In en, this message translates to:
  /// **'Paid to'**
  String get paidToLabel;

  /// No description provided for @expenseSaved.
  ///
  /// In en, this message translates to:
  /// **'Expense saved'**
  String get expenseSaved;

  /// No description provided for @editExpense.
  ///
  /// In en, this message translates to:
  /// **'Edit expense'**
  String get editExpense;

  /// No description provided for @whatWasItFor.
  ///
  /// In en, this message translates to:
  /// **'What was it for?'**
  String get whatWasItFor;

  /// No description provided for @paidWith.
  ///
  /// In en, this message translates to:
  /// **'Paid with'**
  String get paidWith;

  /// No description provided for @paidToOptional.
  ///
  /// In en, this message translates to:
  /// **'Paid to (optional)'**
  String get paidToOptional;

  /// No description provided for @linkPartyOptional.
  ///
  /// In en, this message translates to:
  /// **'Link a party (optional)'**
  String get linkPartyOptional;

  /// No description provided for @referenceBillOptional.
  ///
  /// In en, this message translates to:
  /// **'Reference / bill no. (optional)'**
  String get referenceBillOptional;

  /// No description provided for @receipts.
  ///
  /// In en, this message translates to:
  /// **'Receipts'**
  String get receipts;

  /// No description provided for @saveExpense.
  ///
  /// In en, this message translates to:
  /// **'Save expense'**
  String get saveExpense;

  /// No description provided for @newLoan.
  ///
  /// In en, this message translates to:
  /// **'New loan'**
  String get newLoan;

  /// No description provided for @noLoans.
  ///
  /// In en, this message translates to:
  /// **'No loans'**
  String get noLoans;

  /// No description provided for @noLoansMessage.
  ///
  /// In en, this message translates to:
  /// **'Track installment, cot and bank loans and never miss a payment.'**
  String get noLoansMessage;

  /// No description provided for @outstanding.
  ///
  /// In en, this message translates to:
  /// **'Outstanding'**
  String get outstanding;

  /// No description provided for @activeLoans.
  ///
  /// In en, this message translates to:
  /// **'Active loans'**
  String get activeLoans;

  /// No description provided for @loanInstallment.
  ///
  /// In en, this message translates to:
  /// **'Installment'**
  String get loanInstallment;

  /// No description provided for @loanCot.
  ///
  /// In en, this message translates to:
  /// **'Cot'**
  String get loanCot;

  /// No description provided for @loanBank.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get loanBank;

  /// No description provided for @freqDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get freqDaily;

  /// No description provided for @freqWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get freqWeekly;

  /// No description provided for @freqMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get freqMonthly;

  /// No description provided for @freqYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get freqYearly;

  /// No description provided for @paidOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{paid}/{total} paid'**
  String paidOfTotal(int paid, int total);

  /// No description provided for @nextDue.
  ///
  /// In en, this message translates to:
  /// **'Next {amount} · {date}'**
  String nextDue(String amount, String date);

  /// No description provided for @overdueDue.
  ///
  /// In en, this message translates to:
  /// **'Overdue {amount} · {date}'**
  String overdueDue(String amount, String date);

  /// No description provided for @installmentPaid.
  ///
  /// In en, this message translates to:
  /// **'Installment paid — added to expenses'**
  String get installmentPaid;

  /// No description provided for @deleteLoanTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this loan?'**
  String get deleteLoanTitle;

  /// No description provided for @deleteLoanBody.
  ///
  /// In en, this message translates to:
  /// **'Its installments and the expenses they created are removed.'**
  String get deleteLoanBody;

  /// No description provided for @loanDeleted.
  ///
  /// In en, this message translates to:
  /// **'Loan deleted'**
  String get loanDeleted;

  /// No description provided for @principal.
  ///
  /// In en, this message translates to:
  /// **'Principal'**
  String get principal;

  /// No description provided for @interestPaid.
  ///
  /// In en, this message translates to:
  /// **'Interest paid'**
  String get interestPaid;

  /// No description provided for @remaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get remaining;

  /// No description provided for @principalRepaid.
  ///
  /// In en, this message translates to:
  /// **'Principal repaid'**
  String get principalRepaid;

  /// No description provided for @principalOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Principal outstanding'**
  String get principalOutstanding;

  /// No description provided for @repaidOn.
  ///
  /// In en, this message translates to:
  /// **'Repaid {date}'**
  String repaidOn(String date);

  /// No description provided for @repayingClosesLoan.
  ///
  /// In en, this message translates to:
  /// **'Repaying the principal closes the loan'**
  String get repayingClosesLoan;

  /// No description provided for @undoPrincipalTitle.
  ///
  /// In en, this message translates to:
  /// **'Undo principal repayment?'**
  String get undoPrincipalTitle;

  /// No description provided for @repayPrincipalTitle.
  ///
  /// In en, this message translates to:
  /// **'Repay {amount} principal?'**
  String repayPrincipalTitle(String amount);

  /// No description provided for @repayPrincipalBody.
  ///
  /// In en, this message translates to:
  /// **'An expense is recorded and the loan is closed.'**
  String get repayPrincipalBody;

  /// No description provided for @repay.
  ///
  /// In en, this message translates to:
  /// **'Repay'**
  String get repay;

  /// No description provided for @schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get schedule;

  /// No description provided for @paidOn.
  ///
  /// In en, this message translates to:
  /// **'Paid {date}'**
  String paidOn(String date);

  /// No description provided for @dueOn.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String dueOn(String date);

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @documents.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get documents;

  /// No description provided for @previousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get previousMonth;

  /// No description provided for @nextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get nextMonth;

  /// No description provided for @upcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get upcoming;

  /// No description provided for @loanFormMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter a title, amount and number of payments'**
  String get loanFormMissing;

  /// No description provided for @loanAdded.
  ///
  /// In en, this message translates to:
  /// **'Loan added'**
  String get loanAdded;

  /// No description provided for @title.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title;

  /// No description provided for @loanTitleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Bank loan — DBBL'**
  String get loanTitleHint;

  /// No description provided for @type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get type;

  /// No description provided for @interestOnlyHelp.
  ///
  /// In en, this message translates to:
  /// **'Interest-only: pay interest each period, repay the principal to close.'**
  String get interestOnlyHelp;

  /// No description provided for @scheduledHelp.
  ///
  /// In en, this message translates to:
  /// **'Repay the amount in scheduled payments.'**
  String get scheduledHelp;

  /// No description provided for @loanAmount.
  ///
  /// In en, this message translates to:
  /// **'Loan amount'**
  String get loanAmount;

  /// No description provided for @numberOfPayments.
  ///
  /// In en, this message translates to:
  /// **'Number of payments'**
  String get numberOfPayments;

  /// No description provided for @every.
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get every;

  /// No description provided for @interestPerPeriod.
  ///
  /// In en, this message translates to:
  /// **'Interest per period'**
  String get interestPerPeriod;

  /// No description provided for @fixedPaymentOptional.
  ///
  /// In en, this message translates to:
  /// **'Fixed payment per period (optional)'**
  String get fixedPaymentOptional;

  /// No description provided for @splitEquallyHelp.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to split the amount equally'**
  String get splitEquallyHelp;

  /// No description provided for @firstPaymentDate.
  ///
  /// In en, this message translates to:
  /// **'First payment date'**
  String get firstPaymentDate;

  /// No description provided for @schedulePreview.
  ///
  /// In en, this message translates to:
  /// **'Schedule preview · {amount} total'**
  String schedulePreview(String amount);

  /// No description provided for @andMore.
  ///
  /// In en, this message translates to:
  /// **'…and {count} more'**
  String andMore(int count);

  /// No description provided for @addLoan.
  ///
  /// In en, this message translates to:
  /// **'Add loan'**
  String get addLoan;

  /// No description provided for @markAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get markAllRead;

  /// No description provided for @allCaughtUp.
  ///
  /// In en, this message translates to:
  /// **'You\'re all caught up'**
  String get allCaughtUp;

  /// No description provided for @notificationsEmptyHelp.
  ///
  /// In en, this message translates to:
  /// **'Alerts about stock, loans and orders show up here.'**
  String get notificationsEmptyHelp;

  /// No description provided for @priceCheck.
  ///
  /// In en, this message translates to:
  /// **'Price check'**
  String get priceCheck;

  /// No description provided for @scanBarcodeOrSerial.
  ///
  /// In en, this message translates to:
  /// **'Scan a barcode or serial'**
  String get scanBarcodeOrSerial;

  /// No description provided for @noExactMatch.
  ///
  /// In en, this message translates to:
  /// **'No exact match for {code}'**
  String noExactMatch(String code);

  /// No description provided for @searchItem.
  ///
  /// In en, this message translates to:
  /// **'Search item'**
  String get searchItem;

  /// No description provided for @scanToCheckPrice.
  ///
  /// In en, this message translates to:
  /// **'Scan to check a price'**
  String get scanToCheckPrice;

  /// No description provided for @worksOffline.
  ///
  /// In en, this message translates to:
  /// **'Works offline from your saved catalog.'**
  String get worksOffline;

  /// No description provided for @cost.
  ///
  /// In en, this message translates to:
  /// **'Cost'**
  String get cost;

  /// No description provided for @warrantySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Serial, invoice, phone or name'**
  String get warrantySearchHint;

  /// No description provided for @scanSerialImei.
  ///
  /// In en, this message translates to:
  /// **'Scan serial / IMEI'**
  String get scanSerialImei;

  /// No description provided for @noWarrantyFound.
  ///
  /// In en, this message translates to:
  /// **'No warranty found'**
  String get noWarrantyFound;

  /// No description provided for @checkSerialOrInvoice.
  ///
  /// In en, this message translates to:
  /// **'Check the serial or invoice number.'**
  String get checkSerialOrInvoice;

  /// No description provided for @serialNo.
  ///
  /// In en, this message translates to:
  /// **'S/N {serial}'**
  String serialNo(String serial);

  /// No description provided for @invoice.
  ///
  /// In en, this message translates to:
  /// **'Invoice'**
  String get invoice;

  /// No description provided for @sold.
  ///
  /// In en, this message translates to:
  /// **'Sold'**
  String get sold;

  /// No description provided for @expires.
  ///
  /// In en, this message translates to:
  /// **'Expires'**
  String get expires;

  /// No description provided for @daysCount.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String daysCount(int count);

  /// No description provided for @daysLeft.
  ///
  /// In en, this message translates to:
  /// **'{date} ({count} days left)'**
  String daysLeft(String date, int count);

  /// No description provided for @openInvoice.
  ///
  /// In en, this message translates to:
  /// **'Open invoice'**
  String get openInvoice;

  /// No description provided for @orderSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Order no., name or phone'**
  String get orderSearchHint;

  /// No description provided for @noOrdersHere.
  ///
  /// In en, this message translates to:
  /// **'No orders here'**
  String get noOrdersHere;

  /// No description provided for @ordersEmptyHelp.
  ///
  /// In en, this message translates to:
  /// **'Orders from your storefront appear here.'**
  String get ordersEmptyHelp;

  /// No description provided for @orderUpdated.
  ///
  /// In en, this message translates to:
  /// **'Order updated'**
  String get orderUpdated;

  /// No description provided for @deleteOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this order?'**
  String get deleteOrderTitle;

  /// No description provided for @orderDeleted.
  ///
  /// In en, this message translates to:
  /// **'Order deleted'**
  String get orderDeleted;

  /// No description provided for @noteLine.
  ///
  /// In en, this message translates to:
  /// **'Note: {note}'**
  String noteLine(String note);

  /// No description provided for @orderWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'Hello {name}, about your order {order}…'**
  String orderWhatsapp(String name, String order);

  /// No description provided for @map.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get map;

  /// No description provided for @delivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get delivery;

  /// No description provided for @updateStatus.
  ///
  /// In en, this message translates to:
  /// **'Update status'**
  String get updateStatus;

  /// No description provided for @markedAsPaid.
  ///
  /// In en, this message translates to:
  /// **'Marked as paid'**
  String get markedAsPaid;

  /// No description provided for @order.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get order;

  /// No description provided for @referenceOrSupplier.
  ///
  /// In en, this message translates to:
  /// **'Reference or supplier'**
  String get referenceOrSupplier;

  /// No description provided for @searchPurchasesHint.
  ///
  /// In en, this message translates to:
  /// **'Reference, supplier, item or serial'**
  String get searchPurchasesHint;

  /// No description provided for @noPurchasesYet.
  ///
  /// In en, this message translates to:
  /// **'No purchases yet'**
  String get noPurchasesYet;

  /// No description provided for @noPurchasesMatch.
  ///
  /// In en, this message translates to:
  /// **'No purchases match'**
  String get noPurchasesMatch;

  /// No description provided for @purchased.
  ///
  /// In en, this message translates to:
  /// **'Purchased'**
  String get purchased;

  /// No description provided for @billsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 bill} other{{count} bills}}'**
  String billsCount(int count);

  /// No description provided for @payable.
  ///
  /// In en, this message translates to:
  /// **'Payable'**
  String get payable;

  /// No description provided for @deletePurchaseTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this purchase?'**
  String get deletePurchaseTitle;

  /// No description provided for @deletePurchaseBody.
  ///
  /// In en, this message translates to:
  /// **'Received stock is removed and the supplier balance adjusted.'**
  String get deletePurchaseBody;

  /// No description provided for @purchaseDeleted.
  ///
  /// In en, this message translates to:
  /// **'Purchase deleted'**
  String get purchaseDeleted;

  /// No description provided for @payAmount.
  ///
  /// In en, this message translates to:
  /// **'Pay {amount}'**
  String payAmount(String amount);

  /// No description provided for @receiveSerialsFor.
  ///
  /// In en, this message translates to:
  /// **'Receive serials · {name}'**
  String receiveSerialsFor(String name);

  /// No description provided for @scanEachUnitSerial.
  ///
  /// In en, this message translates to:
  /// **'Scan each unit’s serial / IMEI'**
  String get scanEachUnitSerial;

  /// No description provided for @serialAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'Serial {serial} already exists'**
  String serialAlreadyExists(String serial);

  /// No description provided for @addSerialNumber.
  ///
  /// In en, this message translates to:
  /// **'Add serial number'**
  String get addSerialNumber;

  /// No description provided for @serialImei.
  ///
  /// In en, this message translates to:
  /// **'Serial / IMEI'**
  String get serialImei;

  /// No description provided for @addItemsWithQuantity.
  ///
  /// In en, this message translates to:
  /// **'Add items with a quantity (scan serials for tracked items)'**
  String get addItemsWithQuantity;

  /// No description provided for @purchaseUpdated.
  ///
  /// In en, this message translates to:
  /// **'Purchase updated'**
  String get purchaseUpdated;

  /// No description provided for @purchaseSaved.
  ///
  /// In en, this message translates to:
  /// **'Purchase saved'**
  String get purchaseSaved;

  /// No description provided for @editPurchase.
  ///
  /// In en, this message translates to:
  /// **'Edit purchase'**
  String get editPurchase;

  /// No description provided for @billReferenceNo.
  ///
  /// In en, this message translates to:
  /// **'Bill / reference no.'**
  String get billReferenceNo;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get addItem;

  /// No description provided for @costPer.
  ///
  /// In en, this message translates to:
  /// **'Cost / {unit}'**
  String costPer(String unit);

  /// No description provided for @typeIn.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get typeIn;

  /// No description provided for @lineTotal.
  ///
  /// In en, this message translates to:
  /// **'Line total {amount}'**
  String lineTotal(String amount);

  /// No description provided for @paidNow.
  ///
  /// In en, this message translates to:
  /// **'Paid now'**
  String get paidNow;

  /// No description provided for @paidInFull.
  ///
  /// In en, this message translates to:
  /// **'Paid in full'**
  String get paidInFull;

  /// No description provided for @receiveStock.
  ///
  /// In en, this message translates to:
  /// **'Receive stock'**
  String get receiveStock;

  /// No description provided for @paySupplier.
  ///
  /// In en, this message translates to:
  /// **'Pay supplier'**
  String get paySupplier;

  /// No description provided for @owedToSupplier.
  ///
  /// In en, this message translates to:
  /// **'{amount} will be owed to the supplier'**
  String owedToSupplier(String amount);

  /// No description provided for @addSupplierToTrackDue.
  ///
  /// In en, this message translates to:
  /// **'{amount} will be owed (add a supplier to track it)'**
  String addSupplierToTrackDue(String amount);

  /// No description provided for @changeBackFromSupplier.
  ///
  /// In en, this message translates to:
  /// **'{amount} back from the supplier'**
  String changeBackFromSupplier(String amount);

  /// No description provided for @newReturn.
  ///
  /// In en, this message translates to:
  /// **'New return'**
  String get newReturn;

  /// No description provided for @invoiceOrCustomer.
  ///
  /// In en, this message translates to:
  /// **'Invoice or customer'**
  String get invoiceOrCustomer;

  /// No description provided for @noReturnsYet.
  ///
  /// In en, this message translates to:
  /// **'No returns yet'**
  String get noReturnsYet;

  /// No description provided for @refunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded'**
  String get refunded;

  /// No description provided for @returnsLabel.
  ///
  /// In en, this message translates to:
  /// **'Returns'**
  String get returnsLabel;

  /// No description provided for @returnTitle.
  ///
  /// In en, this message translates to:
  /// **'Return'**
  String get returnTitle;

  /// No description provided for @deleteReturnTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this return?'**
  String get deleteReturnTitle;

  /// No description provided for @deleteReturnBody.
  ///
  /// In en, this message translates to:
  /// **'Stock and balances changed by this return are reversed.'**
  String get deleteReturnBody;

  /// No description provided for @returnDeleted.
  ///
  /// In en, this message translates to:
  /// **'Return deleted'**
  String get returnDeleted;

  /// No description provided for @refundedLower.
  ///
  /// In en, this message translates to:
  /// **'refunded'**
  String get refundedLower;

  /// No description provided for @reasonLine.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String reasonLine(String reason);

  /// No description provided for @chooseItemToReturn.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one item to return'**
  String get chooseItemToReturn;

  /// No description provided for @returnRecorded.
  ///
  /// In en, this message translates to:
  /// **'Return recorded'**
  String get returnRecorded;

  /// No description provided for @newSalesReturn.
  ///
  /// In en, this message translates to:
  /// **'New sales return'**
  String get newSalesReturn;

  /// No description provided for @newPurchaseReturn.
  ///
  /// In en, this message translates to:
  /// **'New purchase return'**
  String get newPurchaseReturn;

  /// No description provided for @invoiceNumberOrSerial.
  ///
  /// In en, this message translates to:
  /// **'Invoice number or serial'**
  String get invoiceNumberOrSerial;

  /// No description provided for @referenceNumberOrSerial.
  ///
  /// In en, this message translates to:
  /// **'Reference number or serial'**
  String get referenceNumberOrSerial;

  /// No description provided for @scanInvoiceOrSerial.
  ///
  /// In en, this message translates to:
  /// **'Scan invoice or serial'**
  String get scanInvoiceOrSerial;

  /// No description provided for @find.
  ///
  /// In en, this message translates to:
  /// **'Find'**
  String get find;

  /// No description provided for @itemsToReturn.
  ///
  /// In en, this message translates to:
  /// **'Items to return'**
  String get itemsToReturn;

  /// No description provided for @reasonOptional.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get reasonOptional;

  /// No description provided for @refund.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get refund;

  /// No description provided for @recordReturn.
  ///
  /// In en, this message translates to:
  /// **'Record return'**
  String get recordReturn;

  /// No description provided for @alreadyFullyReturned.
  ///
  /// In en, this message translates to:
  /// **'Already fully returned'**
  String get alreadyFullyReturned;

  /// No description provided for @canReturnOf.
  ///
  /// In en, this message translates to:
  /// **'Can return {quantity} of {total}'**
  String canReturnOf(String quantity, num total);

  /// No description provided for @addStaff.
  ///
  /// In en, this message translates to:
  /// **'Add staff'**
  String get addStaff;

  /// No description provided for @activeStaff.
  ///
  /// In en, this message translates to:
  /// **'Active staff'**
  String get activeStaff;

  /// No description provided for @monthlySalary.
  ///
  /// In en, this message translates to:
  /// **'Monthly salary'**
  String get monthlySalary;

  /// No description provided for @paidThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Paid this month'**
  String get paidThisMonth;

  /// No description provided for @onLeaveToday.
  ///
  /// In en, this message translates to:
  /// **'On leave today'**
  String get onLeaveToday;

  /// No description provided for @pendingLeaves.
  ///
  /// In en, this message translates to:
  /// **'Pending leaves'**
  String get pendingLeaves;

  /// No description provided for @noStaffYet.
  ///
  /// In en, this message translates to:
  /// **'No staff yet'**
  String get noStaffYet;

  /// No description provided for @noStaffHelp.
  ///
  /// In en, this message translates to:
  /// **'Invite members to the store first, then add them as staff.'**
  String get noStaffHelp;

  /// No description provided for @removeStaffTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove staff record?'**
  String get removeStaffTitle;

  /// No description provided for @removeStaffBody.
  ///
  /// In en, this message translates to:
  /// **'Salary history and leaves for this person are deleted. Their store membership is kept.'**
  String get removeStaffBody;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @staffRemoved.
  ///
  /// In en, this message translates to:
  /// **'Staff removed'**
  String get staffRemoved;

  /// No description provided for @salary.
  ///
  /// In en, this message translates to:
  /// **'Salary'**
  String get salary;

  /// No description provided for @joined.
  ///
  /// In en, this message translates to:
  /// **'Joined'**
  String get joined;

  /// No description provided for @salaryPayments.
  ///
  /// In en, this message translates to:
  /// **'Salary payments'**
  String get salaryPayments;

  /// No description provided for @paySalary.
  ///
  /// In en, this message translates to:
  /// **'Pay salary'**
  String get paySalary;

  /// No description provided for @noSalaryPaymentsYet.
  ///
  /// In en, this message translates to:
  /// **'No salary payments yet'**
  String get noSalaryPaymentsYet;

  /// No description provided for @deleteSalaryPaymentBody.
  ///
  /// In en, this message translates to:
  /// **'The linked expense is removed too.'**
  String get deleteSalaryPaymentBody;

  /// No description provided for @addLeave.
  ///
  /// In en, this message translates to:
  /// **'Add leave'**
  String get addLeave;

  /// No description provided for @noLeavesRecorded.
  ///
  /// In en, this message translates to:
  /// **'No leaves recorded'**
  String get noLeavesRecorded;

  /// No description provided for @paySalaryFor.
  ///
  /// In en, this message translates to:
  /// **'Pay salary · {name}'**
  String paySalaryFor(String name);

  /// No description provided for @forPeriod.
  ///
  /// In en, this message translates to:
  /// **'For period'**
  String get forPeriod;

  /// No description provided for @salaryPaid.
  ///
  /// In en, this message translates to:
  /// **'Salary paid — added to expenses'**
  String get salaryPaid;

  /// No description provided for @recordPayment.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get recordPayment;

  /// No description provided for @leaveDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String leaveDays(int count);

  /// No description provided for @paidLower.
  ///
  /// In en, this message translates to:
  /// **'paid'**
  String get paidLower;

  /// No description provided for @unpaidLower.
  ///
  /// In en, this message translates to:
  /// **'unpaid'**
  String get unpaidLower;

  /// No description provided for @reject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// No description provided for @approve.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approve;

  /// No description provided for @deleteLeaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this leave?'**
  String get deleteLeaveTitle;

  /// No description provided for @leaveApproved.
  ///
  /// In en, this message translates to:
  /// **'Leave approved'**
  String get leaveApproved;

  /// No description provided for @leaveRejected.
  ///
  /// In en, this message translates to:
  /// **'Leave rejected'**
  String get leaveRejected;

  /// No description provided for @staffMember.
  ///
  /// In en, this message translates to:
  /// **'Staff member'**
  String get staffMember;

  /// No description provided for @leaveCasual.
  ///
  /// In en, this message translates to:
  /// **'Casual'**
  String get leaveCasual;

  /// No description provided for @leaveSick.
  ///
  /// In en, this message translates to:
  /// **'Sick'**
  String get leaveSick;

  /// No description provided for @leaveAnnual.
  ///
  /// In en, this message translates to:
  /// **'Annual'**
  String get leaveAnnual;

  /// No description provided for @leaveUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get leaveUnpaid;

  /// No description provided for @leaveOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get leaveOther;

  /// No description provided for @from.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get from;

  /// No description provided for @to.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get to;

  /// No description provided for @paidLeave.
  ///
  /// In en, this message translates to:
  /// **'Paid leave'**
  String get paidLeave;

  /// No description provided for @leaveAdded.
  ///
  /// In en, this message translates to:
  /// **'Leave added'**
  String get leaveAdded;

  /// No description provided for @saveLeave.
  ///
  /// In en, this message translates to:
  /// **'Save leave'**
  String get saveLeave;

  /// No description provided for @noLeaves.
  ///
  /// In en, this message translates to:
  /// **'No leaves'**
  String get noLeaves;

  /// No description provided for @chooseStoreMember.
  ///
  /// In en, this message translates to:
  /// **'Choose a store member'**
  String get chooseStoreMember;

  /// No description provided for @editName.
  ///
  /// In en, this message translates to:
  /// **'Edit {name}'**
  String editName(String name);

  /// No description provided for @everyMemberHasStaff.
  ///
  /// In en, this message translates to:
  /// **'Every store member already has a staff record. Invite new members from Store settings → Members.'**
  String get everyMemberHasStaff;

  /// No description provided for @storeMember.
  ///
  /// In en, this message translates to:
  /// **'Store member'**
  String get storeMember;

  /// No description provided for @designation.
  ///
  /// In en, this message translates to:
  /// **'Designation'**
  String get designation;

  /// No description provided for @designationHint.
  ///
  /// In en, this message translates to:
  /// **'Cashier, Manager…'**
  String get designationHint;

  /// No description provided for @per.
  ///
  /// In en, this message translates to:
  /// **'Per'**
  String get per;

  /// No description provided for @joinDate.
  ///
  /// In en, this message translates to:
  /// **'Join date'**
  String get joinDate;

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get exportCsv;

  /// No description provided for @group.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get group;

  /// No description provided for @byDay.
  ///
  /// In en, this message translates to:
  /// **'By day'**
  String get byDay;

  /// No description provided for @byWeek.
  ///
  /// In en, this message translates to:
  /// **'By week'**
  String get byWeek;

  /// No description provided for @byMonth.
  ///
  /// In en, this message translates to:
  /// **'By month'**
  String get byMonth;

  /// No description provided for @vsPrevious.
  ///
  /// In en, this message translates to:
  /// **'{percent} vs previous'**
  String vsPrevious(String percent);

  /// No description provided for @revenue.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get revenue;

  /// No description provided for @marginPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}% margin'**
  String marginPercent(String percent);

  /// No description provided for @orders.
  ///
  /// In en, this message translates to:
  /// **'Memos'**
  String get orders;

  /// No description provided for @avgOrder.
  ///
  /// In en, this message translates to:
  /// **'Average memo'**
  String get avgOrder;

  /// No description provided for @itemsSold.
  ///
  /// In en, this message translates to:
  /// **'Items sold'**
  String get itemsSold;

  /// No description provided for @returnsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 return} other{{count} returns}}'**
  String returnsCount(int count);

  /// No description provided for @netRevenue.
  ///
  /// In en, this message translates to:
  /// **'Sales after returns'**
  String get netRevenue;

  /// No description provided for @trend.
  ///
  /// In en, this message translates to:
  /// **'Sales over time'**
  String get trend;

  /// No description provided for @detailedReport.
  ///
  /// In en, this message translates to:
  /// **'Detailed report'**
  String get detailedReport;

  /// No description provided for @noMatchingRows.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches that'**
  String get noMatchingRows;

  /// No description provided for @noDataYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this period'**
  String get noDataYet;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @sortNameAsc.
  ///
  /// In en, this message translates to:
  /// **'Name (A–Z)'**
  String get sortNameAsc;

  /// No description provided for @sortNameDesc.
  ///
  /// In en, this message translates to:
  /// **'Name (Z–A)'**
  String get sortNameDesc;

  /// No description provided for @sortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest added'**
  String get sortNewest;

  /// No description provided for @sortOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest added'**
  String get sortOldest;

  /// No description provided for @sortRecentlyUpdated.
  ///
  /// In en, this message translates to:
  /// **'Recently updated'**
  String get sortRecentlyUpdated;

  /// No description provided for @sortPriceLow.
  ///
  /// In en, this message translates to:
  /// **'Price: low to high'**
  String get sortPriceLow;

  /// No description provided for @sortPriceHigh.
  ///
  /// In en, this message translates to:
  /// **'Price: high to low'**
  String get sortPriceHigh;

  /// No description provided for @sortStockLow.
  ///
  /// In en, this message translates to:
  /// **'Stock: low to high'**
  String get sortStockLow;

  /// No description provided for @sortStockHigh.
  ///
  /// In en, this message translates to:
  /// **'Stock: high to low'**
  String get sortStockHigh;

  /// No description provided for @shareOfSales.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of sales'**
  String shareOfSales(String percent);

  /// No description provided for @orderCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 memo} other{{count} memos}}'**
  String orderCount(int count);

  /// No description provided for @rowsShown.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row} other{{count} rows}}'**
  String rowsShown(int count);

  /// No description provided for @dueApportionedNote.
  ///
  /// In en, this message translates to:
  /// **'Due is shared across a sale\'s items in proportion to what each earned: a part payment is taken against the whole sale, not against the lines inside it.'**
  String get dueApportionedNote;

  /// No description provided for @byCategory.
  ///
  /// In en, this message translates to:
  /// **'By category'**
  String get byCategory;

  /// No description provided for @byPaymentMethod.
  ///
  /// In en, this message translates to:
  /// **'By payment method'**
  String get byPaymentMethod;

  /// No description provided for @topProducts.
  ///
  /// In en, this message translates to:
  /// **'Top products'**
  String get topProducts;

  /// No description provided for @topCustomers.
  ///
  /// In en, this message translates to:
  /// **'Top customers'**
  String get topCustomers;

  /// No description provided for @productStats.
  ///
  /// In en, this message translates to:
  /// **'{quantity} sold · {orders} memos'**
  String productStats(num quantity, int orders);

  /// No description provided for @ordersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 memo} other{{count} memos}}'**
  String ordersCount(int count);

  /// No description provided for @roleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get roleOwner;

  /// No description provided for @roleManager.
  ///
  /// In en, this message translates to:
  /// **'Manager'**
  String get roleManager;

  /// No description provided for @roleSeller.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get roleSeller;

  /// No description provided for @roleViewer.
  ///
  /// In en, this message translates to:
  /// **'Viewer'**
  String get roleViewer;

  /// No description provided for @roleOwnerHelp.
  ///
  /// In en, this message translates to:
  /// **'Everything, including deleting the shop'**
  String get roleOwnerHelp;

  /// No description provided for @roleManagerHelp.
  ///
  /// In en, this message translates to:
  /// **'Everything except deleting the store'**
  String get roleManagerHelp;

  /// No description provided for @roleSellerHelp.
  ///
  /// In en, this message translates to:
  /// **'Sells and makes memos; sees only their own sales'**
  String get roleSellerHelp;

  /// No description provided for @roleViewerHelp.
  ///
  /// In en, this message translates to:
  /// **'Read-only access'**
  String get roleViewerHelp;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @logo.
  ///
  /// In en, this message translates to:
  /// **'Logo'**
  String get logo;

  /// No description provided for @storeUpdated.
  ///
  /// In en, this message translates to:
  /// **'Store updated'**
  String get storeUpdated;

  /// No description provided for @membersAndInvitations.
  ///
  /// In en, this message translates to:
  /// **'Members & invitations'**
  String get membersAndInvitations;

  /// No description provided for @apiKeys.
  ///
  /// In en, this message translates to:
  /// **'API keys'**
  String get apiKeys;

  /// No description provided for @forOnlineStorefront.
  ///
  /// In en, this message translates to:
  /// **'For your online storefront'**
  String get forOnlineStorefront;

  /// No description provided for @dangerZone.
  ///
  /// In en, this message translates to:
  /// **'Danger zone'**
  String get dangerZone;

  /// No description provided for @leaveThisStore.
  ///
  /// In en, this message translates to:
  /// **'Leave this store'**
  String get leaveThisStore;

  /// No description provided for @leaveStoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave {store}?'**
  String leaveStoreTitle(String store);

  /// No description provided for @leaveStoreBody.
  ///
  /// In en, this message translates to:
  /// **'You\'ll lose access until you\'re invited again.'**
  String get leaveStoreBody;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @deleteThisStore.
  ///
  /// In en, this message translates to:
  /// **'Delete this store'**
  String get deleteThisStore;

  /// No description provided for @deleteStoreHelp.
  ///
  /// In en, this message translates to:
  /// **'All sales, items and records are deleted permanently'**
  String get deleteStoreHelp;

  /// No description provided for @deleteStoreBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes the store and all of its data. Type the store name to confirm.'**
  String get deleteStoreBody;

  /// No description provided for @storeDeleted.
  ///
  /// In en, this message translates to:
  /// **'Store deleted'**
  String get storeDeleted;

  /// No description provided for @invite.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get invite;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'{name} (you)'**
  String you(String name);

  /// No description provided for @pendingInvitations.
  ///
  /// In en, this message translates to:
  /// **'Pending invitations'**
  String get pendingInvitations;

  /// No description provided for @roleExpires.
  ///
  /// In en, this message translates to:
  /// **'{role} · expires {date}'**
  String roleExpires(String role, String date);

  /// No description provided for @cancelInvitation.
  ///
  /// In en, this message translates to:
  /// **'Cancel invitation'**
  String get cancelInvitation;

  /// No description provided for @invitationCancelled.
  ///
  /// In en, this message translates to:
  /// **'Invitation cancelled'**
  String get invitationCancelled;

  /// No description provided for @removeFromStore.
  ///
  /// In en, this message translates to:
  /// **'Remove from store'**
  String get removeFromStore;

  /// No description provided for @makeRole.
  ///
  /// In en, this message translates to:
  /// **'Make {role}'**
  String makeRole(String role);

  /// No description provided for @removeMemberTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String removeMemberTitle(String name);

  /// No description provided for @memberRemoved.
  ///
  /// In en, this message translates to:
  /// **'Member removed'**
  String get memberRemoved;

  /// No description provided for @roleUpdated.
  ///
  /// In en, this message translates to:
  /// **'Role updated'**
  String get roleUpdated;

  /// No description provided for @rolesAndPermissions.
  ///
  /// In en, this message translates to:
  /// **'Roles & permissions'**
  String get rolesAndPermissions;

  /// No description provided for @rolesAndPermissionsHelp.
  ///
  /// In en, this message translates to:
  /// **'What each role can do'**
  String get rolesAndPermissionsHelp;

  /// No description provided for @rolesIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose what each role can do in this store. “Own” means only the records that member created.'**
  String get rolesIntro;

  /// No description provided for @rolesOwnerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the store\'s owner can change roles.'**
  String get rolesOwnerOnly;

  /// No description provided for @roleLockedHelp.
  ///
  /// In en, this message translates to:
  /// **'The owner always has every permission, so nobody can lock the store\'s owner out.'**
  String get roleLockedHelp;

  /// No description provided for @roleCustomized.
  ///
  /// In en, this message translates to:
  /// **'Customized'**
  String get roleCustomized;

  /// No description provided for @roleDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get roleDefault;

  /// No description provided for @roleMemberCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No members} =1{1 member} other{{count} members}}'**
  String roleMemberCount(int count);

  /// No description provided for @rolePermissionsTitle.
  ///
  /// In en, this message translates to:
  /// **'{role} permissions'**
  String rolePermissionsTitle(String role);

  /// No description provided for @rolePermView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get rolePermView;

  /// No description provided for @rolePermAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get rolePermAdd;

  /// No description provided for @rolePermEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get rolePermEdit;

  /// No description provided for @rolePermDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get rolePermDelete;

  /// No description provided for @scopeNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get scopeNone;

  /// No description provided for @scopeOwn.
  ///
  /// In en, this message translates to:
  /// **'Own'**
  String get scopeOwn;

  /// No description provided for @scopeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get scopeAll;

  /// No description provided for @scopeLegend.
  ///
  /// In en, this message translates to:
  /// **'Own: only what this member created. All: everyone\'s.'**
  String get scopeLegend;

  /// No description provided for @seeCostPrices.
  ///
  /// In en, this message translates to:
  /// **'See cost prices and profit'**
  String get seeCostPrices;

  /// No description provided for @seeCostPricesHelp.
  ///
  /// In en, this message translates to:
  /// **'Purchase prices, profit and stock value'**
  String get seeCostPricesHelp;

  /// No description provided for @seeCostPricesRequired.
  ///
  /// In en, this message translates to:
  /// **'Needed to add or edit purchases'**
  String get seeCostPricesRequired;

  /// No description provided for @featureSalesHint.
  ///
  /// In en, this message translates to:
  /// **'Includes sales returns'**
  String get featureSalesHint;

  /// No description provided for @featurePurchaseHint.
  ///
  /// In en, this message translates to:
  /// **'Includes purchase returns'**
  String get featurePurchaseHint;

  /// No description provided for @featureExpensesAndLoans.
  ///
  /// In en, this message translates to:
  /// **'Expenses & loans'**
  String get featureExpensesAndLoans;

  /// No description provided for @resetToDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get resetToDefault;

  /// No description provided for @resetRoleTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset {role} to default?'**
  String resetRoleTitle(String role);

  /// No description provided for @resetRoleBody.
  ///
  /// In en, this message translates to:
  /// **'Every change made to this role is undone, and its members get the default permissions again.'**
  String get resetRoleBody;

  /// No description provided for @rolePermissionsSaved.
  ///
  /// In en, this message translates to:
  /// **'Permissions saved'**
  String get rolePermissionsSaved;

  /// No description provided for @inviteTo.
  ///
  /// In en, this message translates to:
  /// **'Invite to {store}'**
  String inviteTo(String store);

  /// No description provided for @invitationSent.
  ///
  /// In en, this message translates to:
  /// **'Invitation sent'**
  String get invitationSent;

  /// No description provided for @sendInvitation.
  ///
  /// In en, this message translates to:
  /// **'Send invitation'**
  String get sendInvitation;

  /// No description provided for @newKey.
  ///
  /// In en, this message translates to:
  /// **'New key'**
  String get newKey;

  /// No description provided for @noApiKeys.
  ///
  /// In en, this message translates to:
  /// **'No API keys'**
  String get noApiKeys;

  /// No description provided for @noApiKeysHelp.
  ///
  /// In en, this message translates to:
  /// **'Create a key to connect your online storefront.'**
  String get noApiKeysHelp;

  /// No description provided for @neverExpires.
  ///
  /// In en, this message translates to:
  /// **'never expires'**
  String get neverExpires;

  /// No description provided for @expiresOn.
  ///
  /// In en, this message translates to:
  /// **'expires {date}'**
  String expiresOn(String date);

  /// No description provided for @deleteKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this key?'**
  String get deleteKeyTitle;

  /// No description provided for @deleteKeyBody.
  ///
  /// In en, this message translates to:
  /// **'Apps using it stop working immediately.'**
  String get deleteKeyBody;

  /// No description provided for @newApiKey.
  ///
  /// In en, this message translates to:
  /// **'New API key'**
  String get newApiKey;

  /// No description provided for @copyKeyNow.
  ///
  /// In en, this message translates to:
  /// **'Copy your key now'**
  String get copyKeyNow;

  /// No description provided for @copyKeyBody.
  ///
  /// In en, this message translates to:
  /// **'This is the only time the full key is shown. Store it somewhere safe.'**
  String get copyKeyBody;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @yourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get yourName;

  /// No description provided for @profileUpdated.
  ///
  /// In en, this message translates to:
  /// **'Profile updated'**
  String get profileUpdated;

  /// No description provided for @changeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change email'**
  String get changeEmail;

  /// No description provided for @changeEmailHelp.
  ///
  /// In en, this message translates to:
  /// **'We will email a confirmation link to your current address.'**
  String get changeEmailHelp;

  /// No description provided for @newEmail.
  ///
  /// In en, this message translates to:
  /// **'New email'**
  String get newEmail;

  /// No description provided for @sendLink.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get sendLink;

  /// No description provided for @checkEmailToConfirm.
  ///
  /// In en, this message translates to:
  /// **'Check your email to confirm'**
  String get checkEmailToConfirm;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountBody.
  ///
  /// In en, this message translates to:
  /// **'We will email you a link. Your account is deleted only after you open it. Stores you own should be transferred or deleted first.'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountBodyPhone.
  ///
  /// In en, this message translates to:
  /// **'We will send a code by SMS to {phone}. Your account is deleted once you enter it. Stores you own should be transferred or deleted first.'**
  String deleteAccountBodyPhone(String phone);

  /// No description provided for @verifyAndDelete.
  ///
  /// In en, this message translates to:
  /// **'Verify and delete'**
  String get verifyAndDelete;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your account has been deleted.'**
  String get accountDeleted;

  /// No description provided for @emailMeTheLink.
  ///
  /// In en, this message translates to:
  /// **'Email me the link'**
  String get emailMeTheLink;

  /// No description provided for @confirmationEmailSent.
  ///
  /// In en, this message translates to:
  /// **'Confirmation email sent'**
  String get confirmationEmailSent;

  /// No description provided for @profilePhoto.
  ///
  /// In en, this message translates to:
  /// **'Profile photo'**
  String get profilePhoto;

  /// No description provided for @usePhoto.
  ///
  /// In en, this message translates to:
  /// **'Use photo'**
  String get usePhoto;

  /// No description provided for @signInMethods.
  ///
  /// In en, this message translates to:
  /// **'Sign-in methods'**
  String get signInMethods;

  /// No description provided for @signOutThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Sign out of this device?'**
  String get signOutThisDevice;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @emailAndPassword.
  ///
  /// In en, this message translates to:
  /// **'Email and password'**
  String get emailAndPassword;

  /// No description provided for @emailSignInCode.
  ///
  /// In en, this message translates to:
  /// **'Email sign-in code'**
  String get emailSignInCode;

  /// No description provided for @emailCodeAlwaysAvailable.
  ///
  /// In en, this message translates to:
  /// **'Always available for your account email'**
  String get emailCodeAlwaysAvailable;

  /// No description provided for @linkedOn.
  ///
  /// In en, this message translates to:
  /// **'Linked {date}'**
  String linkedOn(String date);

  /// No description provided for @unlinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlink {provider}?'**
  String unlinkTitle(String provider);

  /// No description provided for @unlinkBody.
  ///
  /// In en, this message translates to:
  /// **'You can still sign in with a code sent to your phone or email.'**
  String get unlinkBody;

  /// No description provided for @unlink.
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get unlink;

  /// No description provided for @unlinked.
  ///
  /// In en, this message translates to:
  /// **'{provider} unlinked'**
  String unlinked(String provider);

  /// No description provided for @devicesHelp.
  ///
  /// In en, this message translates to:
  /// **'Phones and computers signed in to the app stay signed in until you sign them out here or from the web dashboard.'**
  String get devicesHelp;

  /// No description provided for @thisDevice.
  ///
  /// In en, this message translates to:
  /// **'{name} (this device)'**
  String thisDevice(String name);

  /// No description provided for @appVersionShort.
  ///
  /// In en, this message translates to:
  /// **'app {version}'**
  String appVersionShort(String version);

  /// No description provided for @activeAgo.
  ///
  /// In en, this message translates to:
  /// **'active {ago}'**
  String activeAgo(String ago);

  /// No description provided for @signOutDeviceTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out {name}?'**
  String signOutDeviceTitle(String name);

  /// No description provided for @thisDeviceLower.
  ///
  /// In en, this message translates to:
  /// **'this device'**
  String get thisDeviceLower;

  /// No description provided for @deviceSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Device signed out'**
  String get deviceSignedOut;

  /// No description provided for @noCategoriesYet.
  ///
  /// In en, this message translates to:
  /// **'No categories yet'**
  String get noCategoriesYet;

  /// No description provided for @categoryCreated.
  ///
  /// In en, this message translates to:
  /// **'Category added'**
  String get categoryCreated;

  /// No description provided for @noCategoryMatches.
  ///
  /// In en, this message translates to:
  /// **'No category by that name'**
  String get noCategoryMatches;

  /// No description provided for @searchCategories.
  ///
  /// In en, this message translates to:
  /// **'Search categories'**
  String get searchCategories;

  /// No description provided for @categoriesSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String categoriesSelectedCount(String count);

  /// No description provided for @moreCount.
  ///
  /// In en, this message translates to:
  /// **'{count} more'**
  String moreCount(String count);

  /// No description provided for @itemsCountPlain.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String itemsCountPlain(int count);

  /// No description provided for @showItems.
  ///
  /// In en, this message translates to:
  /// **'Show items'**
  String get showItems;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @noItemsInCategory.
  ///
  /// In en, this message translates to:
  /// **'No items in this category'**
  String get noItemsInCategory;

  /// No description provided for @deleteCategoryBody.
  ///
  /// In en, this message translates to:
  /// **'Categories still used by items can\'t be deleted.'**
  String get deleteCategoryBody;

  /// No description provided for @categoryDeleted.
  ///
  /// In en, this message translates to:
  /// **'Category deleted'**
  String get categoryDeleted;

  /// No description provided for @newCategory.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get newCategory;

  /// No description provided for @renameCategory.
  ///
  /// In en, this message translates to:
  /// **'Rename category'**
  String get renameCategory;

  /// No description provided for @noUnitsYet.
  ///
  /// In en, this message translates to:
  /// **'No units yet'**
  String get noUnitsYet;

  /// No description provided for @noUnitsHelp.
  ///
  /// In en, this message translates to:
  /// **'Add units like Pieces (pcs), Box, Kilogram (kg).'**
  String get noUnitsHelp;

  /// No description provided for @unitUsage.
  ///
  /// In en, this message translates to:
  /// **'{short} · used by {count} items'**
  String unitUsage(String short, int count);

  /// No description provided for @unitDeleted.
  ///
  /// In en, this message translates to:
  /// **'Unit deleted'**
  String get unitDeleted;

  /// No description provided for @newUnit.
  ///
  /// In en, this message translates to:
  /// **'New unit'**
  String get newUnit;

  /// No description provided for @editUnit.
  ///
  /// In en, this message translates to:
  /// **'Edit unit'**
  String get editUnit;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @unitFullHint.
  ///
  /// In en, this message translates to:
  /// **'Pieces'**
  String get unitFullHint;

  /// No description provided for @shortName.
  ///
  /// In en, this message translates to:
  /// **'Short name'**
  String get shortName;

  /// No description provided for @max10Chars.
  ///
  /// In en, this message translates to:
  /// **'Max 10 characters'**
  String get max10Chars;

  /// No description provided for @itemFormFields.
  ///
  /// In en, this message translates to:
  /// **'Item form fields'**
  String get itemFormFields;

  /// No description provided for @serialNumberTracking.
  ///
  /// In en, this message translates to:
  /// **'Serial number tracking'**
  String get serialNumberTracking;

  /// No description provided for @wholesalePrice.
  ///
  /// In en, this message translates to:
  /// **'Wholesale price'**
  String get wholesalePrice;

  /// No description provided for @taxRate.
  ///
  /// In en, this message translates to:
  /// **'Tax rate'**
  String get taxRate;

  /// No description provided for @enableWarranty.
  ///
  /// In en, this message translates to:
  /// **'Enable warranty'**
  String get enableWarranty;

  /// No description provided for @printWarrantyOnInvoice.
  ///
  /// In en, this message translates to:
  /// **'Print warranty on invoice'**
  String get printWarrantyOnInvoice;

  /// No description provided for @customPeriod.
  ///
  /// In en, this message translates to:
  /// **'Custom period'**
  String get customPeriod;

  /// No description provided for @customFieldsCount.
  ///
  /// In en, this message translates to:
  /// **'Custom fields ({count}/8)'**
  String customFieldsCount(int count);

  /// No description provided for @newCustomField.
  ///
  /// In en, this message translates to:
  /// **'New custom field'**
  String get newCustomField;

  /// No description provided for @editCustomField.
  ///
  /// In en, this message translates to:
  /// **'Edit custom field'**
  String get editCustomField;

  /// No description provided for @customFieldType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get customFieldType;

  /// No description provided for @fieldTypeText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get fieldTypeText;

  /// No description provided for @fieldTypeNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get fieldTypeNumber;

  /// No description provided for @fieldTypeOption.
  ///
  /// In en, this message translates to:
  /// **'Option'**
  String get fieldTypeOption;

  /// No description provided for @fieldOptions.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get fieldOptions;

  /// No description provided for @addOption.
  ///
  /// In en, this message translates to:
  /// **'Add option'**
  String get addOption;

  /// No description provided for @optionsHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Green, Red, White, Black'**
  String get optionsHint;

  /// No description provided for @optionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Add at least one option'**
  String get optionNeeded;

  /// No description provided for @removeOption.
  ///
  /// In en, this message translates to:
  /// **'Remove {option}'**
  String removeOption(String option);

  /// No description provided for @notAnOption.
  ///
  /// In en, this message translates to:
  /// **'Was \"{value}\", which is not one of the options'**
  String notAnOption(String value);

  /// No description provided for @enterNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get enterNumber;

  /// No description provided for @fieldName.
  ///
  /// In en, this message translates to:
  /// **'Field name'**
  String get fieldName;

  /// No description provided for @fieldNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Color, Model'**
  String get fieldNameHint;

  /// No description provided for @fieldNamesUnique.
  ///
  /// In en, this message translates to:
  /// **'Field names must be unique'**
  String get fieldNamesUnique;

  /// No description provided for @printedOnInvoice.
  ///
  /// In en, this message translates to:
  /// **'Printed on invoice'**
  String get printedOnInvoice;

  /// No description provided for @notPrinted.
  ///
  /// In en, this message translates to:
  /// **'Not printed'**
  String get notPrinted;

  /// No description provided for @max3Printed.
  ///
  /// In en, this message translates to:
  /// **'At most 3 fields can be printed on invoices'**
  String get max3Printed;

  /// No description provided for @settingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Settings saved'**
  String get settingsSaved;

  /// No description provided for @invoiceSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Invoice settings'**
  String get invoiceSettingsTitle;

  /// No description provided for @invoiceSettingsHelp.
  ///
  /// In en, this message translates to:
  /// **'How your invoices print. The web and the app read the same settings, so a sale looks the same from either.'**
  String get invoiceSettingsHelp;

  /// No description provided for @invoicePaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get invoicePaper;

  /// No description provided for @invoiceDocumentName.
  ///
  /// In en, this message translates to:
  /// **'Document name'**
  String get invoiceDocumentName;

  /// No description provided for @docTitleInvoice.
  ///
  /// In en, this message translates to:
  /// **'Invoice'**
  String get docTitleInvoice;

  /// No description provided for @docTitleCashMemo.
  ///
  /// In en, this message translates to:
  /// **'Cash memo'**
  String get docTitleCashMemo;

  /// No description provided for @docTitleBoth.
  ///
  /// In en, this message translates to:
  /// **'Invoice / Cash memo'**
  String get docTitleBoth;

  /// No description provided for @storeContactSection.
  ///
  /// In en, this message translates to:
  /// **'Store contact'**
  String get storeContactSection;

  /// No description provided for @storeContactHelp.
  ///
  /// In en, this message translates to:
  /// **'Printed under your store name. Leave empty to print nothing.'**
  String get storeContactHelp;

  /// No description provided for @invoiceShowsSection.
  ///
  /// In en, this message translates to:
  /// **'Show on the invoice'**
  String get invoiceShowsSection;

  /// No description provided for @showStoreLogo.
  ///
  /// In en, this message translates to:
  /// **'Store logo'**
  String get showStoreLogo;

  /// No description provided for @showCustomerPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Customer phone'**
  String get showCustomerPhoneLabel;

  /// No description provided for @showCustomerAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Customer address'**
  String get showCustomerAddressLabel;

  /// No description provided for @showInvoiceBarcode.
  ///
  /// In en, this message translates to:
  /// **'Invoice barcode'**
  String get showInvoiceBarcode;

  /// No description provided for @showAmountInWordsLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount in words'**
  String get showAmountInWordsLabel;

  /// No description provided for @showPaidStamp.
  ///
  /// In en, this message translates to:
  /// **'Paid / unpaid stamp'**
  String get showPaidStamp;

  /// No description provided for @showSignatureLines.
  ///
  /// In en, this message translates to:
  /// **'Signature lines'**
  String get showSignatureLines;

  /// No description provided for @showTotalQuantityLabel.
  ///
  /// In en, this message translates to:
  /// **'Total quantity'**
  String get showTotalQuantityLabel;

  /// No description provided for @invoiceNotesSection.
  ///
  /// In en, this message translates to:
  /// **'Printed on every invoice'**
  String get invoiceNotesSection;

  /// No description provided for @invoiceTermsLabel.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get invoiceTermsLabel;

  /// No description provided for @invoiceTermsHint.
  ///
  /// In en, this message translates to:
  /// **'Goods once sold are not returnable.'**
  String get invoiceTermsHint;

  /// No description provided for @invoiceFooterLabel.
  ///
  /// In en, this message translates to:
  /// **'Footer note'**
  String get invoiceFooterLabel;

  /// No description provided for @invoiceFooterHint.
  ///
  /// In en, this message translates to:
  /// **'Thank you for your business.'**
  String get invoiceFooterHint;

  /// No description provided for @previewInvoice.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get previewInvoice;

  /// No description provided for @addUsualUnits.
  ///
  /// In en, this message translates to:
  /// **'Add the usual units'**
  String get addUsualUnits;

  /// No description provided for @addUsualUnitsHelp.
  ///
  /// In en, this message translates to:
  /// **'Adds the units most shops keep: pieces, boxes, kilograms, litres, metres and the rest.'**
  String get addUsualUnitsHelp;

  /// No description provided for @unitsAdded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unit added} other{{count} units added}}'**
  String unitsAdded(int count);

  /// No description provided for @unitsAlreadyThere.
  ///
  /// In en, this message translates to:
  /// **'You already have those units'**
  String get unitsAlreadyThere;

  /// No description provided for @additionalItem.
  ///
  /// In en, this message translates to:
  /// **'Additional item'**
  String get additionalItem;

  /// No description provided for @editAdditionalItem.
  ///
  /// In en, this message translates to:
  /// **'Edit additional item'**
  String get editAdditionalItem;

  /// No description provided for @additionalItemHelp.
  ///
  /// In en, this message translates to:
  /// **'For anything that isn\'t in your Items, like a repair charge or a delivery fee. It goes on this bill only and moves no stock.'**
  String get additionalItemHelp;

  /// No description provided for @additionalItemAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to cart'**
  String get additionalItemAdd;

  /// No description provided for @additionalItemBadge.
  ///
  /// In en, this message translates to:
  /// **'Additional'**
  String get additionalItemBadge;

  /// No description provided for @enterPrice.
  ///
  /// In en, this message translates to:
  /// **'Enter a price'**
  String get enterPrice;

  /// No description provided for @saveToItems.
  ///
  /// In en, this message translates to:
  /// **'Save to Items'**
  String get saveToItems;

  /// No description provided for @saveToItemsHelp.
  ///
  /// In en, this message translates to:
  /// **'Keep it in your Items to sell it again and track its stock.'**
  String get saveToItemsHelp;

  /// No description provided for @addTypedToCart.
  ///
  /// In en, this message translates to:
  /// **'Add \"{name}\" to the cart'**
  String addTypedToCart(String name);

  /// No description provided for @addTypedToCartHelp.
  ///
  /// In en, this message translates to:
  /// **'As an additional item, without saving it to your Items'**
  String get addTypedToCartHelp;

  /// No description provided for @savedToItemsLinked.
  ///
  /// In en, this message translates to:
  /// **'{name} is in your Items now, and this sale uses it'**
  String savedToItemsLinked(String name);

  /// No description provided for @alreadyInItems.
  ///
  /// In en, this message translates to:
  /// **'Already in your Items'**
  String get alreadyInItems;

  /// No description provided for @useItem.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get useItem;

  /// No description provided for @useItemHint.
  ///
  /// In en, this message translates to:
  /// **'Put {name} in the cart instead'**
  String useItemHint(String name);

  /// No description provided for @saveSettings.
  ///
  /// In en, this message translates to:
  /// **'Save settings'**
  String get saveSettings;

  /// No description provided for @customWarranty.
  ///
  /// In en, this message translates to:
  /// **'Custom warranty'**
  String get customWarranty;

  /// No description provided for @label.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get label;

  /// No description provided for @customWarrantyHint.
  ///
  /// In en, this message translates to:
  /// **'18 Months'**
  String get customWarrantyHint;

  /// No description provided for @days.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get days;

  /// No description provided for @customFields.
  ///
  /// In en, this message translates to:
  /// **'Custom fields'**
  String get customFields;

  /// No description provided for @codeInUse.
  ///
  /// In en, this message translates to:
  /// **'Code already in use'**
  String get codeInUse;

  /// No description provided for @scanSerialNumbers.
  ///
  /// In en, this message translates to:
  /// **'Scan serial numbers'**
  String get scanSerialNumbers;

  /// No description provided for @serialExists.
  ///
  /// In en, this message translates to:
  /// **'Serial already exists'**
  String get serialExists;

  /// No description provided for @enterConversion.
  ///
  /// In en, this message translates to:
  /// **'Enter how many secondary units make one primary unit'**
  String get enterConversion;

  /// No description provided for @itemUpdated.
  ///
  /// In en, this message translates to:
  /// **'Item updated'**
  String get itemUpdated;

  /// No description provided for @itemCreated.
  ///
  /// In en, this message translates to:
  /// **'Item created'**
  String get itemCreated;

  /// No description provided for @editItem.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get editItem;

  /// No description provided for @newProduct.
  ///
  /// In en, this message translates to:
  /// **'New product'**
  String get newProduct;

  /// No description provided for @newService.
  ///
  /// In en, this message translates to:
  /// **'New service'**
  String get newService;

  /// No description provided for @product.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get product;

  /// No description provided for @service.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get service;

  /// No description provided for @itemNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Item name is required'**
  String get itemNameRequired;

  /// No description provided for @itemCodeBarcode.
  ///
  /// In en, this message translates to:
  /// **'Item code / barcode'**
  String get itemCodeBarcode;

  /// No description provided for @scanBarcode.
  ///
  /// In en, this message translates to:
  /// **'Scan barcode'**
  String get scanBarcode;

  /// No description provided for @minQty.
  ///
  /// In en, this message translates to:
  /// **'Min qty'**
  String get minQty;

  /// No description provided for @unitField.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get unitField;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @secondaryUnit.
  ///
  /// In en, this message translates to:
  /// **'Secondary unit'**
  String get secondaryUnit;

  /// No description provided for @conversionQuestion.
  ///
  /// In en, this message translates to:
  /// **'1 {primary} = how many {secondary}?'**
  String conversionQuestion(String primary, String secondary);

  /// No description provided for @manageUnits.
  ///
  /// In en, this message translates to:
  /// **'Manage units'**
  String get manageUnits;

  /// No description provided for @newLabel.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newLabel;

  /// No description provided for @trackStock.
  ///
  /// In en, this message translates to:
  /// **'Track stock'**
  String get trackStock;

  /// No description provided for @trackSerialNumbers.
  ///
  /// In en, this message translates to:
  /// **'Track serial numbers'**
  String get trackSerialNumbers;

  /// No description provided for @trackSerialHelp.
  ///
  /// In en, this message translates to:
  /// **'IMEI / serial per unit; stock = serials in hand'**
  String get trackSerialHelp;

  /// No description provided for @openingStock.
  ///
  /// In en, this message translates to:
  /// **'Opening stock'**
  String get openingStock;

  /// No description provided for @openingStockHelp.
  ///
  /// In en, this message translates to:
  /// **'Changing this shifts current stock'**
  String get openingStockHelp;

  /// No description provided for @lowStockAlertAt.
  ///
  /// In en, this message translates to:
  /// **'Low stock alert at'**
  String get lowStockAlertAt;

  /// No description provided for @enterStockIn.
  ///
  /// In en, this message translates to:
  /// **'Enter stock in'**
  String get enterStockIn;

  /// No description provided for @serialsInStockCount.
  ///
  /// In en, this message translates to:
  /// **'Serial numbers in stock ({count})'**
  String serialsInStockCount(int count);

  /// No description provided for @scanOrTypeSerials.
  ///
  /// In en, this message translates to:
  /// **'Scan or type each unit’s serial number.'**
  String get scanOrTypeSerials;

  /// No description provided for @soldSerialsKept.
  ///
  /// In en, this message translates to:
  /// **'{count} sold serial(s) are kept automatically.'**
  String soldSerialsKept(int count);

  /// No description provided for @defaultWarranty.
  ///
  /// In en, this message translates to:
  /// **'Default warranty'**
  String get defaultWarranty;

  /// No description provided for @visibility.
  ///
  /// In en, this message translates to:
  /// **'Visibility'**
  String get visibility;

  /// No description provided for @errTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server took too long to respond. Check your connection and try again.'**
  String get errTimeout;

  /// No description provided for @errOffline.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline or the server can\'t be reached.'**
  String get errOffline;

  /// No description provided for @errCancelled.
  ///
  /// In en, this message translates to:
  /// **'Request cancelled'**
  String get errCancelled;

  /// No description provided for @errSecureConnection.
  ///
  /// In en, this message translates to:
  /// **'Secure connection failed.'**
  String get errSecureConnection;

  /// No description provided for @errServer.
  ///
  /// In en, this message translates to:
  /// **'Server error. Please try again.'**
  String get errServer;

  /// No description provided for @errSignInAgain.
  ///
  /// In en, this message translates to:
  /// **'Please sign in again.'**
  String get errSignInAgain;

  /// No description provided for @errUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed. Try again.'**
  String get errUploadFailed;

  /// No description provided for @selectParty.
  ///
  /// In en, this message translates to:
  /// **'Select party'**
  String get selectParty;

  /// No description provided for @selectItem.
  ///
  /// In en, this message translates to:
  /// **'Select item'**
  String get selectItem;

  /// No description provided for @noPartiesFound.
  ///
  /// In en, this message translates to:
  /// **'No parties found'**
  String get noPartiesFound;

  /// No description provided for @scanItem.
  ///
  /// In en, this message translates to:
  /// **'Scan item'**
  String get scanItem;

  /// No description provided for @nameOrCode.
  ///
  /// In en, this message translates to:
  /// **'Name or code'**
  String get nameOrCode;

  /// No description provided for @noItemsYet.
  ///
  /// In en, this message translates to:
  /// **'No items yet'**
  String get noItemsYet;

  /// No description provided for @noMatchFor.
  ///
  /// In en, this message translates to:
  /// **'No match for \"{query}\"'**
  String noMatchFor(String query);

  /// No description provided for @stockQuantity.
  ///
  /// In en, this message translates to:
  /// **'Stock {quantity}'**
  String stockQuantity(String quantity);

  /// No description provided for @pageNotFound.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get pageNotFound;

  /// No description provided for @todaysSales.
  ///
  /// In en, this message translates to:
  /// **'Today\'s sales'**
  String get todaysSales;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// Badge shown while real-time updates from the server are connected
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get liveStatus;

  /// No description provided for @quickActionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get quickActionsTitle;

  /// No description provided for @settled.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get settled;

  /// No description provided for @featureFastPos.
  ///
  /// In en, this message translates to:
  /// **'Sell in seconds'**
  String get featureFastPos;

  /// No description provided for @featureOffline.
  ///
  /// In en, this message translates to:
  /// **'Works offline'**
  String get featureOffline;

  /// No description provided for @featureLive.
  ///
  /// In en, this message translates to:
  /// **'Live on every device'**
  String get featureLive;

  /// No description provided for @serverUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server · showing data from {ago}'**
  String serverUnreachable(String ago);

  /// No description provided for @updateCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get updateCheck;

  /// No description provided for @updateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get updateChecking;

  /// No description provided for @updateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re up to date'**
  String get updateUpToDate;

  /// No description provided for @updateUpToDateBody.
  ///
  /// In en, this message translates to:
  /// **'My Store {version} is the latest version.'**
  String updateUpToDateBody(String version);

  /// No description provided for @updateVersionSize.
  ///
  /// In en, this message translates to:
  /// **'Version {version} · {size}'**
  String updateVersionSize(String version, String size);

  /// No description provided for @updateWhatsNew.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get updateWhatsNew;

  /// No description provided for @updateDownloadInstall.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get updateDownloadInstall;

  /// No description provided for @updateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading update…'**
  String get updateDownloading;

  /// No description provided for @updateProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String updateProgress(String done, String total);

  /// No description provided for @updateResume.
  ///
  /// In en, this message translates to:
  /// **'Resume download'**
  String get updateResume;

  /// No description provided for @updateVerifying.
  ///
  /// In en, this message translates to:
  /// **'Checking the download…'**
  String get updateVerifying;

  /// No description provided for @updateInstall.
  ///
  /// In en, this message translates to:
  /// **'Install update'**
  String get updateInstall;

  /// No description provided for @updateInstallHint.
  ///
  /// In en, this message translates to:
  /// **'Android will ask you to confirm. Your data stays safe on the server.'**
  String get updateInstallHint;

  /// No description provided for @updateReady.
  ///
  /// In en, this message translates to:
  /// **'Ready to install'**
  String get updateReady;

  /// No description provided for @updateInstallSteps.
  ///
  /// In en, this message translates to:
  /// **'Android asks you to confirm: tap Update, then Open when it says the app is installed. Your data stays safe on the server.'**
  String get updateInstallSteps;

  /// No description provided for @updateNewVersion.
  ///
  /// In en, this message translates to:
  /// **'New version'**
  String get updateNewVersion;

  /// No description provided for @updateStepDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get updateStepDownload;

  /// No description provided for @updateStepCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get updateStepCheck;

  /// No description provided for @updateStepInstall.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get updateStepInstall;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @updateInstalling.
  ///
  /// In en, this message translates to:
  /// **'Finish the update in the Android installer.'**
  String get updateInstalling;

  /// No description provided for @updatePermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow My Store to install updates'**
  String get updatePermissionTitle;

  /// No description provided for @updatePermissionBody.
  ///
  /// In en, this message translates to:
  /// **'Android needs your OK once: turn on \"Allow from this source\" for My Store, then come back here.'**
  String get updatePermissionBody;

  /// No description provided for @updateOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get updateOpenSettings;

  /// No description provided for @updateFailedNetwork.
  ///
  /// In en, this message translates to:
  /// **'The download stopped. Check your internet connection and try again.'**
  String get updateFailedNetwork;

  /// No description provided for @updateFailedServer.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the update server. Try again in a little while.'**
  String get updateFailedServer;

  /// No description provided for @updateFailedStorage.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space on this phone for the update.'**
  String get updateFailedStorage;

  /// No description provided for @updateFailedCorrupted.
  ///
  /// In en, this message translates to:
  /// **'The downloaded file was damaged and has been deleted. Try again.'**
  String get updateFailedCorrupted;

  /// No description provided for @updateFailedUntrusted.
  ///
  /// In en, this message translates to:
  /// **'This update isn\'t signed by My Store, so it was deleted instead of installed.'**
  String get updateFailedUntrusted;

  /// No description provided for @updateFailedInstaller.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the Android installer.'**
  String get updateFailedInstaller;

  /// No description provided for @updateManagedByStore.
  ///
  /// In en, this message translates to:
  /// **'This copy of My Store gets its updates from Google Play.'**
  String get updateManagedByStore;

  /// No description provided for @updateInstallStepsWindows.
  ///
  /// In en, this message translates to:
  /// **'My Store closes, installs the update and opens again by itself. Your data stays safe on the server.'**
  String get updateInstallStepsWindows;

  /// No description provided for @updateInstallingWindows.
  ///
  /// In en, this message translates to:
  /// **'Installing the update. My Store opens again in a moment.'**
  String get updateInstallingWindows;

  /// No description provided for @updateFailedInstallerWindows.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t start the Windows installer.'**
  String get updateFailedInstallerWindows;

  /// No description provided for @updateFailedStorageWindows.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space on this PC for the update.'**
  String get updateFailedStorageWindows;

  /// No description provided for @updateDownloadInstaller.
  ///
  /// In en, this message translates to:
  /// **'Download the installer instead'**
  String get updateDownloadInstaller;

  /// No description provided for @updateRequiredShort.
  ///
  /// In en, this message translates to:
  /// **'Required update'**
  String get updateRequiredShort;

  /// No description provided for @googleSignInNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in isn\'t set up for this version of the app yet. Sign in with the email code instead.'**
  String get googleSignInNotConfigured;

  /// No description provided for @pasteCode.
  ///
  /// In en, this message translates to:
  /// **'Paste code'**
  String get pasteCode;

  /// No description provided for @noCodeOnClipboard.
  ///
  /// In en, this message translates to:
  /// **'No 6-digit code on the clipboard. Copy the code from the email first.'**
  String get noCodeOnClipboard;

  /// No description provided for @scanFromPhoto.
  ///
  /// In en, this message translates to:
  /// **'Scan from photo'**
  String get scanFromPhoto;

  /// No description provided for @noBarcodeInPhoto.
  ///
  /// In en, this message translates to:
  /// **'No barcode found in that photo. Try a sharper photo, closer to the label.'**
  String get noBarcodeInPhoto;

  /// No description provided for @photoScanUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This device can\'t read codes from photos.'**
  String get photoScanUnsupported;

  /// No description provided for @codesInPhoto.
  ///
  /// In en, this message translates to:
  /// **'{count} codes found — pick one'**
  String codesInPhoto(int count);

  /// No description provided for @readingPhoto.
  ///
  /// In en, this message translates to:
  /// **'Reading photo…'**
  String get readingPhoto;

  /// No description provided for @scannerGesturesHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to focus · pinch to zoom'**
  String get scannerGesturesHint;

  /// No description provided for @zoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomIn;

  /// No description provided for @zoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get zoomOut;

  /// No description provided for @autoZoom.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get autoZoom;

  /// No description provided for @resetZoom.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetZoom;

  /// No description provided for @cameraPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera access is off. Allow it in Settings, or scan from a photo.'**
  String get cameraPermissionDenied;

  /// No description provided for @cameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The camera couldn\'t start. You can scan from a photo instead.'**
  String get cameraUnavailable;

  /// No description provided for @allSalesLoaded.
  ///
  /// In en, this message translates to:
  /// **'All {count} sales shown'**
  String allSalesLoaded(int count);

  /// No description provided for @noSalesInRange.
  ///
  /// In en, this message translates to:
  /// **'No sales · {range}'**
  String noSalesInRange(String range);

  /// No description provided for @showAllTime.
  ///
  /// In en, this message translates to:
  /// **'Show all time'**
  String get showAllTime;

  /// No description provided for @methodBanglaQr.
  ///
  /// In en, this message translates to:
  /// **'Bangla QR'**
  String get methodBanglaQr;

  /// No description provided for @transactionId.
  ///
  /// In en, this message translates to:
  /// **'Transaction ID'**
  String get transactionId;

  /// No description provided for @transactionIdFor.
  ///
  /// In en, this message translates to:
  /// **'{method} transaction ID'**
  String transactionIdFor(String method);

  /// No description provided for @transactionIdHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 9JH4K2L1MN'**
  String get transactionIdHint;

  /// No description provided for @payForSales.
  ///
  /// In en, this message translates to:
  /// **'Which sales is this for?'**
  String get payForSales;

  /// No description provided for @payForPurchases.
  ///
  /// In en, this message translates to:
  /// **'Which purchases is this for?'**
  String get payForPurchases;

  /// No description provided for @payAllDue.
  ///
  /// In en, this message translates to:
  /// **'All due · {amount}'**
  String payAllDue(String amount);

  /// No description provided for @allocationSummary.
  ///
  /// In en, this message translates to:
  /// **'{amount} on {count} invoices'**
  String allocationSummary(String amount, int count);

  /// No description provided for @advanceRemainder.
  ///
  /// In en, this message translates to:
  /// **'{amount} stays as advance'**
  String advanceRemainder(String amount);

  /// No description provided for @invoiceTotalPaid.
  ///
  /// In en, this message translates to:
  /// **'Total {total} · paid {paid}'**
  String invoiceTotalPaid(String total, String paid);

  /// No description provided for @raiseAmountToApply.
  ///
  /// In en, this message translates to:
  /// **'Raise the amount to apply it here'**
  String get raiseAmountToApply;

  /// No description provided for @appliedTo.
  ///
  /// In en, this message translates to:
  /// **'Applied to'**
  String get appliedTo;

  /// No description provided for @advanceNotApplied.
  ///
  /// In en, this message translates to:
  /// **'Advance (not on an invoice)'**
  String get advanceNotApplied;

  /// No description provided for @paymentHistory.
  ///
  /// In en, this message translates to:
  /// **'Payment history'**
  String get paymentHistory;

  /// No description provided for @paidAtSale.
  ///
  /// In en, this message translates to:
  /// **'At sale'**
  String get paidAtSale;

  /// No description provided for @paidAtPurchase.
  ///
  /// In en, this message translates to:
  /// **'At purchase'**
  String get paidAtPurchase;

  /// No description provided for @noPaymentYet.
  ///
  /// In en, this message translates to:
  /// **'No payment yet'**
  String get noPaymentYet;

  /// No description provided for @ofPaymentAmount.
  ///
  /// In en, this message translates to:
  /// **'of {amount}'**
  String ofPaymentAmount(String amount);

  /// No description provided for @scanWithReaderHint.
  ///
  /// In en, this message translates to:
  /// **'Scan with a USB or Bluetooth barcode reader, or type the code and press Enter.'**
  String get scanWithReaderHint;

  /// No description provided for @typeOrScanCode.
  ///
  /// In en, this message translates to:
  /// **'Barcode, serial or IMEI'**
  String get typeOrScanCode;

  /// No description provided for @useCode.
  ///
  /// In en, this message translates to:
  /// **'Use code'**
  String get useCode;

  /// No description provided for @pdfInvoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'INVOICE'**
  String get pdfInvoiceTitle;

  /// No description provided for @pdfCashMemoTitle.
  ///
  /// In en, this message translates to:
  /// **'CASH MEMO'**
  String get pdfCashMemoTitle;

  /// No description provided for @pdfTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms'**
  String get pdfTerms;

  /// No description provided for @pdfPurchaseTitle.
  ///
  /// In en, this message translates to:
  /// **'PURCHASE BILL'**
  String get pdfPurchaseTitle;

  /// No description provided for @pdfSalesReturnTitle.
  ///
  /// In en, this message translates to:
  /// **'SALES RETURN'**
  String get pdfSalesReturnTitle;

  /// No description provided for @pdfPurchaseReturnTitle.
  ///
  /// In en, this message translates to:
  /// **'PURCHASE RETURN'**
  String get pdfPurchaseReturnTitle;

  /// No description provided for @pdfInvoiceNo.
  ///
  /// In en, this message translates to:
  /// **'Invoice no.'**
  String get pdfInvoiceNo;

  /// No description provided for @pdfDueDate.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get pdfDueDate;

  /// No description provided for @pdfDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get pdfDescription;

  /// No description provided for @pdfQty.
  ///
  /// In en, this message translates to:
  /// **'Qty'**
  String get pdfQty;

  /// No description provided for @pdfRate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get pdfRate;

  /// No description provided for @pdfLineAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get pdfLineAmount;

  /// No description provided for @pdfGrandTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get pdfGrandTotal;

  /// No description provided for @pdfReceivedAmount.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get pdfReceivedAmount;

  /// No description provided for @pdfPaidAmount.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get pdfPaidAmount;

  /// No description provided for @pdfInWords.
  ///
  /// In en, this message translates to:
  /// **'In words'**
  String get pdfInWords;

  /// No description provided for @pdfTakaOnly.
  ///
  /// In en, this message translates to:
  /// **'{words} taka only'**
  String pdfTakaOnly(String words);

  /// No description provided for @pdfTakaPaisaOnly.
  ///
  /// In en, this message translates to:
  /// **'{taka} taka and {paisa} paisa only'**
  String pdfTakaPaisaOnly(String taka, String paisa);

  /// No description provided for @pdfPaymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get pdfPaymentMethod;

  /// No description provided for @pdfSerialNo.
  ///
  /// In en, this message translates to:
  /// **'S/N'**
  String get pdfSerialNo;

  /// No description provided for @pdfTotalQty.
  ///
  /// In en, this message translates to:
  /// **'Total qty'**
  String get pdfTotalQty;

  /// No description provided for @pdfCustomerSignature.
  ///
  /// In en, this message translates to:
  /// **'Customer\'s signature'**
  String get pdfCustomerSignature;

  /// No description provided for @pdfSupplierSignature.
  ///
  /// In en, this message translates to:
  /// **'Supplier\'s signature'**
  String get pdfSupplierSignature;

  /// No description provided for @pdfAuthorizedSignature.
  ///
  /// In en, this message translates to:
  /// **'Authorized signature'**
  String get pdfAuthorizedSignature;

  /// No description provided for @pdfThanksShopping.
  ///
  /// In en, this message translates to:
  /// **'Thank you for shopping with us!'**
  String get pdfThanksShopping;

  /// No description provided for @pdfThanks.
  ///
  /// In en, this message translates to:
  /// **'Thank you!'**
  String get pdfThanks;

  /// No description provided for @pdfPageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {pages}'**
  String pdfPageOf(String page, String pages);

  /// No description provided for @pdfMemoNo.
  ///
  /// In en, this message translates to:
  /// **'No.'**
  String get pdfMemoNo;

  /// No description provided for @pdfSl.
  ///
  /// In en, this message translates to:
  /// **'Sl.'**
  String get pdfSl;

  /// No description provided for @pdfPaisa.
  ///
  /// In en, this message translates to:
  /// **'Ps.'**
  String get pdfPaisa;

  /// No description provided for @pdfItemAndSerial.
  ///
  /// In en, this message translates to:
  /// **'Item & IMEI / serial'**
  String get pdfItemAndSerial;

  /// No description provided for @pdfValidUntil.
  ///
  /// In en, this message translates to:
  /// **'until {date}'**
  String pdfValidUntil(String date);

  /// No description provided for @pdfWarrantyCard.
  ///
  /// In en, this message translates to:
  /// **'Warranty card'**
  String get pdfWarrantyCard;

  /// No description provided for @pdfCutAndKeep.
  ///
  /// In en, this message translates to:
  /// **'Cut and keep'**
  String get pdfCutAndKeep;

  /// No description provided for @pdfScanToCheck.
  ///
  /// In en, this message translates to:
  /// **'Scan to check this memo'**
  String get pdfScanToCheck;

  /// No description provided for @pdfProprietor.
  ///
  /// In en, this message translates to:
  /// **'Prop. {name}'**
  String pdfProprietor(String name);

  /// No description provided for @pdfMoneyReceipt.
  ///
  /// In en, this message translates to:
  /// **'MONEY RECEIPT'**
  String get pdfMoneyReceipt;

  /// No description provided for @pdfPaymentVoucher.
  ///
  /// In en, this message translates to:
  /// **'PAYMENT VOUCHER'**
  String get pdfPaymentVoucher;

  /// No description provided for @pdfReceivedFrom.
  ///
  /// In en, this message translates to:
  /// **'Received from'**
  String get pdfReceivedFrom;

  /// No description provided for @pdfPaidTo.
  ///
  /// In en, this message translates to:
  /// **'Paid to'**
  String get pdfPaidTo;

  /// No description provided for @pdfAccountStatement.
  ///
  /// In en, this message translates to:
  /// **'ACCOUNT STATEMENT'**
  String get pdfAccountStatement;

  /// No description provided for @pdfBalanceDueToUs.
  ///
  /// In en, this message translates to:
  /// **'Balance due to us'**
  String get pdfBalanceDueToUs;

  /// No description provided for @pdfBalanceWeOwe.
  ///
  /// In en, this message translates to:
  /// **'Balance we owe'**
  String get pdfBalanceWeOwe;

  /// No description provided for @pdfAdvanceBalance.
  ///
  /// In en, this message translates to:
  /// **'Advance balance'**
  String get pdfAdvanceBalance;

  /// No description provided for @pdfStatementNote.
  ///
  /// In en, this message translates to:
  /// **'Shows the most recent activity. The balance is as of {time}.'**
  String pdfStatementNote(String time);

  /// No description provided for @pdfReturn.
  ///
  /// In en, this message translates to:
  /// **'Return'**
  String get pdfReturn;

  /// No description provided for @warrantyService.
  ///
  /// In en, this message translates to:
  /// **'Warranty service'**
  String get warrantyService;

  /// No description provided for @warrantyClaims.
  ///
  /// In en, this message translates to:
  /// **'Warranty claims'**
  String get warrantyClaims;

  /// No description provided for @newClaim.
  ///
  /// In en, this message translates to:
  /// **'New claim'**
  String get newClaim;

  /// No description provided for @startClaim.
  ///
  /// In en, this message translates to:
  /// **'Start claim'**
  String get startClaim;

  /// No description provided for @claimRef.
  ///
  /// In en, this message translates to:
  /// **'Claim {number}'**
  String claimRef(String number);

  /// No description provided for @noClaimsYet.
  ///
  /// In en, this message translates to:
  /// **'No warranty claims yet'**
  String get noClaimsYet;

  /// No description provided for @claimsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Scan a serial to check a unit\'s warranty and start a claim.'**
  String get claimsEmptyHint;

  /// No description provided for @claimOpened.
  ///
  /// In en, this message translates to:
  /// **'Claim {number} opened'**
  String claimOpened(String number);

  /// No description provided for @claimsDisabled.
  ///
  /// In en, this message translates to:
  /// **'Warranty claims are turned off in item settings.'**
  String get claimsDisabled;

  /// No description provided for @warrantyOff.
  ///
  /// In en, this message translates to:
  /// **'Warranty is turned off'**
  String get warrantyOff;

  /// No description provided for @warrantyOffHelp.
  ///
  /// In en, this message translates to:
  /// **'Turn on warranty in Item settings to check warranties, take claims and track warranty stock.'**
  String get warrantyOffHelp;

  /// No description provided for @filterOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get filterOpen;

  /// No description provided for @filterAwaitingStock.
  ///
  /// In en, this message translates to:
  /// **'Awaiting stock'**
  String get filterAwaitingStock;

  /// No description provided for @filterReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get filterReady;

  /// No description provided for @filterWithSupplier.
  ///
  /// In en, this message translates to:
  /// **'With supplier'**
  String get filterWithSupplier;

  /// No description provided for @filterClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get filterClosed;

  /// No description provided for @statusOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get statusOpen;

  /// No description provided for @statusInRepair.
  ///
  /// In en, this message translates to:
  /// **'In repair'**
  String get statusInRepair;

  /// No description provided for @statusAwaitingStock.
  ///
  /// In en, this message translates to:
  /// **'Awaiting stock'**
  String get statusAwaitingStock;

  /// No description provided for @statusWithSupplier.
  ///
  /// In en, this message translates to:
  /// **'With supplier'**
  String get statusWithSupplier;

  /// No description provided for @statusReadyForHandover.
  ///
  /// In en, this message translates to:
  /// **'Ready to hand over'**
  String get statusReadyForHandover;

  /// No description provided for @statusResolved.
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get statusResolved;

  /// No description provided for @statusReplaced.
  ///
  /// In en, this message translates to:
  /// **'Replaced'**
  String get statusReplaced;

  /// No description provided for @statusRepaired.
  ///
  /// In en, this message translates to:
  /// **'Repaired'**
  String get statusRepaired;

  /// No description provided for @statusRefunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded'**
  String get statusRefunded;

  /// No description provided for @statusReturned.
  ///
  /// In en, this message translates to:
  /// **'Returned'**
  String get statusReturned;

  /// No description provided for @statusPartlyReturned.
  ///
  /// In en, this message translates to:
  /// **'Partly returned'**
  String get statusPartlyReturned;

  /// No description provided for @statusExchanged.
  ///
  /// In en, this message translates to:
  /// **'Exchanged'**
  String get statusExchanged;

  /// No description provided for @statusPartlyExchanged.
  ///
  /// In en, this message translates to:
  /// **'Partly exchanged'**
  String get statusPartlyExchanged;

  /// No description provided for @returnedAmount.
  ///
  /// In en, this message translates to:
  /// **'Returned {amount}'**
  String returnedAmount(String amount);

  /// No description provided for @coverage.
  ///
  /// In en, this message translates to:
  /// **'Coverage'**
  String get coverage;

  /// No description provided for @coverageInWarranty.
  ///
  /// In en, this message translates to:
  /// **'In warranty'**
  String get coverageInWarranty;

  /// No description provided for @coverageOutOfWarranty.
  ///
  /// In en, this message translates to:
  /// **'Out of warranty'**
  String get coverageOutOfWarranty;

  /// No description provided for @coverageNone.
  ///
  /// In en, this message translates to:
  /// **'No warranty'**
  String get coverageNone;

  /// No description provided for @coveredDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} days of warranty left'**
  String coveredDaysLeft(int count);

  /// No description provided for @warrantyEndedDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'Warranty ended {count} days ago'**
  String warrantyEndedDaysAgo(int count);

  /// No description provided for @soldWithoutWarranty.
  ///
  /// In en, this message translates to:
  /// **'Sold without a warranty'**
  String get soldWithoutWarranty;

  /// No description provided for @findTheUnit.
  ///
  /// In en, this message translates to:
  /// **'Find the unit'**
  String get findTheUnit;

  /// No description provided for @claimLookupHint.
  ///
  /// In en, this message translates to:
  /// **'Serial, invoice, phone or name'**
  String get claimLookupHint;

  /// No description provided for @unitNotFound.
  ///
  /// In en, this message translates to:
  /// **'Nothing found for that serial, invoice, phone or name.'**
  String get unitNotFound;

  /// No description provided for @selectTheUnit.
  ///
  /// In en, this message translates to:
  /// **'Select the unit'**
  String get selectTheUnit;

  /// No description provided for @theUnit.
  ///
  /// In en, this message translates to:
  /// **'The unit'**
  String get theUnit;

  /// No description provided for @problemReported.
  ///
  /// In en, this message translates to:
  /// **'Problem the customer reported (optional)'**
  String get problemReported;

  /// No description provided for @problemHint.
  ///
  /// In en, this message translates to:
  /// **'No power after 2 months'**
  String get problemHint;

  /// No description provided for @accessories.
  ///
  /// In en, this message translates to:
  /// **'Accessories brought in'**
  String get accessories;

  /// No description provided for @accessoriesHint.
  ///
  /// In en, this message translates to:
  /// **'Box, charger, cable'**
  String get accessoriesHint;

  /// No description provided for @priorityLabel.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get priorityLabel;

  /// No description provided for @priorityNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get priorityNormal;

  /// No description provided for @priorityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get priorityHigh;

  /// No description provided for @acceptOutsideWarranty.
  ///
  /// In en, this message translates to:
  /// **'Accept outside warranty'**
  String get acceptOutsideWarranty;

  /// No description provided for @overrideReason.
  ///
  /// In en, this message translates to:
  /// **'Why are you accepting it?'**
  String get overrideReason;

  /// No description provided for @overrideManagerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only an owner or manager can accept a claim outside warranty.'**
  String get overrideManagerOnly;

  /// No description provided for @openClaimAction.
  ///
  /// In en, this message translates to:
  /// **'Open claim'**
  String get openClaimAction;

  /// No description provided for @replaceNow.
  ///
  /// In en, this message translates to:
  /// **'Replace now'**
  String get replaceNow;

  /// No description provided for @queueForStock.
  ///
  /// In en, this message translates to:
  /// **'Wait for stock'**
  String get queueForStock;

  /// No description provided for @handOverNow.
  ///
  /// In en, this message translates to:
  /// **'Hand over now'**
  String get handOverNow;

  /// No description provided for @sendToSupplier.
  ///
  /// In en, this message translates to:
  /// **'Send to supplier'**
  String get sendToSupplier;

  /// No description provided for @startRepair.
  ///
  /// In en, this message translates to:
  /// **'Send for repair'**
  String get startRepair;

  /// No description provided for @completeRepair.
  ///
  /// In en, this message translates to:
  /// **'Repair done'**
  String get completeRepair;

  /// No description provided for @refundClaim.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get refundClaim;

  /// No description provided for @rejectClaim.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get rejectClaim;

  /// No description provided for @cancelClaim.
  ///
  /// In en, this message translates to:
  /// **'Cancel claim'**
  String get cancelClaim;

  /// No description provided for @deleteClaim.
  ///
  /// In en, this message translates to:
  /// **'Delete claim'**
  String get deleteClaim;

  /// No description provided for @claimActions.
  ///
  /// In en, this message translates to:
  /// **'Claim actions'**
  String get claimActions;

  /// No description provided for @replacement.
  ///
  /// In en, this message translates to:
  /// **'Replacement'**
  String get replacement;

  /// No description provided for @replacementUnit.
  ///
  /// In en, this message translates to:
  /// **'Replacement unit'**
  String get replacementUnit;

  /// No description provided for @anyUnit.
  ///
  /// In en, this message translates to:
  /// **'Any unit'**
  String get anyUnit;

  /// No description provided for @availableNow.
  ///
  /// In en, this message translates to:
  /// **'{count} available now'**
  String availableNow(int count);

  /// No description provided for @reservedForClaims.
  ///
  /// In en, this message translates to:
  /// **'{count} reserved for claims'**
  String reservedForClaims(String count);

  /// No description provided for @waitingAhead.
  ///
  /// In en, this message translates to:
  /// **'{count} claims waiting ahead'**
  String waitingAhead(int count);

  /// No description provided for @noStockQueueInstead.
  ///
  /// In en, this message translates to:
  /// **'No free stock. The claim waits, and the shop is told the moment stock arrives.'**
  String get noStockQueueInstead;

  /// No description provided for @stockArrivedHandOver.
  ///
  /// In en, this message translates to:
  /// **'Stock arrived — hand it to the customer.'**
  String get stockArrivedHandOver;

  /// No description provided for @promisedDate.
  ///
  /// In en, this message translates to:
  /// **'Promised date'**
  String get promisedDate;

  /// No description provided for @promisedOn.
  ///
  /// In en, this message translates to:
  /// **'Promised {date}'**
  String promisedOn(String date);

  /// No description provided for @handedOver.
  ///
  /// In en, this message translates to:
  /// **'Handed over'**
  String get handedOver;

  /// No description provided for @replacedWith.
  ///
  /// In en, this message translates to:
  /// **'Replaced with {item}'**
  String replacedWith(String item);

  /// No description provided for @replacementWarrantyLeft.
  ///
  /// In en, this message translates to:
  /// **'The replacement carries {count} days of warranty'**
  String replacementWarrantyLeft(int count);

  /// No description provided for @supplierClaimRef.
  ///
  /// In en, this message translates to:
  /// **'Supplier claim reference'**
  String get supplierClaimRef;

  /// No description provided for @expectedBack.
  ///
  /// In en, this message translates to:
  /// **'Expected back'**
  String get expectedBack;

  /// No description provided for @sentToSupplierOn.
  ///
  /// In en, this message translates to:
  /// **'Sent to the supplier on {date}'**
  String sentToSupplierOn(String date);

  /// No description provided for @pickSupplier.
  ///
  /// In en, this message translates to:
  /// **'Pick the supplier'**
  String get pickSupplier;

  /// No description provided for @repairCost.
  ///
  /// In en, this message translates to:
  /// **'Repair cost'**
  String get repairCost;

  /// No description provided for @claimTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get claimTimeline;

  /// No description provided for @addNote.
  ///
  /// In en, this message translates to:
  /// **'Add a note'**
  String get addNote;

  /// No description provided for @noteAdded.
  ///
  /// In en, this message translates to:
  /// **'Note added'**
  String get noteAdded;

  /// No description provided for @rejectReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason for the customer'**
  String get rejectReasonLabel;

  /// No description provided for @refundAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Refund amount'**
  String get refundAmountLabel;

  /// No description provided for @refundAsCredit.
  ///
  /// In en, this message translates to:
  /// **'Keep as credit'**
  String get refundAsCredit;

  /// No description provided for @refundInCash.
  ///
  /// In en, this message translates to:
  /// **'Pay cash'**
  String get refundInCash;

  /// No description provided for @claimResolved.
  ///
  /// In en, this message translates to:
  /// **'Claim resolved'**
  String get claimResolved;

  /// No description provided for @claimQueued.
  ///
  /// In en, this message translates to:
  /// **'The claim is waiting for stock'**
  String get claimQueued;

  /// No description provided for @claimSentToSupplier.
  ///
  /// In en, this message translates to:
  /// **'Sent to the supplier'**
  String get claimSentToSupplier;

  /// No description provided for @claimRejectedMsg.
  ///
  /// In en, this message translates to:
  /// **'Claim rejected'**
  String get claimRejectedMsg;

  /// No description provided for @claimCancelledMsg.
  ///
  /// In en, this message translates to:
  /// **'Claim cancelled'**
  String get claimCancelledMsg;

  /// No description provided for @replacementHandedOver.
  ///
  /// In en, this message translates to:
  /// **'Replacement handed over'**
  String get replacementHandedOver;

  /// No description provided for @readyToHandOver.
  ///
  /// In en, this message translates to:
  /// **'Ready to hand over'**
  String get readyToHandOver;

  /// No description provided for @overdueLabel.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdueLabel;

  /// No description provided for @claimsReadyCount.
  ///
  /// In en, this message translates to:
  /// **'{count} ready to hand over'**
  String claimsReadyCount(int count);

  /// No description provided for @claimsAwaitingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} waiting for stock'**
  String claimsAwaitingCount(int count);

  /// No description provided for @warrantyQueueCard.
  ///
  /// In en, this message translates to:
  /// **'Warranty service'**
  String get warrantyQueueCard;

  /// No description provided for @openClaimsFor.
  ///
  /// In en, this message translates to:
  /// **'Open claims for {item}'**
  String openClaimsFor(String item);

  /// No description provided for @deleteClaimConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this claim?'**
  String get deleteClaimConfirm;

  /// No description provided for @deleteClaimWarning.
  ///
  /// In en, this message translates to:
  /// **'Everything it did is undone: a replacement it handed out goes back into stock and a refund it made is charged back. The timeline goes with it.'**
  String get deleteClaimWarning;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @claimDeleted.
  ///
  /// In en, this message translates to:
  /// **'Claim deleted'**
  String get claimDeleted;

  /// No description provided for @refundOnly.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get refundOnly;

  /// No description provided for @exchangeInstead.
  ///
  /// In en, this message translates to:
  /// **'Exchange'**
  String get exchangeInstead;

  /// No description provided for @itemsTakenInstead.
  ///
  /// In en, this message translates to:
  /// **'Items taken instead'**
  String get itemsTakenInstead;

  /// No description provided for @addExchangeItem.
  ///
  /// In en, this message translates to:
  /// **'Add an item'**
  String get addExchangeItem;

  /// No description provided for @creditForReturn.
  ///
  /// In en, this message translates to:
  /// **'Credit for returned goods'**
  String get creditForReturn;

  /// No description provided for @newGoods.
  ///
  /// In en, this message translates to:
  /// **'New goods'**
  String get newGoods;

  /// No description provided for @customerPays.
  ///
  /// In en, this message translates to:
  /// **'Customer pays'**
  String get customerPays;

  /// No description provided for @storeOwes.
  ///
  /// In en, this message translates to:
  /// **'Store owes'**
  String get storeOwes;

  /// No description provided for @collectedNow.
  ///
  /// In en, this message translates to:
  /// **'Collected now'**
  String get collectedNow;

  /// No description provided for @recordExchange.
  ///
  /// In en, this message translates to:
  /// **'Record exchange'**
  String get recordExchange;

  /// No description provided for @exchangeRecorded.
  ///
  /// In en, this message translates to:
  /// **'Exchange recorded'**
  String get exchangeRecorded;

  /// No description provided for @exchangeNeedsItems.
  ///
  /// In en, this message translates to:
  /// **'Add at least one item the customer takes instead.'**
  String get exchangeNeedsItems;

  /// No description provided for @howIsRefundPaid.
  ///
  /// In en, this message translates to:
  /// **'How is the refund settled?'**
  String get howIsRefundPaid;

  /// No description provided for @exchangeInvoice.
  ///
  /// In en, this message translates to:
  /// **'Exchange invoice'**
  String get exchangeInvoice;

  /// No description provided for @afterSales.
  ///
  /// In en, this message translates to:
  /// **'Returns, exchanges & claims'**
  String get afterSales;

  /// No description provided for @returnTypeRefund.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get returnTypeRefund;

  /// No description provided for @returnTypeExchange.
  ///
  /// In en, this message translates to:
  /// **'Exchange'**
  String get returnTypeExchange;

  /// No description provided for @returnTypeWarranty.
  ///
  /// In en, this message translates to:
  /// **'Warranty'**
  String get returnTypeWarranty;

  /// No description provided for @priceLabel.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get priceLabel;

  /// No description provided for @openClaimRow.
  ///
  /// In en, this message translates to:
  /// **'Claim {number}'**
  String openClaimRow(String number);

  /// No description provided for @startClaimForLine.
  ///
  /// In en, this message translates to:
  /// **'Warranty claim'**
  String get startClaimForLine;

  /// No description provided for @replacementFromSupplier.
  ///
  /// In en, this message translates to:
  /// **'Replacement'**
  String get replacementFromSupplier;

  /// No description provided for @receiveReplacement.
  ///
  /// In en, this message translates to:
  /// **'Receive replacement'**
  String get receiveReplacement;

  /// No description provided for @replacementReceived.
  ///
  /// In en, this message translates to:
  /// **'Replacement received'**
  String get replacementReceived;

  /// No description provided for @unitsReceived.
  ///
  /// In en, this message translates to:
  /// **'Units received'**
  String get unitsReceived;

  /// No description provided for @awaitingReplacement.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the supplier'**
  String get awaitingReplacement;

  /// No description provided for @replacementPurchase.
  ///
  /// In en, this message translates to:
  /// **'Replacement purchase'**
  String get replacementPurchase;

  /// No description provided for @sentToSupplier.
  ///
  /// In en, this message translates to:
  /// **'Sent to the supplier'**
  String get sentToSupplier;

  /// No description provided for @freeReplacementHint.
  ///
  /// In en, this message translates to:
  /// **'A free replacement costs nothing; set a cost only if the supplier charged.'**
  String get freeReplacementHint;

  /// No description provided for @noSerialsYet.
  ///
  /// In en, this message translates to:
  /// **'No serials yet'**
  String get noSerialsYet;

  /// No description provided for @editSerial.
  ///
  /// In en, this message translates to:
  /// **'Edit serial'**
  String get editSerial;

  /// No description provided for @serialNumbersLabel.
  ///
  /// In en, this message translates to:
  /// **'Serial numbers'**
  String get serialNumbersLabel;

  /// No description provided for @overrideReasonNeeded.
  ///
  /// In en, this message translates to:
  /// **'Say why you are accepting it outside warranty.'**
  String get overrideReasonNeeded;

  /// No description provided for @claimNextStep.
  ///
  /// In en, this message translates to:
  /// **'What happens next?'**
  String get claimNextStep;

  /// No description provided for @decideLater.
  ///
  /// In en, this message translates to:
  /// **'Decide later'**
  String get decideLater;

  /// No description provided for @refundAmountHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to refund what was paid for the unit.'**
  String get refundAmountHint;

  /// No description provided for @claimSlip.
  ///
  /// In en, this message translates to:
  /// **'Claim slip'**
  String get claimSlip;

  /// No description provided for @pdfClaimSlipTitle.
  ///
  /// In en, this message translates to:
  /// **'WARRANTY CLAIM'**
  String get pdfClaimSlipTitle;

  /// No description provided for @pdfHandoverSlipTitle.
  ///
  /// In en, this message translates to:
  /// **'WARRANTY REPLACEMENT'**
  String get pdfHandoverSlipTitle;

  /// No description provided for @pdfUnitReceived.
  ///
  /// In en, this message translates to:
  /// **'Unit received'**
  String get pdfUnitReceived;

  /// No description provided for @pdfUnitHandedOver.
  ///
  /// In en, this message translates to:
  /// **'Unit handed over'**
  String get pdfUnitHandedOver;

  /// No description provided for @pdfWarrantyUntil.
  ///
  /// In en, this message translates to:
  /// **'Warranty until'**
  String get pdfWarrantyUntil;

  /// No description provided for @pdfClaimSlipNote.
  ///
  /// In en, this message translates to:
  /// **'Keep this slip and bring it when you collect your unit.'**
  String get pdfClaimSlipNote;

  /// No description provided for @pdfHandoverNote.
  ///
  /// In en, this message translates to:
  /// **'The replacement is under warranty until the date above. Keep this slip with your invoice.'**
  String get pdfHandoverNote;

  /// No description provided for @pdfExchangeSlipTitle.
  ///
  /// In en, this message translates to:
  /// **'EXCHANGE SLIP'**
  String get pdfExchangeSlipTitle;

  /// No description provided for @pdfOriginalInvoice.
  ///
  /// In en, this message translates to:
  /// **'Original invoice'**
  String get pdfOriginalInvoice;

  /// No description provided for @pdfItemsReturned.
  ///
  /// In en, this message translates to:
  /// **'Items returned'**
  String get pdfItemsReturned;

  /// No description provided for @pdfItemsTaken.
  ///
  /// In en, this message translates to:
  /// **'Items taken instead'**
  String get pdfItemsTaken;

  /// No description provided for @pdfEvenExchange.
  ///
  /// In en, this message translates to:
  /// **'Even exchange'**
  String get pdfEvenExchange;

  /// No description provided for @exchangeDifferenceLabel.
  ///
  /// In en, this message translates to:
  /// **'Difference'**
  String get exchangeDifferenceLabel;

  /// No description provided for @pdfLeftOnAccount.
  ///
  /// In en, this message translates to:
  /// **'Left on account'**
  String get pdfLeftOnAccount;

  /// No description provided for @pdfKeptAsCredit.
  ///
  /// In en, this message translates to:
  /// **'The difference is kept as credit on the customer\'s account.'**
  String get pdfKeptAsCredit;

  /// No description provided for @pdfExchangeSlipNote.
  ///
  /// In en, this message translates to:
  /// **'Returned goods were credited at the amounts above. Keep this slip with your new invoice.'**
  String get pdfExchangeSlipNote;

  /// No description provided for @exchangeSlip.
  ///
  /// In en, this message translates to:
  /// **'Exchange slip'**
  String get exchangeSlip;

  /// No description provided for @openWarrantyClaims.
  ///
  /// In en, this message translates to:
  /// **'Open warranty claims'**
  String get openWarrantyClaims;

  /// No description provided for @openClaimsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 open claim} other{{count} open claims}}'**
  String openClaimsCount(int count);

  /// No description provided for @returnsAndClaims.
  ///
  /// In en, this message translates to:
  /// **'Returns & claims'**
  String get returnsAndClaims;

  /// No description provided for @noReturnsOrClaims.
  ///
  /// In en, this message translates to:
  /// **'No returns or warranty claims yet.'**
  String get noReturnsOrClaims;

  /// No description provided for @tookInstead.
  ///
  /// In en, this message translates to:
  /// **'Took {items}'**
  String tookInstead(String items);

  /// No description provided for @olderNotShown.
  ///
  /// In en, this message translates to:
  /// **'{count} older not shown'**
  String olderNotShown(int count);

  /// No description provided for @withThisSupplier.
  ///
  /// In en, this message translates to:
  /// **'With this supplier'**
  String get withThisSupplier;

  /// No description provided for @unitsAtSupplier.
  ///
  /// In en, this message translates to:
  /// **'At the supplier'**
  String get unitsAtSupplier;

  /// No description provided for @recoveryRate.
  ///
  /// In en, this message translates to:
  /// **'Recovery rate'**
  String get recoveryRate;

  /// No description provided for @recoveredOfDue.
  ///
  /// In en, this message translates to:
  /// **'{recovered} of {due} units due back have come back'**
  String recoveredOfDue(String recovered, String due);

  /// No description provided for @nothingDueBackYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing is due back yet'**
  String get nothingDueBackYet;

  /// No description provided for @nothingWithSupplier.
  ///
  /// In en, this message translates to:
  /// **'Nothing is with this supplier right now'**
  String get nothingWithSupplier;

  /// No description provided for @sentOn.
  ///
  /// In en, this message translates to:
  /// **'Sent {date}'**
  String sentOn(String date);

  /// No description provided for @expectedOn.
  ///
  /// In en, this message translates to:
  /// **'Expected {date}'**
  String expectedOn(String date);

  /// No description provided for @noExpectedDate.
  ///
  /// In en, this message translates to:
  /// **'No date given'**
  String get noExpectedDate;

  /// No description provided for @daysLate.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day late} other{{count} days late}}'**
  String daysLate(int count);

  /// No description provided for @statusAwaitingReplacement.
  ///
  /// In en, this message translates to:
  /// **'Awaiting replacement'**
  String get statusAwaitingReplacement;

  /// No description provided for @noReturnsAwaitingReplacement.
  ///
  /// In en, this message translates to:
  /// **'Nothing is waiting for a supplier'**
  String get noReturnsAwaitingReplacement;

  /// No description provided for @deleteSaleReturnsToo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Its return is reversed too: the restocked unit leaves stock again and the refund is charged back.} other{Its {count} returns are reversed too: restocked units leave stock again and refunds are charged back.}}'**
  String deleteSaleReturnsToo(int count);

  /// No description provided for @deleteSaleClaimsToo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Its warranty claim is deleted too: a replacement it handed out goes back into stock and a refund it made is charged back.} other{Its {count} warranty claims are deleted too: replacements they handed out go back into stock and refunds they made are charged back.}}'**
  String deleteSaleClaimsToo(int count);

  /// No description provided for @deleteSaleSupplierUnits.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One unit has gone to a supplier, so it does not come back into stock — their replacement is what you hold, and it stays on its own purchase.} other{{count} units have gone to a supplier, so they do not come back into stock — their replacements are what you hold, and they stay on their own purchases.}}'**
  String deleteSaleSupplierUnits(int count);

  /// No description provided for @warrantyStock.
  ///
  /// In en, this message translates to:
  /// **'Warranty stock'**
  String get warrantyStock;

  /// No description provided for @warrantyStockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Units at a supplier to be exchanged'**
  String get warrantyStockSubtitle;

  /// No description provided for @warrantyStockSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Item, supplier, serial, claim or purchase'**
  String get warrantyStockSearchHint;

  /// No description provided for @noWarrantyStock.
  ///
  /// In en, this message translates to:
  /// **'No warranty units to track'**
  String get noWarrantyStock;

  /// No description provided for @warrantyStockEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Replace a customer\'s unit from your stock and the one they hand back lands here as pending. Send it to its supplier, and their replacement goes straight into your stock.'**
  String get warrantyStockEmptyHint;

  /// No description provided for @filterPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get filterPending;

  /// No description provided for @filterCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get filterCompleted;

  /// No description provided for @atTheSupplier.
  ///
  /// In en, this message translates to:
  /// **'At the supplier'**
  String get atTheSupplier;

  /// No description provided for @supplierTicket.
  ///
  /// In en, this message translates to:
  /// **'Supplier ticket'**
  String get supplierTicket;

  /// No description provided for @turnaround.
  ///
  /// In en, this message translates to:
  /// **'Turnaround'**
  String get turnaround;

  /// No description provided for @waitingCustomer.
  ///
  /// In en, this message translates to:
  /// **'Waiting customer'**
  String get waitingCustomer;

  /// No description provided for @openReturn.
  ///
  /// In en, this message translates to:
  /// **'Open the return'**
  String get openReturn;

  /// No description provided for @waitingFor.
  ///
  /// In en, this message translates to:
  /// **'For {name}'**
  String waitingFor(String name);

  /// No description provided for @supplierRecoveryRate.
  ///
  /// In en, this message translates to:
  /// **'{rate}% of units due back have come back · {suppliers} supplier(s) holding stock now'**
  String supplierRecoveryRate(String rate, String suppliers);

  /// No description provided for @openClaim.
  ///
  /// In en, this message translates to:
  /// **'Open {claimNumber}'**
  String openClaim(String claimNumber);

  /// No description provided for @filterAtSupplier.
  ///
  /// In en, this message translates to:
  /// **'At supplier'**
  String get filterAtSupplier;

  /// No description provided for @inYourShop.
  ///
  /// In en, this message translates to:
  /// **'In your shop'**
  String get inYourShop;

  /// No description provided for @whereIsIt.
  ///
  /// In en, this message translates to:
  /// **'Where it is'**
  String get whereIsIt;

  /// No description provided for @inHandSince.
  ///
  /// In en, this message translates to:
  /// **'In hand since'**
  String get inHandSince;

  /// No description provided for @sendToSupplierHint.
  ///
  /// In en, this message translates to:
  /// **'Send this unit to its supplier to be exchanged. The replacement they send back is added to your stock.'**
  String get sendToSupplierHint;

  /// No description provided for @stepPendingHint.
  ///
  /// In en, this message translates to:
  /// **'This unit is on your shelf. Send it to its supplier to be exchanged.'**
  String get stepPendingHint;

  /// No description provided for @stepSentHint.
  ///
  /// In en, this message translates to:
  /// **'The supplier has it. Receive their replacement when it arrives.'**
  String get stepSentHint;

  /// No description provided for @stepCompletedHint.
  ///
  /// In en, this message translates to:
  /// **'Done — the supplier\'s replacement is in your stock.'**
  String get stepCompletedHint;

  /// No description provided for @newSerialNumbers.
  ///
  /// In en, this message translates to:
  /// **'New serial numbers'**
  String get newSerialNumbers;

  /// No description provided for @receiveAddsToStock.
  ///
  /// In en, this message translates to:
  /// **'These units are added to your stock.'**
  String get receiveAddsToStock;

  /// No description provided for @unitLeftBehindHint.
  ///
  /// In en, this message translates to:
  /// **'The unit this customer handed back is with you. Send it to its supplier to be exchanged, and their replacement goes into your stock.'**
  String get unitLeftBehindHint;

  /// No description provided for @openWarrantyStock.
  ///
  /// In en, this message translates to:
  /// **'Open warranty stock'**
  String get openWarrantyStock;

  /// No description provided for @allSerialNumbers.
  ///
  /// In en, this message translates to:
  /// **'All serial numbers'**
  String get allSerialNumbers;

  /// No description provided for @serialInStock.
  ///
  /// In en, this message translates to:
  /// **'In stock'**
  String get serialInStock;

  /// No description provided for @serialSold.
  ///
  /// In en, this message translates to:
  /// **'Sold'**
  String get serialSold;

  /// No description provided for @serialDefective.
  ///
  /// In en, this message translates to:
  /// **'Defective'**
  String get serialDefective;

  /// No description provided for @serialReplaced.
  ///
  /// In en, this message translates to:
  /// **'Replaced'**
  String get serialReplaced;

  /// No description provided for @serialScrapped.
  ///
  /// In en, this message translates to:
  /// **'Written off'**
  String get serialScrapped;

  /// No description provided for @costOptional.
  ///
  /// In en, this message translates to:
  /// **'Cost (optional)'**
  String get costOptional;

  /// No description provided for @soldOn.
  ///
  /// In en, this message translates to:
  /// **'Sold {date}'**
  String soldOn(String date);

  /// No description provided for @allSerialsWithOthers.
  ///
  /// In en, this message translates to:
  /// **'All {total} serial numbers · {others} not in stock'**
  String allSerialsWithOthers(String total, String others);

  /// No description provided for @stockDoesNotMatchSerials.
  ///
  /// In en, this message translates to:
  /// **'Stock count does not match the serials'**
  String get stockDoesNotMatchSerials;

  /// No description provided for @recountStock.
  ///
  /// In en, this message translates to:
  /// **'Recount stock'**
  String get recountStock;

  /// No description provided for @stockCorrected.
  ///
  /// In en, this message translates to:
  /// **'Stock corrected'**
  String get stockCorrected;

  /// No description provided for @stockMismatchDetail.
  ///
  /// In en, this message translates to:
  /// **'The card says {stock}, but only {serials} unit(s) have a serial you can hand out. One serial is one unit, so {serials} is what you can actually sell.'**
  String stockMismatchDetail(String stock, String serials);

  /// No description provided for @setStockTo.
  ///
  /// In en, this message translates to:
  /// **'Set stock to {count}'**
  String setStockTo(String count);

  /// No description provided for @recountStockBody.
  ///
  /// In en, this message translates to:
  /// **'Stock goes from {stock} to {serials}, counted from the serial numbers. The change is recorded in this item\'s stock history.'**
  String recountStockBody(String stock, String serials);

  /// No description provided for @warrantyReplacement.
  ///
  /// In en, this message translates to:
  /// **'Warranty replacement'**
  String get warrantyReplacement;

  /// No description provided for @aiVisualSearch.
  ///
  /// In en, this message translates to:
  /// **'AI visual search'**
  String get aiVisualSearch;

  /// No description provided for @aiVisualSearchBlurb.
  ///
  /// In en, this message translates to:
  /// **'Find products by taking a photo. Search works offline after setup.'**
  String get aiVisualSearchBlurb;

  /// No description provided for @aiModelDownloadSize.
  ///
  /// In en, this message translates to:
  /// **'Downloads {size} once'**
  String aiModelDownloadSize(String size);

  /// No description provided for @aiModelNeedsInternet.
  ///
  /// In en, this message translates to:
  /// **'Needs internet for the download. After that, searching works offline.'**
  String get aiModelNeedsInternet;

  /// No description provided for @aiDownloadModel.
  ///
  /// In en, this message translates to:
  /// **'Download AI model'**
  String get aiDownloadModel;

  /// No description provided for @aiResumeDownload.
  ///
  /// In en, this message translates to:
  /// **'Resume download'**
  String get aiResumeDownload;

  /// No description provided for @aiStatusNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Not installed'**
  String get aiStatusNotInstalled;

  /// No description provided for @aiStatusChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get aiStatusChecking;

  /// No description provided for @aiStatusDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get aiStatusDownloading;

  /// No description provided for @aiStatusVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying'**
  String get aiStatusVerifying;

  /// No description provided for @aiStatusInstalling.
  ///
  /// In en, this message translates to:
  /// **'Installing'**
  String get aiStatusInstalling;

  /// No description provided for @aiStatusStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting up'**
  String get aiStatusStarting;

  /// No description provided for @aiStatusIndexing.
  ///
  /// In en, this message translates to:
  /// **'Indexing products'**
  String get aiStatusIndexing;

  /// No description provided for @aiStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get aiStatusReady;

  /// No description provided for @aiStatusUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get aiStatusUpdateAvailable;

  /// No description provided for @aiStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get aiStatusFailed;

  /// No description provided for @aiDownloadProgress.
  ///
  /// In en, this message translates to:
  /// **'{received} of {total}'**
  String aiDownloadProgress(String received, String total);

  /// No description provided for @aiIndexProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} photos'**
  String aiIndexProgress(int done, int total);

  /// No description provided for @aiIndexedPhotos.
  ///
  /// In en, this message translates to:
  /// **'{count} product photos indexed'**
  String aiIndexedPhotos(int count);

  /// No description provided for @aiIndexRemaining.
  ///
  /// In en, this message translates to:
  /// **'{count} left'**
  String aiIndexRemaining(int count);

  /// No description provided for @aiIndexFailedPhotos.
  ///
  /// In en, this message translates to:
  /// **'{count} couldn\'t be read'**
  String aiIndexFailedPhotos(int count);

  /// No description provided for @aiKeepUsing.
  ///
  /// In en, this message translates to:
  /// **'You can keep using the app while this runs.'**
  String get aiKeepUsing;

  /// No description provided for @aiIndexDataNote.
  ///
  /// In en, this message translates to:
  /// **'Product photos are downloaded once, at a small size.'**
  String get aiIndexDataNote;

  /// No description provided for @aiSearchOnline.
  ///
  /// In en, this message translates to:
  /// **'Search on the server instead'**
  String get aiSearchOnline;

  /// No description provided for @aiSearchOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Search on this device'**
  String get aiSearchOnDevice;

  /// No description provided for @aiNoMatchTitle.
  ///
  /// In en, this message translates to:
  /// **'No matching product'**
  String get aiNoMatchTitle;

  /// No description provided for @aiNoMatchBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this shop looked close enough. Try another angle, or search by name or code.'**
  String get aiNoMatchBody;

  /// No description provided for @aiNothingIndexed.
  ///
  /// In en, this message translates to:
  /// **'No product photos indexed yet'**
  String get aiNothingIndexed;

  /// No description provided for @aiNothingIndexedBody.
  ///
  /// In en, this message translates to:
  /// **'Add photos to your products, index them, and photo search will find them.'**
  String get aiNothingIndexedBody;

  /// No description provided for @aiIndexForOffline.
  ///
  /// In en, this message translates to:
  /// **'Photo search works now. Index photos on this device to use it without internet too.'**
  String get aiIndexForOffline;

  /// No description provided for @aiIndexNow.
  ///
  /// In en, this message translates to:
  /// **'Index product photos'**
  String get aiIndexNow;

  /// No description provided for @aiPauseIndexing.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get aiPauseIndexing;

  /// No description provided for @aiRebuildIndex.
  ///
  /// In en, this message translates to:
  /// **'Rebuild index'**
  String get aiRebuildIndex;

  /// No description provided for @aiUpdateModel.
  ///
  /// In en, this message translates to:
  /// **'Update AI model'**
  String get aiUpdateModel;

  /// No description provided for @aiRemoveModel.
  ///
  /// In en, this message translates to:
  /// **'Remove AI model'**
  String get aiRemoveModel;

  /// No description provided for @aiRemoveModelConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove the AI model? Photo search will go back to the server, and you can download it again later.'**
  String get aiRemoveModelConfirm;

  /// No description provided for @aiModelVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version} · {size}'**
  String aiModelVersion(String version, String size);

  /// No description provided for @aiFailedNetwork.
  ///
  /// In en, this message translates to:
  /// **'The download stopped. Check your connection and try again.'**
  String get aiFailedNetwork;

  /// No description provided for @aiFailedServer.
  ///
  /// In en, this message translates to:
  /// **'The AI model couldn\'t be fetched. Try again later.'**
  String get aiFailedServer;

  /// No description provided for @aiFailedManifest.
  ///
  /// In en, this message translates to:
  /// **'The AI model settings for this app couldn\'t be read.'**
  String get aiFailedManifest;

  /// No description provided for @aiFailedStorage.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space on this device for the AI model.'**
  String get aiFailedStorage;

  /// No description provided for @aiFailedCorrupted.
  ///
  /// In en, this message translates to:
  /// **'The download didn\'t match its checksum, so it was discarded. Try again.'**
  String get aiFailedCorrupted;

  /// No description provided for @aiFailedRuntime.
  ///
  /// In en, this message translates to:
  /// **'This device can\'t run the AI model.'**
  String get aiFailedRuntime;

  /// No description provided for @aiFailedPhoto.
  ///
  /// In en, this message translates to:
  /// **'That photo couldn\'t be read. Try taking it again.'**
  String get aiFailedPhoto;

  /// No description provided for @aiFailedSearch.
  ///
  /// In en, this message translates to:
  /// **'The search didn\'t finish. Try again.'**
  String get aiFailedSearch;

  /// No description provided for @aiSearching.
  ///
  /// In en, this message translates to:
  /// **'Looking for matches…'**
  String get aiSearching;

  /// No description provided for @stockByOption.
  ///
  /// In en, this message translates to:
  /// **'Stock by option'**
  String get stockByOption;

  /// No description provided for @countStockByOption.
  ///
  /// In en, this message translates to:
  /// **'Count stock by option'**
  String get countStockByOption;

  /// No description provided for @countStockByOptionHelp.
  ///
  /// In en, this message translates to:
  /// **'Keep a stock count per colour, size and the like. Pick the option fields, then the choices this item comes in.'**
  String get countStockByOptionHelp;

  /// No description provided for @needOptionFieldFirst.
  ///
  /// In en, this message translates to:
  /// **'Add an option custom field, like Color, in item settings first.'**
  String get needOptionFieldFirst;

  /// No description provided for @optionsItemComesIn.
  ///
  /// In en, this message translates to:
  /// **'{field} this item comes in'**
  String optionsItemComesIn(String field);

  /// No description provided for @combinationsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 combination} other{{count} combinations}}'**
  String combinationsCount(int count);

  /// No description provided for @chooseCombination.
  ///
  /// In en, this message translates to:
  /// **'Choose {fields}'**
  String chooseCombination(String fields);

  /// No description provided for @useCombination.
  ///
  /// In en, this message translates to:
  /// **'Use {label}'**
  String useCombination(String label);

  /// No description provided for @combinationLabel.
  ///
  /// In en, this message translates to:
  /// **'Combination'**
  String get combinationLabel;

  /// No description provided for @chooseCombinationFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose the combination first'**
  String get chooseCombinationFirst;

  /// No description provided for @shareOutStock.
  ///
  /// In en, this message translates to:
  /// **'Share out all {total} in stock across the combinations.'**
  String shareOutStock(num total);

  /// No description provided for @stockLeftToPlace.
  ///
  /// In en, this message translates to:
  /// **'{left} still to place'**
  String stockLeftToPlace(num left);

  /// No description provided for @stockOverPlaced.
  ///
  /// In en, this message translates to:
  /// **'{over} more than this item holds'**
  String stockOverPlaced(num over);

  /// No description provided for @allStockPlaced.
  ///
  /// In en, this message translates to:
  /// **'All stock placed'**
  String get allStockPlaced;

  /// No description provided for @serialCombinationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Which combination is each unit?'**
  String get serialCombinationsTitle;

  /// No description provided for @serialsNeedCombination.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 serial still needs a combination} other{{count} serials still need a combination}}'**
  String serialsNeedCombination(int count);

  /// No description provided for @unassignedStockNote.
  ///
  /// In en, this message translates to:
  /// **'{count} on hand are not under any combination yet — adjust stock to place them.'**
  String unassignedStockNote(num count);

  /// No description provided for @onlyCombinationInStock.
  ///
  /// In en, this message translates to:
  /// **'Only {amount} of {label} in stock'**
  String onlyCombinationInStock(String amount, String label);

  /// No description provided for @combinationOutOfStock.
  ///
  /// In en, this message translates to:
  /// **'{label} is out of stock'**
  String combinationOutOfStock(String label);

  /// No description provided for @serialIsCombination.
  ///
  /// In en, this message translates to:
  /// **'{serial} is {label}'**
  String serialIsCombination(String serial, String label);

  /// No description provided for @oneLinePerCombination.
  ///
  /// In en, this message translates to:
  /// **'One line per combination. Add another line for a different {fields}.'**
  String oneLinePerCombination(String fields);

  /// No description provided for @combinationPicked.
  ///
  /// In en, this message translates to:
  /// **'{label} picked'**
  String combinationPicked(String label);

  /// No description provided for @smsSendTitle.
  ///
  /// In en, this message translates to:
  /// **'Send due reminder'**
  String get smsSendTitle;

  /// No description provided for @smsSendButton.
  ///
  /// In en, this message translates to:
  /// **'Send SMS'**
  String get smsSendButton;

  /// No description provided for @smsMessageLabel.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get smsMessageLabel;

  /// No description provided for @smsTo.
  ///
  /// In en, this message translates to:
  /// **'To {phone}'**
  String smsTo(String phone);

  /// No description provided for @smsDueLine.
  ///
  /// In en, this message translates to:
  /// **'Due {amount}'**
  String smsDueLine(String amount);

  /// No description provided for @smsCharacterCount.
  ///
  /// In en, this message translates to:
  /// **'{count} / {perPart} characters'**
  String smsCharacterCount(int count, int perPart);

  /// No description provided for @smsPartCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No SMS} =1{1 SMS} other{{count} SMS}}'**
  String smsPartCount(int count);

  /// No description provided for @smsUnicodeBadge.
  ///
  /// In en, this message translates to:
  /// **'Unicode'**
  String get smsUnicodeBadge;

  /// No description provided for @smsUnicodeBecause.
  ///
  /// In en, this message translates to:
  /// **'“{character}” makes this a unicode message, so each part holds 70 characters instead of 160.'**
  String smsUnicodeBecause(String character);

  /// No description provided for @smsBlockedPhoneMissing.
  ///
  /// In en, this message translates to:
  /// **'This customer has no phone number saved.'**
  String get smsBlockedPhoneMissing;

  /// No description provided for @smsBlockedPhoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'This phone number is not a valid Bangladeshi mobile number.'**
  String get smsBlockedPhoneInvalid;

  /// No description provided for @smsBlockedNoDue.
  ///
  /// In en, this message translates to:
  /// **'There is nothing due to tell this customer about.'**
  String get smsBlockedNoDue;

  /// No description provided for @smsBlockedNotCustomer.
  ///
  /// In en, this message translates to:
  /// **'These messages are only sent to customers.'**
  String get smsBlockedNotCustomer;

  /// No description provided for @smsBlockedDisabled.
  ///
  /// In en, this message translates to:
  /// **'Customer SMS is turned off for this store.'**
  String get smsBlockedDisabled;

  /// No description provided for @smsBlockedNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'SMS sending is not set up on the server yet.'**
  String get smsBlockedNotConfigured;

  /// No description provided for @smsAddPhoneAction.
  ///
  /// In en, this message translates to:
  /// **'Add a phone number'**
  String get smsAddPhoneAction;

  /// No description provided for @smsOpenSettingsAction.
  ///
  /// In en, this message translates to:
  /// **'Open SMS settings'**
  String get smsOpenSettingsAction;

  /// No description provided for @smsSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Customer SMS'**
  String get smsSettingsTitle;

  /// No description provided for @smsSettingsHelp.
  ///
  /// In en, this message translates to:
  /// **'What your customers are told about their bills, their payments and what they owe. The store name, their name and the amounts are filled in as each message is sent.'**
  String get smsSettingsHelp;

  /// No description provided for @smsNotConfiguredTitle.
  ///
  /// In en, this message translates to:
  /// **'Not set up yet'**
  String get smsNotConfiguredTitle;

  /// No description provided for @smsNotConfiguredBody.
  ///
  /// In en, this message translates to:
  /// **'The SMS gateway key is missing on the server, so nothing can be sent. Your wording is still saved.'**
  String get smsNotConfiguredBody;

  /// No description provided for @smsEnabledLabel.
  ///
  /// In en, this message translates to:
  /// **'Send customer SMS'**
  String get smsEnabledLabel;

  /// No description provided for @smsEnabledHelp.
  ///
  /// In en, this message translates to:
  /// **'The master switch. Off sends nothing at all, whatever is set below.'**
  String get smsEnabledHelp;

  /// No description provided for @smsDefaultLanguage.
  ///
  /// In en, this message translates to:
  /// **'Default language'**
  String get smsDefaultLanguage;

  /// No description provided for @smsTemplateFor.
  ///
  /// In en, this message translates to:
  /// **'{language} message'**
  String smsTemplateFor(String language);

  /// No description provided for @smsInsertHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to insert:'**
  String get smsInsertHint;

  /// No description provided for @smsExampleLabel.
  ///
  /// In en, this message translates to:
  /// **'Example'**
  String get smsExampleLabel;

  /// No description provided for @smsTooLong.
  ///
  /// In en, this message translates to:
  /// **'Keep the message under {max} characters.'**
  String smsTooLong(int max);

  /// No description provided for @smsPlaceholderStore.
  ///
  /// In en, this message translates to:
  /// **'Your store\'s name'**
  String get smsPlaceholderStore;

  /// No description provided for @smsPlaceholderName.
  ///
  /// In en, this message translates to:
  /// **'The customer\'s name'**
  String get smsPlaceholderName;

  /// No description provided for @smsPlaceholderDue.
  ///
  /// In en, this message translates to:
  /// **'What they owe, with the currency'**
  String get smsPlaceholderDue;

  /// No description provided for @smsPlaceholderDate.
  ///
  /// In en, this message translates to:
  /// **'Today\'s date'**
  String get smsPlaceholderDate;

  /// No description provided for @smsPlaceholderStorePhone.
  ///
  /// In en, this message translates to:
  /// **'Your store phone from invoice settings'**
  String get smsPlaceholderStorePhone;

  /// No description provided for @smsDueReminderSection.
  ///
  /// In en, this message translates to:
  /// **'Due reminder'**
  String get smsDueReminderSection;

  /// No description provided for @smsNeverSent.
  ///
  /// In en, this message translates to:
  /// **'No reminder sent yet'**
  String get smsNeverSent;

  /// No description provided for @smsLastSent.
  ///
  /// In en, this message translates to:
  /// **'Last sent {when}'**
  String smsLastSent(String when);

  /// No description provided for @smsLastFailed.
  ///
  /// In en, this message translates to:
  /// **'Last attempt {when} failed'**
  String smsLastFailed(String when);

  /// No description provided for @smsHistoryLink.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reminder sent} other{{count} reminders sent}}'**
  String smsHistoryLink(int count);

  /// No description provided for @smsHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Sent reminders'**
  String get smsHistoryTitle;

  /// No description provided for @smsStatusSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get smsStatusSent;

  /// No description provided for @smsStatusSimulated.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get smsStatusSimulated;

  /// No description provided for @smsStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get smsStatusFailed;

  /// No description provided for @smsSent.
  ///
  /// In en, this message translates to:
  /// **'Reminder sent'**
  String get smsSent;

  /// No description provided for @smsSimulated.
  ///
  /// In en, this message translates to:
  /// **'Test mode: nothing was actually sent'**
  String get smsSimulated;

  /// No description provided for @smsSaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Tell the customer about this bill'**
  String get smsSaleTitle;

  /// No description provided for @smsPaymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Tell the customer about this payment'**
  String get smsPaymentTitle;

  /// No description provided for @smsTellCustomer.
  ///
  /// In en, this message translates to:
  /// **'Text the customer'**
  String get smsTellCustomer;

  /// No description provided for @smsPaidLine.
  ///
  /// In en, this message translates to:
  /// **'Paid in full'**
  String get smsPaidLine;

  /// No description provided for @smsEventsSection.
  ///
  /// In en, this message translates to:
  /// **'Which messages to send'**
  String get smsEventsSection;

  /// No description provided for @smsEventsDisabledNote.
  ///
  /// In en, this message translates to:
  /// **'Turn on Send customer SMS above to use these.'**
  String get smsEventsDisabledNote;

  /// No description provided for @smsEventDueReminder.
  ///
  /// In en, this message translates to:
  /// **'Due reminder'**
  String get smsEventDueReminder;

  /// No description provided for @smsEventDueReminderHelp.
  ///
  /// In en, this message translates to:
  /// **'Sent when you tap it on a customer who owes you.'**
  String get smsEventDueReminderHelp;

  /// No description provided for @smsEventSaleDue.
  ///
  /// In en, this message translates to:
  /// **'Sale with a due'**
  String get smsEventSaleDue;

  /// No description provided for @smsEventSaleDueHelp.
  ///
  /// In en, this message translates to:
  /// **'Offered after a sale that left a balance: total, paid, still owing.'**
  String get smsEventSaleDueHelp;

  /// No description provided for @smsEventSalePaid.
  ///
  /// In en, this message translates to:
  /// **'Paid-in-full receipt'**
  String get smsEventSalePaid;

  /// No description provided for @smsEventSalePaidHelp.
  ///
  /// In en, this message translates to:
  /// **'Offered after a sale with nothing left to pay. Costs an SMS on every such sale.'**
  String get smsEventSalePaidHelp;

  /// No description provided for @smsEventPayment.
  ///
  /// In en, this message translates to:
  /// **'Payment received'**
  String get smsEventPayment;

  /// No description provided for @smsEventPaymentHelp.
  ///
  /// In en, this message translates to:
  /// **'Offered after you collect money: what you took, what is left.'**
  String get smsEventPaymentHelp;

  /// No description provided for @smsEditWording.
  ///
  /// In en, this message translates to:
  /// **'Edit the wording'**
  String get smsEditWording;

  /// No description provided for @smsHideWording.
  ///
  /// In en, this message translates to:
  /// **'Hide the wording'**
  String get smsHideWording;

  /// No description provided for @smsBlockedEventOff.
  ///
  /// In en, this message translates to:
  /// **'This message is turned off in SMS settings.'**
  String get smsBlockedEventOff;

  /// No description provided for @smsPlaceholderTotal.
  ///
  /// In en, this message translates to:
  /// **'The bill total'**
  String get smsPlaceholderTotal;

  /// No description provided for @smsPlaceholderReceived.
  ///
  /// In en, this message translates to:
  /// **'What the customer paid'**
  String get smsPlaceholderReceived;

  /// No description provided for @smsPlaceholderInvoice.
  ///
  /// In en, this message translates to:
  /// **'The invoice number'**
  String get smsPlaceholderInvoice;

  /// No description provided for @smsPlaceholderReference.
  ///
  /// In en, this message translates to:
  /// **'The receipt or reference number'**
  String get smsPlaceholderReference;

  /// No description provided for @salePaymentDate.
  ///
  /// In en, this message translates to:
  /// **'Payment date'**
  String get salePaymentDate;

  /// No description provided for @salePaymentDateHelp.
  ///
  /// In en, this message translates to:
  /// **'Take a date if the customer will pay later'**
  String get salePaymentDateHelp;

  /// No description provided for @salePromisedOn.
  ///
  /// In en, this message translates to:
  /// **'Promised {when}'**
  String salePromisedOn(String when);

  /// No description provided for @salePromisedToPay.
  ///
  /// In en, this message translates to:
  /// **'Customer promised to pay'**
  String get salePromisedToPay;

  /// No description provided for @smsSaleHelp.
  ///
  /// In en, this message translates to:
  /// **'Tells them the total, what they paid, and what is left'**
  String get smsSaleHelp;

  /// No description provided for @smsSaleWithDateHelp.
  ///
  /// In en, this message translates to:
  /// **'Tells them the total, what is left and the day they promised now, and texts them again on that day'**
  String get smsSaleWithDateHelp;

  /// No description provided for @smsPaymentHelp.
  ///
  /// In en, this message translates to:
  /// **'Tells them what you took and what is still owed'**
  String get smsPaymentHelp;

  /// No description provided for @smsEventSaleDueDated.
  ///
  /// In en, this message translates to:
  /// **'With a payment date'**
  String get smsEventSaleDueDated;

  /// No description provided for @notificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Notification'**
  String get notificationTitle;

  /// No description provided for @notificationGone.
  ///
  /// In en, this message translates to:
  /// **'This notification is no longer here'**
  String get notificationGone;

  /// No description provided for @notificationOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get notificationOpen;

  /// No description provided for @smsEventDueToday.
  ///
  /// In en, this message translates to:
  /// **'Due today reminder'**
  String get smsEventDueToday;

  /// No description provided for @smsEventDueTodayHelp.
  ///
  /// In en, this message translates to:
  /// **'Sent automatically on the day a customer promised to pay, once per bill'**
  String get smsEventDueTodayHelp;

  /// No description provided for @notificationSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationSettingsTitle;

  /// No description provided for @notificationsKindsSection.
  ///
  /// In en, this message translates to:
  /// **'What to tell me about'**
  String get notificationsKindsSection;

  /// No description provided for @notificationsQuietSection.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get notificationsQuietSection;

  /// No description provided for @notificationsPushToggle.
  ///
  /// In en, this message translates to:
  /// **'Notify my phone'**
  String get notificationsPushToggle;

  /// No description provided for @notificationsPushHelp.
  ///
  /// In en, this message translates to:
  /// **'Alerts arrive even when the app is closed.'**
  String get notificationsPushHelp;

  /// No description provided for @notificationsKindOffForStore.
  ///
  /// In en, this message translates to:
  /// **'Turned off for the whole store'**
  String get notificationsKindOffForStore;

  /// No description provided for @notificationsQuietToggle.
  ///
  /// In en, this message translates to:
  /// **'Hold alerts overnight'**
  String get notificationsQuietToggle;

  /// No description provided for @notificationsQuietHelp.
  ///
  /// In en, this message translates to:
  /// **'Nothing buzzes between these times. Money arriving still does.'**
  String get notificationsQuietHelp;

  /// No description provided for @notificationsQuietFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get notificationsQuietFrom;

  /// No description provided for @notificationsQuietTo.
  ///
  /// In en, this message translates to:
  /// **'Until'**
  String get notificationsQuietTo;

  /// No description provided for @notificationsPushAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn on notifications'**
  String get notificationsPushAskTitle;

  /// No description provided for @notificationsPushAskBody.
  ///
  /// In en, this message translates to:
  /// **'Be told when a customer owes you money today, an order comes in, or stock runs low.'**
  String get notificationsPushAskBody;

  /// No description provided for @notificationsPushEnable.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get notificationsPushEnable;

  /// No description provided for @notificationsPushOnTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications are on'**
  String get notificationsPushOnTitle;

  /// No description provided for @notificationsPushOnBody.
  ///
  /// In en, this message translates to:
  /// **'This phone is registered and will receive alerts.'**
  String get notificationsPushOnBody;

  /// No description provided for @notificationsPushConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting this phone…'**
  String get notificationsPushConnecting;

  /// No description provided for @notificationsPushDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications are blocked'**
  String get notificationsPushDeniedTitle;

  /// No description provided for @notificationsPushDeniedBody.
  ///
  /// In en, this message translates to:
  /// **'Turn them back on for My Store in your phone\'s Settings, under Notifications.'**
  String get notificationsPushDeniedBody;

  /// No description provided for @notificationsPushUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications are not available'**
  String get notificationsPushUnavailableTitle;

  /// No description provided for @notificationsPushNotSetUp.
  ///
  /// In en, this message translates to:
  /// **'This build has no notification service set up, so alerts only appear inside the app.'**
  String get notificationsPushNotSetUp;

  /// No description provided for @notificationsPushNoPlatform.
  ///
  /// In en, this message translates to:
  /// **'This device cannot receive push notifications.'**
  String get notificationsPushNoPlatform;

  /// No description provided for @notificationsStoreOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Turned off for this store'**
  String get notificationsStoreOffTitle;

  /// No description provided for @notificationsStoreOffBody.
  ///
  /// In en, this message translates to:
  /// **'The owner has turned notifications off for the whole store, so nothing is sent.'**
  String get notificationsStoreOffBody;

  /// No description provided for @notificationsNoSchedulerTitle.
  ///
  /// In en, this message translates to:
  /// **'Reminders are not running'**
  String get notificationsNoSchedulerTitle;

  /// No description provided for @notificationsNoSchedulerBody.
  ///
  /// In en, this message translates to:
  /// **'This server has no scheduler set up yet, so reminders and daily summaries will not arrive.'**
  String get notificationsNoSchedulerBody;

  /// No description provided for @notifKindPaymentReminder.
  ///
  /// In en, this message translates to:
  /// **'Payments due'**
  String get notifKindPaymentReminder;

  /// No description provided for @notifKindPaymentReceived.
  ///
  /// In en, this message translates to:
  /// **'Payments received'**
  String get notifKindPaymentReceived;

  /// No description provided for @notifKindOrderStatus.
  ///
  /// In en, this message translates to:
  /// **'Online orders'**
  String get notifKindOrderStatus;

  /// No description provided for @notifKindLowStock.
  ///
  /// In en, this message translates to:
  /// **'Low stock'**
  String get notifKindLowStock;

  /// No description provided for @notifKindSubscription.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get notifKindSubscription;

  /// No description provided for @notifKindDailyReport.
  ///
  /// In en, this message translates to:
  /// **'Daily summary'**
  String get notifKindDailyReport;

  /// No description provided for @notifKindWeeklyReport.
  ///
  /// In en, this message translates to:
  /// **'Weekly summary'**
  String get notifKindWeeklyReport;

  /// No description provided for @notifKindMonthlyReport.
  ///
  /// In en, this message translates to:
  /// **'Monthly summary'**
  String get notifKindMonthlyReport;

  /// No description provided for @notifKindWarranty.
  ///
  /// In en, this message translates to:
  /// **'Warranty and service'**
  String get notifKindWarranty;

  /// No description provided for @notifKindBroadcast.
  ///
  /// In en, this message translates to:
  /// **'Notices from the shop'**
  String get notifKindBroadcast;

  /// No description provided for @notifKindCustom.
  ///
  /// In en, this message translates to:
  /// **'Other reminders'**
  String get notifKindCustom;

  /// No description provided for @notifKindSystem.
  ///
  /// In en, this message translates to:
  /// **'Problems the app notices'**
  String get notifKindSystem;

  /// No description provided for @adminConsole.
  ///
  /// In en, this message translates to:
  /// **'Admin console'**
  String get adminConsole;

  /// No description provided for @adminConsoleHelp.
  ///
  /// In en, this message translates to:
  /// **'Every store, user and device on this platform'**
  String get adminConsoleHelp;

  /// No description provided for @adminPlatform.
  ///
  /// In en, this message translates to:
  /// **'Platform'**
  String get adminPlatform;

  /// No description provided for @adminOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get adminOverview;

  /// No description provided for @adminStores.
  ///
  /// In en, this message translates to:
  /// **'Stores'**
  String get adminStores;

  /// No description provided for @adminUsers.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get adminUsers;

  /// No description provided for @adminAudit.
  ///
  /// In en, this message translates to:
  /// **'Audit log'**
  String get adminAudit;

  /// No description provided for @adminAuditHelp.
  ///
  /// In en, this message translates to:
  /// **'What administrators changed, and when'**
  String get adminAuditHelp;

  /// No description provided for @adminSearchStores.
  ///
  /// In en, this message translates to:
  /// **'Search stores'**
  String get adminSearchStores;

  /// No description provided for @adminSearchUsers.
  ///
  /// In en, this message translates to:
  /// **'Name or email'**
  String get adminSearchUsers;

  /// No description provided for @adminNewThisWeek.
  ///
  /// In en, this message translates to:
  /// **'{count} new this week'**
  String adminNewThisWeek(String count);

  /// No description provided for @adminSalesToday.
  ///
  /// In en, this message translates to:
  /// **'Sales today'**
  String get adminSalesToday;

  /// No description provided for @adminSalesLast30.
  ///
  /// In en, this message translates to:
  /// **'Sales, 30 days'**
  String get adminSalesLast30;

  /// No description provided for @adminDevicesSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get adminDevicesSignedIn;

  /// No description provided for @adminActiveToday.
  ///
  /// In en, this message translates to:
  /// **'{count} active today'**
  String adminActiveToday(String count);

  /// No description provided for @adminSuspendedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} suspended'**
  String adminSuspendedCount(String count);

  /// No description provided for @adminWaitingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} waiting'**
  String adminWaitingCount(String count);

  /// No description provided for @adminOpenStore.
  ///
  /// In en, this message translates to:
  /// **'Open this store'**
  String get adminOpenStore;

  /// No description provided for @adminOpenStoreHelp.
  ///
  /// In en, this message translates to:
  /// **'Work inside it with an owner\'s access'**
  String get adminOpenStoreHelp;

  /// No description provided for @adminOpenStoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Open {store} as an administrator?'**
  String adminOpenStoreTitle(String store);

  /// No description provided for @adminOpenStoreBody.
  ///
  /// In en, this message translates to:
  /// **'You are not a member of this shop. Everything you change there is their real data, and it is recorded.'**
  String get adminOpenStoreBody;

  /// No description provided for @adminAccessBanner.
  ///
  /// In en, this message translates to:
  /// **'Admin access: {store}'**
  String adminAccessBanner(String store);

  /// No description provided for @adminAccessBannerHelp.
  ///
  /// In en, this message translates to:
  /// **'You are not a member of this store'**
  String get adminAccessBannerHelp;

  /// No description provided for @adminExitStore.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get adminExitStore;

  /// No description provided for @adminLeftStore.
  ///
  /// In en, this message translates to:
  /// **'Left the store'**
  String get adminLeftStore;

  /// No description provided for @adminOwnerLabel.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get adminOwnerLabel;

  /// No description provided for @adminNoOwner.
  ///
  /// In en, this message translates to:
  /// **'No owner'**
  String get adminNoOwner;

  /// No description provided for @adminEditStore.
  ///
  /// In en, this message translates to:
  /// **'Edit store'**
  String get adminEditStore;

  /// No description provided for @adminStoreUpdated.
  ///
  /// In en, this message translates to:
  /// **'Store updated'**
  String get adminStoreUpdated;

  /// No description provided for @adminDeleteStore.
  ///
  /// In en, this message translates to:
  /// **'Delete this store'**
  String get adminDeleteStore;

  /// No description provided for @adminDeleteStoreBody.
  ///
  /// In en, this message translates to:
  /// **'Items, invoices, parties, reports and members all go with it. This cannot be undone.'**
  String get adminDeleteStoreBody;

  /// No description provided for @adminStoreDeleted.
  ///
  /// In en, this message translates to:
  /// **'Store deleted'**
  String get adminStoreDeleted;

  /// No description provided for @adminLastSale.
  ///
  /// In en, this message translates to:
  /// **'Last sale {date}'**
  String adminLastSale(String date);

  /// No description provided for @adminNoSales.
  ///
  /// In en, this message translates to:
  /// **'No sales yet'**
  String get adminNoSales;

  /// No description provided for @adminCreatedOn.
  ///
  /// In en, this message translates to:
  /// **'Created {date}'**
  String adminCreatedOn(String date);

  /// No description provided for @adminStoresCount.
  ///
  /// In en, this message translates to:
  /// **'{count} stores'**
  String adminStoresCount(String count);

  /// No description provided for @adminStatMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get adminStatMembers;

  /// No description provided for @adminStatProducts.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get adminStatProducts;

  /// No description provided for @adminStatParties.
  ///
  /// In en, this message translates to:
  /// **'Parties'**
  String get adminStatParties;

  /// No description provided for @adminStatInvoices.
  ///
  /// In en, this message translates to:
  /// **'Invoices'**
  String get adminStatInvoices;

  /// No description provided for @adminStatRevenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get adminStatRevenue;

  /// No description provided for @adminStatApiKeys.
  ///
  /// In en, this message translates to:
  /// **'API keys'**
  String get adminStatApiKeys;

  /// No description provided for @adminPlatformAdmin.
  ///
  /// In en, this message translates to:
  /// **'Administrator'**
  String get adminPlatformAdmin;

  /// No description provided for @adminShopUser.
  ///
  /// In en, this message translates to:
  /// **'Shop user'**
  String get adminShopUser;

  /// No description provided for @adminMakeAdmin.
  ///
  /// In en, this message translates to:
  /// **'Make administrator'**
  String get adminMakeAdmin;

  /// No description provided for @adminMakeAdminBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will be able to open, change and delete every store on this platform.'**
  String adminMakeAdminBody(String name);

  /// No description provided for @adminRemoveAdmin.
  ///
  /// In en, this message translates to:
  /// **'Remove administrator'**
  String get adminRemoveAdmin;

  /// No description provided for @adminRoleUpdated.
  ///
  /// In en, this message translates to:
  /// **'Role updated'**
  String get adminRoleUpdated;

  /// No description provided for @adminSuspend.
  ///
  /// In en, this message translates to:
  /// **'Suspend account'**
  String get adminSuspend;

  /// No description provided for @adminSuspendBody.
  ///
  /// In en, this message translates to:
  /// **'They are signed out everywhere and cannot sign in again until you restore the account.'**
  String get adminSuspendBody;

  /// No description provided for @adminSuspendReason.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get adminSuspendReason;

  /// No description provided for @adminSuspendDays.
  ///
  /// In en, this message translates to:
  /// **'Days (empty = no end date)'**
  String get adminSuspendDays;

  /// No description provided for @adminSuspended.
  ///
  /// In en, this message translates to:
  /// **'Account suspended'**
  String get adminSuspended;

  /// No description provided for @adminRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore account'**
  String get adminRestore;

  /// No description provided for @adminRestored.
  ///
  /// In en, this message translates to:
  /// **'Account restored'**
  String get adminRestored;

  /// No description provided for @adminSuspendedUntil.
  ///
  /// In en, this message translates to:
  /// **'Suspended until {date}'**
  String adminSuspendedUntil(String date);

  /// No description provided for @adminSuspendedLabel.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get adminSuspendedLabel;

  /// No description provided for @adminSignOutEverywhere.
  ///
  /// In en, this message translates to:
  /// **'Sign out everywhere'**
  String get adminSignOutEverywhere;

  /// No description provided for @adminSignOutEverywhereBody.
  ///
  /// In en, this message translates to:
  /// **'Ends every web session and app device for this account.'**
  String get adminSignOutEverywhereBody;

  /// No description provided for @adminSignedOutEverywhere.
  ///
  /// In en, this message translates to:
  /// **'Signed out everywhere'**
  String get adminSignedOutEverywhere;

  /// No description provided for @adminSessionsActive.
  ///
  /// In en, this message translates to:
  /// **'{count} active sessions'**
  String adminSessionsActive(String count);

  /// No description provided for @adminJoinedOn.
  ///
  /// In en, this message translates to:
  /// **'Joined {date}'**
  String adminJoinedOn(String date);

  /// No description provided for @adminFilterAdmins.
  ///
  /// In en, this message translates to:
  /// **'Admins'**
  String get adminFilterAdmins;

  /// No description provided for @adminFilterSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get adminFilterSuspended;

  /// No description provided for @adminSortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get adminSortNewest;

  /// No description provided for @adminSortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get adminSortName;

  /// No description provided for @adminSortMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get adminSortMembers;

  /// No description provided for @adminNoStoresFound.
  ///
  /// In en, this message translates to:
  /// **'No stores found'**
  String get adminNoStoresFound;

  /// No description provided for @adminNoUsersFound.
  ///
  /// In en, this message translates to:
  /// **'No users found'**
  String get adminNoUsersFound;

  /// No description provided for @adminNoEvents.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded yet'**
  String get adminNoEvents;

  /// No description provided for @adminEmailNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Email not verified'**
  String get adminEmailNotVerified;

  /// No description provided for @adminEventsAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get adminEventsAdmin;

  /// No description provided for @adminEventsSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get adminEventsSecurity;

  /// No description provided for @adminThisIsYou.
  ///
  /// In en, this message translates to:
  /// **'This is you'**
  String get adminThisIsYou;

  /// No description provided for @purchaseSupplierHint.
  ///
  /// In en, this message translates to:
  /// **'Optional · keeps track of what you owe'**
  String get purchaseSupplierHint;

  /// No description provided for @addBillNo.
  ///
  /// In en, this message translates to:
  /// **'Add bill no.'**
  String get addBillNo;

  /// No description provided for @billNoValue.
  ///
  /// In en, this message translates to:
  /// **'Bill {number}'**
  String billNoValue(String number);

  /// No description provided for @purchaseEmpty.
  ///
  /// In en, this message translates to:
  /// **'No items yet'**
  String get purchaseEmpty;

  /// No description provided for @purchaseEmptyHelp.
  ///
  /// In en, this message translates to:
  /// **'Search or scan the items you’re buying.'**
  String get purchaseEmptyHelp;

  /// No description provided for @purchaseEmptyHelpNoScan.
  ///
  /// In en, this message translates to:
  /// **'Search for the items you’re buying.'**
  String get purchaseEmptyHelpNoScan;

  /// No description provided for @addCost.
  ///
  /// In en, this message translates to:
  /// **'Add cost'**
  String get addCost;

  /// No description provided for @itemsNeedSerials.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item still needs serial numbers} other{{count} items still need serial numbers}}'**
  String itemsNeedSerials(int count);

  /// No description provided for @itemsNeedQuantity.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item has no quantity} other{{count} items have no quantity}}'**
  String itemsNeedQuantity(int count);

  /// No description provided for @discountAndNotes.
  ///
  /// In en, this message translates to:
  /// **'Discount and notes'**
  String get discountAndNotes;

  /// No description provided for @scanItemBarcodes.
  ///
  /// In en, this message translates to:
  /// **'Scan item barcodes'**
  String get scanItemBarcodes;

  /// No description provided for @scanSerialsOnBill.
  ///
  /// In en, this message translates to:
  /// **'{name} added. Scan its serials on the bill.'**
  String scanSerialsOnBill(String name);

  /// No description provided for @planAndBilling.
  ///
  /// In en, this message translates to:
  /// **'Plan & billing'**
  String get planAndBilling;

  /// No description provided for @planFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get planFree;

  /// No description provided for @planBasic.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get planBasic;

  /// No description provided for @planBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get planBusiness;

  /// No description provided for @planPro.
  ///
  /// In en, this message translates to:
  /// **'Pro'**
  String get planPro;

  /// No description provided for @planUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get planUnlimited;

  /// No description provided for @featureReturns.
  ///
  /// In en, this message translates to:
  /// **'Sales and purchase returns'**
  String get featureReturns;

  /// No description provided for @featureFullReports.
  ///
  /// In en, this message translates to:
  /// **'Full report history'**
  String get featureFullReports;

  /// No description provided for @featureCustomBranding.
  ///
  /// In en, this message translates to:
  /// **'Your logo on memos'**
  String get featureCustomBranding;

  /// No description provided for @featureAdvancedPricing.
  ///
  /// In en, this message translates to:
  /// **'MRP, wholesale price and tax'**
  String get featureAdvancedPricing;

  /// No description provided for @featureSms.
  ///
  /// In en, this message translates to:
  /// **'SMS to customers'**
  String get featureSms;

  /// No description provided for @featureSerials.
  ///
  /// In en, this message translates to:
  /// **'Serial number tracking'**
  String get featureSerials;

  /// No description provided for @featureVariants.
  ///
  /// In en, this message translates to:
  /// **'Stock by size, colour and other options'**
  String get featureVariants;

  /// No description provided for @featureCustomFields.
  ///
  /// In en, this message translates to:
  /// **'Custom item fields'**
  String get featureCustomFields;

  /// No description provided for @featureVisualSearch.
  ///
  /// In en, this message translates to:
  /// **'Find items by photo'**
  String get featureVisualSearch;

  /// No description provided for @featureWarranty.
  ///
  /// In en, this message translates to:
  /// **'Warranty and service claims'**
  String get featureWarranty;

  /// No description provided for @featureLoans.
  ///
  /// In en, this message translates to:
  /// **'Loans'**
  String get featureLoans;

  /// No description provided for @featureStaff.
  ///
  /// In en, this message translates to:
  /// **'Staff and attendance'**
  String get featureStaff;

  /// No description provided for @featureCustomRoles.
  ///
  /// In en, this message translates to:
  /// **'Custom roles'**
  String get featureCustomRoles;

  /// No description provided for @featureDuePromises.
  ///
  /// In en, this message translates to:
  /// **'Told on the day a customer promised to pay'**
  String get featureDuePromises;

  /// No description provided for @featureReportDigests.
  ///
  /// In en, this message translates to:
  /// **'Weekly and monthly report notifications'**
  String get featureReportDigests;

  /// No description provided for @featureOnlineStore.
  ///
  /// In en, this message translates to:
  /// **'Online store'**
  String get featureOnlineStore;

  /// No description provided for @featureApiKeys.
  ///
  /// In en, this message translates to:
  /// **'API keys'**
  String get featureApiKeys;

  /// No description provided for @featureNeedsPlan.
  ///
  /// In en, this message translates to:
  /// **'{feature} needs the {plan} plan'**
  String featureNeedsPlan(String feature, String plan);

  /// No description provided for @billingStatusTrial.
  ///
  /// In en, this message translates to:
  /// **'Trial'**
  String get billingStatusTrial;

  /// No description provided for @billingStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get billingStatusActive;

  /// No description provided for @billingStatusGrace.
  ///
  /// In en, this message translates to:
  /// **'Grace days'**
  String get billingStatusGrace;

  /// No description provided for @billingStatusEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get billingStatusEnded;

  /// No description provided for @billingStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get billingStatusCancelled;

  /// No description provided for @cycleMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get cycleMonthly;

  /// No description provided for @cycleYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get cycleYearly;

  /// No description provided for @cycleThreeYears.
  ///
  /// In en, this message translates to:
  /// **'3 years'**
  String get cycleThreeYears;

  /// No description provided for @cycleNoEnd.
  ///
  /// In en, this message translates to:
  /// **'No end'**
  String get cycleNoEnd;

  /// No description provided for @cycleCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get cycleCustom;

  /// No description provided for @paymentStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get paymentStatusPending;

  /// No description provided for @paymentStatusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paymentStatusPaid;

  /// No description provided for @paymentStatusReview.
  ///
  /// In en, this message translates to:
  /// **'Checking'**
  String get paymentStatusReview;

  /// No description provided for @paymentStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get paymentStatusFailed;

  /// No description provided for @paymentStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get paymentStatusCancelled;

  /// No description provided for @paymentStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get paymentStatusExpired;

  /// No description provided for @paymentStatusRefunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded'**
  String get paymentStatusRefunded;

  /// No description provided for @smsPackName.
  ///
  /// In en, this message translates to:
  /// **'{count} SMS'**
  String smsPackName(String count);

  /// No description provided for @planWithCycle.
  ///
  /// In en, this message translates to:
  /// **'{plan}, {cycle}'**
  String planWithCycle(String plan, String cycle);

  /// No description provided for @unlimitedLimit.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get unlimitedLimit;

  /// No description provided for @planUpgradeTitle.
  ///
  /// In en, this message translates to:
  /// **'Upgrade your plan'**
  String get planUpgradeTitle;

  /// No description provided for @planUpgradeBody.
  ///
  /// In en, this message translates to:
  /// **'Upgrade the plan to use it. Everything you already have stays.'**
  String get planUpgradeBody;

  /// No description provided for @seePlans.
  ///
  /// In en, this message translates to:
  /// **'See plans'**
  String get seePlans;

  /// No description provided for @askOwnerToUpgrade.
  ///
  /// In en, this message translates to:
  /// **'Ask the store owner to upgrade the plan.'**
  String get askOwnerToUpgrade;

  /// No description provided for @planEndedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your plan has ended'**
  String get planEndedTitle;

  /// No description provided for @planEndedBody.
  ///
  /// In en, this message translates to:
  /// **'Paid features are locked; your data is safe. Renew to unlock them.'**
  String get planEndedBody;

  /// No description provided for @planGraceTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan ended: {days} days to renew'**
  String planGraceTitle(String days);

  /// No description provided for @planGraceBody.
  ///
  /// In en, this message translates to:
  /// **'Pay now to keep every feature'**
  String get planGraceBody;

  /// No description provided for @trialDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{plan} trial: {days} days left'**
  String trialDaysLeft(String plan, String days);

  /// No description provided for @trialBannerBody.
  ///
  /// In en, this message translates to:
  /// **'Choose a plan to keep everything after the trial'**
  String get trialBannerBody;

  /// No description provided for @planEndsInDays.
  ///
  /// In en, this message translates to:
  /// **'{plan} ends in {days} days'**
  String planEndsInDays(String plan, String days);

  /// No description provided for @planRenewBody.
  ///
  /// In en, this message translates to:
  /// **'Renew now so nothing stops'**
  String get planRenewBody;

  /// No description provided for @choosePlan.
  ///
  /// In en, this message translates to:
  /// **'Choose a plan'**
  String get choosePlan;

  /// No description provided for @yearlySaving.
  ///
  /// In en, this message translates to:
  /// **'2 months free'**
  String get yearlySaving;

  /// No description provided for @threeYearSaving.
  ///
  /// In en, this message translates to:
  /// **'About 11 months free'**
  String get threeYearSaving;

  /// No description provided for @bkashUnavailable.
  ///
  /// In en, this message translates to:
  /// **'bKash payments are not available right now. Contact support to pay.'**
  String get bkashUnavailable;

  /// No description provided for @smsPacks.
  ///
  /// In en, this message translates to:
  /// **'SMS packs'**
  String get smsPacks;

  /// No description provided for @smsPackHint.
  ///
  /// In en, this message translates to:
  /// **'Extra SMS, used after the monthly ones'**
  String get smsPackHint;

  /// No description provided for @noBillingPayments.
  ///
  /// In en, this message translates to:
  /// **'No payments yet'**
  String get noBillingPayments;

  /// No description provided for @unlimitedPlanBody.
  ///
  /// In en, this message translates to:
  /// **'Every feature is on, with no limits and no end date.'**
  String get unlimitedPlanBody;

  /// No description provided for @currentPlan.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get currentPlan;

  /// No description provided for @planNeverEnds.
  ///
  /// In en, this message translates to:
  /// **'Never expires'**
  String get planNeverEnds;

  /// No description provided for @planLapsedLine.
  ///
  /// In en, this message translates to:
  /// **'{plan} ended. Paid features are locked.'**
  String planLapsedLine(String plan);

  /// No description provided for @trialEndsOn.
  ///
  /// In en, this message translates to:
  /// **'Trial ends {date} ({days} days left)'**
  String trialEndsOn(String date, String days);

  /// No description provided for @graceEndsOn.
  ///
  /// In en, this message translates to:
  /// **'Paid features stay on until {date} ({days} days)'**
  String graceEndsOn(String date, String days);

  /// No description provided for @planActiveUntil.
  ///
  /// In en, this message translates to:
  /// **'Active until {date} ({days} days left)'**
  String planActiveUntil(String date, String days);

  /// No description provided for @discountPercentOff.
  ///
  /// In en, this message translates to:
  /// **'{percent}% off'**
  String discountPercentOff(String percent);

  /// No description provided for @discountAmountOff.
  ///
  /// In en, this message translates to:
  /// **'{amount} off'**
  String discountAmountOff(String amount);

  /// No description provided for @planUsage.
  ///
  /// In en, this message translates to:
  /// **'Usage'**
  String get planUsage;

  /// No description provided for @smsThisMonth.
  ///
  /// In en, this message translates to:
  /// **'SMS this month'**
  String get smsThisMonth;

  /// No description provided for @smsCreditsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} extra SMS left'**
  String smsCreditsLeft(String count);

  /// No description provided for @usedOfLimit.
  ///
  /// In en, this message translates to:
  /// **'{used} of {limit}'**
  String usedOfLimit(String used, String limit);

  /// No description provided for @usedOfUnlimited.
  ///
  /// In en, this message translates to:
  /// **'{used} · no limit'**
  String usedOfUnlimited(String used);

  /// No description provided for @renewPlan.
  ///
  /// In en, this message translates to:
  /// **'Renew'**
  String get renewPlan;

  /// No description provided for @choosePlanAction.
  ///
  /// In en, this message translates to:
  /// **'Choose {plan}'**
  String choosePlanAction(String plan);

  /// No description provided for @switchToPlan.
  ///
  /// In en, this message translates to:
  /// **'Switch to {plan}'**
  String switchToPlan(String plan);

  /// No description provided for @perMonthEquivalent.
  ///
  /// In en, this message translates to:
  /// **'{amount} a month'**
  String perMonthEquivalent(String amount);

  /// No description provided for @limitMembers.
  ///
  /// In en, this message translates to:
  /// **'{count} members'**
  String limitMembers(String count);

  /// No description provided for @limitProducts.
  ///
  /// In en, this message translates to:
  /// **'{count} products'**
  String limitProducts(String count);

  /// No description provided for @limitSms.
  ///
  /// In en, this message translates to:
  /// **'{count} SMS a month'**
  String limitSms(String count);

  /// No description provided for @everythingInPlus.
  ///
  /// In en, this message translates to:
  /// **'Everything in {plan}, plus:'**
  String everythingInPlus(String plan);

  /// No description provided for @recommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get recommended;

  /// No description provided for @bkashTrxId.
  ///
  /// In en, this message translates to:
  /// **'bKash TrxID'**
  String get bkashTrxId;

  /// No description provided for @bkashWallet.
  ///
  /// In en, this message translates to:
  /// **'bKash wallet'**
  String get bkashWallet;

  /// No description provided for @coversUntil.
  ///
  /// In en, this message translates to:
  /// **'Covers until'**
  String get coversUntil;

  /// No description provided for @payWithBkash.
  ///
  /// In en, this message translates to:
  /// **'Pay with bKash'**
  String get payWithBkash;

  /// No description provided for @payWithBkashTitle.
  ///
  /// In en, this message translates to:
  /// **'Pay {amount}?'**
  String payWithBkashTitle(String amount);

  /// No description provided for @payWithBkashBody.
  ///
  /// In en, this message translates to:
  /// **'{item}. bKash opens to take the payment; come back here when it\'s done.'**
  String payWithBkashBody(String item);

  /// No description provided for @planActivated.
  ///
  /// In en, this message translates to:
  /// **'Plan activated'**
  String get planActivated;

  /// No description provided for @couldNotOpenBkash.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open bKash. Try again.'**
  String get couldNotOpenBkash;

  /// No description provided for @paymentReceivedBody.
  ///
  /// In en, this message translates to:
  /// **'Thank you. Your plan is updated.'**
  String get paymentReceivedBody;

  /// No description provided for @paymentInReview.
  ///
  /// In en, this message translates to:
  /// **'We\'re checking this payment'**
  String get paymentInReview;

  /// No description provided for @paymentInReviewBody.
  ///
  /// In en, this message translates to:
  /// **'bKash took the payment but something didn\'t match. We\'ll check it and apply it; there\'s nothing more to do.'**
  String get paymentInReviewBody;

  /// No description provided for @paymentFailed.
  ///
  /// In en, this message translates to:
  /// **'Payment didn\'t go through'**
  String get paymentFailed;

  /// No description provided for @paymentNotCharged.
  ///
  /// In en, this message translates to:
  /// **'No money was taken. You can try again.'**
  String get paymentNotCharged;

  /// No description provided for @paymentStillWaiting.
  ///
  /// In en, this message translates to:
  /// **'Still waiting for bKash'**
  String get paymentStillWaiting;

  /// No description provided for @paymentStillWaitingBody.
  ///
  /// In en, this message translates to:
  /// **'If you paid, your plan updates on its own within a few minutes. You can close this.'**
  String get paymentStillWaitingBody;

  /// No description provided for @waitingForBkash.
  ///
  /// In en, this message translates to:
  /// **'Waiting for bKash'**
  String get waitingForBkash;

  /// No description provided for @waitingForBkashBody.
  ///
  /// In en, this message translates to:
  /// **'Finish the payment in bKash. This updates on its own.'**
  String get waitingForBkashBody;

  /// No description provided for @bkashTrxIdValue.
  ///
  /// In en, this message translates to:
  /// **'TrxID: {trxId}'**
  String bkashTrxIdValue(String trxId);

  /// No description provided for @openBkashAgain.
  ///
  /// In en, this message translates to:
  /// **'Open bKash again'**
  String get openBkashAgain;

  /// No description provided for @checkAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get checkAgain;

  /// No description provided for @adminBilling.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get adminBilling;

  /// No description provided for @adminBillingHelp.
  ///
  /// In en, this message translates to:
  /// **'Plans, payments and bKash checks'**
  String get adminBillingHelp;

  /// No description provided for @adminBillingStoreHelp.
  ///
  /// In en, this message translates to:
  /// **'Plan, discounts, SMS and payments'**
  String get adminBillingStoreHelp;

  /// No description provided for @adminPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get adminPayments;

  /// No description provided for @adminPaymentsToReview.
  ///
  /// In en, this message translates to:
  /// **'To review'**
  String get adminPaymentsToReview;

  /// No description provided for @adminPaymentsToReviewHelp.
  ///
  /// In en, this message translates to:
  /// **'bKash payments that didn\'t match; check them in the merchant portal'**
  String get adminPaymentsToReviewHelp;

  /// No description provided for @adminAllPayments.
  ///
  /// In en, this message translates to:
  /// **'All payments'**
  String get adminAllPayments;

  /// No description provided for @adminPaymentsWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count} waiting for bKash'**
  String adminPaymentsWaiting(String count);

  /// No description provided for @adminStoresByPlan.
  ///
  /// In en, this message translates to:
  /// **'Stores by plan'**
  String get adminStoresByPlan;

  /// No description provided for @adminNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not opened yet'**
  String get adminNotStarted;

  /// No description provided for @adminNotStartedHelp.
  ///
  /// In en, this message translates to:
  /// **'Not opened since billing started; the trial starts on the first visit'**
  String get adminNotStartedHelp;

  /// No description provided for @adminRecentPayments.
  ///
  /// In en, this message translates to:
  /// **'Recent payments'**
  String get adminRecentPayments;

  /// No description provided for @adminMonthlyRevenue.
  ///
  /// In en, this message translates to:
  /// **'Monthly revenue'**
  String get adminMonthlyRevenue;

  /// No description provided for @adminMonthlyRevenueHelp.
  ///
  /// In en, this message translates to:
  /// **'Paid plans, per month'**
  String get adminMonthlyRevenueHelp;

  /// No description provided for @adminRevenue30.
  ///
  /// In en, this message translates to:
  /// **'Paid, last 30 days'**
  String get adminRevenue30;

  /// No description provided for @adminPaymentsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} payments'**
  String adminPaymentsCount(String count);

  /// No description provided for @adminPayingAndTrials.
  ///
  /// In en, this message translates to:
  /// **'{paying} paying · {trials} on trial'**
  String adminPayingAndTrials(String paying, String trials);

  /// No description provided for @adminEndingSoon.
  ///
  /// In en, this message translates to:
  /// **'Ending in 7 days'**
  String get adminEndingSoon;

  /// No description provided for @adminEndingSoonHelp.
  ///
  /// In en, this message translates to:
  /// **'Trials and paid plans'**
  String get adminEndingSoonHelp;

  /// No description provided for @adminSearchPayments.
  ///
  /// In en, this message translates to:
  /// **'Store, invoice or TrxID'**
  String get adminSearchPayments;

  /// No description provided for @adminVerifyWithBkash.
  ///
  /// In en, this message translates to:
  /// **'Check with bKash'**
  String get adminVerifyWithBkash;

  /// No description provided for @adminPaymentVerified.
  ///
  /// In en, this message translates to:
  /// **'Checked with bKash'**
  String get adminPaymentVerified;

  /// No description provided for @adminApprovePayment.
  ///
  /// In en, this message translates to:
  /// **'Approve and apply'**
  String get adminApprovePayment;

  /// No description provided for @adminApprovePaymentTitle.
  ///
  /// In en, this message translates to:
  /// **'Approve {amount}?'**
  String adminApprovePaymentTitle(String amount);

  /// No description provided for @adminApprovePaymentBody.
  ///
  /// In en, this message translates to:
  /// **'Approve only after you have found this transaction, for the same amount, in the bKash merchant portal. The plan or SMS is applied at once.'**
  String get adminApprovePaymentBody;

  /// No description provided for @adminPaymentApproved.
  ///
  /// In en, this message translates to:
  /// **'Payment approved and applied'**
  String get adminPaymentApproved;

  /// No description provided for @adminRefund.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get adminRefund;

  /// No description provided for @adminRefundTitle.
  ///
  /// In en, this message translates to:
  /// **'Refund of {amount}'**
  String adminRefundTitle(String amount);

  /// No description provided for @adminRefundBkashHelp.
  ///
  /// In en, this message translates to:
  /// **'The money goes back to the payer\'s bKash wallet. The plan doesn\'t change; change it separately if needed.'**
  String get adminRefundBkashHelp;

  /// No description provided for @adminRefundManualHelp.
  ///
  /// In en, this message translates to:
  /// **'Marks the payment refunded. Give the money back yourself; the plan doesn\'t change.'**
  String get adminRefundManualHelp;

  /// No description provided for @adminRefundAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount up to what was paid'**
  String get adminRefundAmountInvalid;

  /// No description provided for @adminReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Write a reason'**
  String get adminReasonRequired;

  /// No description provided for @adminRefunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded'**
  String get adminRefunded;

  /// No description provided for @adminOpenStoreBilling.
  ///
  /// In en, this message translates to:
  /// **'Open the store\'s plan'**
  String get adminOpenStoreBilling;

  /// No description provided for @adminPlanControls.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get adminPlanControls;

  /// No description provided for @adminChangePlan.
  ///
  /// In en, this message translates to:
  /// **'Change plan'**
  String get adminChangePlan;

  /// No description provided for @adminChangePlanHelp.
  ///
  /// In en, this message translates to:
  /// **'Any plan, for any length, or a trial'**
  String get adminChangePlanHelp;

  /// No description provided for @adminMakeUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Make unlimited'**
  String get adminMakeUnlimited;

  /// No description provided for @adminMakeUnlimitedHelp.
  ///
  /// In en, this message translates to:
  /// **'Every feature, no limits, never expires'**
  String get adminMakeUnlimitedHelp;

  /// No description provided for @adminMakeUnlimitedTitle.
  ///
  /// In en, this message translates to:
  /// **'Give this store Unlimited?'**
  String get adminMakeUnlimitedTitle;

  /// No description provided for @adminMakeUnlimitedBody.
  ///
  /// In en, this message translates to:
  /// **'Every feature unlocks, with no limits and no end date, until an administrator changes it.'**
  String get adminMakeUnlimitedBody;

  /// No description provided for @adminExtend.
  ///
  /// In en, this message translates to:
  /// **'Add days'**
  String get adminExtend;

  /// No description provided for @adminEndsOn.
  ///
  /// In en, this message translates to:
  /// **'Ends {date}'**
  String adminEndsOn(String date);

  /// No description provided for @adminDiscount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get adminDiscount;

  /// No description provided for @adminNoDiscount.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get adminNoDiscount;

  /// No description provided for @adminUntilRemoved.
  ///
  /// In en, this message translates to:
  /// **'until removed'**
  String get adminUntilRemoved;

  /// No description provided for @adminUntilDate.
  ///
  /// In en, this message translates to:
  /// **'until {date}'**
  String adminUntilDate(String date);

  /// No description provided for @adminSmsCredits.
  ///
  /// In en, this message translates to:
  /// **'SMS credits'**
  String get adminSmsCredits;

  /// No description provided for @adminExtraSeats.
  ///
  /// In en, this message translates to:
  /// **'Extra members'**
  String get adminExtraSeats;

  /// No description provided for @adminExtraSeatsValue.
  ///
  /// In en, this message translates to:
  /// **'{count} on top of the plan'**
  String adminExtraSeatsValue(String count);

  /// No description provided for @adminExtraSeatsHelp.
  ///
  /// In en, this message translates to:
  /// **'Members allowed on top of the plan\'s limit'**
  String get adminExtraSeatsHelp;

  /// No description provided for @adminRecordPayment.
  ///
  /// In en, this message translates to:
  /// **'Record a payment'**
  String get adminRecordPayment;

  /// No description provided for @adminRecordPaymentHelp.
  ///
  /// In en, this message translates to:
  /// **'Cash, bank or bKash taken by hand; applied at once'**
  String get adminRecordPaymentHelp;

  /// No description provided for @adminNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get adminNote;

  /// No description provided for @adminNoNote.
  ///
  /// In en, this message translates to:
  /// **'Only administrators see it'**
  String get adminNoNote;

  /// No description provided for @adminNoteHelp.
  ///
  /// In en, this message translates to:
  /// **'For administrators only; the store never sees it'**
  String get adminNoteHelp;

  /// No description provided for @adminBillingHistory.
  ///
  /// In en, this message translates to:
  /// **'Plan history'**
  String get adminBillingHistory;

  /// No description provided for @adminNoBillingHistory.
  ///
  /// In en, this message translates to:
  /// **'No changes yet'**
  String get adminNoBillingHistory;

  /// No description provided for @adminPlanUpdated.
  ///
  /// In en, this message translates to:
  /// **'Plan updated'**
  String get adminPlanUpdated;

  /// No description provided for @adminDays.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get adminDays;

  /// No description provided for @adminDaysCount.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String adminDaysCount(String count);

  /// No description provided for @adminDaysHelp.
  ///
  /// In en, this message translates to:
  /// **'A minus number takes days away'**
  String get adminDaysHelp;

  /// No description provided for @adminDaysInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number of days (up to 3650)'**
  String get adminDaysInvalid;

  /// No description provided for @adminDiscountRemoved.
  ///
  /// In en, this message translates to:
  /// **'Discount removed'**
  String get adminDiscountRemoved;

  /// No description provided for @adminDiscountSaved.
  ///
  /// In en, this message translates to:
  /// **'Discount saved'**
  String get adminDiscountSaved;

  /// No description provided for @adminSmsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a number of SMS'**
  String get adminSmsInvalid;

  /// No description provided for @adminSmsToAdd.
  ///
  /// In en, this message translates to:
  /// **'SMS to add'**
  String get adminSmsToAdd;

  /// No description provided for @adminSmsToAddHelp.
  ///
  /// In en, this message translates to:
  /// **'A minus number takes credits away'**
  String get adminSmsToAddHelp;

  /// No description provided for @adminSmsCreditsSaved.
  ///
  /// In en, this message translates to:
  /// **'SMS credits updated'**
  String get adminSmsCreditsSaved;

  /// No description provided for @adminSeatsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter 0 to 500'**
  String get adminSeatsInvalid;

  /// No description provided for @adminPaymentRecorded.
  ///
  /// In en, this message translates to:
  /// **'Payment recorded'**
  String get adminPaymentRecorded;

  /// No description provided for @adminChooseEndDate.
  ///
  /// In en, this message translates to:
  /// **'Choose the end date'**
  String get adminChooseEndDate;

  /// No description provided for @adminUnlimitedHelp.
  ///
  /// In en, this message translates to:
  /// **'Every feature, no limits, and it never expires.'**
  String get adminUnlimitedHelp;

  /// No description provided for @adminFreeHelp.
  ///
  /// In en, this message translates to:
  /// **'Free never ends. Paid features lock; nothing is deleted.'**
  String get adminFreeHelp;

  /// No description provided for @adminAsTrial.
  ///
  /// In en, this message translates to:
  /// **'As a trial'**
  String get adminAsTrial;

  /// No description provided for @adminAsTrialHelp.
  ///
  /// In en, this message translates to:
  /// **'The store sees a trial that ends on the date you choose'**
  String get adminAsTrialHelp;

  /// No description provided for @adminOneCycle.
  ///
  /// In en, this message translates to:
  /// **'One cycle'**
  String get adminOneCycle;

  /// No description provided for @adminUntilADate.
  ///
  /// In en, this message translates to:
  /// **'Until a date'**
  String get adminUntilADate;

  /// No description provided for @adminEndDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get adminEndDate;

  /// No description provided for @adminNoEndHelp.
  ///
  /// In en, this message translates to:
  /// **'The plan stays until an administrator changes it.'**
  String get adminNoEndHelp;

  /// No description provided for @adminDiscountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a discount (a percentage up to 100)'**
  String get adminDiscountInvalid;

  /// No description provided for @adminDiscountHelp.
  ///
  /// In en, this message translates to:
  /// **'Taken off every plan price this store sees, until it ends or you remove it.'**
  String get adminDiscountHelp;

  /// No description provided for @adminPercentOff.
  ///
  /// In en, this message translates to:
  /// **'Percent off'**
  String get adminPercentOff;

  /// No description provided for @adminAmountOff.
  ///
  /// In en, this message translates to:
  /// **'Amount off'**
  String get adminAmountOff;

  /// No description provided for @adminPercent.
  ///
  /// In en, this message translates to:
  /// **'Percent'**
  String get adminPercent;

  /// No description provided for @adminAmountOffEachPayment.
  ///
  /// In en, this message translates to:
  /// **'Amount off each payment'**
  String get adminAmountOffEachPayment;

  /// No description provided for @adminDiscountEnds.
  ///
  /// In en, this message translates to:
  /// **'Discount ends (optional)'**
  String get adminDiscountEnds;

  /// No description provided for @adminRemoveDiscount.
  ///
  /// In en, this message translates to:
  /// **'Remove discount'**
  String get adminRemoveDiscount;

  /// No description provided for @adminAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount received'**
  String get adminAmountInvalid;

  /// No description provided for @adminTrxRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the bKash TrxID'**
  String get adminTrxRequired;

  /// No description provided for @adminForPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get adminForPlan;

  /// No description provided for @adminAmountReceived.
  ///
  /// In en, this message translates to:
  /// **'Amount received'**
  String get adminAmountReceived;

  /// No description provided for @adminMethodBank.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get adminMethodBank;

  /// No description provided for @adminMethodOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get adminMethodOther;

  /// No description provided for @adminReference.
  ///
  /// In en, this message translates to:
  /// **'Reference (optional)'**
  String get adminReference;

  /// No description provided for @eventPlanChanged.
  ///
  /// In en, this message translates to:
  /// **'Plan set to {plan}'**
  String eventPlanChanged(String plan);

  /// No description provided for @eventTrialStarted.
  ///
  /// In en, this message translates to:
  /// **'{plan} trial started'**
  String eventTrialStarted(String plan);

  /// No description provided for @eventPaymentCompleted.
  ///
  /// In en, this message translates to:
  /// **'Paid {amount}'**
  String eventPaymentCompleted(String amount);

  /// No description provided for @eventSmsPack.
  ///
  /// In en, this message translates to:
  /// **'SMS pack bought for {amount}'**
  String eventSmsPack(String amount);

  /// No description provided for @eventPeriodExtended.
  ///
  /// In en, this message translates to:
  /// **'{days} days added'**
  String eventPeriodExtended(String days);

  /// No description provided for @eventDiscountSet.
  ///
  /// In en, this message translates to:
  /// **'Discount set'**
  String get eventDiscountSet;

  /// No description provided for @eventDiscountCleared.
  ///
  /// In en, this message translates to:
  /// **'Discount removed'**
  String get eventDiscountCleared;

  /// No description provided for @eventSmsCredits.
  ///
  /// In en, this message translates to:
  /// **'SMS credits changed by {count}'**
  String eventSmsCredits(String count);

  /// No description provided for @eventSeatsChanged.
  ///
  /// In en, this message translates to:
  /// **'Extra members set to {count}'**
  String eventSeatsChanged(String count);

  /// No description provided for @eventPaymentReview.
  ///
  /// In en, this message translates to:
  /// **'Payment held for review'**
  String get eventPaymentReview;

  /// No description provided for @eventPaymentFailed.
  ///
  /// In en, this message translates to:
  /// **'Payment failed'**
  String get eventPaymentFailed;

  /// No description provided for @eventRefunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded {amount}'**
  String eventRefunded(String amount);

  /// No description provided for @eventExpired.
  ///
  /// In en, this message translates to:
  /// **'{plan} ended'**
  String eventExpired(String plan);

  /// No description provided for @branches.
  ///
  /// In en, this message translates to:
  /// **'Branches'**
  String get branches;

  /// No description provided for @branchesHint.
  ///
  /// In en, this message translates to:
  /// **'Your shops in other places'**
  String get branchesHint;

  /// No description provided for @mainStore.
  ///
  /// In en, this message translates to:
  /// **'Main store'**
  String get mainStore;

  /// No description provided for @branchLabel.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get branchLabel;

  /// No description provided for @branchOf.
  ///
  /// In en, this message translates to:
  /// **'Branch of {store}'**
  String branchOf(String store);

  /// No description provided for @addBranch.
  ///
  /// In en, this message translates to:
  /// **'Add branch'**
  String get addBranch;

  /// No description provided for @linkStore.
  ///
  /// In en, this message translates to:
  /// **'Link a store'**
  String get linkStore;

  /// No description provided for @linkStoreHelp.
  ///
  /// In en, this message translates to:
  /// **'Make a store you already run a branch of this one'**
  String get linkStoreHelp;

  /// No description provided for @branchName.
  ///
  /// In en, this message translates to:
  /// **'Branch name'**
  String get branchName;

  /// No description provided for @branchCode.
  ///
  /// In en, this message translates to:
  /// **'Short code'**
  String get branchCode;

  /// No description provided for @branchCodeHelp.
  ///
  /// In en, this message translates to:
  /// **'2 to 6 letters or digits, like MIR'**
  String get branchCodeHelp;

  /// No description provided for @branchCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use 2 to 6 letters or digits'**
  String get branchCodeInvalid;

  /// No description provided for @copyFromMain.
  ///
  /// In en, this message translates to:
  /// **'Start with the main store\'s'**
  String get copyFromMain;

  /// No description provided for @copyItems.
  ///
  /// In en, this message translates to:
  /// **'Items and prices'**
  String get copyItems;

  /// No description provided for @copySettings.
  ///
  /// In en, this message translates to:
  /// **'Item, invoice and SMS settings'**
  String get copySettings;

  /// No description provided for @branchStockStartsZero.
  ///
  /// In en, this message translates to:
  /// **'Stock starts at 0. Fill it with a purchase or opening stock.'**
  String get branchStockStartsZero;

  /// No description provided for @createBranch.
  ///
  /// In en, this message translates to:
  /// **'Create branch'**
  String get createBranch;

  /// No description provided for @branchCreated.
  ///
  /// In en, this message translates to:
  /// **'{store} is ready'**
  String branchCreated(String store);

  /// No description provided for @branchCopiedItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No items copied} =1{1 item copied} other{{count} items copied}}'**
  String branchCopiedItems(int count);

  /// No description provided for @openStore.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openStore;

  /// No description provided for @editBranch.
  ///
  /// In en, this message translates to:
  /// **'Edit branch'**
  String get editBranch;

  /// No description provided for @branchUpdated.
  ///
  /// In en, this message translates to:
  /// **'Branch updated'**
  String get branchUpdated;

  /// No description provided for @unlinkBranch.
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get unlinkBranch;

  /// No description provided for @unlinkBranchTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlink {store}?'**
  String unlinkBranchTitle(String store);

  /// No description provided for @unlinkBranchBody.
  ///
  /// In en, this message translates to:
  /// **'It becomes a separate store again and keeps all its sales, stock and staff. It will need a plan of its own.'**
  String get unlinkBranchBody;

  /// No description provided for @branchUnlinked.
  ///
  /// In en, this message translates to:
  /// **'Branch unlinked'**
  String get branchUnlinked;

  /// No description provided for @storeLinked.
  ///
  /// In en, this message translates to:
  /// **'Linked. {matched} items matched the main store\'s, {unmatched} didn\'t.'**
  String storeLinked(int matched, int unmatched);

  /// No description provided for @pickStoreToLink.
  ///
  /// In en, this message translates to:
  /// **'Store to link'**
  String get pickStoreToLink;

  /// No description provided for @noStoresToLink.
  ///
  /// In en, this message translates to:
  /// **'You don\'t own another separate store to link.'**
  String get noStoresToLink;

  /// No description provided for @branchesUsed.
  ///
  /// In en, this message translates to:
  /// **'{used} of {max} branches on your plan'**
  String branchesUsed(int used, int max);

  /// No description provided for @branchesNoLimit.
  ///
  /// In en, this message translates to:
  /// **'No limit on branches with your plan'**
  String get branchesNoLimit;

  /// No description provided for @noBranchesTitle.
  ///
  /// In en, this message translates to:
  /// **'No branches yet'**
  String get noBranchesTitle;

  /// No description provided for @noBranchesMessage.
  ///
  /// In en, this message translates to:
  /// **'Opened a shop somewhere else? Add it as a branch: one sign-in for every shop, each with its own stock and cash.'**
  String get noBranchesMessage;

  /// No description provided for @branchPlanNote.
  ///
  /// In en, this message translates to:
  /// **'Uses the plan of {store}'**
  String branchPlanNote(String store);

  /// No description provided for @notAMember.
  ///
  /// In en, this message translates to:
  /// **'Not a member'**
  String get notAMember;

  /// No description provided for @openNow.
  ///
  /// In en, this message translates to:
  /// **'Open now'**
  String get openNow;

  /// No description provided for @branchesOwnerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the main store\'s owner can add or change branches.'**
  String get branchesOwnerOnly;

  /// No description provided for @branchesNeedPlan.
  ///
  /// In en, this message translates to:
  /// **'Your plan doesn\'t include branches. Upgrade to add one.'**
  String get branchesNeedPlan;

  /// No description provided for @linkThisStore.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get linkThisStore;

  /// No description provided for @shopTypeElectronics.
  ///
  /// In en, this message translates to:
  /// **'Electronics & mobile'**
  String get shopTypeElectronics;

  /// No description provided for @shopTypeElectronicsExamples.
  ///
  /// In en, this message translates to:
  /// **'Mobiles, TVs, fridges, fans'**
  String get shopTypeElectronicsExamples;

  /// No description provided for @shopTypeGrocery.
  ///
  /// In en, this message translates to:
  /// **'Grocery'**
  String get shopTypeGrocery;

  /// No description provided for @shopTypeGroceryExamples.
  ///
  /// In en, this message translates to:
  /// **'Rice, lentils, oil, soap'**
  String get shopTypeGroceryExamples;

  /// No description provided for @shopTypePharmacy.
  ///
  /// In en, this message translates to:
  /// **'Pharmacy'**
  String get shopTypePharmacy;

  /// No description provided for @shopTypePharmacyExamples.
  ///
  /// In en, this message translates to:
  /// **'Tablets, syrups, surgical'**
  String get shopTypePharmacyExamples;

  /// No description provided for @shopTypeConstruction.
  ///
  /// In en, this message translates to:
  /// **'Rod & cement'**
  String get shopTypeConstruction;

  /// No description provided for @shopTypeConstructionExamples.
  ///
  /// In en, this message translates to:
  /// **'Rod, cement, sand, bricks'**
  String get shopTypeConstructionExamples;

  /// No description provided for @shopTypeClothing.
  ///
  /// In en, this message translates to:
  /// **'Clothes & shoes'**
  String get shopTypeClothing;

  /// No description provided for @shopTypeClothingExamples.
  ///
  /// In en, this message translates to:
  /// **'Shirts, saris, trousers, shoes'**
  String get shopTypeClothingExamples;

  /// No description provided for @shopTypeOther.
  ///
  /// In en, this message translates to:
  /// **'Other shop'**
  String get shopTypeOther;

  /// No description provided for @shopTypeOtherExamples.
  ///
  /// In en, this message translates to:
  /// **'Stationery, cosmetics, hardware'**
  String get shopTypeOtherExamples;

  /// No description provided for @moduleSerial.
  ///
  /// In en, this message translates to:
  /// **'IMEI & serial numbers'**
  String get moduleSerial;

  /// No description provided for @moduleSerialDesc.
  ///
  /// In en, this message translates to:
  /// **'Buy and sell each phone or set by its number'**
  String get moduleSerialDesc;

  /// No description provided for @moduleWarranty.
  ///
  /// In en, this message translates to:
  /// **'Warranty'**
  String get moduleWarranty;

  /// No description provided for @moduleWarrantyDesc.
  ///
  /// In en, this message translates to:
  /// **'When each warranty ends, and claims in one place'**
  String get moduleWarrantyDesc;

  /// No description provided for @moduleMrp.
  ///
  /// In en, this message translates to:
  /// **'MRP (printed price)'**
  String get moduleMrp;

  /// No description provided for @moduleMrpDesc.
  ///
  /// In en, this message translates to:
  /// **'Keep the price printed on the pack apart'**
  String get moduleMrpDesc;

  /// No description provided for @moduleWholesale.
  ///
  /// In en, this message translates to:
  /// **'Wholesale price'**
  String get moduleWholesale;

  /// No description provided for @moduleWholesaleDesc.
  ///
  /// In en, this message translates to:
  /// **'Two prices: retail and wholesale'**
  String get moduleWholesaleDesc;

  /// No description provided for @moduleVariants.
  ///
  /// In en, this message translates to:
  /// **'Colour, size or model'**
  String get moduleVariants;

  /// No description provided for @moduleVariantsDesc.
  ///
  /// In en, this message translates to:
  /// **'Separate stock for each colour and size of one product'**
  String get moduleVariantsDesc;

  /// No description provided for @modulePhotoSearch.
  ///
  /// In en, this message translates to:
  /// **'Find products by photo'**
  String get modulePhotoSearch;

  /// No description provided for @modulePhotoSearchDesc.
  ///
  /// In en, this message translates to:
  /// **'Take a photo of a product and it finds it'**
  String get modulePhotoSearchDesc;

  /// No description provided for @moduleDualUnit.
  ///
  /// In en, this message translates to:
  /// **'Two units'**
  String get moduleDualUnit;

  /// No description provided for @moduleDualUnitDesc.
  ///
  /// In en, this message translates to:
  /// **'A big and a small unit, like box and strip or tonne and kg'**
  String get moduleDualUnitDesc;

  /// No description provided for @moduleShopLoan.
  ///
  /// In en, this message translates to:
  /// **'Shop loans & instalments'**
  String get moduleShopLoan;

  /// No description provided for @moduleShopLoanDesc.
  ///
  /// In en, this message translates to:
  /// **'Loans from a bank, NGO or person, and their instalment days'**
  String get moduleShopLoanDesc;

  /// No description provided for @moduleSalary.
  ///
  /// In en, this message translates to:
  /// **'Staff salary & leave'**
  String get moduleSalary;

  /// No description provided for @moduleSalaryDesc.
  ///
  /// In en, this message translates to:
  /// **'Who earns what, what was paid, who is on leave'**
  String get moduleSalaryDesc;

  /// No description provided for @moduleOnlineStore.
  ///
  /// In en, this message translates to:
  /// **'Online orders'**
  String get moduleOnlineStore;

  /// No description provided for @moduleOnlineStoreDesc.
  ///
  /// In en, this message translates to:
  /// **'Put products online and take orders'**
  String get moduleOnlineStoreDesc;

  /// No description provided for @moduleApiKeys.
  ///
  /// In en, this message translates to:
  /// **'API keys'**
  String get moduleApiKeys;

  /// No description provided for @moduleApiKeysDesc.
  ///
  /// In en, this message translates to:
  /// **'For your own website or software to read the shop\'s data'**
  String get moduleApiKeysDesc;

  /// No description provided for @moduleCustomRoles.
  ///
  /// In en, this message translates to:
  /// **'Detailed permissions'**
  String get moduleCustomRoles;

  /// No description provided for @moduleCustomRolesDesc.
  ///
  /// In en, this message translates to:
  /// **'Manager and viewer roles, and changing what each may do'**
  String get moduleCustomRolesDesc;

  /// No description provided for @setupStepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String setupStepOf(int step, int total);

  /// No description provided for @setupNameTitle.
  ///
  /// In en, this message translates to:
  /// **'What is your shop called?'**
  String get setupNameTitle;

  /// No description provided for @setupNameHelp.
  ///
  /// In en, this message translates to:
  /// **'The name printed on your memos'**
  String get setupNameHelp;

  /// No description provided for @shopName.
  ///
  /// In en, this message translates to:
  /// **'Shop name'**
  String get shopName;

  /// No description provided for @shopPhone.
  ///
  /// In en, this message translates to:
  /// **'Shop mobile number'**
  String get shopPhone;

  /// No description provided for @shopPhoneHelp.
  ///
  /// In en, this message translates to:
  /// **'Printed on the memo. You can leave it for later.'**
  String get shopPhoneHelp;

  /// No description provided for @invalidBdMobile.
  ///
  /// In en, this message translates to:
  /// **'Enter an 11-digit number starting 01'**
  String get invalidBdMobile;

  /// No description provided for @nextStep.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get nextStep;

  /// No description provided for @setupTypeTitle.
  ///
  /// In en, this message translates to:
  /// **'What kind of shop?'**
  String get setupTypeTitle;

  /// No description provided for @setupTypeHelp.
  ///
  /// In en, this message translates to:
  /// **'What your kind of shop needs comes switched on. You can change it later.'**
  String get setupTypeHelp;

  /// No description provided for @setupReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Ready to open'**
  String get setupReadyTitle;

  /// No description provided for @setupReadyModules.
  ///
  /// In en, this message translates to:
  /// **'Switched on for your shop'**
  String get setupReadyModules;

  /// No description provided for @setupReadyNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing extra is on. Switch anything on from More features when you need it.'**
  String get setupReadyNone;

  /// No description provided for @setupLaterHint.
  ///
  /// In en, this message translates to:
  /// **'All of this can be changed later in More features.'**
  String get setupLaterHint;

  /// No description provided for @openShop.
  ///
  /// In en, this message translates to:
  /// **'Open the shop'**
  String get openShop;

  /// No description provided for @changeShopTypeLink.
  ///
  /// In en, this message translates to:
  /// **'Pick another kind of shop'**
  String get changeShopTypeLink;

  /// No description provided for @shopOpened.
  ///
  /// In en, this message translates to:
  /// **'Your shop is open'**
  String get shopOpened;

  /// No description provided for @pickTypeTitle.
  ///
  /// In en, this message translates to:
  /// **'What kind of shop is this?'**
  String get pickTypeTitle;

  /// No description provided for @pickTypeBody.
  ///
  /// In en, this message translates to:
  /// **'Pick once and the app shows what your shop needs. All your records stay as they are.'**
  String get pickTypeBody;

  /// No description provided for @pickTypeSaved.
  ///
  /// In en, this message translates to:
  /// **'Shop type saved'**
  String get pickTypeSaved;

  /// No description provided for @moreFeatures.
  ///
  /// In en, this message translates to:
  /// **'More features'**
  String get moreFeatures;

  /// No description provided for @moreFeaturesHint.
  ///
  /// In en, this message translates to:
  /// **'Kind of shop, and what is switched on'**
  String get moreFeaturesHint;

  /// No description provided for @shopTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Kind of shop'**
  String get shopTypeLabel;

  /// No description provided for @changeAction.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeAction;

  /// No description provided for @modulesOn.
  ///
  /// In en, this message translates to:
  /// **'Switched on'**
  String get modulesOn;

  /// No description provided for @modulesOff.
  ///
  /// In en, this message translates to:
  /// **'Can be switched on'**
  String get modulesOff;

  /// No description provided for @modulesAdvanced.
  ///
  /// In en, this message translates to:
  /// **'For bigger shops'**
  String get modulesAdvanced;

  /// No description provided for @modulesOwnerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the owner can switch these.'**
  String get modulesOwnerOnly;

  /// No description provided for @moduleNotInPlan.
  ///
  /// In en, this message translates to:
  /// **'Not in your plan'**
  String get moduleNotInPlan;

  /// No description provided for @moduleOnSaved.
  ///
  /// In en, this message translates to:
  /// **'{name} is on'**
  String moduleOnSaved(String name);

  /// No description provided for @moduleOffSaved.
  ///
  /// In en, this message translates to:
  /// **'{name} is off'**
  String moduleOffSaved(String name);

  /// No description provided for @changeTypeTitle.
  ///
  /// In en, this message translates to:
  /// **'Change to {type}?'**
  String changeTypeTitle(String type);

  /// No description provided for @changeTypeBody.
  ///
  /// In en, this message translates to:
  /// **'What this kind of shop needs is switched on. What you switched on yourself stays on, and none of your records change.'**
  String get changeTypeBody;

  /// No description provided for @branchTypeFromMain.
  ///
  /// In en, this message translates to:
  /// **'A branch is the same kind of shop as its main store.'**
  String get branchTypeFromMain;

  /// No description provided for @tilePurchase.
  ///
  /// In en, this message translates to:
  /// **'Buy stock'**
  String get tilePurchase;

  /// No description provided for @tileKhata.
  ///
  /// In en, this message translates to:
  /// **'Dues book'**
  String get tileKhata;

  /// No description provided for @tileStock.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get tileStock;

  /// No description provided for @tileMemo.
  ///
  /// In en, this message translates to:
  /// **'Memos'**
  String get tileMemo;

  /// No description provided for @tileExpense.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get tileExpense;

  /// No description provided for @tileReport.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get tileReport;

  /// No description provided for @tileReturns.
  ///
  /// In en, this message translates to:
  /// **'Returns'**
  String get tileReturns;

  /// No description provided for @tileSerial.
  ///
  /// In en, this message translates to:
  /// **'Find IMEI'**
  String get tileSerial;

  /// No description provided for @tileWarranty.
  ///
  /// In en, this message translates to:
  /// **'Warranty'**
  String get tileWarranty;

  /// No description provided for @tileMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get tileMore;

  /// No description provided for @homeCashIn.
  ///
  /// In en, this message translates to:
  /// **'Cash in'**
  String get homeCashIn;

  /// No description provided for @homeOnCredit.
  ///
  /// In en, this message translates to:
  /// **'On credit'**
  String get homeOnCredit;

  /// No description provided for @homeMyCashIn.
  ///
  /// In en, this message translates to:
  /// **'You took'**
  String get homeMyCashIn;

  /// No description provided for @homeMyOnCredit.
  ///
  /// In en, this message translates to:
  /// **'You gave on credit'**
  String get homeMyOnCredit;

  /// No description provided for @homeLastMemos.
  ///
  /// In en, this message translates to:
  /// **'Latest memos'**
  String get homeLastMemos;

  /// No description provided for @homeNoMemos.
  ///
  /// In en, this message translates to:
  /// **'No memos yet. Tap New sale for the first one.'**
  String get homeNoMemos;

  /// No description provided for @itemMoreInfo.
  ///
  /// In en, this message translates to:
  /// **'More details'**
  String get itemMoreInfo;

  /// No description provided for @itemMoreInfoHint.
  ///
  /// In en, this message translates to:
  /// **'Photo, barcode, cost, unit, category and the rest. All optional.'**
  String get itemMoreInfoHint;

  /// No description provided for @partyMoreInfoHint.
  ///
  /// In en, this message translates to:
  /// **'Address, opening balance, {fields}. All optional.'**
  String partyMoreInfoHint(String fields);

  /// No description provided for @partyMoreInfoHintPlain.
  ///
  /// In en, this message translates to:
  /// **'Address, opening balance, email, photo. All optional.'**
  String get partyMoreInfoHintPlain;

  /// No description provided for @partyFieldFatherName.
  ///
  /// In en, this message translates to:
  /// **'Father\'s name'**
  String get partyFieldFatherName;

  /// No description provided for @partyFieldNid.
  ///
  /// In en, this message translates to:
  /// **'NID number'**
  String get partyFieldNid;

  /// No description provided for @partyFieldNidPhoto.
  ///
  /// In en, this message translates to:
  /// **'NID photo'**
  String get partyFieldNidPhoto;

  /// No description provided for @partyFieldGuarantor.
  ///
  /// In en, this message translates to:
  /// **'Guarantor'**
  String get partyFieldGuarantor;

  /// No description provided for @partyFieldOtherPapers.
  ///
  /// In en, this message translates to:
  /// **'Other papers'**
  String get partyFieldOtherPapers;

  /// No description provided for @guarantorName.
  ///
  /// In en, this message translates to:
  /// **'Guarantor\'s name'**
  String get guarantorName;

  /// No description provided for @guarantorPhone.
  ///
  /// In en, this message translates to:
  /// **'Guarantor\'s mobile'**
  String get guarantorPhone;

  /// No description provided for @guarantorRelation.
  ///
  /// In en, this message translates to:
  /// **'Relation'**
  String get guarantorRelation;

  /// No description provided for @guarantorRelationHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Brother'**
  String get guarantorRelationHint;

  /// No description provided for @nidHelp.
  ///
  /// In en, this message translates to:
  /// **'10, 13 or 17 digits'**
  String get nidHelp;

  /// No description provided for @nidInvalid.
  ///
  /// In en, this message translates to:
  /// **'An NID number has 10, 13 or 17 digits'**
  String get nidInvalid;

  /// No description provided for @nidSavedOwnerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the owner can change a saved NID'**
  String get nidSavedOwnerOnly;

  /// No description provided for @nidChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get nidChange;

  /// No description provided for @nidWillBeRemoved.
  ///
  /// In en, this message translates to:
  /// **'Will be removed when you save'**
  String get nidWillBeRemoved;

  /// No description provided for @nidFront.
  ///
  /// In en, this message translates to:
  /// **'Front'**
  String get nidFront;

  /// No description provided for @nidBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get nidBack;

  /// No description provided for @paperSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get paperSaved;

  /// No description provided for @paperOwnerReplaces.
  ///
  /// In en, this message translates to:
  /// **'Only the owner can replace it'**
  String get paperOwnerReplaces;

  /// No description provided for @paperNew.
  ///
  /// In en, this message translates to:
  /// **'New, goes up when you save'**
  String get paperNew;

  /// No description provided for @addPaper.
  ///
  /// In en, this message translates to:
  /// **'Add paper'**
  String get addPaper;

  /// No description provided for @paperPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF file'**
  String get paperPdf;

  /// No description provided for @paperName.
  ///
  /// In en, this message translates to:
  /// **'Name of the paper'**
  String get paperName;

  /// No description provided for @paperNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Trade licence'**
  String get paperNameHint;

  /// No description provided for @paperTooLarge.
  ///
  /// In en, this message translates to:
  /// **'A file must be under 5 MB'**
  String get paperTooLarge;

  /// No description provided for @papersMax.
  ///
  /// In en, this message translates to:
  /// **'A party can keep up to 10 papers'**
  String get papersMax;

  /// No description provided for @papersUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} papers didn\'t go up. Add them again from the party\'s page.'**
  String papersUploadFailed(int count);

  /// No description provided for @nidInUseTitle.
  ///
  /// In en, this message translates to:
  /// **'Same NID on another party'**
  String get nidInUseTitle;

  /// No description provided for @nidInUseBody.
  ///
  /// In en, this message translates to:
  /// **'{name} has this NID number too. Save anyway?'**
  String nidInUseBody(String name);

  /// No description provided for @saveAnyway.
  ///
  /// In en, this message translates to:
  /// **'Save anyway'**
  String get saveAnyway;

  /// No description provided for @partyPapers.
  ///
  /// In en, this message translates to:
  /// **'Papers'**
  String get partyPapers;

  /// No description provided for @showNid.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get showNid;

  /// No description provided for @nidRevealLogged.
  ///
  /// In en, this message translates to:
  /// **'This look is kept in the log.'**
  String get nidRevealLogged;

  /// No description provided for @paperOwnerOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the owner can open papers'**
  String get paperOwnerOnly;

  /// No description provided for @openInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get openInBrowser;

  /// No description provided for @deletePaperBody.
  ///
  /// In en, this message translates to:
  /// **'The file is deleted for good.'**
  String get deletePaperBody;

  /// No description provided for @paperDeleted.
  ///
  /// In en, this message translates to:
  /// **'Paper deleted'**
  String get paperDeleted;

  /// No description provided for @paperAdded.
  ///
  /// In en, this message translates to:
  /// **'Paper added'**
  String get paperAdded;

  /// No description provided for @accessLog.
  ///
  /// In en, this message translates to:
  /// **'Who opened them'**
  String get accessLog;

  /// No description provided for @accessLogEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nobody has opened the NID or papers yet.'**
  String get accessLogEmpty;

  /// No description provided for @accessLogNid.
  ///
  /// In en, this message translates to:
  /// **'saw the NID number'**
  String get accessLogNid;

  /// No description provided for @accessLogDocument.
  ///
  /// In en, this message translates to:
  /// **'opened {name}'**
  String accessLogDocument(String name);

  /// No description provided for @neededForCreditMissing.
  ///
  /// In en, this message translates to:
  /// **'Needed before credit: {fields}'**
  String neededForCreditMissing(String fields);

  /// No description provided for @partyInfoNeededTitle.
  ///
  /// In en, this message translates to:
  /// **'Details needed for credit'**
  String get partyInfoNeededTitle;

  /// No description provided for @partyInfoNeededBody.
  ///
  /// In en, this message translates to:
  /// **'Before selling on credit to {name}, fill in: {fields}.'**
  String partyInfoNeededBody(String name, String fields);

  /// No description provided for @partyInfoNeededNoEdit.
  ///
  /// In en, this message translates to:
  /// **'Ask the owner or a manager to fill them in.'**
  String get partyInfoNeededNoEdit;

  /// No description provided for @fillDetails.
  ///
  /// In en, this message translates to:
  /// **'Fill in'**
  String get fillDetails;

  /// No description provided for @partySettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Party details'**
  String get partySettingsTitle;

  /// No description provided for @partySettingsHint.
  ///
  /// In en, this message translates to:
  /// **'What customers and suppliers carry beyond name and mobile'**
  String get partySettingsHint;

  /// No description provided for @partyFieldShown.
  ///
  /// In en, this message translates to:
  /// **'Show in the form'**
  String get partyFieldShown;

  /// No description provided for @partyFieldNeededForCredit.
  ///
  /// In en, this message translates to:
  /// **'Needed before credit'**
  String get partyFieldNeededForCredit;

  /// No description provided for @partyFieldNeededForCreditHint.
  ///
  /// In en, this message translates to:
  /// **'A sale on credit or installment waits until it is filled'**
  String get partyFieldNeededForCreditHint;

  /// No description provided for @partyFieldPrint.
  ///
  /// In en, this message translates to:
  /// **'Print on memo and statement'**
  String get partyFieldPrint;

  /// No description provided for @partyFieldNeverPrints.
  ///
  /// In en, this message translates to:
  /// **'The NID and papers never print'**
  String get partyFieldNeverPrints;

  /// No description provided for @partyFieldOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get partyFieldOff;

  /// No description provided for @partyCustomFieldsCount.
  ///
  /// In en, this message translates to:
  /// **'Your own fields ({count}/10)'**
  String partyCustomFieldsCount(int count);

  /// No description provided for @partyBuiltInFields.
  ///
  /// In en, this message translates to:
  /// **'Ready-made fields'**
  String get partyBuiltInFields;

  /// No description provided for @fieldTypeDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get fieldTypeDate;

  /// No description provided for @fieldTypeFile.
  ///
  /// In en, this message translates to:
  /// **'Photo or paper'**
  String get fieldTypeFile;

  /// No description provided for @fieldNamePartyHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Shop name, Area'**
  String get fieldNamePartyHint;

  /// No description provided for @searchPartyHint.
  ///
  /// In en, this message translates to:
  /// **'Name, mobile, NID or father\'s name'**
  String get searchPartyHint;

  /// No description provided for @partyEditFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Field: {name}'**
  String partyEditFieldTitle(String name);

  /// No description provided for @mobileNumber.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get mobileNumber;

  /// No description provided for @enterMobileNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter your mobile number'**
  String get enterMobileNumber;

  /// No description provided for @invalidMobileNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a Bangladeshi mobile number (11 digits, starting 01)'**
  String get invalidMobileNumber;

  /// No description provided for @sendSmsCode.
  ///
  /// In en, this message translates to:
  /// **'Send code by SMS'**
  String get sendSmsCode;

  /// No description provided for @signInWithEmail.
  ///
  /// In en, this message translates to:
  /// **'Sign in with email'**
  String get signInWithEmail;

  /// No description provided for @signInWithMobile.
  ///
  /// In en, this message translates to:
  /// **'Sign in with mobile number'**
  String get signInWithMobile;

  /// No description provided for @checkYourSms.
  ///
  /// In en, this message translates to:
  /// **'Check your SMS'**
  String get checkYourSms;

  /// No description provided for @codeSentToNumber.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to '**
  String get codeSentToNumber;

  /// No description provided for @verifyAndSave.
  ///
  /// In en, this message translates to:
  /// **'Verify and save'**
  String get verifyAndSave;

  /// No description provided for @yourNameTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s your name?'**
  String get yourNameTitle;

  /// No description provided for @yourNameHelp.
  ///
  /// In en, this message translates to:
  /// **'It shows on memos and in the staff list. You can change it later.'**
  String get yourNameHelp;

  /// No description provided for @enterYourName.
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get enterYourName;

  /// No description provided for @addMobileTitle.
  ///
  /// In en, this message translates to:
  /// **'Add your mobile number'**
  String get addMobileTitle;

  /// No description provided for @changeMobileTitle.
  ///
  /// In en, this message translates to:
  /// **'Change mobile number'**
  String get changeMobileTitle;

  /// No description provided for @addMobileHelp.
  ///
  /// In en, this message translates to:
  /// **'Then you can also sign in with it, and shop invitations reach you by it.'**
  String get addMobileHelp;

  /// No description provided for @mobileNumberSaved.
  ///
  /// In en, this message translates to:
  /// **'Mobile number saved'**
  String get mobileNumberSaved;

  /// No description provided for @noMobileNumber.
  ///
  /// In en, this message translates to:
  /// **'Not added'**
  String get noMobileNumber;

  /// No description provided for @smsSignInCode.
  ///
  /// In en, this message translates to:
  /// **'SMS code to your number'**
  String get smsSignInCode;

  /// No description provided for @errWrongCode.
  ///
  /// In en, this message translates to:
  /// **'That code doesn\'t match. Check it and try again.'**
  String get errWrongCode;

  /// No description provided for @errCodeExpired.
  ///
  /// In en, this message translates to:
  /// **'This code has expired. Ask for a new one.'**
  String get errCodeExpired;

  /// No description provided for @errTooManyTries.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong tries. Ask for a new code.'**
  String get errTooManyTries;

  /// No description provided for @errSmsFailed.
  ///
  /// In en, this message translates to:
  /// **'The code couldn\'t be sent. Try again in a minute.'**
  String get errSmsFailed;

  /// No description provided for @errPhoneInUse.
  ///
  /// In en, this message translates to:
  /// **'This number already signs in to another account.'**
  String get errPhoneInUse;

  /// No description provided for @errAlreadyMember.
  ///
  /// In en, this message translates to:
  /// **'Someone with this number is already in the shop.'**
  String get errAlreadyMember;

  /// No description provided for @errTryLater.
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Wait a little and try again.'**
  String get errTryLater;

  /// No description provided for @inviteByMobileHelp.
  ///
  /// In en, this message translates to:
  /// **'They sign in to My Store with this number and accept. No SMS is sent: tell them yourself.'**
  String get inviteByMobileHelp;

  /// No description provided for @inviteByMobileInstead.
  ///
  /// In en, this message translates to:
  /// **'Invite by mobile number'**
  String get inviteByMobileInstead;

  /// No description provided for @inviteByEmailInstead.
  ///
  /// In en, this message translates to:
  /// **'Invite by email instead'**
  String get inviteByEmailInstead;

  /// No description provided for @invitationReadyByMobile.
  ///
  /// In en, this message translates to:
  /// **'Invitation ready. Ask them to sign in with this number.'**
  String get invitationReadyByMobile;

  /// No description provided for @creditCustomerTitle.
  ///
  /// In en, this message translates to:
  /// **'Who owes this?'**
  String get creditCustomerTitle;

  /// No description provided for @creditCustomerHelp.
  ///
  /// In en, this message translates to:
  /// **'A sale on credit needs the customer\'s name and mobile number.'**
  String get creditCustomerHelp;

  /// No description provided for @creditNameNeeded.
  ///
  /// In en, this message translates to:
  /// **'Write the customer\'s name'**
  String get creditNameNeeded;

  /// No description provided for @sendDueSms.
  ///
  /// In en, this message translates to:
  /// **'Text the customer'**
  String get sendDueSms;

  /// No description provided for @errBelowCost.
  ///
  /// In en, this message translates to:
  /// **'{items}: this price is below cost. Give less discount.'**
  String errBelowCost(String items);

  /// No description provided for @errSaleCancelled.
  ///
  /// In en, this message translates to:
  /// **'This memo is cancelled.'**
  String get errSaleCancelled;

  /// No description provided for @errSharedPartyCredit.
  ///
  /// In en, this message translates to:
  /// **'This person is from another branch. You may not sell or buy on credit with them.'**
  String get errSharedPartyCredit;

  /// No description provided for @cancelSale.
  ///
  /// In en, this message translates to:
  /// **'Cancel memo'**
  String get cancelSale;

  /// No description provided for @cancelSaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel {invoice}?'**
  String cancelSaleTitle(String invoice);

  /// No description provided for @cancelSaleBody.
  ///
  /// In en, this message translates to:
  /// **'The memo stays in the list, marked cancelled. Its goods and serial numbers go back into stock and the customer\'s balance is put right.'**
  String get cancelSaleBody;

  /// No description provided for @cancelReasonOptional.
  ///
  /// In en, this message translates to:
  /// **'Why? (optional)'**
  String get cancelReasonOptional;

  /// No description provided for @keepSale.
  ///
  /// In en, this message translates to:
  /// **'Keep the memo'**
  String get keepSale;

  /// No description provided for @saleCancelled.
  ///
  /// In en, this message translates to:
  /// **'Memo cancelled'**
  String get saleCancelled;

  /// No description provided for @memoHistory.
  ///
  /// In en, this message translates to:
  /// **'Memo history'**
  String get memoHistory;

  /// No description provided for @historyCreated.
  ///
  /// In en, this message translates to:
  /// **'{name} made it'**
  String historyCreated(String name);

  /// No description provided for @historyEdited.
  ///
  /// In en, this message translates to:
  /// **'{name} changed it'**
  String historyEdited(String name);

  /// No description provided for @historyCancelled.
  ///
  /// In en, this message translates to:
  /// **'{name} cancelled it'**
  String historyCancelled(String name);

  /// No description provided for @historySomeone.
  ///
  /// In en, this message translates to:
  /// **'Someone'**
  String get historySomeone;

  /// No description provided for @historyItemAdded.
  ///
  /// In en, this message translates to:
  /// **'Added {item}'**
  String historyItemAdded(String item);

  /// No description provided for @historyItemRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed {item}'**
  String historyItemRemoved(String item);

  /// No description provided for @keptOnPhone.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone'**
  String get keptOnPhone;

  /// No description provided for @keptOnPhoneBody.
  ///
  /// In en, this message translates to:
  /// **'No internet now. It goes to the shop\'s account by itself when the internet is back.'**
  String get keptOnPhoneBody;

  /// No description provided for @unsentBar.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 memo or payment is on this phone} other{{count} memos or payments are on this phone}} — they go when the internet is back'**
  String unsentBar(int count);

  /// No description provided for @unsentStuckBar.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 could not go to the shop\'s account} other{{count} could not go to the shop\'s account}} — tap to see'**
  String unsentStuckBar(int count);

  /// No description provided for @unsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Not sent yet'**
  String get unsentTitle;

  /// No description provided for @notSent.
  ///
  /// In en, this message translates to:
  /// **'Not sent'**
  String get notSent;

  /// No description provided for @couldNotGo.
  ///
  /// In en, this message translates to:
  /// **'Could not go'**
  String get couldNotGo;

  /// No description provided for @waitingForInternet.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the internet'**
  String get waitingForInternet;

  /// No description provided for @sendNow.
  ///
  /// In en, this message translates to:
  /// **'Send now'**
  String get sendNow;

  /// No description provided for @sentAll.
  ///
  /// In en, this message translates to:
  /// **'Everything has gone to the shop\'s account'**
  String get sentAll;

  /// No description provided for @stillNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet yet — it goes by itself later'**
  String get stillNoInternet;

  /// No description provided for @numberComesLater.
  ///
  /// In en, this message translates to:
  /// **'Number comes later'**
  String get numberComesLater;

  /// No description provided for @makeAgain.
  ///
  /// In en, this message translates to:
  /// **'Fix it in a new sale'**
  String get makeAgain;

  /// No description provided for @makeAgainHelp.
  ///
  /// In en, this message translates to:
  /// **'Opens the sale again with the same items and number. Change what was wrong and complete it.'**
  String get makeAgainHelp;

  /// No description provided for @removeFromPhone.
  ///
  /// In en, this message translates to:
  /// **'Remove from this phone'**
  String get removeFromPhone;

  /// No description provided for @removeUnsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {invoice} from this phone?'**
  String removeUnsentTitle(String invoice);

  /// No description provided for @removeUnsentBody.
  ///
  /// In en, this message translates to:
  /// **'It never reached the shop\'s account. Remove it only if this sale did not really happen.'**
  String get removeUnsentBody;

  /// No description provided for @unsentRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed from this phone'**
  String get unsentRemoved;

  /// No description provided for @unsentPayment.
  ///
  /// In en, this message translates to:
  /// **'Payment from {name}'**
  String unsentPayment(String name);

  /// No description provided for @paymentKeptOnPhone.
  ///
  /// In en, this message translates to:
  /// **'Payment saved on this phone — it goes when the internet is back'**
  String get paymentKeptOnPhone;

  /// No description provided for @madeAt.
  ///
  /// In en, this message translates to:
  /// **'Made {time}'**
  String madeAt(String time);

  /// No description provided for @signOutUnsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Send these first'**
  String get signOutUnsentTitle;

  /// No description provided for @signOutUnsentBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 memo or payment on this phone has} other{{count} memos or payments on this phone have}} not reached the shop\'s account yet. Turn the internet on and send them before signing out.'**
  String signOutUnsentBody(int count);

  /// No description provided for @errSerialSold.
  ///
  /// In en, this message translates to:
  /// **'{serials}: this unit was sold on another memo. Pick another unit.'**
  String errSerialSold(String serials);

  /// No description provided for @smsAfterSending.
  ///
  /// In en, this message translates to:
  /// **'The customer gets the SMS once it is sent'**
  String get smsAfterSending;

  /// No description provided for @finishOpenSaleFirst.
  ///
  /// In en, this message translates to:
  /// **'Finish or clear the sale that is open now first'**
  String get finishOpenSaleFirst;

  /// No description provided for @unsentSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get unsentSending;

  /// No description provided for @cashClose.
  ///
  /// In en, this message translates to:
  /// **'Cash close'**
  String get cashClose;

  /// No description provided for @cashCloseHome.
  ///
  /// In en, this message translates to:
  /// **'Close your cash'**
  String get cashCloseHome;

  /// No description provided for @cashCountAction.
  ///
  /// In en, this message translates to:
  /// **'Count cash'**
  String get cashCountAction;

  /// No description provided for @cashYourDrawer.
  ///
  /// In en, this message translates to:
  /// **'Your drawer'**
  String get cashYourDrawer;

  /// No description provided for @cashSinceStartOfDay.
  ///
  /// In en, this message translates to:
  /// **'Since the start of today'**
  String get cashSinceStartOfDay;

  /// No description provided for @cashSince.
  ///
  /// In en, this message translates to:
  /// **'Since {time}'**
  String cashSince(String time);

  /// No description provided for @cashBlindHint.
  ///
  /// In en, this message translates to:
  /// **'Count your drawer first. Whether it matches shows once you save the count.'**
  String get cashBlindHint;

  /// No description provided for @cashFirstOpeningQuestion.
  ///
  /// In en, this message translates to:
  /// **'How much was in the drawer when the day started?'**
  String get cashFirstOpeningQuestion;

  /// No description provided for @cashFirstOpeningHint.
  ///
  /// In en, this message translates to:
  /// **'Asked once, on your first count. After that, what you leave in the drawer is the start.'**
  String get cashFirstOpeningHint;

  /// No description provided for @cashLastClosed.
  ///
  /// In en, this message translates to:
  /// **'Last counted {time}'**
  String cashLastClosed(String time);

  /// No description provided for @cashNotClosedYet.
  ///
  /// In en, this message translates to:
  /// **'Not counted yet'**
  String get cashNotClosedYet;

  /// No description provided for @cashShouldHave.
  ///
  /// In en, this message translates to:
  /// **'Should be in the drawer: {amount}'**
  String cashShouldHave(String amount);

  /// No description provided for @cashEveryone.
  ///
  /// In en, this message translates to:
  /// **'Everyone\'s cash'**
  String get cashEveryone;

  /// No description provided for @cashEveryoneTotal.
  ///
  /// In en, this message translates to:
  /// **'Should be with everyone now'**
  String get cashEveryoneTotal;

  /// No description provided for @cashSomeone.
  ///
  /// In en, this message translates to:
  /// **'A member'**
  String get cashSomeone;

  /// No description provided for @cashPastCloses.
  ///
  /// In en, this message translates to:
  /// **'Past counts'**
  String get cashPastCloses;

  /// No description provided for @cashClosesOf.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s counts'**
  String cashClosesOf(String name);

  /// No description provided for @cashNoCloses.
  ///
  /// In en, this message translates to:
  /// **'No cash counted yet'**
  String get cashNoCloses;

  /// No description provided for @cashOpening.
  ///
  /// In en, this message translates to:
  /// **'At the start'**
  String get cashOpening;

  /// No description provided for @cashSales.
  ///
  /// In en, this message translates to:
  /// **'Cash sales'**
  String get cashSales;

  /// No description provided for @cashReceived.
  ///
  /// In en, this message translates to:
  /// **'Due collected'**
  String get cashReceived;

  /// No description provided for @cashExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get cashExpenses;

  /// No description provided for @cashRefunds.
  ///
  /// In en, this message translates to:
  /// **'Paid back'**
  String get cashRefunds;

  /// No description provided for @cashSuppliers.
  ///
  /// In en, this message translates to:
  /// **'Paid to suppliers'**
  String get cashSuppliers;

  /// No description provided for @cashExpected.
  ///
  /// In en, this message translates to:
  /// **'Should be there'**
  String get cashExpected;

  /// No description provided for @cashCounted.
  ///
  /// In en, this message translates to:
  /// **'Counted'**
  String get cashCounted;

  /// No description provided for @cashKept.
  ///
  /// In en, this message translates to:
  /// **'Left in the drawer'**
  String get cashKept;

  /// No description provided for @cashHandedOver.
  ///
  /// In en, this message translates to:
  /// **'Given to the owner'**
  String get cashHandedOver;

  /// No description provided for @cashOtherMethods.
  ///
  /// In en, this message translates to:
  /// **'Not in the drawer (other ways of paying)'**
  String get cashOtherMethods;

  /// No description provided for @cashMethodIn.
  ///
  /// In en, this message translates to:
  /// **'In {amount}'**
  String cashMethodIn(String amount);

  /// No description provided for @cashMethodOut.
  ///
  /// In en, this message translates to:
  /// **'Out {amount}'**
  String cashMethodOut(String amount);

  /// No description provided for @cashMatched.
  ///
  /// In en, this message translates to:
  /// **'Matched'**
  String get cashMatched;

  /// No description provided for @cashShort.
  ///
  /// In en, this message translates to:
  /// **'{amount} short'**
  String cashShort(String amount);

  /// No description provided for @cashOver.
  ///
  /// In en, this message translates to:
  /// **'{amount} over'**
  String cashOver(String amount);

  /// No description provided for @cashExpectedCounted.
  ///
  /// In en, this message translates to:
  /// **'Should be {expected}, counted {counted}'**
  String cashExpectedCounted(String expected, String counted);

  /// No description provided for @cashOwnerTold.
  ///
  /// In en, this message translates to:
  /// **'The owner has been told.'**
  String get cashOwnerTold;

  /// No description provided for @cashHowItAddsUp.
  ///
  /// In en, this message translates to:
  /// **'How it adds up'**
  String get cashHowItAddsUp;

  /// No description provided for @cashNotesCounted.
  ///
  /// In en, this message translates to:
  /// **'Notes counted'**
  String get cashNotesCounted;

  /// No description provided for @cashCountTitle.
  ///
  /// In en, this message translates to:
  /// **'Count the drawer'**
  String get cashCountTitle;

  /// No description provided for @cashByNotes.
  ///
  /// In en, this message translates to:
  /// **'Note by note'**
  String get cashByNotes;

  /// No description provided for @cashByTotal.
  ///
  /// In en, this message translates to:
  /// **'Type the total'**
  String get cashByTotal;

  /// No description provided for @cashTotalCounted.
  ///
  /// In en, this message translates to:
  /// **'Total counted'**
  String get cashTotalCounted;

  /// No description provided for @cashKeptQuestion.
  ///
  /// In en, this message translates to:
  /// **'How much are you leaving in the drawer?'**
  String get cashKeptQuestion;

  /// No description provided for @cashGivingOwner.
  ///
  /// In en, this message translates to:
  /// **'Giving the owner {amount}'**
  String cashGivingOwner(String amount);

  /// No description provided for @cashTakingOut.
  ///
  /// In en, this message translates to:
  /// **'Taking out {amount}'**
  String cashTakingOut(String amount);

  /// No description provided for @cashKeptTooMuch.
  ///
  /// In en, this message translates to:
  /// **'You can\'t leave more than you counted'**
  String get cashKeptTooMuch;

  /// No description provided for @cashSave.
  ///
  /// In en, this message translates to:
  /// **'Save the count'**
  String get cashSave;

  /// No description provided for @cashSaveFinal.
  ///
  /// In en, this message translates to:
  /// **'A saved count can\'t be changed.'**
  String get cashSaveFinal;

  /// No description provided for @cashNeedsInternet.
  ///
  /// In en, this message translates to:
  /// **'Counting the cash needs the internet'**
  String get cashNeedsInternet;

  /// No description provided for @cashSendUnsentFirst.
  ///
  /// In en, this message translates to:
  /// **'Memos or payments are still on this phone. Send them first, so they are in this count.'**
  String get cashSendUnsentFirst;

  /// No description provided for @cancelMoneyQuestion.
  ///
  /// In en, this message translates to:
  /// **'{amount} was taken on this memo. Did you pay it back?'**
  String cancelMoneyQuestion(String amount);

  /// No description provided for @cancelRefundedYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, paid back'**
  String get cancelRefundedYes;

  /// No description provided for @cancelRefundedYesHint.
  ///
  /// In en, this message translates to:
  /// **'It comes out of your cash at the cash count'**
  String get cancelRefundedYesHint;

  /// No description provided for @cancelRefundedNo.
  ///
  /// In en, this message translates to:
  /// **'No, the customer leaves it with the shop'**
  String get cancelRefundedNo;

  /// No description provided for @cancelRefundedNoHint.
  ///
  /// In en, this message translates to:
  /// **'It stays on their account as an advance'**
  String get cancelRefundedNoHint;

  /// No description provided for @cancelWalkInRefund.
  ///
  /// In en, this message translates to:
  /// **'{amount} was taken on this memo. A walk-in customer has no account to keep it on, so pay it back: it comes out of your cash at the cash count.'**
  String cancelWalkInRefund(String amount);

  /// No description provided for @cancelPaidBack.
  ///
  /// In en, this message translates to:
  /// **'Paid back on cancel'**
  String get cancelPaidBack;

  /// No description provided for @cancelKeptAsAdvance.
  ///
  /// In en, this message translates to:
  /// **'Kept as the customer\'s advance'**
  String get cancelKeptAsAdvance;

  /// No description provided for @errNoAccountForAdvance.
  ///
  /// In en, this message translates to:
  /// **'A walk-in customer has no account, so the money has to be paid back.'**
  String get errNoAccountForAdvance;

  /// No description provided for @errNotesDoNotAddUp.
  ///
  /// In en, this message translates to:
  /// **'The notes don\'t add up to the amount. Count again.'**
  String get errNotesDoNotAddUp;

  /// No description provided for @errOpeningNeeded.
  ///
  /// In en, this message translates to:
  /// **'Say how much was in the drawer when the day started.'**
  String get errOpeningNeeded;

  /// No description provided for @printer.
  ///
  /// In en, this message translates to:
  /// **'Printer'**
  String get printer;

  /// No description provided for @bluetoothPrinter.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth printer'**
  String get bluetoothPrinter;

  /// No description provided for @printerNotChosen.
  ///
  /// In en, this message translates to:
  /// **'Not chosen · Print uses the phone\'s print menu'**
  String get printerNotChosen;

  /// No description provided for @printerPaper.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get printerPaper;

  /// No description provided for @paper58.
  ///
  /// In en, this message translates to:
  /// **'58 mm'**
  String get paper58;

  /// No description provided for @paper80.
  ///
  /// In en, this message translates to:
  /// **'80 mm'**
  String get paper80;

  /// No description provided for @printerPaired.
  ///
  /// In en, this message translates to:
  /// **'Paired with this phone'**
  String get printerPaired;

  /// No description provided for @printerNonePaired.
  ///
  /// In en, this message translates to:
  /// **'No device is paired with this phone yet.'**
  String get printerNonePaired;

  /// No description provided for @printerPairNew.
  ///
  /// In en, this message translates to:
  /// **'Pair a new printer'**
  String get printerPairNew;

  /// No description provided for @printerPairHint.
  ///
  /// In en, this message translates to:
  /// **'Turn the printer on and pair it in the phone\'s Bluetooth settings (the PIN is usually 0000 or 1234). Then come back here and choose it.'**
  String get printerPairHint;

  /// No description provided for @printerAutoPrint.
  ///
  /// In en, this message translates to:
  /// **'Print each memo after the sale'**
  String get printerAutoPrint;

  /// No description provided for @printerAutoPrintHint.
  ///
  /// In en, this message translates to:
  /// **'One copy, as soon as the memo is saved'**
  String get printerAutoPrintHint;

  /// No description provided for @printerTest.
  ///
  /// In en, this message translates to:
  /// **'Test print'**
  String get printerTest;

  /// No description provided for @printerTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Test print'**
  String get printerTestTitle;

  /// No description provided for @printerTestBangla.
  ///
  /// In en, this message translates to:
  /// **'Bangla check: আমার দোকান, ধন্যবাদ'**
  String get printerTestBangla;

  /// No description provided for @printerForget.
  ///
  /// In en, this message translates to:
  /// **'Stop using this printer'**
  String get printerForget;

  /// No description provided for @printerPermissionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Allow \"Nearby devices\" so the app can reach the printer.'**
  String get printerPermissionNeeded;

  /// No description provided for @printerAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get printerAllow;

  /// No description provided for @printerBluetoothOff.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off on this phone.'**
  String get printerBluetoothOff;

  /// No description provided for @printerOpenBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth settings'**
  String get printerOpenBluetooth;

  /// No description provided for @printerNoBluetooth.
  ///
  /// In en, this message translates to:
  /// **'This phone has no Bluetooth.'**
  String get printerNoBluetooth;

  /// No description provided for @printSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to the printer'**
  String get printSent;

  /// No description provided for @printFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Didn\'t print'**
  String get printFailedTitle;

  /// No description provided for @printOtherWay.
  ///
  /// In en, this message translates to:
  /// **'Print another way'**
  String get printOtherWay;

  /// No description provided for @printErrBtOff.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off. Turn it on and try again.'**
  String get printErrBtOff;

  /// No description provided for @printErrPermission.
  ///
  /// In en, this message translates to:
  /// **'The app may not use Bluetooth. In the phone\'s settings, allow \"Nearby devices\" for My Store.'**
  String get printErrPermission;

  /// No description provided for @printErrConnect.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the printer. Check that it is on, has paper and is near the phone.'**
  String get printErrConnect;

  /// No description provided for @printErrWrite.
  ///
  /// In en, this message translates to:
  /// **'The printer was lost while printing. Try again.'**
  String get printErrWrite;

  /// No description provided for @printErrRender.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t make the receipt for the printer.'**
  String get printErrRender;

  /// No description provided for @printErrNoPrinter.
  ///
  /// In en, this message translates to:
  /// **'No printer is chosen. Choose one in App settings → Printer.'**
  String get printErrNoPrinter;

  /// No description provided for @printing.
  ///
  /// In en, this message translates to:
  /// **'Printing…'**
  String get printing;

  /// No description provided for @printDone.
  ///
  /// In en, this message translates to:
  /// **'Printed'**
  String get printDone;

  /// No description provided for @printNotDone.
  ///
  /// In en, this message translates to:
  /// **'Didn\'t print. Tap Print to try again.'**
  String get printNotDone;

  /// No description provided for @printReceipt.
  ///
  /// In en, this message translates to:
  /// **'Print receipt'**
  String get printReceipt;

  /// No description provided for @sendOnWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'Send on WhatsApp'**
  String get sendOnWhatsApp;

  /// No description provided for @whatsApp.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get whatsApp;

  /// No description provided for @whatsAppBusiness.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp Business'**
  String get whatsAppBusiness;

  /// No description provided for @whatsAppPick.
  ///
  /// In en, this message translates to:
  /// **'Send with'**
  String get whatsAppPick;

  /// No description provided for @whatsAppNotOpened.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open WhatsApp.'**
  String get whatsAppNotOpened;

  /// No description provided for @hideCost.
  ///
  /// In en, this message translates to:
  /// **'Hide cost prices'**
  String get hideCost;

  /// No description provided for @hideCostHelp.
  ///
  /// In en, this message translates to:
  /// **'On this device, no cost price, profit or stock value shows, except on purchase screens'**
  String get hideCostHelp;

  /// No description provided for @costHiddenNote.
  ///
  /// In en, this message translates to:
  /// **'Cost prices are hidden on this device'**
  String get costHiddenNote;

  /// No description provided for @showCostTitle.
  ///
  /// In en, this message translates to:
  /// **'Show cost prices again'**
  String get showCostTitle;

  /// No description provided for @showCostHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter the app lock PIN to show cost prices on this device.'**
  String get showCostHelp;

  /// No description provided for @useFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Use fingerprint or face'**
  String get useFingerprint;

  /// No description provided for @showCostAction.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get showCostAction;

  /// No description provided for @allShops.
  ///
  /// In en, this message translates to:
  /// **'All branches'**
  String get allShops;

  /// No description provided for @allShopsToday.
  ///
  /// In en, this message translates to:
  /// **'All branches · today'**
  String get allShopsToday;

  /// No description provided for @shopMoneyIn.
  ///
  /// In en, this message translates to:
  /// **'Money in'**
  String get shopMoneyIn;

  /// No description provided for @withDueCollected.
  ///
  /// In en, this message translates to:
  /// **'with due collected'**
  String get withDueCollected;

  /// No description provided for @shopNewDue.
  ///
  /// In en, this message translates to:
  /// **'New due'**
  String get shopNewDue;

  /// No description provided for @allShopsTotal.
  ///
  /// In en, this message translates to:
  /// **'All branches together'**
  String get allShopsTotal;

  /// No description provided for @mainShopTag.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get mainShopTag;

  /// No description provided for @allShopsAccounts.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get allShopsAccounts;

  /// No description provided for @allShopsCash.
  ///
  /// In en, this message translates to:
  /// **'Cash count'**
  String get allShopsCash;

  /// No description provided for @drawersShouldHave.
  ///
  /// In en, this message translates to:
  /// **'In the drawers now: {amount}'**
  String drawersShouldHave(String amount);

  /// No description provided for @notCountedToday.
  ///
  /// In en, this message translates to:
  /// **'Not counted today'**
  String get notCountedToday;

  /// No description provided for @lowStockLine.
  ///
  /// In en, this message translates to:
  /// **'{stock} left · alert at {min}'**
  String lowStockLine(String stock, String min);

  /// No description provided for @nothingLow.
  ///
  /// In en, this message translates to:
  /// **'Nothing is low'**
  String get nothingLow;

  /// No description provided for @moreItems.
  ///
  /// In en, this message translates to:
  /// **'{count} more'**
  String moreItems(String count);

  /// No description provided for @allShopsStockValue.
  ///
  /// In en, this message translates to:
  /// **'Stock value at cost'**
  String get allShopsStockValue;

  /// No description provided for @allShopsDues.
  ///
  /// In en, this message translates to:
  /// **'Customers\' dues'**
  String get allShopsDues;

  /// No description provided for @noOneOwes.
  ///
  /// In en, this message translates to:
  /// **'No one owes anything'**
  String get noOneOwes;

  /// No description provided for @morePeople.
  ///
  /// In en, this message translates to:
  /// **'{count} more people'**
  String morePeople(String count);

  /// No description provided for @noNumber.
  ///
  /// In en, this message translates to:
  /// **'No number'**
  String get noNumber;

  /// No description provided for @dueInAllShops.
  ///
  /// In en, this message translates to:
  /// **'Due in all branches'**
  String get dueInAllShops;

  /// No description provided for @transfers.
  ///
  /// In en, this message translates to:
  /// **'Stock transfers'**
  String get transfers;

  /// No description provided for @newTransfer.
  ///
  /// In en, this message translates to:
  /// **'New challan'**
  String get newTransfer;

  /// No description provided for @challan.
  ///
  /// In en, this message translates to:
  /// **'Challan'**
  String get challan;

  /// No description provided for @transferOnTheWay.
  ///
  /// In en, this message translates to:
  /// **'On the way'**
  String get transferOnTheWay;

  /// No description provided for @transferShort.
  ///
  /// In en, this message translates to:
  /// **'Arrived short'**
  String get transferShort;

  /// No description provided for @transferReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get transferReceived;

  /// No description provided for @transferCanceled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get transferCanceled;

  /// No description provided for @transfersBoxAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get transfersBoxAll;

  /// No description provided for @transfersBoxIn.
  ///
  /// In en, this message translates to:
  /// **'Coming in'**
  String get transfersBoxIn;

  /// No description provided for @transfersBoxOut.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get transfersBoxOut;

  /// No description provided for @noTransfers.
  ///
  /// In en, this message translates to:
  /// **'No challans yet'**
  String get noTransfers;

  /// No description provided for @noTransfersHint.
  ///
  /// In en, this message translates to:
  /// **'Goods sent between your shops show here.'**
  String get noTransfersHint;

  /// No description provided for @onTheWaySummary.
  ///
  /// In en, this message translates to:
  /// **'Challans on the way: {count} · {value}'**
  String onTheWaySummary(String count, String value);

  /// No description provided for @onTheWayCount.
  ///
  /// In en, this message translates to:
  /// **'Challans on the way: {count}'**
  String onTheWayCount(String count);

  /// No description provided for @nothingOnTheWay.
  ///
  /// In en, this message translates to:
  /// **'Nothing on the way'**
  String get nothingOnTheWay;

  /// No description provided for @earlierTransfers.
  ///
  /// In en, this message translates to:
  /// **'Earlier challans'**
  String get earlierTransfers;

  /// No description provided for @transferProductsQty.
  ///
  /// In en, this message translates to:
  /// **'Products: {products} · in all: {quantity}'**
  String transferProductsQty(String products, String quantity);

  /// No description provided for @transferPendingQty.
  ///
  /// In en, this message translates to:
  /// **'{quantity} still on the way'**
  String transferPendingQty(String quantity);

  /// No description provided for @printChallan.
  ///
  /// In en, this message translates to:
  /// **'Print challan'**
  String get printChallan;

  /// No description provided for @shareChallan.
  ///
  /// In en, this message translates to:
  /// **'Share challan'**
  String get shareChallan;

  /// No description provided for @transferFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get transferFrom;

  /// No description provided for @transferTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get transferTo;

  /// No description provided for @transferSentOn.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get transferSentOn;

  /// No description provided for @transferReceivedOn.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get transferReceivedOn;

  /// No description provided for @transferCanceledOn.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get transferCanceledOn;

  /// No description provided for @transferSentQty.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get transferSentQty;

  /// No description provided for @transferArrivedQty.
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get transferArrivedQty;

  /// No description provided for @transferReturnedQty.
  ///
  /// In en, this message translates to:
  /// **'Sent back'**
  String get transferReturnedQty;

  /// No description provided for @transferLostQty.
  ///
  /// In en, this message translates to:
  /// **'Lost'**
  String get transferLostQty;

  /// No description provided for @transferNewProduct.
  ///
  /// In en, this message translates to:
  /// **'Added to {shop} as a new product'**
  String transferNewProduct(String shop);

  /// No description provided for @transferValue.
  ///
  /// In en, this message translates to:
  /// **'Value at cost'**
  String get transferValue;

  /// No description provided for @transferLossValue.
  ///
  /// In en, this message translates to:
  /// **'Loss at cost'**
  String get transferLossValue;

  /// No description provided for @cancelTransfer.
  ///
  /// In en, this message translates to:
  /// **'Cancel challan'**
  String get cancelTransfer;

  /// No description provided for @cancelTransferTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel {number}?'**
  String cancelTransferTitle(String number);

  /// No description provided for @cancelTransferBody.
  ///
  /// In en, this message translates to:
  /// **'Everything goes back into {shop}\'s stock. The challan stays, marked cancelled.'**
  String cancelTransferBody(String shop);

  /// No description provided for @transferCanceledMsg.
  ///
  /// In en, this message translates to:
  /// **'Challan cancelled'**
  String get transferCanceledMsg;

  /// No description provided for @settleRest.
  ///
  /// In en, this message translates to:
  /// **'What didn\'t arrive'**
  String get settleRest;

  /// No description provided for @settleRestTitle.
  ///
  /// In en, this message translates to:
  /// **'{count} didn\'t arrive'**
  String settleRestTitle(String count);

  /// No description provided for @settleLater.
  ///
  /// In en, this message translates to:
  /// **'Arrived later'**
  String get settleLater;

  /// No description provided for @settleLaterHint.
  ///
  /// In en, this message translates to:
  /// **'{shop} counts them in with “Got them”.'**
  String settleLaterHint(String shop);

  /// No description provided for @settleReturn.
  ///
  /// In en, this message translates to:
  /// **'Back to {shop}'**
  String settleReturn(String shop);

  /// No description provided for @settleReturnTitle.
  ///
  /// In en, this message translates to:
  /// **'Take the {count} back into {shop}?'**
  String settleReturnTitle(String count, String shop);

  /// No description provided for @settleReturnHint.
  ///
  /// In en, this message translates to:
  /// **'They go back into the sending shop\'s stock.'**
  String get settleReturnHint;

  /// No description provided for @settleLost.
  ///
  /// In en, this message translates to:
  /// **'Lost'**
  String get settleLost;

  /// No description provided for @settleLostTitle.
  ///
  /// In en, this message translates to:
  /// **'Write off the {count} as lost?'**
  String settleLostTitle(String count);

  /// No description provided for @settleLostHint.
  ///
  /// In en, this message translates to:
  /// **'Written off in {shop} at cost. This can’t be undone.'**
  String settleLostHint(String shop);

  /// No description provided for @settledReturn.
  ///
  /// In en, this message translates to:
  /// **'Sent back'**
  String get settledReturn;

  /// No description provided for @settledLost.
  ///
  /// In en, this message translates to:
  /// **'Written off as lost'**
  String get settledLost;

  /// No description provided for @receiveGoods.
  ///
  /// In en, this message translates to:
  /// **'Count them in'**
  String get receiveGoods;

  /// No description provided for @receiveHint.
  ///
  /// In en, this message translates to:
  /// **'The challan’s counts are filled in. Change one if fewer arrived.'**
  String get receiveHint;

  /// No description provided for @receiveAll.
  ///
  /// In en, this message translates to:
  /// **'Got them all'**
  String get receiveAll;

  /// No description provided for @receiveSome.
  ///
  /// In en, this message translates to:
  /// **'Got {count}'**
  String receiveSome(String count);

  /// No description provided for @receiveOfSent.
  ///
  /// In en, this message translates to:
  /// **'{arrived} of {sent}'**
  String receiveOfSent(String arrived, String sent);

  /// No description provided for @receiveNothing.
  ///
  /// In en, this message translates to:
  /// **'Count at least one in'**
  String get receiveNothing;

  /// No description provided for @receiveShortTitle.
  ///
  /// In en, this message translates to:
  /// **'Fewer than sent?'**
  String get receiveShortTitle;

  /// No description provided for @receiveShortBody.
  ///
  /// In en, this message translates to:
  /// **'{count} didn\'t arrive. They stay on the way until the owner decides.'**
  String receiveShortBody(String count);

  /// No description provided for @receivedMsg.
  ///
  /// In en, this message translates to:
  /// **'Goods received'**
  String get receivedMsg;

  /// No description provided for @tickSerials.
  ///
  /// In en, this message translates to:
  /// **'Scan the units that arrived'**
  String get tickSerials;

  /// No description provided for @serialNotOnTransfer.
  ///
  /// In en, this message translates to:
  /// **'{serial} isn\'t on this challan'**
  String serialNotOnTransfer(String serial);

  /// No description provided for @cantSendNoStock.
  ///
  /// In en, this message translates to:
  /// **'{name} doesn\'t keep stock, so it can\'t be sent'**
  String cantSendNoStock(String name);

  /// No description provided for @outOfStockCantSend.
  ///
  /// In en, this message translates to:
  /// **'{name} is out of stock'**
  String outOfStockCantSend(String name);

  /// No description provided for @inStockNow.
  ///
  /// In en, this message translates to:
  /// **'In stock: {count}'**
  String inStockNow(String count);

  /// No description provided for @pickShopToSend.
  ///
  /// In en, this message translates to:
  /// **'Pick the shop to send to'**
  String get pickShopToSend;

  /// No description provided for @nothingToSend.
  ///
  /// In en, this message translates to:
  /// **'Add the products to send'**
  String get nothingToSend;

  /// No description provided for @sendingFrom.
  ///
  /// In en, this message translates to:
  /// **'Sending from {shop}'**
  String sendingFrom(String shop);

  /// No description provided for @sendTo.
  ///
  /// In en, this message translates to:
  /// **'Send to'**
  String get sendTo;

  /// No description provided for @sendProducts.
  ///
  /// In en, this message translates to:
  /// **'Send (products: {count})'**
  String sendProducts(String count);

  /// No description provided for @transferSentMsg.
  ///
  /// In en, this message translates to:
  /// **'{number} sent'**
  String transferSentMsg(String number);

  /// No description provided for @challanTotalCount.
  ///
  /// In en, this message translates to:
  /// **'Total count'**
  String get challanTotalCount;

  /// No description provided for @challanSentBy.
  ///
  /// In en, this message translates to:
  /// **'Sent by'**
  String get challanSentBy;

  /// No description provided for @challanReceivedBy.
  ///
  /// In en, this message translates to:
  /// **'Received by'**
  String get challanReceivedBy;

  /// No description provided for @goodsComing.
  ///
  /// In en, this message translates to:
  /// **'Goods coming ({count})'**
  String goodsComing(String count);

  /// No description provided for @goodsComingFrom.
  ///
  /// In en, this message translates to:
  /// **'{number} from {shop}'**
  String goodsComingFrom(String shop, String number);

  /// No description provided for @receivedToday.
  ///
  /// In en, this message translates to:
  /// **'Received today'**
  String get receivedToday;

  /// No description provided for @sentToday.
  ///
  /// In en, this message translates to:
  /// **'Sent today'**
  String get sentToday;

  /// No description provided for @receivedTodayCount.
  ///
  /// In en, this message translates to:
  /// **'Received today: {count}'**
  String receivedTodayCount(String count);

  /// No description provided for @sentTodayCount.
  ///
  /// In en, this message translates to:
  /// **'Sent today: {count}'**
  String sentTodayCount(String count);

  /// No description provided for @nothingToday.
  ///
  /// In en, this message translates to:
  /// **'Nothing yet today'**
  String get nothingToday;

  /// No description provided for @stockInShops.
  ///
  /// In en, this message translates to:
  /// **'Stock in every shop'**
  String get stockInShops;

  /// No description provided for @sendGoods.
  ///
  /// In en, this message translates to:
  /// **'Send goods'**
  String get sendGoods;

  /// No description provided for @buyGoods.
  ///
  /// In en, this message translates to:
  /// **'Buy goods'**
  String get buyGoods;

  /// No description provided for @thisShop.
  ///
  /// In en, this message translates to:
  /// **'This shop'**
  String get thisShop;

  /// No description provided for @notInShop.
  ///
  /// In en, this message translates to:
  /// **'Not in this shop'**
  String get notInShop;

  /// No description provided for @godown.
  ///
  /// In en, this message translates to:
  /// **'Godown'**
  String get godown;

  /// No description provided for @godownToday.
  ///
  /// In en, this message translates to:
  /// **'Godown · today'**
  String get godownToday;

  /// No description provided for @keepAsGodown.
  ///
  /// In en, this message translates to:
  /// **'Run as a godown'**
  String get keepAsGodown;

  /// No description provided for @keepAsGodownHint.
  ///
  /// In en, this message translates to:
  /// **'Buys, keeps and sends goods. No sales or customers. Old sales stay.'**
  String get keepAsGodownHint;

  /// No description provided for @movementTransferOut.
  ///
  /// In en, this message translates to:
  /// **'Sent to a shop'**
  String get movementTransferOut;

  /// No description provided for @movementTransferIn.
  ///
  /// In en, this message translates to:
  /// **'From a shop'**
  String get movementTransferIn;

  /// No description provided for @movementTransferBack.
  ///
  /// In en, this message translates to:
  /// **'Back from a challan'**
  String get movementTransferBack;

  /// No description provided for @movementAdjustIn.
  ///
  /// In en, this message translates to:
  /// **'Stock added'**
  String get movementAdjustIn;

  /// No description provided for @movementAdjustOut.
  ///
  /// In en, this message translates to:
  /// **'Stock reduced'**
  String get movementAdjustOut;

  /// No description provided for @movementMemoEdited.
  ///
  /// In en, this message translates to:
  /// **'Memo edited'**
  String get movementMemoEdited;

  /// No description provided for @movementExchangeOut.
  ///
  /// In en, this message translates to:
  /// **'Given in exchange'**
  String get movementExchangeOut;

  /// No description provided for @movementExchangeIn.
  ///
  /// In en, this message translates to:
  /// **'Back from an exchange'**
  String get movementExchangeIn;

  /// No description provided for @movementWarrantyOut.
  ///
  /// In en, this message translates to:
  /// **'Given under warranty'**
  String get movementWarrantyOut;

  /// No description provided for @movementWarrantyIn.
  ///
  /// In en, this message translates to:
  /// **'Came in under warranty'**
  String get movementWarrantyIn;

  /// No description provided for @movementWarrantyCancel.
  ///
  /// In en, this message translates to:
  /// **'Warranty claim cancelled'**
  String get movementWarrantyCancel;

  /// No description provided for @errTransferStock.
  ///
  /// In en, this message translates to:
  /// **'Some products have less in stock than that. See the marked lines.'**
  String get errTransferStock;

  /// No description provided for @errGodownNoSales.
  ///
  /// In en, this message translates to:
  /// **'A godown doesn\'t sell. Sell from a shop.'**
  String get errGodownNoSales;

  /// No description provided for @errTransferNotCancellable.
  ///
  /// In en, this message translates to:
  /// **'This challan can\'t be cancelled any more.'**
  String get errTransferNotCancellable;

  /// No description provided for @errTransferNotOnTheWay.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this challan is on the way any more.'**
  String get errTransferNotOnTheWay;

  /// No description provided for @errTransferItemGone.
  ///
  /// In en, this message translates to:
  /// **'A product on this challan was deleted in this shop. Add it again, then count it in.'**
  String get errTransferItemGone;

  /// No description provided for @errMoreThanSent.
  ///
  /// In en, this message translates to:
  /// **'That\'s more than is on the way.'**
  String get errMoreThanSent;

  /// No description provided for @errSerialsNotOnTheWay.
  ///
  /// In en, this message translates to:
  /// **'Not on the way any more: {serials}'**
  String errSerialsNotOnTheWay(String serials);

  /// No description provided for @errSerialsNotInStock.
  ///
  /// In en, this message translates to:
  /// **'Not in stock here: {serials}'**
  String errSerialsNotInStock(String serials);

  /// No description provided for @errSerialOnTheWay.
  ///
  /// In en, this message translates to:
  /// **'On the way to another shop: {serials}'**
  String errSerialOnTheWay(String serials);

  /// No description provided for @roleBranchManager.
  ///
  /// In en, this message translates to:
  /// **'Branch manager'**
  String get roleBranchManager;

  /// No description provided for @pushToBranchesNew.
  ///
  /// In en, this message translates to:
  /// **'Add to the branches too'**
  String get pushToBranchesNew;

  /// No description provided for @pushToBranchesNewHelp.
  ///
  /// In en, this message translates to:
  /// **'Every branch and godown gets it, with stock 0.'**
  String get pushToBranchesNewHelp;

  /// No description provided for @pushToBranchesEdit.
  ///
  /// In en, this message translates to:
  /// **'Change in the branches too'**
  String get pushToBranchesEdit;

  /// No description provided for @pushToBranchesEditHelp.
  ///
  /// In en, this message translates to:
  /// **'Name, code, prices, category, unit, VAT, photos and more go to every branch. Stock, cost and the low-stock alert stay each shop\'s own.'**
  String get pushToBranchesEditHelp;

  /// No description provided for @branchPricesDiffered.
  ///
  /// In en, this message translates to:
  /// **'Branches with a different price: {count}'**
  String branchPricesDiffered(String count);

  /// No description provided for @mainPriceWins.
  ///
  /// In en, this message translates to:
  /// **'The main store\'s price will be set in every branch.'**
  String get mainPriceWins;

  /// No description provided for @matchBranchPrices.
  ///
  /// In en, this message translates to:
  /// **'Match prices in branches'**
  String get matchBranchPrices;

  /// No description provided for @matchBranchPricesShort.
  ///
  /// In en, this message translates to:
  /// **'Products whose price differs, or that a branch lacks'**
  String get matchBranchPricesShort;

  /// No description provided for @matchBranchPricesHelp.
  ///
  /// In en, this message translates to:
  /// **'Only products whose price differs in a branch, or that a branch doesn\'t have yet. Tick and send: the main store\'s price goes to every branch.'**
  String get matchBranchPricesHelp;

  /// No description provided for @branchPricesMatch.
  ///
  /// In en, this message translates to:
  /// **'Prices match in every branch'**
  String get branchPricesMatch;

  /// No description provided for @branchPricesMatchHelp.
  ///
  /// In en, this message translates to:
  /// **'Every product has the main store\'s price in every branch.'**
  String get branchPricesMatchHelp;

  /// No description provided for @pushToBranchesCount.
  ///
  /// In en, this message translates to:
  /// **'Send {count} to the branches'**
  String pushToBranchesCount(String count);

  /// No description provided for @pushedToBranches.
  ///
  /// In en, this message translates to:
  /// **'{updated} changed, {created} added in the branches'**
  String pushedToBranches(String updated, String created);

  /// No description provided for @wholesaleShort.
  ///
  /// In en, this message translates to:
  /// **'Wholesale'**
  String get wholesaleShort;

  /// No description provided for @inStockCount.
  ///
  /// In en, this message translates to:
  /// **'{count} in stock'**
  String inStockCount(String count);

  /// No description provided for @branchOwnItems.
  ///
  /// In en, this message translates to:
  /// **'Branches\' own products ({count})'**
  String branchOwnItems(String count);

  /// No description provided for @branchOwnItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Branches\' own products'**
  String get branchOwnItemsTitle;

  /// No description provided for @branchOwnItemsHelp.
  ///
  /// In en, this message translates to:
  /// **'Products a branch added itself. Bring them into the main store\'s list and every other shop.'**
  String get branchOwnItemsHelp;

  /// No description provided for @noBranchOwnItems.
  ///
  /// In en, this message translates to:
  /// **'No branch has its own products'**
  String get noBranchOwnItems;

  /// No description provided for @promoteToAllShops.
  ///
  /// In en, this message translates to:
  /// **'Bring into the main store and all branches'**
  String get promoteToAllShops;

  /// No description provided for @promoteJoins.
  ///
  /// In en, this message translates to:
  /// **'Joins {name} in {shop}'**
  String promoteJoins(String shop, String name);

  /// No description provided for @promoteMakes.
  ///
  /// In en, this message translates to:
  /// **'Added new in: {shops}'**
  String promoteMakes(String shops);

  /// No description provided for @promoteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Bring in'**
  String get promoteConfirm;

  /// No description provided for @promoted.
  ///
  /// In en, this message translates to:
  /// **'Now in every shop: {count}'**
  String promoted(String count);

  /// No description provided for @peopleInShops.
  ///
  /// In en, this message translates to:
  /// **'People in the shops'**
  String get peopleInShops;

  /// No description provided for @addPerson.
  ///
  /// In en, this message translates to:
  /// **'Add a person'**
  String get addPerson;

  /// No description provided for @addPersonHelp.
  ///
  /// In en, this message translates to:
  /// **'Their mobile number, the shops they work in, and their role in each.'**
  String get addPersonHelp;

  /// No description provided for @invitedByMobile.
  ///
  /// In en, this message translates to:
  /// **'Invited by mobile'**
  String get invitedByMobile;

  /// No description provided for @pickAShop.
  ///
  /// In en, this message translates to:
  /// **'Tick at least one shop'**
  String get pickAShop;

  /// No description provided for @managerSeesCost.
  ///
  /// In en, this message translates to:
  /// **'Manager sees cost prices'**
  String get managerSeesCost;

  /// No description provided for @managerSeesCostHelp.
  ///
  /// In en, this message translates to:
  /// **'Off: this shop\'s manager sees no cost or profit, except on purchase screens.'**
  String get managerSeesCostHelp;

  /// No description provided for @inOtherShops.
  ///
  /// In en, this message translates to:
  /// **'In other branches'**
  String get inOtherShops;

  /// No description provided for @inStockHere.
  ///
  /// In en, this message translates to:
  /// **'In stock there'**
  String get inStockHere;

  /// No description provided for @collectAllDues.
  ///
  /// In en, this message translates to:
  /// **'Take dues from all branches'**
  String get collectAllDues;

  /// No description provided for @collectAllDuesHelp.
  ///
  /// In en, this message translates to:
  /// **'One payment pays this shop\'s due first, then each branch\'s.'**
  String get collectAllDuesHelp;

  /// No description provided for @collectAllDuesDrawer.
  ///
  /// In en, this message translates to:
  /// **'Each shop records its own payment, in its own cash.'**
  String get collectAllDuesDrawer;

  /// No description provided for @moreThanAllDues.
  ///
  /// In en, this message translates to:
  /// **'{amount} is more than all the dues and won\'t be taken'**
  String moreThanAllDues(String amount);

  /// No description provided for @collectedAcross.
  ///
  /// In en, this message translates to:
  /// **'Shops with a payment recorded: {count}'**
  String collectedAcross(String count);

  /// No description provided for @branchClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get branchClosed;

  /// No description provided for @closeBranch.
  ///
  /// In en, this message translates to:
  /// **'Close branch'**
  String get closeBranch;

  /// No description provided for @reopenBranch.
  ///
  /// In en, this message translates to:
  /// **'Open again'**
  String get reopenBranch;

  /// No description provided for @closeBranchTitle.
  ///
  /// In en, this message translates to:
  /// **'Close {name}?'**
  String closeBranchTitle(String name);

  /// No description provided for @reopenBranchTitle.
  ///
  /// In en, this message translates to:
  /// **'Open {name} again?'**
  String reopenBranchTitle(String name);

  /// No description provided for @closeStockLine.
  ///
  /// In en, this message translates to:
  /// **'Stock: {products} products, {quantity} in all'**
  String closeStockLine(String products, String quantity);

  /// No description provided for @closeDuesLine.
  ///
  /// In en, this message translates to:
  /// **'Customers owe: {count}, {amount}'**
  String closeDuesLine(String count, String amount);

  /// No description provided for @closePayablesLine.
  ///
  /// In en, this message translates to:
  /// **'Owed to suppliers: {count}, {amount}'**
  String closePayablesLine(String count, String amount);

  /// No description provided for @closeSendGoodsFirst.
  ///
  /// In en, this message translates to:
  /// **'Better send its goods to another branch first.'**
  String get closeSendGoodsFirst;

  /// No description provided for @closeBranchEffect.
  ///
  /// In en, this message translates to:
  /// **'Its staff can\'t enter once it\'s closed; you can still look. Nothing is deleted.'**
  String get closeBranchEffect;

  /// No description provided for @errStoreClosed.
  ///
  /// In en, this message translates to:
  /// **'This branch is closed.'**
  String get errStoreClosed;

  /// No description provided for @moduleBatch.
  ///
  /// In en, this message translates to:
  /// **'Batch numbers'**
  String get moduleBatch;

  /// No description provided for @moduleBatchDesc.
  ///
  /// In en, this message translates to:
  /// **'Batch number per lot at purchase; the oldest goes first.'**
  String get moduleBatchDesc;

  /// No description provided for @moduleExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expiry dates'**
  String get moduleExpiry;

  /// No description provided for @moduleExpiryDesc.
  ///
  /// In en, this message translates to:
  /// **'Expiry per lot, a Home warning 90 days ahead, and red on expired goods at the till.'**
  String get moduleExpiryDesc;

  /// No description provided for @moduleGeneric.
  ///
  /// In en, this message translates to:
  /// **'Generic names'**
  String get moduleGeneric;

  /// No description provided for @moduleGenericDesc.
  ///
  /// In en, this message translates to:
  /// **'A medicine\'s generic name, searchable, with other brands of the same generic.'**
  String get moduleGenericDesc;

  /// No description provided for @moduleShelf.
  ///
  /// In en, this message translates to:
  /// **'Shelf'**
  String get moduleShelf;

  /// No description provided for @moduleShelfDesc.
  ///
  /// In en, this message translates to:
  /// **'Where it sits (A-3), shown beside the name when selling and searching.'**
  String get moduleShelfDesc;

  /// No description provided for @moduleLoose.
  ///
  /// In en, this message translates to:
  /// **'Loose goods'**
  String get moduleLoose;

  /// No description provided for @moduleLooseDesc.
  ///
  /// In en, this message translates to:
  /// **'Sell by taka, or 250 g / 500 g / 1 kg in one tap.'**
  String get moduleLooseDesc;

  /// No description provided for @moduleQuickSale.
  ///
  /// In en, this message translates to:
  /// **'Quick sale'**
  String get moduleQuickSale;

  /// No description provided for @moduleQuickSaleDesc.
  ///
  /// In en, this message translates to:
  /// **'Buttons for the 3 best sellers on the sale page; long-press to pin.'**
  String get moduleQuickSaleDesc;

  /// No description provided for @moduleDailyPrice.
  ///
  /// In en, this message translates to:
  /// **'Today\'s price'**
  String get moduleDailyPrice;

  /// No description provided for @moduleDailyPriceDesc.
  ///
  /// In en, this message translates to:
  /// **'Set today\'s prices on one page, with yesterday\'s beside each and the history.'**
  String get moduleDailyPriceDesc;

  /// No description provided for @tileExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expiry'**
  String get tileExpiry;

  /// No description provided for @tileGeneric.
  ///
  /// In en, this message translates to:
  /// **'Generic'**
  String get tileGeneric;

  /// No description provided for @expiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Expiring soon ({count})'**
  String expiringSoon(String count);

  /// No description provided for @expiringWithExpired.
  ///
  /// In en, this message translates to:
  /// **'Expiring soon ({count}) · {expired} expired'**
  String expiringWithExpired(String count, String expired);

  /// No description provided for @expiryTitle.
  ///
  /// In en, this message translates to:
  /// **'Expiry'**
  String get expiryTitle;

  /// No description provided for @nothingExpiring.
  ///
  /// In en, this message translates to:
  /// **'Nothing expires in the next 90 days'**
  String get nothingExpiring;

  /// No description provided for @batch.
  ///
  /// In en, this message translates to:
  /// **'Batch'**
  String get batch;

  /// No description provided for @noBatch.
  ///
  /// In en, this message translates to:
  /// **'No batch'**
  String get noBatch;

  /// No description provided for @expiredOn.
  ///
  /// In en, this message translates to:
  /// **'Expired {date}'**
  String expiredOn(String date);

  /// No description provided for @batchesAndExpiry.
  ///
  /// In en, this message translates to:
  /// **'Batches and expiry'**
  String get batchesAndExpiry;

  /// No description provided for @expiryDate.
  ///
  /// In en, this message translates to:
  /// **'Expiry date'**
  String get expiryDate;

  /// No description provided for @expiredWarning.
  ///
  /// In en, this message translates to:
  /// **'Expired: check before selling'**
  String get expiredWarning;

  /// No description provided for @genericName.
  ///
  /// In en, this message translates to:
  /// **'Generic name'**
  String get genericName;

  /// No description provided for @shelf.
  ///
  /// In en, this message translates to:
  /// **'Shelf'**
  String get shelf;

  /// No description provided for @sameGeneric.
  ///
  /// In en, this message translates to:
  /// **'Same generic: {name}'**
  String sameGeneric(String name);

  /// No description provided for @noSameGeneric.
  ///
  /// In en, this message translates to:
  /// **'No other medicine with this generic'**
  String get noSameGeneric;

  /// No description provided for @looseSale.
  ///
  /// In en, this message translates to:
  /// **'Loose'**
  String get looseSale;

  /// No description provided for @byTaka.
  ///
  /// In en, this message translates to:
  /// **'By taka'**
  String get byTaka;

  /// No description provided for @byTakaShort.
  ///
  /// In en, this message translates to:
  /// **'By taka'**
  String get byTakaShort;

  /// No description provided for @looseQtyFor.
  ///
  /// In en, this message translates to:
  /// **'{qty} {unit} at {price}'**
  String looseQtyFor(String qty, String unit, String price);

  /// No description provided for @looseNeedsPrice.
  ///
  /// In en, this message translates to:
  /// **'Set a price first'**
  String get looseNeedsPrice;

  /// No description provided for @dailyPriceTitle.
  ///
  /// In en, this message translates to:
  /// **'Today\'s price'**
  String get dailyPriceTitle;

  /// No description provided for @yesterdayPrice.
  ///
  /// In en, this message translates to:
  /// **'Yesterday {price}'**
  String yesterdayPrice(String price);

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @savePricesCount.
  ///
  /// In en, this message translates to:
  /// **'Save prices ({count})'**
  String savePricesCount(String count);

  /// No description provided for @pricesSaved.
  ///
  /// In en, this message translates to:
  /// **'Prices changed: {count}'**
  String pricesSaved(String count);

  /// No description provided for @priceHistory.
  ///
  /// In en, this message translates to:
  /// **'Price history'**
  String get priceHistory;

  /// No description provided for @noPriceChanges.
  ///
  /// In en, this message translates to:
  /// **'No changes yet'**
  String get noPriceChanges;

  /// No description provided for @moduleChallan.
  ///
  /// In en, this message translates to:
  /// **'Delivery challan'**
  String get moduleChallan;

  /// No description provided for @moduleChallanDesc.
  ///
  /// In en, this message translates to:
  /// **'A challan for a memo\'s goods (vehicle, driver, address, no prices), and the lorry fare.'**
  String get moduleChallanDesc;

  /// No description provided for @moduleSiteDue.
  ///
  /// In en, this message translates to:
  /// **'Customer sites'**
  String get moduleSiteDue;

  /// No description provided for @moduleSiteDueDesc.
  ///
  /// In en, this message translates to:
  /// **'A customer\'s building sites on memos and payments; dues and statements by site.'**
  String get moduleSiteDueDesc;

  /// No description provided for @moduleEmi.
  ///
  /// In en, this message translates to:
  /// **'Installments'**
  String get moduleEmi;

  /// No description provided for @moduleEmiDesc.
  ///
  /// In en, this message translates to:
  /// **'Sell on daily, weekly or monthly installments: down payment, extra price, reminders, late ones first.'**
  String get moduleEmiDesc;

  /// No description provided for @moduleBarcodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Barcode labels'**
  String get moduleBarcodeLabel;

  /// No description provided for @moduleBarcodeLabelDesc.
  ///
  /// In en, this message translates to:
  /// **'Print price labels with a barcode on an A4 sheet or a Bluetooth printer.'**
  String get moduleBarcodeLabelDesc;

  /// No description provided for @tileChallan.
  ///
  /// In en, this message translates to:
  /// **'Challan'**
  String get tileChallan;

  /// No description provided for @deliveryChallan.
  ///
  /// In en, this message translates to:
  /// **'Delivery challan'**
  String get deliveryChallan;

  /// No description provided for @vehicleNumber.
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get vehicleNumber;

  /// No description provided for @driverName.
  ///
  /// In en, this message translates to:
  /// **'Driver'**
  String get driverName;

  /// No description provided for @driverPhone.
  ///
  /// In en, this message translates to:
  /// **'Driver\'s phone'**
  String get driverPhone;

  /// No description provided for @deliveryAddress.
  ///
  /// In en, this message translates to:
  /// **'Delivery address'**
  String get deliveryAddress;

  /// No description provided for @lorryFare.
  ///
  /// In en, this message translates to:
  /// **'Lorry fare'**
  String get lorryFare;

  /// No description provided for @farePaidByCustomer.
  ///
  /// In en, this message translates to:
  /// **'Customer pays (on the memo)'**
  String get farePaidByCustomer;

  /// No description provided for @farePaidByShop.
  ///
  /// In en, this message translates to:
  /// **'Shop\'s expense'**
  String get farePaidByShop;

  /// No description provided for @fareRecorded.
  ///
  /// In en, this message translates to:
  /// **'Fare {amount}: {who}'**
  String fareRecorded(String amount, String who);

  /// No description provided for @challanSaved.
  ///
  /// In en, this message translates to:
  /// **'Challan saved'**
  String get challanSaved;

  /// No description provided for @serviceChargeLine.
  ///
  /// In en, this message translates to:
  /// **'Installment service charge'**
  String get serviceChargeLine;

  /// No description provided for @site.
  ///
  /// In en, this message translates to:
  /// **'Site'**
  String get site;

  /// No description provided for @sites.
  ///
  /// In en, this message translates to:
  /// **'Sites'**
  String get sites;

  /// No description provided for @newSite.
  ///
  /// In en, this message translates to:
  /// **'New site'**
  String get newSite;

  /// No description provided for @siteName.
  ///
  /// In en, this message translates to:
  /// **'Site name'**
  String get siteName;

  /// No description provided for @noSites.
  ///
  /// In en, this message translates to:
  /// **'No sites yet'**
  String get noSites;

  /// No description provided for @siteMemos.
  ///
  /// In en, this message translates to:
  /// **'Memos: {count} · {amount}'**
  String siteMemos(String count, String amount);

  /// No description provided for @noSiteMemos.
  ///
  /// In en, this message translates to:
  /// **'No memos for this site yet'**
  String get noSiteMemos;

  /// No description provided for @onInstallments.
  ///
  /// In en, this message translates to:
  /// **'On installments'**
  String get onInstallments;

  /// No description provided for @downPayment.
  ///
  /// In en, this message translates to:
  /// **'Down payment'**
  String get downPayment;

  /// No description provided for @installmentMonths.
  ///
  /// In en, this message translates to:
  /// **'How many installments'**
  String get installmentMonths;

  /// No description provided for @firstInstallment.
  ///
  /// In en, this message translates to:
  /// **'First: {date}'**
  String firstInstallment(String date);

  /// No description provided for @serviceChargeOptional.
  ///
  /// In en, this message translates to:
  /// **'Extra on installments (optional)'**
  String get serviceChargeOptional;

  /// No description provided for @startInstallments.
  ///
  /// In en, this message translates to:
  /// **'Start installments'**
  String get startInstallments;

  /// No description provided for @installmentsStarted.
  ///
  /// In en, this message translates to:
  /// **'Installments started'**
  String get installmentsStarted;

  /// No description provided for @warnNoNid.
  ///
  /// In en, this message translates to:
  /// **'The customer has no NID number'**
  String get warnNoNid;

  /// No description provided for @warnNoGuarantor.
  ///
  /// In en, this message translates to:
  /// **'No guarantor'**
  String get warnNoGuarantor;

  /// No description provided for @installments.
  ///
  /// In en, this message translates to:
  /// **'Installments'**
  String get installments;

  /// No description provided for @noInstallments.
  ///
  /// In en, this message translates to:
  /// **'No sales on installments'**
  String get noInstallments;

  /// No description provided for @installmentProgress.
  ///
  /// In en, this message translates to:
  /// **'{paid}/{months} paid · {monthly}'**
  String installmentProgress(String paid, String months, String monthly);

  /// No description provided for @lateAmount.
  ///
  /// In en, this message translates to:
  /// **'{amount} late'**
  String lateAmount(String amount);

  /// No description provided for @nextOn.
  ///
  /// In en, this message translates to:
  /// **'Next {date}'**
  String nextOn(String date);

  /// No description provided for @installmentLeft.
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String installmentLeft(String amount);

  /// No description provided for @takeInstallment.
  ///
  /// In en, this message translates to:
  /// **'Take installment'**
  String get takeInstallment;

  /// No description provided for @installmentTaken.
  ///
  /// In en, this message translates to:
  /// **'Installment received'**
  String get installmentTaken;

  /// No description provided for @labelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Barcode labels'**
  String get labelsTitle;

  /// No description provided for @labelsHelp.
  ///
  /// In en, this message translates to:
  /// **'Labels to print wait here, from everyone\'s phone in the shop. Printed together, many products fill a sheet and no paper is wasted.'**
  String get labelsHelp;

  /// No description provided for @labelsAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add a product'**
  String get labelsAddItem;

  /// No description provided for @labelsPickItems.
  ///
  /// In en, this message translates to:
  /// **'Tick the products'**
  String get labelsPickItems;

  /// No description provided for @labelsAddItems.
  ///
  /// In en, this message translates to:
  /// **'Add products ({count})'**
  String labelsAddItems(String count);

  /// No description provided for @labelsFromPurchase.
  ///
  /// In en, this message translates to:
  /// **'From a purchase'**
  String get labelsFromPurchase;

  /// No description provided for @labelsTyped.
  ///
  /// In en, this message translates to:
  /// **'Type one'**
  String get labelsTyped;

  /// No description provided for @labelsTypedHelp.
  ///
  /// In en, this message translates to:
  /// **'For something that is not in your product list'**
  String get labelsTypedHelp;

  /// No description provided for @labelsCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for a new barcode'**
  String get labelsCodeHint;

  /// No description provided for @labelsCodeBad.
  ///
  /// In en, this message translates to:
  /// **'English letters and digits only, up to 40'**
  String get labelsCodeBad;

  /// No description provided for @labelsHowMany.
  ///
  /// In en, this message translates to:
  /// **'How many labels'**
  String get labelsHowMany;

  /// No description provided for @labelForEach.
  ///
  /// In en, this message translates to:
  /// **'Each {unit}'**
  String labelForEach(String unit);

  /// No description provided for @labelsAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to labels ({count})'**
  String labelsAdd(String count);

  /// No description provided for @labelsAdded.
  ///
  /// In en, this message translates to:
  /// **'{count} labels are waiting to be printed'**
  String labelsAdded(String count);

  /// No description provided for @labelsOpen.
  ///
  /// In en, this message translates to:
  /// **'See'**
  String get labelsOpen;

  /// No description provided for @labelsPrintNow.
  ///
  /// In en, this message translates to:
  /// **'Print now'**
  String get labelsPrintNow;

  /// No description provided for @labelsAddHelp.
  ///
  /// In en, this message translates to:
  /// **'Keep them and print all products together later, so no paper is wasted.'**
  String get labelsAddHelp;

  /// No description provided for @labelsNoPurchase.
  ///
  /// In en, this message translates to:
  /// **'No purchased goods to label'**
  String get labelsNoPurchase;

  /// No description provided for @labelsNoCode.
  ///
  /// In en, this message translates to:
  /// **'No barcode yet'**
  String get labelsNoCode;

  /// No description provided for @labelsCodeTooLong.
  ///
  /// In en, this message translates to:
  /// **'May not scan at this size; pick a bigger label'**
  String get labelsCodeTooLong;

  /// No description provided for @labelsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No labels waiting'**
  String get labelsEmpty;

  /// No description provided for @labelsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add a product, or send them here after buying goods.'**
  String get labelsEmptyBody;

  /// No description provided for @labelsEmptyList.
  ///
  /// In en, this message translates to:
  /// **'Empty the list'**
  String get labelsEmptyList;

  /// No description provided for @labelsEmptyConfirm.
  ///
  /// In en, this message translates to:
  /// **'Every waiting label goes, on everyone\'s phone. The products stay as they are.'**
  String get labelsEmptyConfirm;

  /// No description provided for @labelsPrintedTitle.
  ///
  /// In en, this message translates to:
  /// **'Did they print well?'**
  String get labelsPrintedTitle;

  /// No description provided for @labelsPrintedBody.
  ///
  /// In en, this message translates to:
  /// **'If so, take them off the list. If not, leave them and print again.'**
  String get labelsPrintedBody;

  /// No description provided for @labelsPaperSection.
  ///
  /// In en, this message translates to:
  /// **'Label paper'**
  String get labelsPaperSection;

  /// No description provided for @labelsPaper.
  ///
  /// In en, this message translates to:
  /// **'Label size'**
  String get labelsPaper;

  /// No description provided for @labelsPaperA4.
  ///
  /// In en, this message translates to:
  /// **'A4, {count} to a page'**
  String labelsPaperA4(String count);

  /// No description provided for @labelsPaperA4Small.
  ///
  /// In en, this message translates to:
  /// **'A4, {count} to a page (small)'**
  String labelsPaperA4Small(String count);

  /// No description provided for @labelsPaperCustom.
  ///
  /// In en, this message translates to:
  /// **'A4, your own grid'**
  String get labelsPaperCustom;

  /// No description provided for @labelsPaperRoll.
  ///
  /// In en, this message translates to:
  /// **'Label printer roll, {size} mm'**
  String labelsPaperRoll(String size);

  /// No description provided for @labelsColumns.
  ///
  /// In en, this message translates to:
  /// **'Across'**
  String get labelsColumns;

  /// No description provided for @labelsRows.
  ///
  /// In en, this message translates to:
  /// **'Down'**
  String get labelsRows;

  /// No description provided for @labelsCutLines.
  ///
  /// In en, this message translates to:
  /// **'Lines to cut along'**
  String get labelsCutLines;

  /// No description provided for @labelsFrom.
  ///
  /// In en, this message translates to:
  /// **'Start at place number'**
  String get labelsFrom;

  /// No description provided for @labelsShows.
  ///
  /// In en, this message translates to:
  /// **'What a label shows'**
  String get labelsShows;

  /// No description provided for @labelsShowShop.
  ///
  /// In en, this message translates to:
  /// **'Shop name'**
  String get labelsShowShop;

  /// No description provided for @labelsShowName.
  ///
  /// In en, this message translates to:
  /// **'Product name'**
  String get labelsShowName;

  /// No description provided for @labelsShowVariant.
  ///
  /// In en, this message translates to:
  /// **'Size and colour'**
  String get labelsShowVariant;

  /// No description provided for @labelsShowPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get labelsShowPrice;

  /// No description provided for @labelsShowNumber.
  ///
  /// In en, this message translates to:
  /// **'Number under the barcode'**
  String get labelsShowNumber;

  /// No description provided for @labelsShowDate.
  ///
  /// In en, this message translates to:
  /// **'Date the goods came in'**
  String get labelsShowDate;

  /// No description provided for @labelsTotal.
  ///
  /// In en, this message translates to:
  /// **'{count} labels'**
  String labelsTotal(String count);

  /// No description provided for @labelsPages.
  ///
  /// In en, this message translates to:
  /// **'Pages: {count}'**
  String labelsPages(String count);

  /// No description provided for @labelsPlacesEmpty.
  ///
  /// In en, this message translates to:
  /// **'{count} places empty'**
  String labelsPlacesEmpty(String count);

  /// No description provided for @labelsNoneEmpty.
  ///
  /// In en, this message translates to:
  /// **'no place empty'**
  String get labelsNoneEmpty;

  /// No description provided for @labelsFillPage.
  ///
  /// In en, this message translates to:
  /// **'Fill the page'**
  String get labelsFillPage;

  /// No description provided for @labelsPdf.
  ///
  /// In en, this message translates to:
  /// **'Get the PDF'**
  String get labelsPdf;

  /// No description provided for @labelsPreview.
  ///
  /// In en, this message translates to:
  /// **'The sheet as it will print'**
  String get labelsPreview;

  /// No description provided for @helpLabelsPaper.
  ///
  /// In en, this message translates to:
  /// **'How many labels go on a page: 24 are big, 65 small. With ready-cut stickers, pick the number your sheet has.'**
  String get helpLabelsPaper;

  /// No description provided for @helpLabelsCutLines.
  ///
  /// In en, this message translates to:
  /// **'Light dashed lines round each label to cut along. Turn off on ready-cut stickers.'**
  String get helpLabelsCutLines;

  /// No description provided for @helpLabelsFrom.
  ///
  /// In en, this message translates to:
  /// **'If the first stickers of the sheet are used, give the number of the first free place, counting left to right.'**
  String get helpLabelsFrom;

  /// No description provided for @helpLabelsShowDate.
  ///
  /// In en, this message translates to:
  /// **'Tells from the label when the goods came in, so older stock can be sold first.'**
  String get helpLabelsShowDate;

  /// No description provided for @helpLabelsShowNumber.
  ///
  /// In en, this message translates to:
  /// **'Without a scanner the product can be found by typing this number.'**
  String get helpLabelsShowNumber;

  /// No description provided for @labelsBluetooth.
  ///
  /// In en, this message translates to:
  /// **'Label printer'**
  String get labelsBluetooth;

  /// No description provided for @smsReminder.
  ///
  /// In en, this message translates to:
  /// **'SMS'**
  String get smsReminder;

  /// No description provided for @setupStepItems.
  ///
  /// In en, this message translates to:
  /// **'Add your products'**
  String get setupStepItems;

  /// No description provided for @setupStepSale.
  ///
  /// In en, this message translates to:
  /// **'Make the first sale'**
  String get setupStepSale;

  /// No description provided for @setupStepStaff.
  ///
  /// In en, this message translates to:
  /// **'Add a staff member'**
  String get setupStepStaff;

  /// No description provided for @setupStepPrinter.
  ///
  /// In en, this message translates to:
  /// **'Connect a printer'**
  String get setupStepPrinter;

  /// No description provided for @setupStepCredit.
  ///
  /// In en, this message translates to:
  /// **'Sell on credit once'**
  String get setupStepCredit;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @tipPresets.
  ///
  /// In en, this message translates to:
  /// **'Tick what your shop sells; set prices and stock later on each product.'**
  String get tipPresets;

  /// No description provided for @tipItemForm.
  ///
  /// In en, this message translates to:
  /// **'Only the name and the selling price are a must; stock and the rest can come later.'**
  String get tipItemForm;

  /// No description provided for @tipPurchaseForm.
  ///
  /// In en, this message translates to:
  /// **'Pick the supplier, add what came in; stock goes up when you save.'**
  String get tipPurchaseForm;

  /// No description provided for @tipPaymentForm.
  ///
  /// In en, this message translates to:
  /// **'Pick the customer and the amount; it comes off their due.'**
  String get tipPaymentForm;

  /// No description provided for @tipExpenseForm.
  ///
  /// In en, this message translates to:
  /// **'Rent, bills, tea: every taka spent here keeps the profit true.'**
  String get tipExpenseForm;

  /// No description provided for @tipPos.
  ///
  /// In en, this message translates to:
  /// **'Type a name or scan a barcode, then take the money and save.'**
  String get tipPos;

  /// No description provided for @tipItems.
  ///
  /// In en, this message translates to:
  /// **'Tap a product for its stock and history; + adds a new one.'**
  String get tipItems;

  /// No description provided for @tipSales.
  ///
  /// In en, this message translates to:
  /// **'Every memo is here; tap one to print, share or take a return.'**
  String get tipSales;

  /// No description provided for @tipParties.
  ///
  /// In en, this message translates to:
  /// **'Customers and suppliers with what each owes; tap to take money.'**
  String get tipParties;

  /// No description provided for @tipPurchases.
  ///
  /// In en, this message translates to:
  /// **'Stock you bought; record each delivery so stock stays right.'**
  String get tipPurchases;

  /// No description provided for @tipExpenses.
  ///
  /// In en, this message translates to:
  /// **'Money spent on the shop, by day and kind.'**
  String get tipExpenses;

  /// No description provided for @tipReports.
  ///
  /// In en, this message translates to:
  /// **'Sales, profit and dues for any day or month.'**
  String get tipReports;

  /// No description provided for @tipPayments.
  ///
  /// In en, this message translates to:
  /// **'Money taken from customers and paid to suppliers.'**
  String get tipPayments;

  /// No description provided for @tipCashClose.
  ///
  /// In en, this message translates to:
  /// **'Count the drawer at day\'s end; the app shows what should be there.'**
  String get tipCashClose;

  /// No description provided for @presetTitle.
  ///
  /// In en, this message translates to:
  /// **'Ready-made list'**
  String get presetTitle;

  /// No description provided for @presetHint.
  ///
  /// In en, this message translates to:
  /// **'Popular products for your kind of shop. Tick to add; prices and stock you set later.'**
  String get presetHint;

  /// No description provided for @presetFromList.
  ///
  /// In en, this message translates to:
  /// **'Add from ready-made list'**
  String get presetFromList;

  /// No description provided for @presetAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'Already in your products'**
  String get presetAlreadyAdded;

  /// No description provided for @presetAddCount.
  ///
  /// In en, this message translates to:
  /// **'Add products ({count})'**
  String presetAddCount(String count);

  /// No description provided for @presetAdded.
  ///
  /// In en, this message translates to:
  /// **'Products added: {count}. Set their prices next.'**
  String presetAdded(String count);

  /// No description provided for @tickAll.
  ///
  /// In en, this message translates to:
  /// **'Tick all'**
  String get tickAll;

  /// No description provided for @voiceSearch.
  ///
  /// In en, this message translates to:
  /// **'Search by voice'**
  String get voiceSearch;

  /// No description provided for @voiceSpeakNow.
  ///
  /// In en, this message translates to:
  /// **'Speak now…'**
  String get voiceSpeakNow;

  /// No description provided for @voiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice search isn\'t available on this phone'**
  String get voiceUnavailable;

  /// No description provided for @voiceNotHeard.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t hear you. Check that the app may use the microphone, then try again.'**
  String get voiceNotHeard;

  /// No description provided for @voiceTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get voiceTryAgain;

  /// No description provided for @loginNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get loginNext;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @enterPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get enterPasswordTitle;

  /// No description provided for @signInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInButton;

  /// No description provided for @useCodeInstead.
  ///
  /// In en, this message translates to:
  /// **'Sign in with a code instead'**
  String get useCodeInstead;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @errWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong password'**
  String get errWrongPassword;

  /// No description provided for @errPasswordLocked.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong passwords. Sign in with a code, or try again in 15 minutes.'**
  String get errPasswordLocked;

  /// No description provided for @passwordMin8.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters'**
  String get passwordMin8;

  /// No description provided for @newPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPasswordLabel;

  /// No description provided for @currentPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get currentPasswordLabel;

  /// No description provided for @enterCurrentPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your current password'**
  String get enterCurrentPassword;

  /// No description provided for @setPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Set a password'**
  String get setPasswordTitle;

  /// No description provided for @setPasswordBody.
  ///
  /// In en, this message translates to:
  /// **'Next time you can sign in with it, without waiting for a code.'**
  String get setPasswordBody;

  /// No description provided for @changePasswordBody.
  ///
  /// In en, this message translates to:
  /// **'Changing it signs you out on every other phone.'**
  String get changePasswordBody;

  /// No description provided for @setPasswordLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get setPasswordLater;

  /// No description provided for @changePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePasswordTitle;

  /// No description provided for @passwordSaved.
  ///
  /// In en, this message translates to:
  /// **'Password saved'**
  String get passwordSaved;

  /// No description provided for @passwordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed. Other phones were signed out.'**
  String get passwordChanged;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Set a new password'**
  String get resetPasswordTitle;

  /// No description provided for @resetCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get resetCodeLabel;

  /// No description provided for @resetAndSignIn.
  ///
  /// In en, this message translates to:
  /// **'Save and sign in'**
  String get resetAndSignIn;

  /// No description provided for @passwordNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get passwordNotSet;

  /// No description provided for @passwordIsSet.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get passwordIsSet;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @sharePartiesTitle.
  ///
  /// In en, this message translates to:
  /// **'Customers and suppliers'**
  String get sharePartiesTitle;

  /// No description provided for @sharePartiesHelp.
  ///
  /// In en, this message translates to:
  /// **'One list across the shops. Dues stay with the shop that sold or bought.'**
  String get sharePartiesHelp;

  /// No description provided for @shareWithAll.
  ///
  /// In en, this message translates to:
  /// **'All branches'**
  String get shareWithAll;

  /// No description provided for @shareWithMain.
  ///
  /// In en, this message translates to:
  /// **'Main store only'**
  String get shareWithMain;

  /// No description provided for @shareOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get shareOff;

  /// No description provided for @featureSharedParties.
  ///
  /// In en, this message translates to:
  /// **'Other branches\' customers and suppliers'**
  String get featureSharedParties;

  /// No description provided for @featureSharedPartiesHint.
  ///
  /// In en, this message translates to:
  /// **'People added in another shop of the group'**
  String get featureSharedPartiesHint;

  /// No description provided for @rolePermTradeOnCredit.
  ///
  /// In en, this message translates to:
  /// **'Sell and buy on credit'**
  String get rolePermTradeOnCredit;

  /// No description provided for @rolePermEditNamePhone.
  ///
  /// In en, this message translates to:
  /// **'Change name and phone'**
  String get rolePermEditNamePhone;

  /// No description provided for @feedback.
  ///
  /// In en, this message translates to:
  /// **'Report a problem or idea'**
  String get feedback;

  /// No description provided for @feedbackHint.
  ///
  /// In en, this message translates to:
  /// **'Something wrong, or something you need'**
  String get feedbackHint;

  /// No description provided for @feedbackTypeBug.
  ///
  /// In en, this message translates to:
  /// **'Problem'**
  String get feedbackTypeBug;

  /// No description provided for @feedbackTypeFeature.
  ///
  /// In en, this message translates to:
  /// **'Want something new'**
  String get feedbackTypeFeature;

  /// No description provided for @feedbackTypeOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get feedbackTypeOther;

  /// No description provided for @feedbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get feedbackTitle;

  /// No description provided for @feedbackTitleHint.
  ///
  /// In en, this message translates to:
  /// **'In one line: what happened, or what you want'**
  String get feedbackTitleHint;

  /// No description provided for @feedbackDescription.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get feedbackDescription;

  /// No description provided for @feedbackDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'What were you doing, what should have happened, and what happened instead?'**
  String get feedbackDescriptionHint;

  /// No description provided for @feedbackPhotos.
  ///
  /// In en, this message translates to:
  /// **'Screenshots (up to 3)'**
  String get feedbackPhotos;

  /// No description provided for @feedbackWhatGoes.
  ///
  /// In en, this message translates to:
  /// **'Your name, phone number and the app\'s details go with it, so we can find the problem.'**
  String get feedbackWhatGoes;

  /// No description provided for @feedbackSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get feedbackSend;

  /// No description provided for @feedbackSent.
  ///
  /// In en, this message translates to:
  /// **'Sent, thank you. Number #{number}'**
  String feedbackSent(String number);

  /// No description provided for @feedbackTitleTooShort.
  ///
  /// In en, this message translates to:
  /// **'Write at least 5 letters'**
  String get feedbackTitleTooShort;

  /// No description provided for @feedbackNeedsInternet.
  ///
  /// In en, this message translates to:
  /// **'Sending needs the internet. What you wrote stays here; send it when you are online.'**
  String get feedbackNeedsInternet;

  /// No description provided for @errFeedbackOff.
  ///
  /// In en, this message translates to:
  /// **'Reports can\'t be sent right now. Try again later.'**
  String get errFeedbackOff;

  /// No description provided for @addMoreItems.
  ///
  /// In en, this message translates to:
  /// **'Add more items'**
  String get addMoreItems;

  /// No description provided for @duplicateItem.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicateItem;

  /// No description provided for @copyOfName.
  ///
  /// In en, this message translates to:
  /// **'{name} (copy)'**
  String copyOfName(String name);

  /// No description provided for @copiedValue.
  ///
  /// In en, this message translates to:
  /// **'Copied: {value}'**
  String copiedValue(String value);

  /// No description provided for @advanceAvailable.
  ///
  /// In en, this message translates to:
  /// **'Advance on account: {amount}'**
  String advanceAvailable(String amount);

  /// No description provided for @payFromAdvance.
  ///
  /// In en, this message translates to:
  /// **'Pay this bill from the advance'**
  String get payFromAdvance;

  /// No description provided for @fromAdvanceHelp.
  ///
  /// In en, this message translates to:
  /// **'{used} comes off the advance, {left} stays'**
  String fromAdvanceHelp(String used, String left);

  /// No description provided for @errNotEnoughAdvance.
  ///
  /// In en, this message translates to:
  /// **'Only {amount} of the advance can be used now. Try again.'**
  String errNotEnoughAdvance(String amount);

  /// No description provided for @goodNoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get goodNoon;

  /// No description provided for @goodNight.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get goodNight;

  /// No description provided for @halfAmount.
  ///
  /// In en, this message translates to:
  /// **'Half'**
  String get halfAmount;

  /// No description provided for @voiceInputSetting.
  ///
  /// In en, this message translates to:
  /// **'Voice input'**
  String get voiceInputSetting;

  /// No description provided for @voiceInputSettingHint.
  ///
  /// In en, this message translates to:
  /// **'Show the mic on search and name boxes'**
  String get voiceInputSettingHint;

  /// No description provided for @sameItemTitle.
  ///
  /// In en, this message translates to:
  /// **'This item is already in your Items'**
  String get sameItemTitle;

  /// No description provided for @sameItemHelp.
  ///
  /// In en, this message translates to:
  /// **'Use it instead of a new one, so its stock and sales stay in one place.'**
  String get sameItemHelp;

  /// No description provided for @useThisItem.
  ///
  /// In en, this message translates to:
  /// **'Use this item'**
  String get useThisItem;

  /// No description provided for @createAnyway.
  ///
  /// In en, this message translates to:
  /// **'Create a new one anyway'**
  String get createAnyway;

  /// No description provided for @newItemQuickSave.
  ///
  /// In en, this message translates to:
  /// **'New item. Add its cost and it is saved to your Items too'**
  String get newItemQuickSave;

  /// No description provided for @saveAndAddToCart.
  ///
  /// In en, this message translates to:
  /// **'Save and add to cart'**
  String get saveAndAddToCart;

  /// No description provided for @saveWithMoreDetails.
  ///
  /// In en, this message translates to:
  /// **'Save with more details'**
  String get saveWithMoreDetails;

  /// No description provided for @pressBackAgainToLeave.
  ///
  /// In en, this message translates to:
  /// **'Press back again to leave'**
  String get pressBackAgainToLeave;

  /// No description provided for @invoiceFormatRemembered.
  ///
  /// In en, this message translates to:
  /// **'This phone will use {format} from now on. Change it in App settings → Invoice format.'**
  String invoiceFormatRemembered(String format);

  /// No description provided for @memoDesign.
  ///
  /// In en, this message translates to:
  /// **'Memo design'**
  String get memoDesign;

  /// No description provided for @memoDesignHelp.
  ///
  /// In en, this message translates to:
  /// **'How the memo looks on A5 and A4 paper. A receipt printer always prints the receipt.'**
  String get memoDesignHelp;

  /// No description provided for @memoDesignRecommended.
  ///
  /// In en, this message translates to:
  /// **'For your kind of shop'**
  String get memoDesignRecommended;

  /// No description provided for @memoDesignOffline.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to see the other designs.'**
  String get memoDesignOffline;

  /// No description provided for @memoPreview.
  ///
  /// In en, this message translates to:
  /// **'See the memo'**
  String get memoPreview;

  /// No description provided for @memoPreviewHelp.
  ///
  /// In en, this message translates to:
  /// **'A sample sale with your settings as they are now, saved or not.'**
  String get memoPreviewHelp;

  /// No description provided for @memoPreviewCustomer.
  ///
  /// In en, this message translates to:
  /// **'Karim Mia'**
  String get memoPreviewCustomer;

  /// No description provided for @memoPreviewAddress.
  ///
  /// In en, this message translates to:
  /// **'Station Road'**
  String get memoPreviewAddress;

  /// No description provided for @memoPreviewItem1.
  ///
  /// In en, this message translates to:
  /// **'Samsung Galaxy A15 (8/256)'**
  String get memoPreviewItem1;

  /// No description provided for @memoPreviewItem2.
  ///
  /// In en, this message translates to:
  /// **'33W charger'**
  String get memoPreviewItem2;

  /// No description provided for @memoPreviewItem3.
  ///
  /// In en, this message translates to:
  /// **'Ceiling fan 56\"'**
  String get memoPreviewItem3;

  /// No description provided for @memoPreviewWarranty.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get memoPreviewWarranty;

  /// No description provided for @memoLanguage.
  ///
  /// In en, this message translates to:
  /// **'Memo language'**
  String get memoLanguage;

  /// No description provided for @memoLanguageApp.
  ///
  /// In en, this message translates to:
  /// **'The printing phone\'s app language'**
  String get memoLanguageApp;

  /// No description provided for @memoLanguageHelp.
  ///
  /// In en, this message translates to:
  /// **'Only the memo\'s own words, dates and amounts change. Names, products and numbers print as they were typed.'**
  String get memoLanguageHelp;

  /// No description provided for @memoInk.
  ///
  /// In en, this message translates to:
  /// **'Ink colour'**
  String get memoInk;

  /// No description provided for @memoInkTemplate.
  ///
  /// In en, this message translates to:
  /// **'The design\'s own'**
  String get memoInkTemplate;

  /// No description provided for @memoInkCustom.
  ///
  /// In en, this message translates to:
  /// **'Own colour code'**
  String get memoInkCustom;

  /// No description provided for @memoInkInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use a colour code like #1D4F91'**
  String get memoInkInvalid;

  /// No description provided for @memoInkHelp.
  ///
  /// In en, this message translates to:
  /// **'A dark ink prints well on black-and-white printers too.'**
  String get memoInkHelp;

  /// No description provided for @memoHeaderSection.
  ///
  /// In en, this message translates to:
  /// **'Memo heading'**
  String get memoHeaderSection;

  /// No description provided for @memoHeaderHelp.
  ///
  /// In en, this message translates to:
  /// **'What prints above the items. A box left empty prints nothing.'**
  String get memoHeaderHelp;

  /// No description provided for @memoTopLine.
  ///
  /// In en, this message translates to:
  /// **'Line above the name'**
  String get memoTopLine;

  /// No description provided for @memoTopLineHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Bismillahir Rahmanir Rahim'**
  String get memoTopLineHint;

  /// No description provided for @memoProprietor.
  ///
  /// In en, this message translates to:
  /// **'Proprietor'**
  String get memoProprietor;

  /// No description provided for @memoTagline.
  ///
  /// In en, this message translates to:
  /// **'What the shop sells'**
  String get memoTagline;

  /// No description provided for @memoTaglineHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. TV, fridge, AC and all electric goods'**
  String get memoTaglineHint;

  /// No description provided for @memoLineBreakHelp.
  ///
  /// In en, this message translates to:
  /// **'Press Enter in these two boxes where the memo should start a new line.'**
  String get memoLineBreakHelp;

  /// No description provided for @memoHeadFirst.
  ///
  /// In en, this message translates to:
  /// **'Which goes on top'**
  String get memoHeadFirst;

  /// No description provided for @memoGoods.
  ///
  /// In en, this message translates to:
  /// **'What you sell, in pictures'**
  String get memoGoods;

  /// No description provided for @memoGoodsHelp.
  ///
  /// In en, this message translates to:
  /// **'Small pictures with names, printed in one row under your name and address, in the memo\'s own ink. Change a name, or drag by the arrows on the right to reorder. Not printed on a receipt printer.'**
  String get memoGoodsHelp;

  /// No description provided for @memoGoodsPick.
  ///
  /// In en, this message translates to:
  /// **'Choose pictures'**
  String get memoGoodsPick;

  /// No description provided for @memoGoodsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max}'**
  String memoGoodsCount(String count, String max);

  /// No description provided for @memoGoodsFull.
  ///
  /// In en, this message translates to:
  /// **'You can have up to {max}. Take one off to add another.'**
  String memoGoodsFull(String max);

  /// No description provided for @memoGoodsNone.
  ///
  /// In en, this message translates to:
  /// **'No picture by that name'**
  String get memoGoodsNone;

  /// No description provided for @memoPhones.
  ///
  /// In en, this message translates to:
  /// **'Numbers on the memo'**
  String get memoPhones;

  /// No description provided for @memoPhonesHelp.
  ///
  /// In en, this message translates to:
  /// **'Tick what each number has; its logos print beside it.'**
  String get memoPhonesHelp;

  /// No description provided for @memoAddPhone.
  ///
  /// In en, this message translates to:
  /// **'Add a number'**
  String get memoAddPhone;

  /// No description provided for @memoFacebook.
  ///
  /// In en, this message translates to:
  /// **'Facebook page'**
  String get memoFacebook;

  /// No description provided for @memoFacebookHint.
  ///
  /// In en, this message translates to:
  /// **'facebook.com/yourshop'**
  String get memoFacebookHint;

  /// No description provided for @memoWebsite.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get memoWebsite;

  /// No description provided for @showContactIconsLabel.
  ///
  /// In en, this message translates to:
  /// **'Logos beside the numbers'**
  String get showContactIconsLabel;

  /// No description provided for @showVerifyQrLabel.
  ///
  /// In en, this message translates to:
  /// **'QR to check the memo'**
  String get showVerifyQrLabel;

  /// No description provided for @showVerifyQrHelp.
  ///
  /// In en, this message translates to:
  /// **'The customer scans it to see the memo is real.'**
  String get showVerifyQrHelp;

  /// No description provided for @showPaidStampHelp.
  ///
  /// In en, this message translates to:
  /// **'A light watermark behind the new designs.'**
  String get showPaidStampHelp;

  /// No description provided for @adminTemplates.
  ///
  /// In en, this message translates to:
  /// **'Memo templates'**
  String get adminTemplates;

  /// No description provided for @adminTemplatesHelp.
  ///
  /// In en, this message translates to:
  /// **'Designs shops can pick, by kind of shop'**
  String get adminTemplatesHelp;

  /// No description provided for @adminTemplateUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload a template'**
  String get adminTemplateUpload;

  /// No description provided for @adminTemplateBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'Built in'**
  String get adminTemplateBuiltIn;

  /// No description provided for @adminTemplateUploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded'**
  String get adminTemplateUploaded;

  /// No description provided for @adminTemplateHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get adminTemplateHidden;

  /// No description provided for @adminTemplateStoresUsing.
  ///
  /// In en, this message translates to:
  /// **'{count} shops use it'**
  String adminTemplateStoresUsing(String count);

  /// No description provided for @adminTemplateShopTypes.
  ///
  /// In en, this message translates to:
  /// **'Kinds of shop that see it'**
  String get adminTemplateShopTypes;

  /// No description provided for @adminTemplateDefaultFor.
  ///
  /// In en, this message translates to:
  /// **'New shops of these kinds start with it'**
  String get adminTemplateDefaultFor;

  /// No description provided for @adminTemplateDefaultHelp.
  ///
  /// In en, this message translates to:
  /// **'Each kind has one; ticking it here takes it from the other template. Shops that exist keep their design.'**
  String get adminTemplateDefaultHelp;

  /// No description provided for @adminTemplateHide.
  ///
  /// In en, this message translates to:
  /// **'Hide from shops'**
  String get adminTemplateHide;

  /// No description provided for @adminTemplateHideHelp.
  ///
  /// In en, this message translates to:
  /// **'Not offered any more; shops already using it keep it.'**
  String get adminTemplateHideHelp;

  /// No description provided for @adminTemplateFile.
  ///
  /// In en, this message translates to:
  /// **'Template file'**
  String get adminTemplateFile;

  /// No description provided for @adminTemplateFileHelp.
  ///
  /// In en, this message translates to:
  /// **'Paste the file\'s text. The format: docs/mobile-api/INVOICE_TEMPLATES.md in the server.'**
  String get adminTemplateFileHelp;

  /// No description provided for @adminTemplatePaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get adminTemplatePaste;

  /// No description provided for @adminTemplateCheck.
  ///
  /// In en, this message translates to:
  /// **'Check and preview'**
  String get adminTemplateCheck;

  /// No description provided for @adminTemplateNotJson.
  ///
  /// In en, this message translates to:
  /// **'This isn\'t a template file (it doesn\'t read as JSON).'**
  String get adminTemplateNotJson;

  /// No description provided for @adminTemplateNotDrawable.
  ///
  /// In en, this message translates to:
  /// **'This app can\'t draw every part of this file: check the blocks and styles, or update the app.'**
  String get adminTemplateNotDrawable;

  /// No description provided for @adminTemplateReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace the file'**
  String get adminTemplateReplace;

  /// No description provided for @adminTemplateReplaceHelp.
  ///
  /// In en, this message translates to:
  /// **'Every shop using it prints the new version.'**
  String get adminTemplateReplaceHelp;

  /// No description provided for @adminTemplateUploaded1.
  ///
  /// In en, this message translates to:
  /// **'Template uploaded'**
  String get adminTemplateUploaded1;

  /// No description provided for @keyboardShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get keyboardShortcuts;

  /// No description provided for @shortcutSave.
  ///
  /// In en, this message translates to:
  /// **'Save (the page\'s main button)'**
  String get shortcutSave;

  /// No description provided for @shortcutBack.
  ///
  /// In en, this message translates to:
  /// **'Back from a page'**
  String get shortcutBack;

  /// No description provided for @shortcutHelp.
  ///
  /// In en, this message translates to:
  /// **'This list'**
  String get shortcutHelp;

  /// No description provided for @memoLogoSection.
  ///
  /// In en, this message translates to:
  /// **'Logo'**
  String get memoLogoSection;

  /// No description provided for @memoLogoHelp.
  ///
  /// In en, this message translates to:
  /// **'The shop\'s logo on every memo. Changing it here changes the shop\'s logo too.'**
  String get memoLogoHelp;

  /// No description provided for @memoShowLogo.
  ///
  /// In en, this message translates to:
  /// **'Show the logo on memos'**
  String get memoShowLogo;

  /// No description provided for @memoLogoPosition.
  ///
  /// In en, this message translates to:
  /// **'Where the logo sits'**
  String get memoLogoPosition;

  /// No description provided for @memoLogoLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get memoLogoLeft;

  /// No description provided for @memoLogoCenter.
  ///
  /// In en, this message translates to:
  /// **'Above the name'**
  String get memoLogoCenter;

  /// No description provided for @memoLogoRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get memoLogoRight;

  /// No description provided for @memoLivePreviewHint.
  ///
  /// In en, this message translates to:
  /// **'A sample sale with your settings as they are now. Tap it to see it full size.'**
  String get memoLivePreviewHint;

  /// No description provided for @roleLowStockAlerts.
  ///
  /// In en, this message translates to:
  /// **'Low-stock alerts'**
  String get roleLowStockAlerts;

  /// No description provided for @roleLowStockAlertsHelp.
  ///
  /// In en, this message translates to:
  /// **'Told when an item falls to its reorder level. The owner always is.'**
  String get roleLowStockAlertsHelp;

  /// No description provided for @lowStockDelayTitle.
  ///
  /// In en, this message translates to:
  /// **'Tell me about low stock after'**
  String get lowStockDelayTitle;

  /// No description provided for @buyShortItems.
  ///
  /// In en, this message translates to:
  /// **'Buy these items ({count})'**
  String buyShortItems(String count);

  /// No description provided for @advanceGoesBack.
  ///
  /// In en, this message translates to:
  /// **'{amount} paid from the advance goes back to the advance.'**
  String advanceGoesBack(String amount);

  /// No description provided for @paidFromAdvanceLabel.
  ///
  /// In en, this message translates to:
  /// **'Paid from the advance'**
  String get paidFromAdvanceLabel;

  /// No description provided for @loginTagline.
  ///
  /// In en, this message translates to:
  /// **'Your whole shop in one place'**
  String get loginTagline;

  /// No description provided for @shopTypePaddy.
  ///
  /// In en, this message translates to:
  /// **'Paddy & rice'**
  String get shopTypePaddy;

  /// No description provided for @shopTypePaddyExamples.
  ///
  /// In en, this message translates to:
  /// **'Buying and selling paddy and rice, by the maund and kilo'**
  String get shopTypePaddyExamples;

  /// No description provided for @paddyKg.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get paddyKg;

  /// No description provided for @paddyMaundKg.
  ///
  /// In en, this message translates to:
  /// **'{maunds} maund {kg} kg'**
  String paddyMaundKg(String maunds, String kg);

  /// No description provided for @paddyMaundsOnly.
  ///
  /// In en, this message translates to:
  /// **'{maunds} maund'**
  String paddyMaundsOnly(String maunds);

  /// No description provided for @paddyKgOnly.
  ///
  /// In en, this message translates to:
  /// **'{kg} kg'**
  String paddyKgOnly(String kg);

  /// No description provided for @paddyWeighTitle.
  ///
  /// In en, this message translates to:
  /// **'Weight and rate'**
  String get paddyWeighTitle;

  /// No description provided for @paddyGrossWeight.
  ///
  /// In en, this message translates to:
  /// **'Gross weight'**
  String get paddyGrossWeight;

  /// No description provided for @paddyBags.
  ///
  /// In en, this message translates to:
  /// **'Bags'**
  String get paddyBags;

  /// No description provided for @paddyBagDeduct.
  ///
  /// In en, this message translates to:
  /// **'Off per bag'**
  String get paddyBagDeduct;

  /// No description provided for @paddyMaundDeduct.
  ///
  /// In en, this message translates to:
  /// **'Off per maund (dholta)'**
  String get paddyMaundDeduct;

  /// No description provided for @paddyPercentDeduct.
  ///
  /// In en, this message translates to:
  /// **'Off by percent'**
  String get paddyPercentDeduct;

  /// No description provided for @paddyRatePerMaund.
  ///
  /// In en, this message translates to:
  /// **'Rate per maund'**
  String get paddyRatePerMaund;

  /// No description provided for @paddyDeduction.
  ///
  /// In en, this message translates to:
  /// **'Deducted'**
  String get paddyDeduction;

  /// No description provided for @paddyNetWeight.
  ///
  /// In en, this message translates to:
  /// **'Net weight'**
  String get paddyNetWeight;

  /// No description provided for @paddyAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get paddyAmount;

  /// No description provided for @paddyDeductBags.
  ///
  /// In en, this message translates to:
  /// **'bags {kg}'**
  String paddyDeductBags(String kg);

  /// No description provided for @paddyDeductMaund.
  ///
  /// In en, this message translates to:
  /// **'dholta {kg}'**
  String paddyDeductMaund(String kg);

  /// No description provided for @paddyDeductPercent.
  ///
  /// In en, this message translates to:
  /// **'percent {kg}'**
  String paddyDeductPercent(String kg);

  /// No description provided for @paddyBagsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} bags'**
  String paddyBagsCount(String count);

  /// No description provided for @paddyAddWeight.
  ///
  /// In en, this message translates to:
  /// **'Add the weight'**
  String get paddyAddWeight;

  /// No description provided for @paddyNothingLeft.
  ///
  /// In en, this message translates to:
  /// **'Nothing is left of the weight after the cuts'**
  String get paddyNothingLeft;

  /// No description provided for @duePaidQuestion.
  ///
  /// In en, this message translates to:
  /// **'Did the money come?'**
  String get duePaidQuestion;

  /// No description provided for @duePaidFull.
  ///
  /// In en, this message translates to:
  /// **'Got {amount}'**
  String duePaidFull(String amount);

  /// No description provided for @duePaidPart.
  ///
  /// In en, this message translates to:
  /// **'Got part of it'**
  String get duePaidPart;

  /// No description provided for @dueNewDate.
  ///
  /// In en, this message translates to:
  /// **'No, a new date'**
  String get dueNewDate;

  /// No description provided for @dueNewDateTitle.
  ///
  /// In en, this message translates to:
  /// **'New payment date'**
  String get dueNewDateTitle;

  /// No description provided for @dueNewDateSaved.
  ///
  /// In en, this message translates to:
  /// **'New date saved'**
  String get dueNewDateSaved;

  /// No description provided for @dueNewDateSms.
  ///
  /// In en, this message translates to:
  /// **'Text the customer on that day'**
  String get dueNewDateSms;

  /// No description provided for @dueNewDatePast.
  ///
  /// In en, this message translates to:
  /// **'Pick a time that is still to come'**
  String get dueNewDatePast;

  /// No description provided for @buySms.
  ///
  /// In en, this message translates to:
  /// **'Buy SMS'**
  String get buySms;

  /// No description provided for @installmentSwitch.
  ///
  /// In en, this message translates to:
  /// **'On installments'**
  String get installmentSwitch;

  /// No description provided for @installmentSwitchHelp.
  ///
  /// In en, this message translates to:
  /// **'The rest is paid a part at a time'**
  String get installmentSwitchHelp;

  /// No description provided for @installmentCountRange.
  ///
  /// In en, this message translates to:
  /// **'Between 1 and {max} installments'**
  String installmentCountRange(String max);

  /// No description provided for @itemEmiAllowed.
  ///
  /// In en, this message translates to:
  /// **'Can be sold on installments'**
  String get itemEmiAllowed;

  /// No description provided for @itemEmiAllowedHelp.
  ///
  /// In en, this message translates to:
  /// **'Installments are offered when you sell it'**
  String get itemEmiAllowedHelp;

  /// No description provided for @installmentsLate.
  ///
  /// In en, this message translates to:
  /// **'Late'**
  String get installmentsLate;

  /// No description provided for @noInstallmentsToday.
  ///
  /// In en, this message translates to:
  /// **'No installments today'**
  String get noInstallmentsToday;

  /// No description provided for @noInstallmentsLate.
  ///
  /// In en, this message translates to:
  /// **'Nobody is late'**
  String get noInstallmentsLate;

  /// No description provided for @takeAmount.
  ///
  /// In en, this message translates to:
  /// **'Took {amount}'**
  String takeAmount(String amount);

  /// No description provided for @takeOther.
  ///
  /// In en, this message translates to:
  /// **'Other amount'**
  String get takeOther;

  /// No description provided for @installmentEachDay.
  ///
  /// In en, this message translates to:
  /// **'{amount} a day'**
  String installmentEachDay(String amount);

  /// No description provided for @installmentEachWeek.
  ///
  /// In en, this message translates to:
  /// **'{amount} a week'**
  String installmentEachWeek(String amount);

  /// No description provided for @installmentEachMonth.
  ///
  /// In en, this message translates to:
  /// **'{amount} a month'**
  String installmentEachMonth(String amount);

  /// No description provided for @installmentCard.
  ///
  /// In en, this message translates to:
  /// **'Installment card'**
  String get installmentCard;

  /// No description provided for @installmentPaidOn.
  ///
  /// In en, this message translates to:
  /// **'Paid {date}'**
  String installmentPaidOn(String date);

  /// No description provided for @installmentPartPaid.
  ///
  /// In en, this message translates to:
  /// **'{amount} paid'**
  String installmentPartPaid(String amount);

  /// No description provided for @installmentPaidOff.
  ///
  /// In en, this message translates to:
  /// **'Paid off'**
  String get installmentPaidOff;

  /// No description provided for @installmentClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get installmentClosed;

  /// No description provided for @smsEventInstallment.
  ///
  /// In en, this message translates to:
  /// **'Installment reminder'**
  String get smsEventInstallment;

  /// No description provided for @smsEventInstallmentHelp.
  ///
  /// In en, this message translates to:
  /// **'Goes by itself the day before an installment, and again if it is missed'**
  String get smsEventInstallmentHelp;

  /// No description provided for @featureMemoTemplates.
  ///
  /// In en, this message translates to:
  /// **'Choice of memo designs'**
  String get featureMemoTemplates;

  /// No description provided for @featureMemoDesign.
  ///
  /// In en, this message translates to:
  /// **'Your own memo style, without our line'**
  String get featureMemoDesign;

  /// No description provided for @featureDueAutoSms.
  ///
  /// In en, this message translates to:
  /// **'Automatic SMS to the customer on the promised day'**
  String get featureDueAutoSms;

  /// No description provided for @featureLowStockSoon.
  ///
  /// In en, this message translates to:
  /// **'Low-stock alerts within minutes'**
  String get featureLowStockSoon;

  /// No description provided for @featureDailyReport.
  ///
  /// In en, this message translates to:
  /// **'Daily report notification'**
  String get featureDailyReport;

  /// No description provided for @memoMadeWithTitle.
  ///
  /// In en, this message translates to:
  /// **'Line at the memo\'s foot'**
  String get memoMadeWithTitle;

  /// No description provided for @lowStockNightly.
  ///
  /// In en, this message translates to:
  /// **'Once a day, at night'**
  String get lowStockNightly;

  /// No description provided for @smsSaleWithDateNow.
  ///
  /// In en, this message translates to:
  /// **'Tells them the total, what is left and the day they promised, now'**
  String get smsSaleWithDateNow;

  /// After the line of an installment sale's terms, when the last installment is smaller than the others
  ///
  /// In en, this message translates to:
  /// **'the last one {amount}'**
  String installmentLast(String amount);

  /// Button on the item form that shows the second unit's box; the example says what it is for
  ///
  /// In en, this message translates to:
  /// **'Secondary unit (1 box = 12 pcs)'**
  String get addSecondUnit;

  /// Beside the second unit's box on the item form while no first unit is picked
  ///
  /// In en, this message translates to:
  /// **'Pick the first unit above'**
  String get pickUnitFirst;

  /// Home's checklist of a new shop: how many of its first steps are left
  ///
  /// In en, this message translates to:
  /// **'Steps left: {count}'**
  String setupStepsLeft(String count);

  /// Beside setupStepsLeft: how many of the steps are done
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String setupStepsDone(String done, String total);

  /// Heading in More features and What you can do
  ///
  /// In en, this message translates to:
  /// **'Items and stock'**
  String get moduleGroupItems;

  /// Heading in More features and What you can do
  ///
  /// In en, this message translates to:
  /// **'Money and expenses'**
  String get moduleGroupMoney;

  /// Heading in More features
  ///
  /// In en, this message translates to:
  /// **'Team and bigger shops'**
  String get moduleGroupTeam;

  /// Hint of the search box in More features and What you can do
  ///
  /// In en, this message translates to:
  /// **'Find a feature: installments, expiry…'**
  String get findFeature;

  /// Nothing found in More features or What you can do
  ///
  /// In en, this message translates to:
  /// **'No feature matches \"{query}\"'**
  String noFeatureMatches(String query);

  /// A page that lists every feature in one line, and its row in More
  ///
  /// In en, this message translates to:
  /// **'What you can do'**
  String get whatYouCanDo;

  /// Under whatYouCanDo in More
  ///
  /// In en, this message translates to:
  /// **'Every feature in one line, one tap to open'**
  String get whatYouCanDoHint;

  /// Heading in the search results for pages of the app that match
  ///
  /// In en, this message translates to:
  /// **'Pages and features'**
  String get searchPages;

  /// Button on a feature of the What you can do page
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openFeature;

  /// Button on a feature that is switched off: goes to its switch
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get turnOnFeature;

  /// Beside a feature that is switched off, in the search results
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get featureOff;

  /// No description provided for @featNewSale.
  ///
  /// In en, this message translates to:
  /// **'Make a memo, take the money, print or send it'**
  String get featNewSale;

  /// No description provided for @featMemos.
  ///
  /// In en, this message translates to:
  /// **'Every memo: see, print, fix or cancel it'**
  String get featMemos;

  /// No description provided for @featSalesReturns.
  ///
  /// In en, this message translates to:
  /// **'A customer brings goods back: stock and money are put right'**
  String get featSalesReturns;

  /// No description provided for @featPriceChecker.
  ///
  /// In en, this message translates to:
  /// **'Scan a barcode to see its price'**
  String get featPriceChecker;

  /// No description provided for @featNewItem.
  ///
  /// In en, this message translates to:
  /// **'A name and a price will do; unit, photo and barcode can wait'**
  String get featNewItem;

  /// No description provided for @featPresets.
  ///
  /// In en, this message translates to:
  /// **'Tick the goods your kind of shop sells and add them together'**
  String get featPresets;

  /// No description provided for @featStock.
  ///
  /// In en, this message translates to:
  /// **'How much of each item you have'**
  String get featStock;

  /// No description provided for @featRestockTitle.
  ///
  /// In en, this message translates to:
  /// **'Running low'**
  String get featRestockTitle;

  /// No description provided for @featRestock.
  ///
  /// In en, this message translates to:
  /// **'What is running out, and buying it from here'**
  String get featRestock;

  /// No description provided for @featPurchase.
  ///
  /// In en, this message translates to:
  /// **'Buying adds to stock; what you owe goes to the supplier'**
  String get featPurchase;

  /// No description provided for @featPurchaseReturns.
  ///
  /// In en, this message translates to:
  /// **'Goods you send back to a supplier'**
  String get featPurchaseReturns;

  /// No description provided for @featTransfers.
  ///
  /// In en, this message translates to:
  /// **'Goods from one branch to another'**
  String get featTransfers;

  /// No description provided for @featCategories.
  ///
  /// In en, this message translates to:
  /// **'Sort your items into groups'**
  String get featCategories;

  /// No description provided for @featUnits.
  ///
  /// In en, this message translates to:
  /// **'Piece, box, kilo: make your own units'**
  String get featUnits;

  /// No description provided for @featPayments.
  ///
  /// In en, this message translates to:
  /// **'Take money from customers, pay suppliers'**
  String get featPayments;

  /// No description provided for @featExpenses.
  ///
  /// In en, this message translates to:
  /// **'Rent, bills, tea: where the money went'**
  String get featExpenses;

  /// No description provided for @featCashClose.
  ///
  /// In en, this message translates to:
  /// **'Count the drawer at the end of the day'**
  String get featCashClose;

  /// No description provided for @featReports.
  ///
  /// In en, this message translates to:
  /// **'How much you sold and made, and what sells most'**
  String get featReports;

  /// No description provided for @featAllShops.
  ///
  /// In en, this message translates to:
  /// **'Every branch on one page'**
  String get featAllShops;

  /// No description provided for @featKhata.
  ///
  /// In en, this message translates to:
  /// **'Who owes you, and whom you owe'**
  String get featKhata;

  /// No description provided for @featSms.
  ///
  /// In en, this message translates to:
  /// **'Tell customers about sales, dues and dates by SMS'**
  String get featSms;

  /// No description provided for @featLeaves.
  ///
  /// In en, this message translates to:
  /// **'Staff ask for leave, you approve it'**
  String get featLeaves;

  /// No description provided for @featMemoSettings.
  ///
  /// In en, this message translates to:
  /// **'The memo\'s design, logo, language and paper size'**
  String get featMemoSettings;

  /// No description provided for @featPrinter.
  ///
  /// In en, this message translates to:
  /// **'Pair a Bluetooth printer, print by itself after a sale'**
  String get featPrinter;

  /// No description provided for @featMembers.
  ///
  /// In en, this message translates to:
  /// **'Let staff into the shop with their own number'**
  String get featMembers;

  /// No description provided for @featPlan.
  ///
  /// In en, this message translates to:
  /// **'What each plan has, and buying SMS'**
  String get featPlan;

  /// Under Profit in Reports: how much of every 100 taka sold is profit
  ///
  /// In en, this message translates to:
  /// **'{amount} taka in every 100'**
  String profitPer100(String amount);

  /// Under Due in Reports
  ///
  /// In en, this message translates to:
  /// **'Still to collect'**
  String get stillToCollect;

  /// Opens the rest of the figures in Reports
  ///
  /// In en, this message translates to:
  /// **'More figures'**
  String get moreFigures;

  /// Beside a switch between the two units on the item form: which unit the prices typed are for
  ///
  /// In en, this message translates to:
  /// **'Price is for one'**
  String get priceFor;

  /// Under a price typed per one unit: what it comes to per the other
  ///
  /// In en, this message translates to:
  /// **'= {price} per {unit}'**
  String equalsPerUnit(String price, String unit);

  /// No description provided for @installmentOver.
  ///
  /// In en, this message translates to:
  /// **'Paid off in'**
  String get installmentOver;

  /// No description provided for @installmentHowOften.
  ///
  /// In en, this message translates to:
  /// **'An installment every'**
  String get installmentHowOften;

  /// No description provided for @monthsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} months'**
  String monthsCount(String count);

  /// No description provided for @oneMonth.
  ///
  /// In en, this message translates to:
  /// **'1 month'**
  String get oneMonth;

  /// No description provided for @yearsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} years'**
  String yearsCount(String count);

  /// No description provided for @oneYear.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get oneYear;

  /// No description provided for @everyNDays.
  ///
  /// In en, this message translates to:
  /// **'Every {days} days'**
  String everyNDays(String days);

  /// No description provided for @installmentEachN.
  ///
  /// In en, this message translates to:
  /// **'{amount} every {days} days'**
  String installmentEachN(String amount, String days);

  /// No description provided for @installmentSum.
  ///
  /// In en, this message translates to:
  /// **'{count} installments × {each}'**
  String installmentSum(String count, String each);

  /// After how often: "Monthly · last one on 15 Jun 2027"
  ///
  /// In en, this message translates to:
  /// **'last one on {date}'**
  String installmentLastDay(String date);

  /// No description provided for @installmentTotal.
  ///
  /// In en, this message translates to:
  /// **'{total} in all'**
  String installmentTotal(String total);

  /// No description provided for @installmentTotalMore.
  ///
  /// In en, this message translates to:
  /// **'{total} in all, {extra} more than cash'**
  String installmentTotalMore(String total, String extra);

  /// No description provided for @installmentSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Installment settings'**
  String get installmentSettingsTitle;

  /// No description provided for @installmentSettingsHint.
  ///
  /// In en, this message translates to:
  /// **'How often, and over how long'**
  String get installmentSettingsHint;

  /// No description provided for @installmentKindsHelp.
  ///
  /// In en, this message translates to:
  /// **'The ones that are on are offered when you sell on installments. Plans already running do not change.'**
  String get installmentKindsHelp;

  /// No description provided for @installmentAddKind.
  ///
  /// In en, this message translates to:
  /// **'Add your own'**
  String get installmentAddKind;

  /// No description provided for @installmentAddKindHelp.
  ///
  /// In en, this message translates to:
  /// **'How many days apart? 10 or 15, for example.'**
  String get installmentAddKindHelp;

  /// No description provided for @installmentDaysLabel.
  ///
  /// In en, this message translates to:
  /// **'Days between installments'**
  String get installmentDaysLabel;

  /// No description provided for @installmentDaysRange.
  ///
  /// In en, this message translates to:
  /// **'Between {min} and {max} days'**
  String installmentDaysRange(String min, String max);

  /// No description provided for @installmentKindTaken.
  ///
  /// In en, this message translates to:
  /// **'That one is already in the list'**
  String get installmentKindTaken;

  /// No description provided for @installmentKeepOne.
  ///
  /// In en, this message translates to:
  /// **'Keep at least one on'**
  String get installmentKeepOne;

  /// No description provided for @installmentMonthsHelp.
  ///
  /// In en, this message translates to:
  /// **'Pick one of these when selling, and how many installments and how much each is worked out for you.'**
  String get installmentMonthsHelp;

  /// No description provided for @installmentReminderRow.
  ///
  /// In en, this message translates to:
  /// **'SMS to remind them of an installment'**
  String get installmentReminderRow;

  /// Among the times to pay in: type the number of installments instead
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get installmentOther;

  /// No description provided for @smsEventSaleInstallment.
  ///
  /// In en, this message translates to:
  /// **'Sale on installments'**
  String get smsEventSaleInstallment;

  /// No description provided for @smsPlaceholderPayDate.
  ///
  /// In en, this message translates to:
  /// **'Pay date'**
  String get smsPlaceholderPayDate;

  /// No description provided for @smsPlaceholderCount.
  ///
  /// In en, this message translates to:
  /// **'Installments left'**
  String get smsPlaceholderCount;

  /// No description provided for @smsPlaceholderEach.
  ///
  /// In en, this message translates to:
  /// **'Installment amount'**
  String get smsPlaceholderEach;

  /// The bottom tab, where a shop buys first
  ///
  /// In en, this message translates to:
  /// **'Purchases'**
  String get navPurchases;

  /// Paying for goods bought from a customer
  ///
  /// In en, this message translates to:
  /// **'Pay the customer'**
  String get payCustomer;

  /// No description provided for @owedToCustomer.
  ///
  /// In en, this message translates to:
  /// **'{amount} will be owed to the customer'**
  String owedToCustomer(String amount);

  /// No description provided for @changeBackFromCustomer.
  ///
  /// In en, this message translates to:
  /// **'{amount} back from the customer'**
  String changeBackFromCustomer(String amount);

  /// No description provided for @tapToChooseSupplier.
  ///
  /// In en, this message translates to:
  /// **'Tap to choose a supplier'**
  String get tapToChooseSupplier;

  /// No description provided for @homeTilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Arrange Home\'s buttons'**
  String get homeTilesTitle;

  /// No description provided for @homeTilesHint.
  ///
  /// In en, this message translates to:
  /// **'Which ones show, and in what order'**
  String get homeTilesHint;

  /// No description provided for @homeTilesHelp.
  ///
  /// In en, this message translates to:
  /// **'Hold a button and drag it to its place. Nobody else\'s Home changes.'**
  String get homeTilesHelp;

  /// No description provided for @homeTilesHelpMouse.
  ///
  /// In en, this message translates to:
  /// **'Drag a button to its place. Nobody else\'s Home changes.'**
  String get homeTilesHelpMouse;

  /// No description provided for @homeTilesLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} on Home, room for {left} more'**
  String homeTilesLeft(String count, String left);

  /// No description provided for @homeTilesFull.
  ///
  /// In en, this message translates to:
  /// **'{count} is the most Home holds. Take one off to add another.'**
  String homeTilesFull(String count);

  /// No description provided for @homeTilesReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get homeTilesReset;

  /// No description provided for @homeTilesMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get homeTilesMove;

  /// No description provided for @homeTilesKeepOne.
  ///
  /// In en, this message translates to:
  /// **'Keep at least one button'**
  String get homeTilesKeepOne;

  /// No description provided for @billPartiesTitle.
  ///
  /// In en, this message translates to:
  /// **'Whose list opens first'**
  String get billPartiesTitle;

  /// No description provided for @billPartiesHint.
  ///
  /// In en, this message translates to:
  /// **'Either can be picked while selling or buying, from the switch at the top. This is only where it starts.'**
  String get billPartiesHint;

  /// No description provided for @billPartySale.
  ///
  /// In en, this message translates to:
  /// **'On a new sale'**
  String get billPartySale;

  /// No description provided for @billPartyPurchase.
  ///
  /// In en, this message translates to:
  /// **'On a new purchase'**
  String get billPartyPurchase;

  /// No description provided for @findSettingOrFeature.
  ///
  /// In en, this message translates to:
  /// **'Find a setting or a feature'**
  String get findSettingOrFeature;

  /// No description provided for @noSettingOrFeature.
  ///
  /// In en, this message translates to:
  /// **'No setting or feature called \"{query}\"'**
  String noSettingOrFeature(String query);

  /// Marks a search result that is a setting
  ///
  /// In en, this message translates to:
  /// **'Setting'**
  String get foundSetting;

  /// Marks a search result that is a feature
  ///
  /// In en, this message translates to:
  /// **'Feature'**
  String get foundFeature;

  /// No description provided for @helpAppLock.
  ///
  /// In en, this message translates to:
  /// **'Opening the app needs a PIN or a fingerprint, so nobody else holding your phone can see the shop\'s accounts.'**
  String get helpAppLock;

  /// No description provided for @helpHideCost.
  ///
  /// In en, this message translates to:
  /// **'Cost prices and profit stay out of sight on this phone. Useful when a customer can see your screen. Other phones are not affected.'**
  String get helpHideCost;

  /// No description provided for @helpAppearance.
  ///
  /// In en, this message translates to:
  /// **'Choose whether the app is light or dark. \"System\" follows your phone. Dark is easier on the eyes at night.'**
  String get helpAppearance;

  /// No description provided for @helpLanguage.
  ///
  /// In en, this message translates to:
  /// **'Whether the app itself reads in Bangla or English, on this phone only. Memos and SMS have their own language settings.'**
  String get helpLanguage;

  /// No description provided for @helpInvoiceFormat.
  ///
  /// In en, this message translates to:
  /// **'The size a memo is printed or shared in from this phone: A4, A5 or a receipt roll. \"Ask every time\" lets you pick each time.'**
  String get helpInvoiceFormat;

  /// No description provided for @helpBeepOnScan.
  ///
  /// In en, this message translates to:
  /// **'Plays a short sound when a barcode or serial is read, so you know it worked without looking at the screen.'**
  String get helpBeepOnScan;

  /// No description provided for @helpVibrateOnScan.
  ///
  /// In en, this message translates to:
  /// **'The phone buzzes when a barcode is read. Handy in a noisy shop.'**
  String get helpVibrateOnScan;

  /// No description provided for @helpAutoZoomOnScan.
  ///
  /// In en, this message translates to:
  /// **'The camera zooms in and out by itself to read a small or far barcode, so you need not move the phone.'**
  String get helpAutoZoomOnScan;

  /// No description provided for @helpVoiceInputSetting.
  ///
  /// In en, this message translates to:
  /// **'Shows a mic button in search and name boxes. Say it instead of typing it.'**
  String get helpVoiceInputSetting;

  /// No description provided for @helpSyncCatalogNow.
  ///
  /// In en, this message translates to:
  /// **'Brings the latest list of products to this phone now. Press it when someone changed an item or a price and it does not show here yet.'**
  String get helpSyncCatalogNow;

  /// No description provided for @helpUpdateCheck.
  ///
  /// In en, this message translates to:
  /// **'Looks for a newer version of the app and lets you get it here. Updating never removes your data.'**
  String get helpUpdateCheck;

  /// No description provided for @helpHomeTilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose which buttons Home shows and in what order. Put what you use most first. Changes this phone only.'**
  String get helpHomeTilesTitle;

  /// No description provided for @helpBluetoothPrinter.
  ///
  /// In en, this message translates to:
  /// **'Pair a Bluetooth receipt printer once, and memos print with one tap after a sale.'**
  String get helpBluetoothPrinter;

  /// No description provided for @helpPrinterAutoPrint.
  ///
  /// In en, this message translates to:
  /// **'A copy prints by itself as soon as a sale is saved. Turn it on if every customer gets a memo.'**
  String get helpPrinterAutoPrint;

  /// No description provided for @helpName.
  ///
  /// In en, this message translates to:
  /// **'Your name. Others in the shop see it on the memos and entries you make.'**
  String get helpName;

  /// No description provided for @helpMobileNumber.
  ///
  /// In en, this message translates to:
  /// **'The number you sign in with. Changing it sends a code to the new number to check it.'**
  String get helpMobileNumber;

  /// No description provided for @helpPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Lets you sign in with a password instead of waiting for a code. Never share it.'**
  String get helpPasswordLabel;

  /// No description provided for @helpSignedInDevices.
  ///
  /// In en, this message translates to:
  /// **'Every phone and computer your account is open on. If you lose a phone or see one you do not know, sign it out here.'**
  String get helpSignedInDevices;

  /// No description provided for @helpEmail.
  ///
  /// In en, this message translates to:
  /// **'An email address, for sending memos and statements and for getting in touch.'**
  String get helpEmail;

  /// No description provided for @helpBillPartiesTitle.
  ///
  /// In en, this message translates to:
  /// **'Whose list opens first on a new sale or purchase: customers or suppliers. Put first the ones you deal with most. The switch at the top of the bill picks the other at any time.'**
  String get helpBillPartiesTitle;

  /// No description provided for @helpPartyFieldFatherName.
  ///
  /// In en, this message translates to:
  /// **'A box for the father\'s name. It tells apart people who share a name.'**
  String get helpPartyFieldFatherName;

  /// No description provided for @helpPartyFieldNid.
  ///
  /// In en, this message translates to:
  /// **'The national ID number. Worth keeping before you sell on credit or installments. Only the owner sees the whole number.'**
  String get helpPartyFieldNid;

  /// No description provided for @helpPartyFieldNidPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photos of both sides of the national ID. They are private; only the owner can open them.'**
  String get helpPartyFieldNidPhoto;

  /// No description provided for @helpPartyFieldGuarantor.
  ///
  /// In en, this message translates to:
  /// **'The person to turn to if the customer does not pay: their name and mobile. Useful for large dues and installments.'**
  String get helpPartyFieldGuarantor;

  /// No description provided for @helpPartyFieldOtherPapers.
  ///
  /// In en, this message translates to:
  /// **'A place for agreements, cheque photos and other papers. They are private; only the owner can open them.'**
  String get helpPartyFieldOtherPapers;

  /// No description provided for @helpInstallmentHowOften.
  ///
  /// In en, this message translates to:
  /// **'How often a customer pays: daily, weekly, monthly or every so many days of your own. The ones that are on are offered when you sell.'**
  String get helpInstallmentHowOften;

  /// No description provided for @helpInstallmentOver.
  ///
  /// In en, this message translates to:
  /// **'Over how many months the whole amount is paid. Pick one when selling and the app works out how many installments and how much each.'**
  String get helpInstallmentOver;

  /// No description provided for @helpSerialNumberTracking.
  ///
  /// In en, this message translates to:
  /// **'Keeps each piece\'s own serial or IMEI, so you can find later which one went to whom and when. For phones, fridges, TVs and the like.'**
  String get helpSerialNumberTracking;

  /// No description provided for @helpMrp.
  ///
  /// In en, this message translates to:
  /// **'A box for the price printed on the pack. When you sell below it, the customer sees what they save.'**
  String get helpMrp;

  /// No description provided for @helpWholesalePrice.
  ///
  /// In en, this message translates to:
  /// **'Keeps a wholesale price beside the retail one, and from how many it applies. Turn it on if you sell cheaper in bulk.'**
  String get helpWholesalePrice;

  /// No description provided for @helpTaxRate.
  ///
  /// In en, this message translates to:
  /// **'A box to note an item\'s VAT or tax rate. It is only a note; it is not added to the bill by itself.'**
  String get helpTaxRate;

  /// No description provided for @helpDescription.
  ///
  /// In en, this message translates to:
  /// **'A box for a few words about an item: model, size, what it is made of. Leave it off to keep the form short.'**
  String get helpDescription;

  /// No description provided for @helpCategory.
  ///
  /// In en, this message translates to:
  /// **'Groups items, such as rice, oil and soap. It makes a long list easier to search and shows what each group sells.'**
  String get helpCategory;

  /// No description provided for @helpEnableWarranty.
  ///
  /// In en, this message translates to:
  /// **'The app remembers how long each thing you sold is covered, and follows it when it comes back for service. For electronics shops.'**
  String get helpEnableWarranty;

  /// No description provided for @helpPrintWarrantyOnInvoice.
  ///
  /// In en, this message translates to:
  /// **'Prints how long the warranty is and when it ends under the item on the memo, so no separate card is needed.'**
  String get helpPrintWarrantyOnInvoice;

  /// No description provided for @helpMemoDesign.
  ///
  /// In en, this message translates to:
  /// **'Pick how your memo looks from the ready designs made for your kind of shop.'**
  String get helpMemoDesign;

  /// No description provided for @helpMemoInk.
  ///
  /// In en, this message translates to:
  /// **'The colour of the memo\'s lines and headings. Match it to your signboard or pad.'**
  String get helpMemoInk;

  /// No description provided for @helpMemoLanguage.
  ///
  /// In en, this message translates to:
  /// **'Whether memos print in Bangla or English. The app\'s own language does not change.'**
  String get helpMemoLanguage;

  /// No description provided for @helpInvoicePaper.
  ///
  /// In en, this message translates to:
  /// **'The paper a memo prints on: A4, A5 or a receipt roll. Pick what is in your printer, or the text is cut off or comes out small.'**
  String get helpInvoicePaper;

  /// No description provided for @helpInvoiceDocumentName.
  ///
  /// In en, this message translates to:
  /// **'What the top of the memo is called, such as memo, bill or invoice.'**
  String get helpInvoiceDocumentName;

  /// No description provided for @helpMemoHeadFirst.
  ///
  /// In en, this message translates to:
  /// **'Whether \"What the shop sells\" or the address prints first in the memo\'s heading. The memo above shows it at once.'**
  String get helpMemoHeadFirst;

  /// No description provided for @helpMemoGoods.
  ///
  /// In en, this message translates to:
  /// **'Prints small pictures of what you sell in the memo\'s heading, such as a router, a mobile or a fan, like a printed memo pad. Customers see at a glance what the shop has.'**
  String get helpMemoGoods;

  /// No description provided for @helpMemoShowLogo.
  ///
  /// In en, this message translates to:
  /// **'Prints your logo at the top of the memo, so customers remember the shop.'**
  String get helpMemoShowLogo;

  /// No description provided for @helpShowContactIconsLabel.
  ///
  /// In en, this message translates to:
  /// **'Small marks beside your numbers (phone, WhatsApp, bKash), so a customer sees at a glance which is which.'**
  String get helpShowContactIconsLabel;

  /// No description provided for @helpShowCustomerPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Prints the customer\'s mobile number under their name, so you can reach them from the memo.'**
  String get helpShowCustomerPhoneLabel;

  /// No description provided for @helpShowCustomerAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Prints the customer\'s address on the memo. Useful when you deliver.'**
  String get helpShowCustomerAddressLabel;

  /// No description provided for @helpShowInvoiceBarcode.
  ///
  /// In en, this message translates to:
  /// **'Puts a barcode on the memo. Scan it when the customer comes back and that sale opens, ready for a return or exchange.'**
  String get helpShowInvoiceBarcode;

  /// No description provided for @helpShowVerifyQrLabel.
  ///
  /// In en, this message translates to:
  /// **'Puts a QR on the memo. A customer scans it to see whether the memo is genuine, which stops forged ones.'**
  String get helpShowVerifyQrLabel;

  /// No description provided for @helpShowAmountInWordsLabel.
  ///
  /// In en, this message translates to:
  /// **'Writes the total in words as well as figures, so nobody can alter the figure later.'**
  String get helpShowAmountInWordsLabel;

  /// No description provided for @helpShowPaidStamp.
  ///
  /// In en, this message translates to:
  /// **'A light \"Paid\" or \"Due\" stamp behind the memo, so it is clear at a glance whether it was paid.'**
  String get helpShowPaidStamp;

  /// No description provided for @helpShowSignatureLines.
  ///
  /// In en, this message translates to:
  /// **'Leaves room at the bottom for the seller and the buyer to sign. Good proof for credit and large sales.'**
  String get helpShowSignatureLines;

  /// No description provided for @helpShowTotalQuantityLabel.
  ///
  /// In en, this message translates to:
  /// **'Prints how many pieces went in all, which makes counting the goods easy.'**
  String get helpShowTotalQuantityLabel;

  /// No description provided for @helpInvoiceTermsLabel.
  ///
  /// In en, this message translates to:
  /// **'Your shop\'s rules, such as \"Exchange within 7 days\". Printed at the bottom of every memo.'**
  String get helpInvoiceTermsLabel;

  /// No description provided for @helpInvoiceFooterLabel.
  ///
  /// In en, this message translates to:
  /// **'A short line at the very end of the memo, such as \"Thank you, come again\".'**
  String get helpInvoiceFooterLabel;

  /// No description provided for @helpSmsEnabledLabel.
  ///
  /// In en, this message translates to:
  /// **'The main switch for texting customers. Off, the shop sends none, whatever the switches below say.'**
  String get helpSmsEnabledLabel;

  /// No description provided for @helpSmsDefaultLanguage.
  ///
  /// In en, this message translates to:
  /// **'The language customers are texted in. A Bangla SMS holds fewer letters, so a long one can cost two.'**
  String get helpSmsDefaultLanguage;

  /// No description provided for @helpSmsEventDueReminder.
  ///
  /// In en, this message translates to:
  /// **'Lets you text someone who owes you, from their page, with one tap.'**
  String get helpSmsEventDueReminder;

  /// No description provided for @helpSmsEventSaleDue.
  ///
  /// In en, this message translates to:
  /// **'After a sale on credit or installments, tells the customer the total, what they paid and what is left, with the next installment\'s date if there is one.'**
  String get helpSmsEventSaleDue;

  /// No description provided for @helpSmsEventSalePaid.
  ///
  /// In en, this message translates to:
  /// **'Offers a receipt by SMS when a customer pays in full. Each one costs an SMS.'**
  String get helpSmsEventSalePaid;

  /// No description provided for @helpSmsEventDueToday.
  ///
  /// In en, this message translates to:
  /// **'Texts the customer by itself on the day they promised to pay. Once for each bill.'**
  String get helpSmsEventDueToday;

  /// No description provided for @helpSmsEventPayment.
  ///
  /// In en, this message translates to:
  /// **'After you take money, offers to text the customer how much you received and what is left.'**
  String get helpSmsEventPayment;

  /// No description provided for @helpSmsEventInstallment.
  ///
  /// In en, this message translates to:
  /// **'Reminds the customer by itself the day before an installment, and again if they miss it, so you need not call.'**
  String get helpSmsEventInstallment;

  /// No description provided for @helpNotificationsPushToggle.
  ///
  /// In en, this message translates to:
  /// **'Important news reaches this phone even when the app is closed. Off, it shows only under the bell in the app.'**
  String get helpNotificationsPushToggle;

  /// No description provided for @helpNotifKindPaymentReminder.
  ///
  /// In en, this message translates to:
  /// **'Reminds you whose payment or installment is due today.'**
  String get helpNotifKindPaymentReminder;

  /// No description provided for @helpNotifKindPaymentReceived.
  ///
  /// In en, this message translates to:
  /// **'Tells you when someone in the shop takes a payment, even if you are not there.'**
  String get helpNotifKindPaymentReceived;

  /// No description provided for @helpNotifKindLowStock.
  ///
  /// In en, this message translates to:
  /// **'Tells you when an item is running out, in time to order more.'**
  String get helpNotifKindLowStock;

  /// No description provided for @helpNotifKindDailyReport.
  ///
  /// In en, this message translates to:
  /// **'A short summary of the day\'s sales and money, at the end of each day.'**
  String get helpNotifKindDailyReport;

  /// No description provided for @helpNotifKindWeeklyReport.
  ///
  /// In en, this message translates to:
  /// **'A short summary of the week\'s sales and money.'**
  String get helpNotifKindWeeklyReport;

  /// No description provided for @helpNotifKindMonthlyReport.
  ///
  /// In en, this message translates to:
  /// **'A short summary of the month\'s sales and money.'**
  String get helpNotifKindMonthlyReport;

  /// No description provided for @helpNotifKindWarranty.
  ///
  /// In en, this message translates to:
  /// **'News of things sent for service: what is back and what is still waiting.'**
  String get helpNotifKindWarranty;

  /// No description provided for @helpLowStockDelayTitle.
  ///
  /// In en, this message translates to:
  /// **'Waits this many minutes after an item runs low before telling you, so stock you are just adding raises no alarm.'**
  String get helpLowStockDelayTitle;

  /// No description provided for @helpNotificationsQuietToggle.
  ///
  /// In en, this message translates to:
  /// **'Keeps the phone silent at night, or in the hours you set. News of a payment still comes.'**
  String get helpNotificationsQuietToggle;

  /// No description provided for @helpModuleSerial.
  ///
  /// In en, this message translates to:
  /// **'Buy and sell phones, TVs and fridges one by one by IMEI or serial. Enter a number to see who has it and whether it is under warranty.'**
  String get helpModuleSerial;

  /// No description provided for @helpModuleWarranty.
  ///
  /// In en, this message translates to:
  /// **'When each warranty ends and where a returned item is now, in one place.'**
  String get helpModuleWarranty;

  /// No description provided for @helpModuleMrp.
  ///
  /// In en, this message translates to:
  /// **'Keeps the price printed on the pack apart, so the discount shows. For pharmacies and groceries.'**
  String get helpModuleMrp;

  /// No description provided for @helpModuleVariants.
  ///
  /// In en, this message translates to:
  /// **'Counts each colour, size or model of a product apart, such as how many red shirts in M. For clothes and shoes.'**
  String get helpModuleVariants;

  /// No description provided for @helpModulePhotoSearch.
  ///
  /// In en, this message translates to:
  /// **'Forgot the name? Take a photo and the app finds the product. The product needs a picture first.'**
  String get helpModulePhotoSearch;

  /// No description provided for @helpModuleDualUnit.
  ///
  /// In en, this message translates to:
  /// **'Buy and sell one product in two units, such as box and piece or maund and kilo. Buy a box, sell pieces, and the stock works itself out.'**
  String get helpModuleDualUnit;

  /// No description provided for @helpModuleShopLoan.
  ///
  /// In en, this message translates to:
  /// **'Keeps the loans you took for the shop from a bank, an NGO or a person, and reminds you when each instalment is due.'**
  String get helpModuleShopLoan;

  /// No description provided for @helpModuleSalary.
  ///
  /// In en, this message translates to:
  /// **'Staff salaries, advances and leave. At month end you see what each is owed.'**
  String get helpModuleSalary;

  /// No description provided for @helpModuleOnlineStore.
  ///
  /// In en, this message translates to:
  /// **'Shows your products online and takes orders from there. For a shop with its own website.'**
  String get helpModuleOnlineStore;

  /// No description provided for @helpModuleApiKeys.
  ///
  /// In en, this message translates to:
  /// **'A key that lets your website or other software read the shop\'s data. Leave it off unless a developer asks for it.'**
  String get helpModuleApiKeys;

  /// No description provided for @helpModuleCustomRoles.
  ///
  /// In en, this message translates to:
  /// **'Decides what each staff member may see and do, such as who cannot see cost prices. For shops with more people.'**
  String get helpModuleCustomRoles;

  /// No description provided for @helpModuleBatch.
  ///
  /// In en, this message translates to:
  /// **'Notes the batch number of each lot you buy and sells the oldest first. If a medicine is recalled you can find the batch.'**
  String get helpModuleBatch;

  /// No description provided for @helpModuleExpiry.
  ///
  /// In en, this message translates to:
  /// **'Keep expiry dates and Home warns you 90 days ahead; expired goods show red when you sell.'**
  String get helpModuleExpiry;

  /// No description provided for @helpModuleGeneric.
  ///
  /// In en, this message translates to:
  /// **'Keeps a medicine\'s generic name. When one brand is out, it shows the others with the same generic.'**
  String get helpModuleGeneric;

  /// No description provided for @helpModuleShelf.
  ///
  /// In en, this message translates to:
  /// **'Notes which shelf an item is on, such as A-3, so even a new helper finds it.'**
  String get helpModuleShelf;

  /// No description provided for @helpModuleLoose.
  ///
  /// In en, this message translates to:
  /// **'Sell rice, lentils and sugar by weight or by taka. Enter \"50 taka of sugar\" and the app works out the grams.'**
  String get helpModuleLoose;

  /// No description provided for @helpModuleQuickSale.
  ///
  /// In en, this message translates to:
  /// **'Puts your 3 best sellers on the sale page as buttons; one tap adds one to the bill. Hold one to keep it there.'**
  String get helpModuleQuickSale;

  /// No description provided for @helpModuleDailyPrice.
  ///
  /// In en, this message translates to:
  /// **'Sets today\'s sale prices on one page for goods whose price moves daily: rod, cement, paddy and rice.'**
  String get helpModuleDailyPrice;

  /// No description provided for @helpModuleChallan.
  ///
  /// In en, this message translates to:
  /// **'Prints a delivery challan without prices, with the vehicle and driver, and keeps the lorry fare.'**
  String get helpModuleChallan;

  /// No description provided for @helpModuleSiteDue.
  ///
  /// In en, this message translates to:
  /// **'When one customer takes goods to several sites, shows what is due for each. For working with contractors.'**
  String get helpModuleSiteDue;

  /// No description provided for @helpModuleEmi.
  ///
  /// In en, this message translates to:
  /// **'Take part now and the rest in daily, weekly or monthly installments. The app tells you whose is due and who missed one.'**
  String get helpModuleEmi;

  /// No description provided for @helpModuleBarcodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Prints labels with the name, price and barcode to stick on your goods. Scan them later to add to a bill.'**
  String get helpModuleBarcodeLabel;

  /// The "?" beside a setting
  ///
  /// In en, this message translates to:
  /// **'What is this?'**
  String get whatIsThis;

  /// No description provided for @contactsTitle.
  ///
  /// In en, this message translates to:
  /// **'From the phone\'s contacts'**
  String get contactsTitle;

  /// No description provided for @contactsRefused.
  ///
  /// In en, this message translates to:
  /// **'The app may not see your contacts. Allow it in the phone\'s settings, or type the number.'**
  String get contactsRefused;

  /// No description provided for @contactsNobody.
  ///
  /// In en, this message translates to:
  /// **'Nobody called \"{name}\" in your contacts. Everyone is below:'**
  String contactsNobody(String name);

  /// No description provided for @contactsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No contacts on this phone'**
  String get contactsEmpty;

  /// Tooltip of the button that changes a bill line to its other unit
  ///
  /// In en, this message translates to:
  /// **'Switch to {unit}'**
  String switchToUnit(String unit);

  /// What a service (a repair, labour, a ride) costs the customer
  ///
  /// In en, this message translates to:
  /// **'Service charge'**
  String get serviceCharge;

  /// No description provided for @serviceChargeHelp.
  ///
  /// In en, this message translates to:
  /// **'You can change it when selling. Left empty, you type it then.'**
  String get serviceChargeHelp;

  /// No description provided for @serviceNameHint.
  ///
  /// In en, this message translates to:
  /// **'Such as TV repair, labour, transport'**
  String get serviceNameHint;

  /// No description provided for @servicesTotal.
  ///
  /// In en, this message translates to:
  /// **'From services in all'**
  String get servicesTotal;

  /// No description provided for @serviceTimes.
  ///
  /// In en, this message translates to:
  /// **'{count} times'**
  String serviceTimes(String count);

  /// The button on a new purchase that opens the list of products
  ///
  /// In en, this message translates to:
  /// **'Add purchased item'**
  String get addPurchaseItem;

  /// No description provided for @serviceHistory.
  ///
  /// In en, this message translates to:
  /// **'Sales of this service'**
  String get serviceHistory;

  /// No description provided for @serviceChargeNeeded.
  ///
  /// In en, this message translates to:
  /// **'Type the charge, or 0 if it is free'**
  String get serviceChargeNeeded;

  /// No description provided for @typeServiceCharge.
  ///
  /// In en, this message translates to:
  /// **'Type the charge'**
  String get typeServiceCharge;

  /// No description provided for @forTheCustomer.
  ///
  /// In en, this message translates to:
  /// **'For the customer'**
  String get forTheCustomer;

  /// No description provided for @toSendToSupplier.
  ///
  /// In en, this message translates to:
  /// **'To send to the supplier'**
  String get toSendToSupplier;

  /// No description provided for @nobodyWaiting.
  ///
  /// In en, this message translates to:
  /// **'No customer is waiting'**
  String get nobodyWaiting;

  /// No description provided for @nobodyWaitingHint.
  ///
  /// In en, this message translates to:
  /// **'When something comes back, scan it or find its memo above.'**
  String get nobodyWaitingHint;

  /// No description provided for @noUnitsToSend.
  ///
  /// In en, this message translates to:
  /// **'Nothing to send'**
  String get noUnitsToSend;

  /// No description provided for @noUnitsToSendHint.
  ///
  /// In en, this message translates to:
  /// **'When you replace an item from stock, the faulty one comes here by itself.'**
  String get noUnitsToSendHint;

  /// No description provided for @nothingAtSuppliers.
  ///
  /// In en, this message translates to:
  /// **'Nothing is at a supplier'**
  String get nothingAtSuppliers;

  /// No description provided for @claimGoodsIn.
  ///
  /// In en, this message translates to:
  /// **'The goods are in'**
  String get claimGoodsIn;

  /// No description provided for @claimRepairToday.
  ///
  /// In en, this message translates to:
  /// **'Taken for repair today'**
  String get claimRepairToday;

  /// No description provided for @claimRepairDays.
  ///
  /// In en, this message translates to:
  /// **'In repair for {count} days'**
  String claimRepairDays(String count);

  /// No description provided for @claimWaitsForStock.
  ///
  /// In en, this message translates to:
  /// **'Not in stock, give it when it comes'**
  String get claimWaitsForStock;

  /// No description provided for @claimUndecided.
  ///
  /// In en, this message translates to:
  /// **'Taken in, not decided yet'**
  String get claimUndecided;

  /// No description provided for @promisedBy.
  ///
  /// In en, this message translates to:
  /// **'promised {date}'**
  String promisedBy(String date);

  /// No description provided for @giveToCustomer.
  ///
  /// In en, this message translates to:
  /// **'Hand it to the customer'**
  String get giveToCustomer;

  /// No description provided for @decideNow.
  ///
  /// In en, this message translates to:
  /// **'Decide what to do'**
  String get decideNow;

  /// No description provided for @checkWarranty.
  ///
  /// In en, this message translates to:
  /// **'Check a warranty'**
  String get checkWarranty;

  /// No description provided for @underWarranty.
  ///
  /// In en, this message translates to:
  /// **'Under warranty'**
  String get underWarranty;

  /// No description provided for @warrantyDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} days left'**
  String warrantyDaysLeft(String count);

  /// No description provided for @warrantyLastDay.
  ///
  /// In en, this message translates to:
  /// **'Today is the last day'**
  String get warrantyLastDay;

  /// No description provided for @warrantyOver.
  ///
  /// In en, this message translates to:
  /// **'Warranty is over'**
  String get warrantyOver;

  /// No description provided for @warrantyEndedAgo.
  ///
  /// In en, this message translates to:
  /// **'It ended {count} days ago'**
  String warrantyEndedAgo(String count);

  /// No description provided for @boughtOn.
  ///
  /// In en, this message translates to:
  /// **'Bought on'**
  String get boughtOn;

  /// No description provided for @whatIsWrong.
  ///
  /// In en, this message translates to:
  /// **'What is wrong?'**
  String get whatIsWrong;

  /// No description provided for @fineToSkip.
  ///
  /// In en, this message translates to:
  /// **'(fine to skip)'**
  String get fineToSkip;

  /// No description provided for @problemDead.
  ///
  /// In en, this message translates to:
  /// **'Won\'t turn on'**
  String get problemDead;

  /// No description provided for @problemWeak.
  ///
  /// In en, this message translates to:
  /// **'Doesn\'t work right'**
  String get problemWeak;

  /// No description provided for @problemHot.
  ///
  /// In en, this message translates to:
  /// **'Gets hot'**
  String get problemHot;

  /// No description provided for @problemCharge.
  ///
  /// In en, this message translates to:
  /// **'Won\'t charge'**
  String get problemCharge;

  /// No description provided for @problemBroken.
  ///
  /// In en, this message translates to:
  /// **'Broken'**
  String get problemBroken;

  /// No description provided for @writeOrPhoto.
  ///
  /// In en, this message translates to:
  /// **'Write, or add a photo'**
  String get writeOrPhoto;

  /// No description provided for @whatWillYouDo.
  ///
  /// In en, this message translates to:
  /// **'What will you do?'**
  String get whatWillYouDo;

  /// No description provided for @swapIt.
  ///
  /// In en, this message translates to:
  /// **'Replace it'**
  String get swapIt;

  /// No description provided for @repairIt.
  ///
  /// In en, this message translates to:
  /// **'Repair'**
  String get repairIt;

  /// No description provided for @repairItHint.
  ///
  /// In en, this message translates to:
  /// **'Fix it and give it back'**
  String get repairItHint;

  /// No description provided for @giveLater.
  ///
  /// In en, this message translates to:
  /// **'Give later'**
  String get giveLater;

  /// No description provided for @giveLaterHint.
  ///
  /// In en, this message translates to:
  /// **'Not in stock now'**
  String get giveLaterHint;

  /// No description provided for @otherWays.
  ///
  /// In en, this message translates to:
  /// **'Other ways'**
  String get otherWays;

  /// No description provided for @giveOtherModel.
  ///
  /// In en, this message translates to:
  /// **'Give another model'**
  String get giveOtherModel;

  /// No description provided for @refuseClaim.
  ///
  /// In en, this message translates to:
  /// **'Refuse it'**
  String get refuseClaim;

  /// No description provided for @keepForNow.
  ///
  /// In en, this message translates to:
  /// **'Take it in, decide later'**
  String get keepForNow;

  /// No description provided for @takeItIn.
  ///
  /// In en, this message translates to:
  /// **'Take it in'**
  String get takeItIn;

  /// No description provided for @swapWillDo.
  ///
  /// In en, this message translates to:
  /// **'It leaves your stock, and the faulty one goes on the list to send to the supplier.'**
  String get swapWillDo;

  /// No description provided for @newUnitSerial.
  ///
  /// In en, this message translates to:
  /// **'Serial of the new one'**
  String get newUnitSerial;

  /// No description provided for @newSerialNeeded.
  ///
  /// In en, this message translates to:
  /// **'Scan or choose the new one\'s serial'**
  String get newSerialNeeded;

  /// No description provided for @serialNotInStock.
  ///
  /// In en, this message translates to:
  /// **'{serial} is not in stock'**
  String serialNotInStock(String serial);

  /// No description provided for @extraFromCustomer.
  ///
  /// In en, this message translates to:
  /// **'Extra money from the customer'**
  String get extraFromCustomer;

  /// No description provided for @leaveEmptyIfNone.
  ///
  /// In en, this message translates to:
  /// **'Leave empty if you take none'**
  String get leaveEmptyIfNone;

  /// No description provided for @extraMemoLine.
  ///
  /// In en, this message translates to:
  /// **'Difference for {item}'**
  String extraMemoLine(String item);

  /// No description provided for @repairMemoLine.
  ///
  /// In en, this message translates to:
  /// **'Repair charge: {item}'**
  String repairMemoLine(String item);

  /// No description provided for @howManyCame.
  ///
  /// In en, this message translates to:
  /// **'How many came back?'**
  String get howManyCame;

  /// No description provided for @alreadyTakenIn.
  ///
  /// In en, this message translates to:
  /// **'Already taken in as {number}'**
  String alreadyTakenIn(String number);

  /// No description provided for @cameBackBefore.
  ///
  /// In en, this message translates to:
  /// **'Came back before'**
  String get cameBackBefore;

  /// No description provided for @alreadyReturnedUnit.
  ///
  /// In en, this message translates to:
  /// **'This one was already returned'**
  String get alreadyReturnedUnit;

  /// No description provided for @doneSwapped.
  ///
  /// In en, this message translates to:
  /// **'Replaced'**
  String get doneSwapped;

  /// No description provided for @doneSwappedHint.
  ///
  /// In en, this message translates to:
  /// **'The faulty one is on the list to send to the supplier.'**
  String get doneSwappedHint;

  /// No description provided for @doneRepair.
  ///
  /// In en, this message translates to:
  /// **'Taken in for repair'**
  String get doneRepair;

  /// No description provided for @doneRepairHint.
  ///
  /// In en, this message translates to:
  /// **'When it is fixed, tap Repair done on the Warranty page.'**
  String get doneRepairHint;

  /// No description provided for @doneLater.
  ///
  /// In en, this message translates to:
  /// **'On the waiting list'**
  String get doneLater;

  /// No description provided for @doneLaterHint.
  ///
  /// In en, this message translates to:
  /// **'The app tells you as soon as it is in stock.'**
  String get doneLaterHint;

  /// No description provided for @doneRefund.
  ///
  /// In en, this message translates to:
  /// **'The money back is written'**
  String get doneRefund;

  /// No description provided for @doneRefused.
  ///
  /// In en, this message translates to:
  /// **'Not taken, and written down'**
  String get doneRefused;

  /// No description provided for @doneKept.
  ///
  /// In en, this message translates to:
  /// **'Taken in'**
  String get doneKept;

  /// No description provided for @doneKeptHint.
  ///
  /// In en, this message translates to:
  /// **'Decide later from the Warranty page.'**
  String get doneKeptHint;

  /// No description provided for @moneyOnMemo.
  ///
  /// In en, this message translates to:
  /// **'{amount} taken on memo {number}'**
  String moneyOnMemo(String amount, String number);

  /// No description provided for @slipForCustomer.
  ///
  /// In en, this message translates to:
  /// **'Slip for the customer'**
  String get slipForCustomer;

  /// No description provided for @repairCostYours.
  ///
  /// In en, this message translates to:
  /// **'What the repair cost you'**
  String get repairCostYours;

  /// No description provided for @repairCostYoursHint.
  ///
  /// In en, this message translates to:
  /// **'Goes into Expenses by itself'**
  String get repairCostYoursHint;

  /// No description provided for @takenFromCustomer.
  ///
  /// In en, this message translates to:
  /// **'Taken from the customer'**
  String get takenFromCustomer;

  /// No description provided for @warrantyChipDays.
  ///
  /// In en, this message translates to:
  /// **'Warranty: {count} days left'**
  String warrantyChipDays(String count);

  /// No description provided for @warrantyChipOver.
  ///
  /// In en, this message translates to:
  /// **'Warranty over'**
  String get warrantyChipOver;

  /// No description provided for @stockHas.
  ///
  /// In en, this message translates to:
  /// **'{count} in stock'**
  String stockHas(String count);

  /// No description provided for @handOverWillDo.
  ///
  /// In en, this message translates to:
  /// **'It leaves your stock and is the customer\'s from now on.'**
  String get handOverWillDo;

  /// No description provided for @sendCountTogether.
  ///
  /// In en, this message translates to:
  /// **'Send {count} together'**
  String sendCountTogether(String count);

  /// No description provided for @supplierNotKnown.
  ///
  /// In en, this message translates to:
  /// **'Supplier not known'**
  String get supplierNotKnown;

  /// No description provided for @supplierNotKnownHint.
  ///
  /// In en, this message translates to:
  /// **'No purchase of these is in the app. Choose who to send them to.'**
  String get supplierNotKnownHint;

  /// No description provided for @changeSupplier.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeSupplier;

  /// No description provided for @supplierSlipNo.
  ///
  /// In en, this message translates to:
  /// **'Supplier\'s slip number'**
  String get supplierSlipNo;

  /// No description provided for @sentCountTo.
  ///
  /// In en, this message translates to:
  /// **'{count} sent to {name}'**
  String sentCountTo(String count, String name);

  /// No description provided for @giveListWithGoods.
  ///
  /// In en, this message translates to:
  /// **'Give this list with the goods, so nothing goes missing.'**
  String get giveListWithGoods;

  /// No description provided for @goodsList.
  ///
  /// In en, this message translates to:
  /// **'List of the goods'**
  String get goodsList;

  /// No description provided for @pdfProblem.
  ///
  /// In en, this message translates to:
  /// **'Problem'**
  String get pdfProblem;

  /// No description provided for @pdfWarrantyGoods.
  ///
  /// In en, this message translates to:
  /// **'Goods sent for warranty'**
  String get pdfWarrantyGoods;

  /// No description provided for @withThemCount.
  ///
  /// In en, this message translates to:
  /// **'{count} with them'**
  String withThemCount(String count);

  /// No description provided for @lateCount.
  ///
  /// In en, this message translates to:
  /// **'{count} late'**
  String lateCount(String count);

  /// No description provided for @writeWhatCame.
  ///
  /// In en, this message translates to:
  /// **'Write what came'**
  String get writeWhatCame;

  /// No description provided for @whatCameBack.
  ///
  /// In en, this message translates to:
  /// **'What came back'**
  String get whatCameBack;

  /// No description provided for @tickWhatCame.
  ///
  /// In en, this message translates to:
  /// **'Tick the ones the supplier has answered for.'**
  String get tickWhatCame;

  /// No description provided for @whatSupplierDid.
  ///
  /// In en, this message translates to:
  /// **'What did the supplier do?'**
  String get whatSupplierDid;

  /// No description provided for @outcomeReplaced.
  ///
  /// In en, this message translates to:
  /// **'Gave another'**
  String get outcomeReplaced;

  /// No description provided for @outcomeRepaired.
  ///
  /// In en, this message translates to:
  /// **'Repaired it'**
  String get outcomeRepaired;

  /// No description provided for @outcomeCredited.
  ///
  /// In en, this message translates to:
  /// **'Took it off the account'**
  String get outcomeCredited;

  /// No description provided for @outcomeRefused.
  ///
  /// In en, this message translates to:
  /// **'Gave nothing'**
  String get outcomeRefused;

  /// No description provided for @outcomeReplacedHint.
  ///
  /// In en, this message translates to:
  /// **'The new unit goes into your stock.'**
  String get outcomeReplacedHint;

  /// No description provided for @outcomeRepairedHint.
  ///
  /// In en, this message translates to:
  /// **'It goes back into your stock.'**
  String get outcomeRepairedHint;

  /// No description provided for @outcomeRepairedWaitingHint.
  ///
  /// In en, this message translates to:
  /// **'{name} is waiting for it. It is theirs to collect.'**
  String outcomeRepairedWaitingHint(String name);

  /// No description provided for @outcomeCreditedHint.
  ///
  /// In en, this message translates to:
  /// **'You will owe the supplier this much less.'**
  String get outcomeCreditedHint;

  /// No description provided for @outcomeRefusedHint.
  ///
  /// In en, this message translates to:
  /// **'It is only written down. No stock or money moves.'**
  String get outcomeRefusedHint;

  /// No description provided for @customerStillWaits.
  ///
  /// In en, this message translates to:
  /// **'{name} is still waiting: decide again what to give.'**
  String customerStillWaits(String name);

  /// No description provided for @amountTakenOff.
  ///
  /// In en, this message translates to:
  /// **'How much did they take off?'**
  String get amountTakenOff;

  /// No description provided for @gaveOtherModel.
  ///
  /// In en, this message translates to:
  /// **'Another model'**
  String get gaveOtherModel;

  /// No description provided for @supplierCharged.
  ///
  /// In en, this message translates to:
  /// **'They charged extra'**
  String get supplierCharged;

  /// No description provided for @chargedEach.
  ///
  /// In en, this message translates to:
  /// **'Charged for each'**
  String get chargedEach;

  /// No description provided for @supplierChargedHint.
  ///
  /// In en, this message translates to:
  /// **'It is added to what you owe them.'**
  String get supplierChargedHint;

  /// No description provided for @howManyArrived.
  ///
  /// In en, this message translates to:
  /// **'How many came'**
  String get howManyArrived;

  /// No description provided for @restNotGiven.
  ///
  /// In en, this message translates to:
  /// **'The other {count} will be written as not given.'**
  String restNotGiven(String count);

  /// No description provided for @newSerialsNeeded.
  ///
  /// In en, this message translates to:
  /// **'Write the new serial'**
  String get newSerialsNeeded;

  /// No description provided for @supplierMemoNo.
  ///
  /// In en, this message translates to:
  /// **'Supplier\'s memo number'**
  String get supplierMemoNo;

  /// No description provided for @writeDown.
  ///
  /// In en, this message translates to:
  /// **'Write down'**
  String get writeDown;

  /// No description provided for @emptyIfNoNumber.
  ///
  /// In en, this message translates to:
  /// **'Leave empty if there is none'**
  String get emptyIfNoNumber;

  /// No description provided for @writeDownCount.
  ///
  /// In en, this message translates to:
  /// **'Write down ({count})'**
  String writeDownCount(String count);

  /// No description provided for @writtenDown.
  ///
  /// In en, this message translates to:
  /// **'Written down'**
  String get writtenDown;

  /// No description provided for @writtenDownServed.
  ///
  /// In en, this message translates to:
  /// **'Written down. {count} waiting customers can have theirs now.'**
  String writtenDownServed(String count);

  /// No description provided for @undoSupplierSaid.
  ///
  /// In en, this message translates to:
  /// **'This was a mistake'**
  String get undoSupplierSaid;

  /// No description provided for @undoSupplierSaidHint.
  ///
  /// In en, this message translates to:
  /// **'What was written is taken back, and the unit shows as still with the supplier.'**
  String get undoSupplierSaidHint;

  /// No description provided for @undoSent.
  ///
  /// In en, this message translates to:
  /// **'It was not sent'**
  String get undoSent;

  /// No description provided for @undoSentHint.
  ///
  /// In en, this message translates to:
  /// **'The unit goes back among those to send.'**
  String get undoSentHint;

  /// No description provided for @takenBack.
  ///
  /// In en, this message translates to:
  /// **'Taken back'**
  String get takenBack;

  /// No description provided for @openReplacementPurchase.
  ///
  /// In en, this message translates to:
  /// **'Open the purchase it came on'**
  String get openReplacementPurchase;

  /// No description provided for @ownUnitBack.
  ///
  /// In en, this message translates to:
  /// **'Repaired and back'**
  String get ownUnitBack;

  /// No description provided for @ownUnitBackHint.
  ///
  /// In en, this message translates to:
  /// **'The supplier repaired it. Give it back to the customer.'**
  String get ownUnitBackHint;

  /// No description provided for @supplierAnswer.
  ///
  /// In en, this message translates to:
  /// **'What the supplier did'**
  String get supplierAnswer;

  /// No description provided for @takenOffAccount.
  ///
  /// In en, this message translates to:
  /// **'Taken off the account'**
  String get takenOffAccount;

  /// No description provided for @warrantyGoods.
  ///
  /// In en, this message translates to:
  /// **'Warranty goods'**
  String get warrantyGoods;

  /// No description provided for @warrantyGoodsOwed.
  ///
  /// In en, this message translates to:
  /// **'{count} warranty units owed to you'**
  String warrantyGoodsOwed(String count);

  /// No description provided for @warrantyGoodsOwedHint.
  ///
  /// In en, this message translates to:
  /// **'Came with this memo? Tick them in.'**
  String get warrantyGoodsOwedHint;

  /// No description provided for @tickOnThisMemo.
  ///
  /// In en, this message translates to:
  /// **'Tick the ones whose replacement came with this memo.'**
  String get tickOnThisMemo;

  /// No description provided for @otherAnswersElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Repaired, money taken off, or nothing given? Write that from Warranty, under At the supplier.'**
  String get otherAnswersElsewhere;

  /// No description provided for @addToMemo.
  ///
  /// In en, this message translates to:
  /// **'Add to the memo'**
  String get addToMemo;

  /// No description provided for @addToMemoCount.
  ///
  /// In en, this message translates to:
  /// **'Add to the memo ({count})'**
  String addToMemoCount(String count);

  /// No description provided for @chargeOnMemoHint.
  ///
  /// In en, this message translates to:
  /// **'It is added to this memo.'**
  String get chargeOnMemoHint;

  /// No description provided for @owedAgain.
  ///
  /// In en, this message translates to:
  /// **'The supplier owes it again.'**
  String get owedAgain;

  /// No description provided for @warrantyGoodsTakenOff.
  ///
  /// In en, this message translates to:
  /// **'Another supplier, so the warranty goods were taken off.'**
  String get warrantyGoodsTakenOff;

  /// No description provided for @takeWarrantyOffFirst.
  ///
  /// In en, this message translates to:
  /// **'Take the warranty goods off first, then change the supplier.'**
  String get takeWarrantyOffFirst;

  /// No description provided for @draftWithoutWarranty.
  ///
  /// In en, this message translates to:
  /// **'A draft does not keep warranty goods. Tick them again when you receive the stock.'**
  String get draftWithoutWarranty;

  /// No description provided for @warrantyOwedAfterDelete.
  ///
  /// In en, this message translates to:
  /// **'The supplier owes the warranty goods on it again.'**
  String get warrantyOwedAfterDelete;

  /// No description provided for @helpSmsEventWarrantyReady.
  ///
  /// In en, this message translates to:
  /// **'Texts a customer who is waiting, by itself, once their warranty item can be collected. It goes once, in the daytime, about an hour after the goods come in.'**
  String get helpSmsEventWarrantyReady;

  /// No description provided for @smsEventWarrantyReady.
  ///
  /// In en, this message translates to:
  /// **'Warranty item is ready'**
  String get smsEventWarrantyReady;

  /// No description provided for @smsEventWarrantyReadyHelp.
  ///
  /// In en, this message translates to:
  /// **'Goes by itself, in the daytime, about an hour after a waiting customer\'s item comes in. Each one costs an SMS.'**
  String get smsEventWarrantyReadyHelp;

  /// No description provided for @smsPlaceholderItem.
  ///
  /// In en, this message translates to:
  /// **'The item that is ready'**
  String get smsPlaceholderItem;

  /// No description provided for @smsPlaceholderClaim.
  ///
  /// In en, this message translates to:
  /// **'The warranty claim number'**
  String get smsPlaceholderClaim;

  /// No description provided for @customerTextedOn.
  ///
  /// In en, this message translates to:
  /// **'The customer was texted on {date}.'**
  String customerTextedOn(String date);

  /// No description provided for @sitesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Site, customer or address'**
  String get sitesSearchHint;

  /// No description provided for @noSitesHint.
  ///
  /// In en, this message translates to:
  /// **'While selling, pick the customer\'s site (or add one). It shows here with everything sent there.'**
  String get noSitesHint;

  /// No description provided for @noSiteFound.
  ///
  /// In en, this message translates to:
  /// **'No site matches'**
  String get noSiteFound;

  /// No description provided for @siteNothingSent.
  ///
  /// In en, this message translates to:
  /// **'Nothing sent yet'**
  String get siteNothingSent;

  /// No description provided for @sitesDueInAll.
  ///
  /// In en, this message translates to:
  /// **'Due on all sites'**
  String get sitesDueInAll;

  /// No description provided for @siteLastSale.
  ///
  /// In en, this message translates to:
  /// **'Last sale {date}'**
  String siteLastSale(String date);

  /// No description provided for @siteBilled.
  ///
  /// In en, this message translates to:
  /// **'Billed'**
  String get siteBilled;

  /// No description provided for @siteReturned.
  ///
  /// In en, this message translates to:
  /// **'Returned'**
  String get siteReturned;

  /// No description provided for @siteCredit.
  ///
  /// In en, this message translates to:
  /// **'{amount} more came in than is owed here. It is on the customer\'s account.'**
  String siteCredit(String amount);

  /// No description provided for @siteWholeDue.
  ///
  /// In en, this message translates to:
  /// **'Due over all dates: {amount}'**
  String siteWholeDue(String amount);

  /// No description provided for @sitePaymentsTab.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get sitePaymentsTab;

  /// No description provided for @noSitePayments.
  ///
  /// In en, this message translates to:
  /// **'Nothing received yet'**
  String get noSitePayments;

  /// No description provided for @sitePaidAtSale.
  ///
  /// In en, this message translates to:
  /// **'With the sale'**
  String get sitePaidAtSale;

  /// No description provided for @siteCashBack.
  ///
  /// In en, this message translates to:
  /// **'Paid back for a return'**
  String get siteCashBack;

  /// No description provided for @siteReturnOf.
  ///
  /// In en, this message translates to:
  /// **'Returned: {name}'**
  String siteReturnOf(String name);

  /// No description provided for @siteSentAndBack.
  ///
  /// In en, this message translates to:
  /// **'Sent {sent}, returned {returned}'**
  String siteSentAndBack(String sent, String returned);

  /// No description provided for @pdfSiteTitle.
  ///
  /// In en, this message translates to:
  /// **'Site account'**
  String get pdfSiteTitle;

  /// No description provided for @pdfSiteDates.
  ///
  /// In en, this message translates to:
  /// **'Dates: {from} to {to}'**
  String pdfSiteDates(String from, String to);

  /// No description provided for @pdfSiteProducts.
  ///
  /// In en, this message translates to:
  /// **'Total of each product'**
  String get pdfSiteProducts;

  /// No description provided for @pdfSitePayments.
  ///
  /// In en, this message translates to:
  /// **'Money received'**
  String get pdfSitePayments;

  /// No description provided for @wontSend.
  ///
  /// In en, this message translates to:
  /// **'Will not send'**
  String get wontSend;

  /// No description provided for @wontSendTitle.
  ///
  /// In en, this message translates to:
  /// **'Take {count} off this list?'**
  String wontSendTitle(String count);

  /// No description provided for @wontSendHint.
  ///
  /// In en, this message translates to:
  /// **'They will not be sent to a supplier. To bring one back, open its claim.'**
  String get wontSendHint;

  /// No description provided for @wontSendDone.
  ///
  /// In en, this message translates to:
  /// **'Taken off the list'**
  String get wontSendDone;

  /// No description provided for @wontBeSentSince.
  ///
  /// In en, this message translates to:
  /// **'Will not be sent to a supplier. Written down on {date}.'**
  String wontBeSentSince(String date);

  /// No description provided for @putBackToSend.
  ///
  /// In en, this message translates to:
  /// **'Put back on the list to send'**
  String get putBackToSend;

  /// No description provided for @stockValueTotal.
  ///
  /// In en, this message translates to:
  /// **'Total stock value'**
  String get stockValueTotal;

  /// No description provided for @stockValueAtCostHint.
  ///
  /// In en, this message translates to:
  /// **'What the goods in stock cost you'**
  String get stockValueAtCostHint;

  /// No description provided for @atMostAtOnce.
  ///
  /// In en, this message translates to:
  /// **'At most {count} at a time. Write these down first, then the rest.'**
  String atMostAtOnce(String count);

  /// No description provided for @forAnotherNoMoney.
  ///
  /// In en, this message translates to:
  /// **'For another unit. The supplier\'s account does not change.'**
  String get forAnotherNoMoney;

  /// No description provided for @siteMemoOver.
  ///
  /// In en, this message translates to:
  /// **'{amount} over'**
  String siteMemoOver(String amount);

  /// No description provided for @siteNotChosen.
  ///
  /// In en, this message translates to:
  /// **'No site chosen'**
  String get siteNotChosen;

  /// No description provided for @pickSite.
  ///
  /// In en, this message translates to:
  /// **'Choose site'**
  String get pickSite;

  /// No description provided for @changeSite.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeSite;

  /// No description provided for @notForASite.
  ///
  /// In en, this message translates to:
  /// **'Not for a site'**
  String get notForASite;

  /// No description provided for @featureSupplierLogin.
  ///
  /// In en, this message translates to:
  /// **'Login for suppliers'**
  String get featureSupplierLogin;

  /// No description provided for @supplierStockTitle.
  ///
  /// In en, this message translates to:
  /// **'Let them see your stock'**
  String get supplierStockTitle;

  /// No description provided for @supplierStockIntro.
  ///
  /// In en, this message translates to:
  /// **'They sign in to this app with their own mobile number and see only how much of their products you have. No prices, no profit, no customers.'**
  String get supplierStockIntro;

  /// No description provided for @supplierLetIn.
  ///
  /// In en, this message translates to:
  /// **'Give them a login'**
  String get supplierLetIn;

  /// No description provided for @supplierLoginNumber.
  ///
  /// In en, this message translates to:
  /// **'The mobile number they sign in with'**
  String get supplierLoginNumber;

  /// No description provided for @supplierLoginOn.
  ///
  /// In en, this message translates to:
  /// **'Sees your stock in the app'**
  String get supplierLoginOn;

  /// No description provided for @supplierNotIn.
  ///
  /// In en, this message translates to:
  /// **'Has not signed in yet'**
  String get supplierNotIn;

  /// No description provided for @supplierLooked.
  ///
  /// In en, this message translates to:
  /// **'Last looked: {when}'**
  String supplierLooked(String when);

  /// No description provided for @supplierNotLooked.
  ///
  /// In en, this message translates to:
  /// **'Signed in, has not looked at the stock yet'**
  String get supplierNotLooked;

  /// No description provided for @supplierSees.
  ///
  /// In en, this message translates to:
  /// **'What they see: {count} products'**
  String supplierSees(String count);

  /// No description provided for @supplierItemsHint.
  ///
  /// In en, this message translates to:
  /// **'Everything you bought from them is here. Turn off what they should not see.'**
  String get supplierItemsHint;

  /// No description provided for @supplierNoItems.
  ///
  /// In en, this message translates to:
  /// **'Nothing bought from them yet'**
  String get supplierNoItems;

  /// No description provided for @supplierNoItemsHint.
  ///
  /// In en, this message translates to:
  /// **'What you buy from them shows up here by itself. You can also add a product.'**
  String get supplierNoItemsHint;

  /// No description provided for @supplierTell.
  ///
  /// In en, this message translates to:
  /// **'Tell them'**
  String get supplierTell;

  /// No description provided for @supplierInvite.
  ///
  /// In en, this message translates to:
  /// **'{shop} lets you see the stock of your products in the My Store app. Install it and sign in with {phone}: {link}'**
  String supplierInvite(String shop, String phone, String link);

  /// No description provided for @supplierChangeNumber.
  ///
  /// In en, this message translates to:
  /// **'Change the number'**
  String get supplierChangeNumber;

  /// No description provided for @supplierChangeNumberHint.
  ///
  /// In en, this message translates to:
  /// **'Whoever had the old number can no longer see your stock.'**
  String get supplierChangeNumberHint;

  /// No description provided for @supplierStop.
  ///
  /// In en, this message translates to:
  /// **'Stop showing'**
  String get supplierStop;

  /// No description provided for @supplierStopBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will no longer see your stock. What you asked them for stays in your list.'**
  String supplierStopBody(String name);

  /// No description provided for @supplierNumberInUse.
  ///
  /// In en, this message translates to:
  /// **'{name} already signs in with this number.'**
  String supplierNumberInUse(String name);

  /// No description provided for @askForGoods.
  ///
  /// In en, this message translates to:
  /// **'Ask for goods'**
  String get askForGoods;

  /// No description provided for @goodsRequests.
  ///
  /// In en, this message translates to:
  /// **'Goods asked for'**
  String get goodsRequests;

  /// No description provided for @goodsRequestsHint.
  ///
  /// In en, this message translates to:
  /// **'Ask a supplier for goods in the app and see their answer'**
  String get goodsRequestsHint;

  /// No description provided for @noGoodsRequests.
  ///
  /// In en, this message translates to:
  /// **'Nothing asked for yet'**
  String get noGoodsRequests;

  /// No description provided for @noGoodsRequestsHint.
  ///
  /// In en, this message translates to:
  /// **'Open a supplier in the ledger and give them a login. Then you can ask them for goods here.'**
  String get noGoodsRequestsHint;

  /// No description provided for @requestSent.
  ///
  /// In en, this message translates to:
  /// **'No answer yet'**
  String get requestSent;

  /// No description provided for @requestAccepted.
  ///
  /// In en, this message translates to:
  /// **'Will send'**
  String get requestAccepted;

  /// No description provided for @requestPartial.
  ///
  /// In en, this message translates to:
  /// **'Will send part'**
  String get requestPartial;

  /// No description provided for @requestDeclined.
  ///
  /// In en, this message translates to:
  /// **'Can\'t send'**
  String get requestDeclined;

  /// No description provided for @requestReceived.
  ///
  /// In en, this message translates to:
  /// **'Goods are in'**
  String get requestReceived;

  /// No description provided for @requestsOpen.
  ///
  /// In en, this message translates to:
  /// **'Going on'**
  String get requestsOpen;

  /// No description provided for @requestsDone.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get requestsDone;

  /// No description provided for @requestPickHint.
  ///
  /// In en, this message translates to:
  /// **'What is running out comes first. Say how many you want.'**
  String get requestPickHint;

  /// No description provided for @requestReview.
  ///
  /// In en, this message translates to:
  /// **'Send to {name}?'**
  String requestReview(String name);

  /// No description provided for @requestNote.
  ///
  /// In en, this message translates to:
  /// **'Note (if any)'**
  String get requestNote;

  /// No description provided for @requestNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Needed by Friday'**
  String get requestNoteHint;

  /// No description provided for @requestWasSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to their app'**
  String get requestWasSent;

  /// No description provided for @requestNotSignedIn.
  ///
  /// In en, this message translates to:
  /// **'They have not signed in to the app yet. They will see this when they do.'**
  String get requestNotSignedIn;

  /// No description provided for @requestAsked.
  ///
  /// In en, this message translates to:
  /// **'Asked'**
  String get requestAsked;

  /// No description provided for @requestWillSend.
  ///
  /// In en, this message translates to:
  /// **'Will send'**
  String get requestWillSend;

  /// No description provided for @requestProducts.
  ///
  /// In en, this message translates to:
  /// **'{count} products'**
  String requestProducts(String count);

  /// No description provided for @goodsArrived.
  ///
  /// In en, this message translates to:
  /// **'Goods are in: add to stock'**
  String get goodsArrived;

  /// No description provided for @goodsAlreadyIn.
  ///
  /// In en, this message translates to:
  /// **'Already in stock, close it'**
  String get goodsAlreadyIn;

  /// No description provided for @cancelRequest.
  ///
  /// In en, this message translates to:
  /// **'No longer needed'**
  String get cancelRequest;

  /// No description provided for @cancelRequestBody.
  ///
  /// In en, this message translates to:
  /// **'They will be told you no longer need these goods.'**
  String get cancelRequestBody;

  /// No description provided for @stockCountNow.
  ///
  /// In en, this message translates to:
  /// **'{count} in stock'**
  String stockCountNow(String count);

  /// No description provided for @shopsISupply.
  ///
  /// In en, this message translates to:
  /// **'Shops you supply'**
  String get shopsISupply;

  /// No description provided for @asSupplier.
  ///
  /// In en, this message translates to:
  /// **'As a supplier'**
  String get asSupplier;

  /// No description provided for @supplierHomeHint.
  ///
  /// In en, this message translates to:
  /// **'See the stock of your products, and what the shops need.'**
  String get supplierHomeHint;

  /// No description provided for @newGoodsRequests.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your answer'**
  String get newGoodsRequests;

  /// No description provided for @noNewRequests.
  ///
  /// In en, this message translates to:
  /// **'No shop is waiting for an answer'**
  String get noNewRequests;

  /// No description provided for @shopNotSharing.
  ///
  /// In en, this message translates to:
  /// **'This shop is not showing its stock now'**
  String get shopNotSharing;

  /// No description provided for @shopNotSharingHint.
  ///
  /// In en, this message translates to:
  /// **'You will see it here again when they turn it back on.'**
  String get shopNotSharingHint;

  /// No description provided for @shopNoItems.
  ///
  /// In en, this message translates to:
  /// **'This shop has none of your products yet'**
  String get shopNoItems;

  /// No description provided for @onlyRunningOut.
  ///
  /// In en, this message translates to:
  /// **'Running out'**
  String get onlyRunningOut;

  /// No description provided for @nothingRunningOut.
  ///
  /// In en, this message translates to:
  /// **'Nothing is running out'**
  String get nothingRunningOut;

  /// No description provided for @leaveShopTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop supplying {shop} here?'**
  String leaveShopTitle(String shop);

  /// No description provided for @leaveShopBody.
  ///
  /// In en, this message translates to:
  /// **'You will not see this shop any more. They can add you again.'**
  String get leaveShopBody;

  /// No description provided for @leaveShop.
  ///
  /// In en, this message translates to:
  /// **'Remove this shop'**
  String get leaveShop;

  /// No description provided for @shopAsked.
  ///
  /// In en, this message translates to:
  /// **'{shop} needs'**
  String shopAsked(String shop);

  /// No description provided for @howManyWillYouSend.
  ///
  /// In en, this message translates to:
  /// **'How many will you send?'**
  String get howManyWillYouSend;

  /// No description provided for @sendAllOfIt.
  ///
  /// In en, this message translates to:
  /// **'Will send all'**
  String get sendAllOfIt;

  /// No description provided for @sendThisMuch.
  ///
  /// In en, this message translates to:
  /// **'Will send this much'**
  String get sendThisMuch;

  /// No description provided for @cannotSend.
  ///
  /// In en, this message translates to:
  /// **'Can\'t send'**
  String get cannotSend;

  /// No description provided for @cannotSendTitle.
  ///
  /// In en, this message translates to:
  /// **'Tell them you can\'t send it?'**
  String get cannotSendTitle;

  /// No description provided for @answerNote.
  ///
  /// In en, this message translates to:
  /// **'A word to the shop (if any)'**
  String get answerNote;

  /// No description provided for @answerNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Will reach you tomorrow morning'**
  String get answerNoteHint;

  /// No description provided for @answerSent.
  ///
  /// In en, this message translates to:
  /// **'The shop has been told'**
  String get answerSent;

  /// No description provided for @changeAnswer.
  ///
  /// In en, this message translates to:
  /// **'Change the answer'**
  String get changeAnswer;

  /// No description provided for @yourAnswer.
  ///
  /// In en, this message translates to:
  /// **'Your answer'**
  String get yourAnswer;

  /// No description provided for @youWillSend.
  ///
  /// In en, this message translates to:
  /// **'You will send'**
  String get youWillSend;

  /// No description provided for @youWillSendPart.
  ///
  /// In en, this message translates to:
  /// **'You will send part'**
  String get youWillSendPart;

  /// No description provided for @youCannotSend.
  ///
  /// In en, this message translates to:
  /// **'You can\'t send'**
  String get youCannotSend;

  /// No description provided for @shopGotGoods.
  ///
  /// In en, this message translates to:
  /// **'The shop got the goods'**
  String get shopGotGoods;

  /// No description provided for @shopCalledOff.
  ///
  /// In en, this message translates to:
  /// **'The shop no longer needs it'**
  String get shopCalledOff;

  /// No description provided for @openYourShop.
  ///
  /// In en, this message translates to:
  /// **'Keep your own shop here too'**
  String get openYourShop;

  /// No description provided for @showOlder.
  ///
  /// In en, this message translates to:
  /// **'Show older'**
  String get showOlder;

  /// No description provided for @noProductFound.
  ///
  /// In en, this message translates to:
  /// **'No product matches'**
  String get noProductFound;

  /// No description provided for @suppliedShops.
  ///
  /// In en, this message translates to:
  /// **'Shops'**
  String get suppliedShops;

  /// No description provided for @addAnotherProduct.
  ///
  /// In en, this message translates to:
  /// **'Add another product'**
  String get addAnotherProduct;

  /// No description provided for @yourNote.
  ///
  /// In en, this message translates to:
  /// **'Your note'**
  String get yourNote;

  /// No description provided for @sendRequest.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get sendRequest;

  /// No description provided for @requestNotOpen.
  ///
  /// In en, this message translates to:
  /// **'This request is finished already.'**
  String get requestNotOpen;

  /// No description provided for @liveStarting.
  ///
  /// In en, this message translates to:
  /// **'Getting the camera ready…'**
  String get liveStarting;

  /// No description provided for @livePointAt.
  ///
  /// In en, this message translates to:
  /// **'Hold the product inside the square'**
  String get livePointAt;

  /// No description provided for @liveTooDark.
  ///
  /// In en, this message translates to:
  /// **'It\'s too dark. Turn on the light.'**
  String get liveTooDark;

  /// No description provided for @liveHoldSteady.
  ///
  /// In en, this message translates to:
  /// **'Hold it steady for a moment'**
  String get liveHoldSteady;

  /// No description provided for @liveKnows.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Knows 1 product} other{Knows {count} products}}'**
  String liveKnows(int count);

  /// No description provided for @liveKnowsNone.
  ///
  /// In en, this message translates to:
  /// **'It knows no product yet. Show it one, and pick its name once.'**
  String get liveKnowsNone;

  /// No description provided for @liveWhich.
  ///
  /// In en, this message translates to:
  /// **'Which one is it?'**
  String get liveWhich;

  /// No description provided for @liveUnknown.
  ///
  /// In en, this message translates to:
  /// **'Can\'t tell which product this is'**
  String get liveUnknown;

  /// No description provided for @liveUnknownTeach.
  ///
  /// In en, this message translates to:
  /// **'Pick it by name once, and the camera will know it next time.'**
  String get liveUnknownTeach;

  /// No description provided for @liveUnknownPick.
  ///
  /// In en, this message translates to:
  /// **'Pick it by name, or scan its barcode.'**
  String get liveUnknownPick;

  /// No description provided for @livePickByName.
  ///
  /// In en, this message translates to:
  /// **'Pick by name'**
  String get livePickByName;

  /// No description provided for @liveNotThis.
  ///
  /// In en, this message translates to:
  /// **'Not this'**
  String get liveNotThis;

  /// No description provided for @liveNoneOfThese.
  ///
  /// In en, this message translates to:
  /// **'None of these'**
  String get liveNoneOfThese;

  /// No description provided for @liveThisOne.
  ///
  /// In en, this message translates to:
  /// **'This one'**
  String get liveThisOne;

  /// No description provided for @liveAddToBill.
  ///
  /// In en, this message translates to:
  /// **'Add to bill'**
  String get liveAddToBill;

  /// No description provided for @liveAdded.
  ///
  /// In en, this message translates to:
  /// **'{name} added'**
  String liveAdded(String name);

  /// No description provided for @liveAddedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing added yet} =1{1 added} other{{count} added}}'**
  String liveAddedCount(int count);

  /// No description provided for @liveTeachTitle.
  ///
  /// In en, this message translates to:
  /// **'Teach the camera'**
  String get liveTeachTitle;

  /// No description provided for @liveTeachBody.
  ///
  /// In en, this message translates to:
  /// **'If it remembers this, the camera will know {name} by itself next time, on every phone of this shop.'**
  String liveTeachBody(String name);

  /// No description provided for @liveRemember.
  ///
  /// In en, this message translates to:
  /// **'Remember it'**
  String get liveRemember;

  /// No description provided for @liveJustPick.
  ///
  /// In en, this message translates to:
  /// **'Just pick it'**
  String get liveJustPick;

  /// No description provided for @liveRemembered.
  ///
  /// In en, this message translates to:
  /// **'The camera now knows {name}'**
  String liveRemembered(String name);

  /// No description provided for @liveOpen.
  ///
  /// In en, this message translates to:
  /// **'Live camera'**
  String get liveOpen;

  /// No description provided for @liveOpenBlurb.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at a product and it tells you which one it is.'**
  String get liveOpenBlurb;

  /// No description provided for @liveForget.
  ///
  /// In en, this message translates to:
  /// **'Forget what the camera was taught'**
  String get liveForget;

  /// No description provided for @liveForgetConfirm.
  ///
  /// In en, this message translates to:
  /// **'The camera will then know {name} only by its own photos.'**
  String liveForgetConfirm(String name);

  /// No description provided for @liveForgotten.
  ///
  /// In en, this message translates to:
  /// **'Forgotten'**
  String get liveForgotten;

  /// No description provided for @liveTaught.
  ///
  /// In en, this message translates to:
  /// **'The camera was taught this item'**
  String get liveTaught;

  /// No description provided for @liveTaughtViews.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Remembers 1 look of it} other{Remembers {count} looks of it}}'**
  String liveTaughtViews(int count);

  /// No description provided for @liveMaybe.
  ///
  /// In en, this message translates to:
  /// **'It looks like this one'**
  String get liveMaybe;

  /// No description provided for @catHousehold.
  ///
  /// In en, this message translates to:
  /// **'Groceries'**
  String get catHousehold;

  /// No description provided for @catHomeBills.
  ///
  /// In en, this message translates to:
  /// **'Home rent & bills'**
  String get catHomeBills;

  /// No description provided for @catEducation.
  ///
  /// In en, this message translates to:
  /// **'Education'**
  String get catEducation;

  /// No description provided for @catMedical.
  ///
  /// In en, this message translates to:
  /// **'Medical'**
  String get catMedical;

  /// No description provided for @catOwnerCash.
  ///
  /// In en, this message translates to:
  /// **'Cash taken'**
  String get catOwnerCash;

  /// No description provided for @shopExpense.
  ///
  /// In en, this message translates to:
  /// **'Shop expenses'**
  String get shopExpense;

  /// No description provided for @personalExpense.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get personalExpense;

  /// No description provided for @personalExpenseHint.
  ///
  /// In en, this message translates to:
  /// **'Leaves the cash, but does not lower the shop\'s profit.'**
  String get personalExpenseHint;

  /// No description provided for @loanExpenseHint.
  ///
  /// In en, this message translates to:
  /// **'Paying back a loan does not lower the profit. It shows on its own line.'**
  String get loanExpenseHint;

  /// No description provided for @howMuchSpent.
  ///
  /// In en, this message translates to:
  /// **'How much?'**
  String get howMuchSpent;

  /// No description provided for @pickExpenseKind.
  ///
  /// In en, this message translates to:
  /// **'Pick what it was for'**
  String get pickExpenseKind;

  /// No description provided for @whatKindOfExpense.
  ///
  /// In en, this message translates to:
  /// **'What was it for?'**
  String get whatKindOfExpense;

  /// No description provided for @moreCategories.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get moreCategories;

  /// No description provided for @writeNewCategory.
  ///
  /// In en, this message translates to:
  /// **'Write a new kind'**
  String get writeNewCategory;

  /// No description provided for @newCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'Generator oil, mosque donation…'**
  String get newCategoryHint;

  /// No description provided for @newPersonalCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'Eid shopping, gift…'**
  String get newPersonalCategoryHint;

  /// No description provided for @expenseNoteOptional.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get expenseNoteOptional;

  /// No description provided for @expenseNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Van fare to Chawkbazar'**
  String get expenseNoteHint;

  /// No description provided for @personalNoteHint.
  ///
  /// In en, this message translates to:
  /// **'School fees for December'**
  String get personalNoteHint;

  /// No description provided for @moreDetails.
  ///
  /// In en, this message translates to:
  /// **'More details'**
  String get moreDetails;

  /// No description provided for @moreExpenseDetailsHint.
  ///
  /// In en, this message translates to:
  /// **'Receipt photo, paid to, bill no., notes'**
  String get moreExpenseDetailsHint;

  /// No description provided for @saveAndAddAnother.
  ///
  /// In en, this message translates to:
  /// **'Save and add another'**
  String get saveAndAddAnother;

  /// No description provided for @onlyThis.
  ///
  /// In en, this message translates to:
  /// **'Only {name}'**
  String onlyThis(String name);

  /// No description provided for @allKinds.
  ///
  /// In en, this message translates to:
  /// **'All {count} kinds'**
  String allKinds(String count);

  /// No description provided for @showLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get showLess;

  /// No description provided for @dayTotal.
  ///
  /// In en, this message translates to:
  /// **'Total {amount}'**
  String dayTotal(String amount);

  /// No description provided for @notInProfit.
  ///
  /// In en, this message translates to:
  /// **'Not taken off the shop\'s profit'**
  String get notInProfit;

  /// No description provided for @monthAccount.
  ///
  /// In en, this message translates to:
  /// **'{month} so far'**
  String monthAccount(String month);

  /// No description provided for @accountOf.
  ///
  /// In en, this message translates to:
  /// **'Account: {range}'**
  String accountOf(String range);

  /// No description provided for @realProfit.
  ///
  /// In en, this message translates to:
  /// **'Real profit'**
  String get realProfit;

  /// No description provided for @realLoss.
  ///
  /// In en, this message translates to:
  /// **'Loss'**
  String get realLoss;

  /// No description provided for @afterExpenses.
  ///
  /// In en, this message translates to:
  /// **'After expenses'**
  String get afterExpenses;

  /// No description provided for @profitFromSales.
  ///
  /// In en, this message translates to:
  /// **'Profit from sales'**
  String get profitFromSales;

  /// No description provided for @goodsCost.
  ///
  /// In en, this message translates to:
  /// **'What the goods cost'**
  String get goodsCost;

  /// No description provided for @uncostedSales.
  ///
  /// In en, this message translates to:
  /// **'Sold with no cost price'**
  String get uncostedSales;

  /// No description provided for @uncostedSalesHelp.
  ///
  /// In en, this message translates to:
  /// **'These were typed onto the bill by hand, so the app does not know what they cost you. They are left out of the profit rather than counted as all profit. Add them as items with a cost price, and they will count.'**
  String get uncostedSalesHelp;

  /// No description provided for @leftAfterAll.
  ///
  /// In en, this message translates to:
  /// **'Left after all this'**
  String get leftAfterAll;

  /// No description provided for @leftAfterAllHelp.
  ///
  /// In en, this message translates to:
  /// **'The real profit, less your personal spending and the loan you paid back. It is not the cash in the drawer: money still due from customers and stock you bought are not in it.'**
  String get leftAfterAllHelp;

  /// No description provided for @windowSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search products, bills, customers or settings'**
  String get windowSearchHint;

  /// No description provided for @onlineNow.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get onlineNow;

  /// No description provided for @offlineNow.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offlineNow;

  /// No description provided for @toLightTheme.
  ///
  /// In en, this message translates to:
  /// **'Switch to light'**
  String get toLightTheme;

  /// No description provided for @toDarkTheme.
  ///
  /// In en, this message translates to:
  /// **'Switch to dark'**
  String get toDarkTheme;

  /// No description provided for @windowMinimize.
  ///
  /// In en, this message translates to:
  /// **'Minimize'**
  String get windowMinimize;

  /// No description provided for @windowMaximize.
  ///
  /// In en, this message translates to:
  /// **'Maximize'**
  String get windowMaximize;

  /// No description provided for @windowRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get windowRestore;

  /// No description provided for @sellThisItem.
  ///
  /// In en, this message translates to:
  /// **'Sell this'**
  String get sellThisItem;

  /// No description provided for @codeColumn.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get codeColumn;

  /// No description provided for @mobileColumn.
  ///
  /// In en, this message translates to:
  /// **'Mobile'**
  String get mobileColumn;

  /// No description provided for @toCollectOrAdvance.
  ///
  /// In en, this message translates to:
  /// **'To collect / advance'**
  String get toCollectOrAdvance;

  /// No description provided for @toPayOrAdvance.
  ///
  /// In en, this message translates to:
  /// **'To pay / advance'**
  String get toPayOrAdvance;

  /// No description provided for @homeWhoOwes.
  ///
  /// In en, this message translates to:
  /// **'Who owes you'**
  String get homeWhoOwes;

  /// No description provided for @homeOwingCount.
  ///
  /// In en, this message translates to:
  /// **'Customers who owe: {count}'**
  String homeOwingCount(String count);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['bn', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'bn':
      return AppLocalizationsBn();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
