import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_it.dart';
import 'app_localizations_pt.dart';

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

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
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
    Locale('ar'),
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('it'),
    Locale('pt'),
  ];

  /// No description provided for @myProfile.
  ///
  /// In en, this message translates to:
  /// **'My Profile'**
  String get myProfile;

  /// No description provided for @changeLanguage.
  ///
  /// In en, this message translates to:
  /// **'Change Language'**
  String get changeLanguage;

  /// No description provided for @aboutApp.
  ///
  /// In en, this message translates to:
  /// **'About App'**
  String get aboutApp;

  /// No description provided for @linkedDevices.
  ///
  /// In en, this message translates to:
  /// **'Linked devices'**
  String get linkedDevices;

  /// No description provided for @devices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get devices;

  /// No description provided for @networkError.
  ///
  /// In en, this message translates to:
  /// **'Network error'**
  String get networkError;

  /// No description provided for @anyDevicesYet.
  ///
  /// In en, this message translates to:
  /// **'Oops... There aren\'t any devices yet.'**
  String get anyDevicesYet;

  /// No description provided for @currentDevice.
  ///
  /// In en, this message translates to:
  /// **'Current device'**
  String get currentDevice;

  /// No description provided for @current.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get current;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @continueText.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueText;

  /// No description provided for @termsConditions.
  ///
  /// In en, this message translates to:
  /// **'Terms and Conditions'**
  String get termsConditions;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @shareApp.
  ///
  /// In en, this message translates to:
  /// **'Share this App'**
  String get shareApp;

  /// No description provided for @basicInformation.
  ///
  /// In en, this message translates to:
  /// **'Basic information'**
  String get basicInformation;

  /// No description provided for @accountInformation.
  ///
  /// In en, this message translates to:
  /// **'Account information'**
  String get accountInformation;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @wallet.
  ///
  /// In en, this message translates to:
  /// **'Wallet'**
  String get wallet;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @myWalletBalance.
  ///
  /// In en, this message translates to:
  /// **'My Wallet Balance'**
  String get myWalletBalance;

  /// No description provided for @activeTrips.
  ///
  /// In en, this message translates to:
  /// **'Active Trips'**
  String get activeTrips;

  /// No description provided for @trips.
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get trips;

  /// No description provided for @tripTimeline.
  ///
  /// In en, this message translates to:
  /// **'Trip Timeline'**
  String get tripTimeline;

  /// No description provided for @tripDetails.
  ///
  /// In en, this message translates to:
  /// **'Trip Details'**
  String get tripDetails;

  /// No description provided for @startTrip.
  ///
  /// In en, this message translates to:
  /// **'Start Trip'**
  String get startTrip;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @exit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get exit;

  /// No description provided for @forgetPassword.
  ///
  /// In en, this message translates to:
  /// **'Forget Password'**
  String get forgetPassword;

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

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome Back'**
  String get welcomeBack;

  /// No description provided for @rememberMe.
  ///
  /// In en, this message translates to:
  /// **'Remember Me'**
  String get rememberMe;

  /// No description provided for @dontHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? '**
  String get dontHaveAccount;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get signUp;

  /// No description provided for @logoutWarning.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to logout?'**
  String get logoutWarning;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get signOut;

  /// No description provided for @youNeedToLoginToContinue.
  ///
  /// In en, this message translates to:
  /// **'You need to login to continue.'**
  String get youNeedToLoginToContinue;

  /// No description provided for @emailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get emailAddress;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// No description provided for @signUpText.
  ///
  /// In en, this message translates to:
  /// **'Please fill in the form below to create a new account.'**
  String get signUpText;

  /// No description provided for @userName.
  ///
  /// In en, this message translates to:
  /// **'User Name'**
  String get userName;

  /// No description provided for @pleaseEnterValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email'**
  String get pleaseEnterValidEmail;

  /// No description provided for @pleaseEnterYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter email'**
  String get pleaseEnterYourEmail;

  /// No description provided for @stops.
  ///
  /// In en, this message translates to:
  /// **'Stops'**
  String get stops;

  /// No description provided for @routes.
  ///
  /// In en, this message translates to:
  /// **'Routes'**
  String get routes;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phoneNumber;

  /// No description provided for @pleaseEnterPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Please enter phone number'**
  String get pleaseEnterPhoneNumber;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @pleaseEnterAddress.
  ///
  /// In en, this message translates to:
  /// **'Please enter your address'**
  String get pleaseEnterAddress;

  /// No description provided for @noStops.
  ///
  /// In en, this message translates to:
  /// **'Oops... No stops found.'**
  String get noStops;

  /// No description provided for @noRoutes.
  ///
  /// In en, this message translates to:
  /// **'Oops... No routes found.'**
  String get noRoutes;

  /// No description provided for @warning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get warning;

  /// No description provided for @areYouSureDeleteDevice.
  ///
  /// In en, this message translates to:
  /// **'Are you sure to delete this device?'**
  String get areYouSureDeleteDevice;

  /// No description provided for @lastActive.
  ///
  /// In en, this message translates to:
  /// **'Last active  '**
  String get lastActive;

  /// No description provided for @deposit.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get deposit;

  /// No description provided for @addMoney.
  ///
  /// In en, this message translates to:
  /// **'Add Money'**
  String get addMoney;

  /// No description provided for @noTransactionsYet.
  ///
  /// In en, this message translates to:
  /// **'Oops... No transactions yet.'**
  String get noTransactionsYet;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @noTrips.
  ///
  /// In en, this message translates to:
  /// **'Oops... No trips.'**
  String get noTrips;

  /// No description provided for @sendComplaint.
  ///
  /// In en, this message translates to:
  /// **'Send Complaint'**
  String get sendComplaint;

  /// No description provided for @enterComplaint.
  ///
  /// In en, this message translates to:
  /// **'Enter your complaint'**
  String get enterComplaint;

  /// No description provided for @pleaseEnterComplaint.
  ///
  /// In en, this message translates to:
  /// **'Please enter your complaint'**
  String get pleaseEnterComplaint;

  /// No description provided for @pleaseEnterValidComplaint.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid complaint (more than 10 characters)'**
  String get pleaseEnterValidComplaint;

  /// No description provided for @paidOn.
  ///
  /// In en, this message translates to:
  /// **'Paid on '**
  String get paidOn;

  /// No description provided for @startSearch.
  ///
  /// In en, this message translates to:
  /// **'Start search'**
  String get startSearch;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @addNew.
  ///
  /// In en, this message translates to:
  /// **'+ Add new'**
  String get addNew;

  /// No description provided for @lastTrips.
  ///
  /// In en, this message translates to:
  /// **'Last Trips'**
  String get lastTrips;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @destination.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get destination;

  /// No description provided for @go.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get go;

  /// No description provided for @chooseYourTrip.
  ///
  /// In en, this message translates to:
  /// **'Choose your trip'**
  String get chooseYourTrip;

  /// No description provided for @book.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get book;

  /// No description provided for @bookTrip.
  ///
  /// In en, this message translates to:
  /// **'Book trip'**
  String get bookTrip;

  /// No description provided for @notEnoughMoney.
  ///
  /// In en, this message translates to:
  /// **'You don\'t have enough money in your wallet.'**
  String get notEnoughMoney;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @areYouSureDeletePlace.
  ///
  /// In en, this message translates to:
  /// **'Are you sure to delete this place?'**
  String get areYouSureDeletePlace;

  /// No description provided for @savePlace.
  ///
  /// In en, this message translates to:
  /// **'Save Place'**
  String get savePlace;

  /// No description provided for @newPlace.
  ///
  /// In en, this message translates to:
  /// **'New Place'**
  String get newPlace;

  /// No description provided for @addFavoritePlace.
  ///
  /// In en, this message translates to:
  /// **'Add Favorite Place'**
  String get addFavoritePlace;

  /// No description provided for @editPlace.
  ///
  /// In en, this message translates to:
  /// **'Edit Place'**
  String get editPlace;

  /// No description provided for @setAddress.
  ///
  /// In en, this message translates to:
  /// **'Set Address'**
  String get setAddress;

  /// No description provided for @noTripsMatchYourSearch.
  ///
  /// In en, this message translates to:
  /// **'Oops... There aren\'t any trip that match your search.'**
  String get noTripsMatchYourSearch;

  /// No description provided for @recentPlaces.
  ///
  /// In en, this message translates to:
  /// **'Recent Places'**
  String get recentPlaces;

  /// No description provided for @noRecentPlacesYet.
  ///
  /// In en, this message translates to:
  /// **'Oops... There aren\'t any recent places yet.'**
  String get noRecentPlacesYet;

  /// No description provided for @areYouSureLogout.
  ///
  /// In en, this message translates to:
  /// **'Are you sure to log out?'**
  String get areYouSureLogout;

  /// No description provided for @tripHasEnded.
  ///
  /// In en, this message translates to:
  /// **'Trip has ended'**
  String get tripHasEnded;

  /// No description provided for @tripNotStartedYet.
  ///
  /// In en, this message translates to:
  /// **'Trip has not started yet'**
  String get tripNotStartedYet;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPassword;

  /// No description provided for @newAccount.
  ///
  /// In en, this message translates to:
  /// **'New Account'**
  String get newAccount;

  /// No description provided for @favoritePlaces.
  ///
  /// In en, this message translates to:
  /// **'Favorite Places'**
  String get favoritePlaces;

  /// No description provided for @noFavoritePlacesYet.
  ///
  /// In en, this message translates to:
  /// **'Oops... There aren\'t any favorite places yet.'**
  String get noFavoritePlacesYet;

  /// No description provided for @addMoneyToWallet.
  ///
  /// In en, this message translates to:
  /// **'Add Money to Wallet'**
  String get addMoneyToWallet;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @from.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get from;

  /// No description provided for @price.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get price;

  /// No description provided for @ticketDetails.
  ///
  /// In en, this message translates to:
  /// **'Ticket Details'**
  String get ticketDetails;

  /// No description provided for @anyNotificationsYet.
  ///
  /// In en, this message translates to:
  /// **'Oops... There aren\'t any notifications yet.'**
  String get anyNotificationsYet;

  /// No description provided for @showMore.
  ///
  /// In en, this message translates to:
  /// **'Show More'**
  String get showMore;

  /// No description provided for @showLess.
  ///
  /// In en, this message translates to:
  /// **'Show Less'**
  String get showLess;

  /// No description provided for @alert.
  ///
  /// In en, this message translates to:
  /// **'Alert'**
  String get alert;

  /// No description provided for @markAllNotificationsAsSeen.
  ///
  /// In en, this message translates to:
  /// **'Mark all notifications as seen'**
  String get markAllNotificationsAsSeen;

  /// No description provided for @markAllAsRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all as read'**
  String get markAllAsRead;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @pay.
  ///
  /// In en, this message translates to:
  /// **'Pay'**
  String get pay;

  /// No description provided for @cash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash;

  /// No description provided for @paymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment Method'**
  String get paymentMethod;

  /// No description provided for @selectPaymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Select Payment Method'**
  String get selectPaymentMethod;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @promoCode.
  ///
  /// In en, this message translates to:
  /// **'Promo Code'**
  String get promoCode;

  /// No description provided for @enterPromoCode.
  ///
  /// In en, this message translates to:
  /// **'Enter Promo Code'**
  String get enterPromoCode;

  /// No description provided for @distance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get distance;

  /// No description provided for @requestDelete.
  ///
  /// In en, this message translates to:
  /// **'Request Delete'**
  String get requestDelete;

  /// No description provided for @discount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get discount;

  /// No description provided for @requestDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to request account deletion? If you request account deletion, your account will be deleted after 3 days. You can cancel the request if you login to your account in the upcoming 3 days'**
  String get requestDeleteMessage;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// No description provided for @doNotShowTip.
  ///
  /// In en, this message translates to:
  /// **'Don\'t show tips again'**
  String get doNotShowTip;

  /// No description provided for @noTripsYet.
  ///
  /// In en, this message translates to:
  /// **'No trips yet.'**
  String get noTripsYet;

  /// No description provided for @currentLocation.
  ///
  /// In en, this message translates to:
  /// **'Current location'**
  String get currentLocation;

  /// No description provided for @selectYourSeat.
  ///
  /// In en, this message translates to:
  /// **'Select Your Seat'**
  String get selectYourSeat;

  /// No description provided for @seatNumber.
  ///
  /// In en, this message translates to:
  /// **'Seat Number'**
  String get seatNumber;

  /// No description provided for @trip.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get trip;

  /// No description provided for @startsAt.
  ///
  /// In en, this message translates to:
  /// **'Starts at'**
  String get startsAt;

  /// No description provided for @endsAt.
  ///
  /// In en, this message translates to:
  /// **'Ends at'**
  String get endsAt;

  /// No description provided for @scheduledTrips.
  ///
  /// In en, this message translates to:
  /// **'Scheduled Trips'**
  String get scheduledTrips;

  /// No description provided for @noScheduledTripsYet.
  ///
  /// In en, this message translates to:
  /// **'Oops... No scheduled trips yet.'**
  String get noScheduledTripsYet;

  /// No description provided for @emailVerification.
  ///
  /// In en, this message translates to:
  /// **'Email Verification'**
  String get emailVerification;

  /// No description provided for @enterCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the code sent to '**
  String get enterCode;

  /// No description provided for @invalidOtp.
  ///
  /// In en, this message translates to:
  /// **'Invalid OTP'**
  String get invalidOtp;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Code resent'**
  String get resendCode;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'VERIFY'**
  String get verify;

  /// No description provided for @youHaveExceedAllowedReservationsForThisTrip.
  ///
  /// In en, this message translates to:
  /// **'You have exceed allowed reservations for this trip.'**
  String get youHaveExceedAllowedReservationsForThisTrip;

  /// No description provided for @selectLocation.
  ///
  /// In en, this message translates to:
  /// **'Select pickup location'**
  String get selectLocation;

  /// No description provided for @selectDestination.
  ///
  /// In en, this message translates to:
  /// **'Select destination'**
  String get selectDestination;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @subscriptions.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get subscriptions;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @welcomeBackPrefix.
  ///
  /// In en, this message translates to:
  /// **'Welcome back, '**
  String get welcomeBackPrefix;

  /// No description provided for @welcomeBackGuest.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBackGuest;

  /// No description provided for @yourJourneyStartsHere.
  ///
  /// In en, this message translates to:
  /// **'Your journey starts here'**
  String get yourJourneyStartsHere;

  /// No description provided for @bookYourNextTrip.
  ///
  /// In en, this message translates to:
  /// **'Book your next trip'**
  String get bookYourNextTrip;

  /// No description provided for @pickupLocation.
  ///
  /// In en, this message translates to:
  /// **'Pickup Location'**
  String get pickupLocation;

  /// No description provided for @selectPickupLocation.
  ///
  /// In en, this message translates to:
  /// **'Select pickup location'**
  String get selectPickupLocation;

  /// No description provided for @destinationLabel.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get destinationLabel;

  /// No description provided for @searchTrip.
  ///
  /// In en, this message translates to:
  /// **'Search Trip'**
  String get searchTrip;

  /// No description provided for @regularSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Regular Subscriptions'**
  String get regularSubscriptions;

  /// No description provided for @saveUpTo40.
  ///
  /// In en, this message translates to:
  /// **'Save up to 40%'**
  String get saveUpTo40;

  /// No description provided for @subscriptionsPromoDesc.
  ///
  /// In en, this message translates to:
  /// **'Subscribe to fixed daily routes with weekly, monthly, or 3-month plans.'**
  String get subscriptionsPromoDesc;

  /// No description provided for @fixedSchedules.
  ///
  /// In en, this message translates to:
  /// **'Fixed schedules'**
  String get fixedSchedules;

  /// No description provided for @betterPrices.
  ///
  /// In en, this message translates to:
  /// **'Better prices'**
  String get betterPrices;

  /// No description provided for @guaranteedSeat.
  ///
  /// In en, this message translates to:
  /// **'Guaranteed seat'**
  String get guaranteedSeat;

  /// No description provided for @exploreSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Explore Subscriptions'**
  String get exploreSubscriptions;

  /// No description provided for @regularSubscriptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Regular Subscriptions'**
  String get regularSubscriptionsTitle;

  /// No description provided for @newFeature.
  ///
  /// In en, this message translates to:
  /// **'New Feature'**
  String get newFeature;

  /// No description provided for @subscribeToFixedRoutes.
  ///
  /// In en, this message translates to:
  /// **'Subscribe to Fixed Routes'**
  String get subscribeToFixedRoutes;

  /// No description provided for @entryScreenDesc.
  ///
  /// In en, this message translates to:
  /// **'Commute daily with ease on fixed times, guaranteed seats, and better prices with our weekly, monthly, or 3-month plans.'**
  String get entryScreenDesc;

  /// No description provided for @subscriptionBenefits.
  ///
  /// In en, this message translates to:
  /// **'Subscription Benefits'**
  String get subscriptionBenefits;

  /// No description provided for @fixedSchedulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Fixed Schedules'**
  String get fixedSchedulesTitle;

  /// No description provided for @fixedSchedulesDesc.
  ///
  /// In en, this message translates to:
  /// **'Commit to daily schedules that fit your routine so you are never late.'**
  String get fixedSchedulesDesc;

  /// No description provided for @betterPricesTitle.
  ///
  /// In en, this message translates to:
  /// **'Better Prices'**
  String get betterPricesTitle;

  /// No description provided for @betterPricesDesc.
  ///
  /// In en, this message translates to:
  /// **'Save up to 40% compared to daily individual bookings with package pricing.'**
  String get betterPricesDesc;

  /// No description provided for @guaranteedSeatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Guaranteed Seats'**
  String get guaranteedSeatsTitle;

  /// No description provided for @guaranteedSeatsDesc.
  ///
  /// In en, this message translates to:
  /// **'Never worry about crowded buses. Enjoy a guaranteed seat reserved just for you.'**
  String get guaranteedSeatsDesc;

  /// No description provided for @liveRouteTrackingTitle.
  ///
  /// In en, this message translates to:
  /// **'Live Route Tracking'**
  String get liveRouteTrackingTitle;

  /// No description provided for @liveRouteTrackingDesc.
  ///
  /// In en, this message translates to:
  /// **'Track your specific subscription bus live on the map and check arrival times.'**
  String get liveRouteTrackingDesc;

  /// No description provided for @flexiblePlans.
  ///
  /// In en, this message translates to:
  /// **'Flexible Plans'**
  String get flexiblePlans;

  /// No description provided for @weeklyPlan.
  ///
  /// In en, this message translates to:
  /// **'Weekly Plan'**
  String get weeklyPlan;

  /// No description provided for @monthlyPlan.
  ///
  /// In en, this message translates to:
  /// **'Monthly Plan'**
  String get monthlyPlan;

  /// No description provided for @threeMonthsPlan.
  ///
  /// In en, this message translates to:
  /// **'3-Month Plan'**
  String get threeMonthsPlan;

  /// No description provided for @daysCommute.
  ///
  /// In en, this message translates to:
  /// **'5 days commute'**
  String get daysCommute;

  /// No description provided for @bestCommuterValue.
  ///
  /// In en, this message translates to:
  /// **'Best commuter value'**
  String get bestCommuterValue;

  /// No description provided for @threeMonthsCommuteValue.
  ///
  /// In en, this message translates to:
  /// **'Best value for long commute'**
  String get threeMonthsCommuteValue;

  /// No description provided for @startingFromEgpWeekly.
  ///
  /// In en, this message translates to:
  /// **'Starting from EGP 350'**
  String get startingFromEgpWeekly;

  /// No description provided for @startingFromEgpMonthly.
  ///
  /// In en, this message translates to:
  /// **'Starting from EGP 1200'**
  String get startingFromEgpMonthly;

  /// No description provided for @startingFromEgpThreeMonths.
  ///
  /// In en, this message translates to:
  /// **'Starting from EGP 3200'**
  String get startingFromEgpThreeMonths;

  /// No description provided for @whereAreYouHeading.
  ///
  /// In en, this message translates to:
  /// **'Where are you heading?'**
  String get whereAreYouHeading;

  /// No description provided for @searchRoutesDesc.
  ///
  /// In en, this message translates to:
  /// **'Search for your daily route to view subscription availability.'**
  String get searchRoutesDesc;

  /// No description provided for @chooseFromStation.
  ///
  /// In en, this message translates to:
  /// **'Choose from station'**
  String get chooseFromStation;

  /// No description provided for @chooseToStation.
  ///
  /// In en, this message translates to:
  /// **'Choose to station'**
  String get chooseToStation;

  /// No description provided for @findAvailableRoutes.
  ///
  /// In en, this message translates to:
  /// **'Find Available Routes'**
  String get findAvailableRoutes;

  /// No description provided for @availableSubscriptionRoutes.
  ///
  /// In en, this message translates to:
  /// **'Available Routes'**
  String get availableSubscriptionRoutes;

  /// No description provided for @seatsLeftSuffix.
  ///
  /// In en, this message translates to:
  /// **' seats left'**
  String get seatsLeftSuffix;

  /// No description provided for @customizeSubscription.
  ///
  /// In en, this message translates to:
  /// **'Customize Subscription'**
  String get customizeSubscription;

  /// No description provided for @selectStartDate.
  ///
  /// In en, this message translates to:
  /// **'Select Start Date'**
  String get selectStartDate;

  /// No description provided for @selectPreferredTime.
  ///
  /// In en, this message translates to:
  /// **'Select Preferred Time'**
  String get selectPreferredTime;

  /// No description provided for @selectPlan.
  ///
  /// In en, this message translates to:
  /// **'Select Plan'**
  String get selectPlan;

  /// No description provided for @progressStepChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get progressStepChoose;

  /// No description provided for @progressStepCustomize.
  ///
  /// In en, this message translates to:
  /// **'Customize'**
  String get progressStepCustomize;

  /// No description provided for @progressStepReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get progressStepReview;

  /// No description provided for @pathSummary.
  ///
  /// In en, this message translates to:
  /// **'Path Summary'**
  String get pathSummary;

  /// No description provided for @selectedSchedule.
  ///
  /// In en, this message translates to:
  /// **'Selected Schedule'**
  String get selectedSchedule;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start Date'**
  String get startDate;

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// No description provided for @priceSummary.
  ///
  /// In en, this message translates to:
  /// **'Price Summary'**
  String get priceSummary;

  /// No description provided for @basePrice.
  ///
  /// In en, this message translates to:
  /// **'Base Price'**
  String get basePrice;

  /// No description provided for @vatText.
  ///
  /// In en, this message translates to:
  /// **'VAT (14%)'**
  String get vatText;

  /// No description provided for @totalPrice.
  ///
  /// In en, this message translates to:
  /// **'Total Price'**
  String get totalPrice;

  /// No description provided for @confirmAndPay.
  ///
  /// In en, this message translates to:
  /// **'Confirm & Pay'**
  String get confirmAndPay;

  /// No description provided for @subscriptionActivated.
  ///
  /// In en, this message translates to:
  /// **'Subscription Activated!'**
  String get subscriptionActivated;

  /// No description provided for @successDesc.
  ///
  /// In en, this message translates to:
  /// **'Your daily subscription is now active. View your pass below or from My Subscriptions screen.'**
  String get successDesc;

  /// No description provided for @subscriptionCodePrefix.
  ///
  /// In en, this message translates to:
  /// **'Subscription Code: '**
  String get subscriptionCodePrefix;

  /// No description provided for @validity.
  ///
  /// In en, this message translates to:
  /// **'Validity'**
  String get validity;

  /// No description provided for @dates.
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get dates;

  /// No description provided for @route.
  ///
  /// In en, this message translates to:
  /// **'Route'**
  String get route;

  /// No description provided for @goToMySubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Go to My Subscriptions'**
  String get goToMySubscriptions;

  /// No description provided for @goHome.
  ///
  /// In en, this message translates to:
  /// **'Go Home'**
  String get goHome;

  /// No description provided for @mySubscriptions.
  ///
  /// In en, this message translates to:
  /// **'My Subscriptions'**
  String get mySubscriptions;

  /// No description provided for @activePlan.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activePlan;

  /// No description provided for @expired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get expired;

  /// No description provided for @scheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get scheduled;

  /// No description provided for @renew.
  ///
  /// In en, this message translates to:
  /// **'Renew'**
  String get renew;

  /// No description provided for @viewPass.
  ///
  /// In en, this message translates to:
  /// **'View Pass'**
  String get viewPass;

  /// No description provided for @daysRemainingSuffix.
  ///
  /// In en, this message translates to:
  /// **' days remaining'**
  String get daysRemainingSuffix;

  /// No description provided for @passDetails.
  ///
  /// In en, this message translates to:
  /// **'Pass Details'**
  String get passDetails;

  /// No description provided for @regularPass.
  ///
  /// In en, this message translates to:
  /// **'Regular Pass'**
  String get regularPass;

  /// No description provided for @passIdPrefix.
  ///
  /// In en, this message translates to:
  /// **'Pass ID: '**
  String get passIdPrefix;

  /// No description provided for @tripBalance.
  ///
  /// In en, this message translates to:
  /// **'Trip Balance'**
  String get tripBalance;

  /// No description provided for @tripsLeft.
  ///
  /// In en, this message translates to:
  /// **' trips left'**
  String get tripsLeft;

  /// No description provided for @statusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statusActive;

  /// No description provided for @timeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get timeline;

  /// No description provided for @startsPoint.
  ///
  /// In en, this message translates to:
  /// **'Starts'**
  String get startsPoint;

  /// No description provided for @midPoint.
  ///
  /// In en, this message translates to:
  /// **'Mid point'**
  String get midPoint;

  /// No description provided for @endsPoint.
  ///
  /// In en, this message translates to:
  /// **'Ends'**
  String get endsPoint;

  /// No description provided for @cancelSubscription.
  ///
  /// In en, this message translates to:
  /// **'Cancel Subscription'**
  String get cancelSubscription;

  /// No description provided for @contactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact Support'**
  String get contactSupport;

  /// No description provided for @searchNewSubscription.
  ///
  /// In en, this message translates to:
  /// **'Search New Subscription'**
  String get searchNewSubscription;

  /// No description provided for @fromStation.
  ///
  /// In en, this message translates to:
  /// **'From Station'**
  String get fromStation;

  /// No description provided for @toStation.
  ///
  /// In en, this message translates to:
  /// **'To Station'**
  String get toStation;

  /// No description provided for @subscriptionStartDate.
  ///
  /// In en, this message translates to:
  /// **'Subscription Start Date'**
  String get subscriptionStartDate;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear All'**
  String get clearAll;

  /// No description provided for @suggestedStations.
  ///
  /// In en, this message translates to:
  /// **'Suggested Stations'**
  String get suggestedStations;

  /// No description provided for @save20OnSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Save 20% on Subscriptions'**
  String get save20OnSubscriptions;

  /// No description provided for @whenPayingMeeza.
  ///
  /// In en, this message translates to:
  /// **'When paying with your Meeza bank card'**
  String get whenPayingMeeza;

  /// No description provided for @homePlace.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homePlace;

  /// No description provided for @workPlace.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get workPlace;

  /// No description provided for @clubPlace.
  ///
  /// In en, this message translates to:
  /// **'Club'**
  String get clubPlace;

  /// No description provided for @universityPlace.
  ///
  /// In en, this message translates to:
  /// **'University'**
  String get universityPlace;

  /// No description provided for @selectedLinePath.
  ///
  /// In en, this message translates to:
  /// **'Selected Line Path'**
  String get selectedLinePath;

  /// No description provided for @stopsTimeline.
  ///
  /// In en, this message translates to:
  /// **'Stops Timeline'**
  String get stopsTimeline;

  /// No description provided for @chooseDepartureTime.
  ///
  /// In en, this message translates to:
  /// **'Choose Departure Time'**
  String get chooseDepartureTime;

  /// No description provided for @bestOffer.
  ///
  /// In en, this message translates to:
  /// **'Best Offer'**
  String get bestOffer;

  /// No description provided for @subscriptionSummary.
  ///
  /// In en, this message translates to:
  /// **'Subscription Summary'**
  String get subscriptionSummary;

  /// No description provided for @departureTime.
  ///
  /// In en, this message translates to:
  /// **'Departure Time'**
  String get departureTime;

  /// No description provided for @subscriptionPlan.
  ///
  /// In en, this message translates to:
  /// **'Subscription Plan'**
  String get subscriptionPlan;

  /// No description provided for @selectedRouteLabel.
  ///
  /// In en, this message translates to:
  /// **'Selected Route'**
  String get selectedRouteLabel;

  /// No description provided for @searchRoutes.
  ///
  /// In en, this message translates to:
  /// **'Search Routes'**
  String get searchRoutes;

  /// No description provided for @viewPlans.
  ///
  /// In en, this message translates to:
  /// **'View Plans'**
  String get viewPlans;

  /// No description provided for @confirmSubscription.
  ///
  /// In en, this message translates to:
  /// **'Confirm Subscription'**
  String get confirmSubscription;

  /// No description provided for @aboutBeepGo.
  ///
  /// In en, this message translates to:
  /// **'About BeepGo'**
  String get aboutBeepGo;

  /// No description provided for @developer.
  ///
  /// In en, this message translates to:
  /// **'Developer'**
  String get developer;

  /// No description provided for @company.
  ///
  /// In en, this message translates to:
  /// **'Company'**
  String get company;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @termsAndConditions.
  ///
  /// In en, this message translates to:
  /// **'Terms & Conditions'**
  String get termsAndConditions;

  /// No description provided for @tripHistory.
  ///
  /// In en, this message translates to:
  /// **'Trip History'**
  String get tripHistory;

  /// No description provided for @trackBus.
  ///
  /// In en, this message translates to:
  /// **'Track Bus'**
  String get trackBus;

  /// No description provided for @upcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get upcoming;

  /// No description provided for @past.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get past;

  /// No description provided for @noTripsFound.
  ///
  /// In en, this message translates to:
  /// **'No trips found'**
  String get noTripsFound;

  /// No description provided for @pleaseSignInToContinue.
  ///
  /// In en, this message translates to:
  /// **'Please sign in to your account to continue.'**
  String get pleaseSignInToContinue;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccount;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get fullName;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get changePassword;

  /// No description provided for @currentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current Password'**
  String get currentPassword;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get newPassword;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountWarning.
  ///
  /// In en, this message translates to:
  /// **'Your data will be permanently removed.'**
  String get deleteAccountWarning;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// No description provided for @otherDevices.
  ///
  /// In en, this message translates to:
  /// **'Other Devices'**
  String get otherDevices;

  /// No description provided for @activeNowCurrentSession.
  ///
  /// In en, this message translates to:
  /// **'Active now â€¢ Current Session'**
  String get activeNowCurrentSession;

  /// No description provided for @activePrefix.
  ///
  /// In en, this message translates to:
  /// **'Active: '**
  String get activePrefix;

  /// No description provided for @logoutOfDevice.
  ///
  /// In en, this message translates to:
  /// **'Log out of device'**
  String get logoutOfDevice;

  /// No description provided for @secureYourAccount.
  ///
  /// In en, this message translates to:
  /// **'Secure your account'**
  String get secureYourAccount;

  /// No description provided for @secureYourAccountDesc.
  ///
  /// In en, this message translates to:
  /// **'Secure your account: You can remove any device you don\'t recognize to protect your account from unauthorized access.'**
  String get secureYourAccountDesc;

  /// No description provided for @suspiciousActivity.
  ///
  /// In en, this message translates to:
  /// **'Noticed suspicious activity?'**
  String get suspiciousActivity;

  /// No description provided for @contactSupportImmediately.
  ///
  /// In en, this message translates to:
  /// **'Contact support immediately'**
  String get contactSupportImmediately;

  /// No description provided for @contactingSupport.
  ///
  /// In en, this message translates to:
  /// **'Contacting BeepGo Support...'**
  String get contactingSupport;

  /// No description provided for @noConnectedDevices.
  ///
  /// In en, this message translates to:
  /// **'No connected devices found'**
  String get noConnectedDevices;

  /// No description provided for @loginSessionsList.
  ///
  /// In en, this message translates to:
  /// **'Your login sessions will list here.'**
  String get loginSessionsList;

  /// No description provided for @logoutDeviceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to log out of device: '**
  String get logoutDeviceConfirm;

  /// No description provided for @complaintsSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Complaints & Suggestions'**
  String get complaintsSuggestions;

  /// No description provided for @weAreHereToHelp.
  ///
  /// In en, this message translates to:
  /// **'We are here to help you'**
  String get weAreHereToHelp;

  /// No description provided for @willRespondAsap.
  ///
  /// In en, this message translates to:
  /// **'We will respond as soon as possible'**
  String get willRespondAsap;

  /// No description provided for @supportTeam247.
  ///
  /// In en, this message translates to:
  /// **'Our technical support team works 24/7 to serve you.'**
  String get supportTeam247;

  /// No description provided for @messageSubject.
  ///
  /// In en, this message translates to:
  /// **'Message Subject'**
  String get messageSubject;

  /// No description provided for @enterSubjectTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter subject title'**
  String get enterSubjectTitle;

  /// No description provided for @pleaseEnterSubjectTitle.
  ///
  /// In en, this message translates to:
  /// **'Please enter a subject title'**
  String get pleaseEnterSubjectTitle;

  /// No description provided for @requestType.
  ///
  /// In en, this message translates to:
  /// **'Request Type'**
  String get requestType;

  /// No description provided for @selectRequestType.
  ///
  /// In en, this message translates to:
  /// **'Select request type'**
  String get selectRequestType;

  /// No description provided for @writeMessageHere.
  ///
  /// In en, this message translates to:
  /// **'Write your message here'**
  String get writeMessageHere;

  /// No description provided for @howCanWeHelp.
  ///
  /// In en, this message translates to:
  /// **'How can we help you today?'**
  String get howCanWeHelp;

  /// No description provided for @attachPhoto.
  ///
  /// In en, this message translates to:
  /// **'Attach Photo or Document (Optional)'**
  String get attachPhoto;

  /// No description provided for @sendMessage.
  ///
  /// In en, this message translates to:
  /// **'Send Message'**
  String get sendMessage;

  /// No description provided for @previousRequests.
  ///
  /// In en, this message translates to:
  /// **'Previous Requests Log'**
  String get previousRequests;

  /// No description provided for @trackPreviousRequests.
  ///
  /// In en, this message translates to:
  /// **'Track the status of your current and past requests'**
  String get trackPreviousRequests;

  /// No description provided for @activePaymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Active payment method: '**
  String get activePaymentMethod;

  /// No description provided for @methods.
  ///
  /// In en, this message translates to:
  /// **'Methods'**
  String get methods;

  /// No description provided for @showAll.
  ///
  /// In en, this message translates to:
  /// **'Show All'**
  String get showAll;

  /// No description provided for @walletRecharge.
  ///
  /// In en, this message translates to:
  /// **'Wallet Recharge'**
  String get walletRecharge;

  /// No description provided for @success.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get success;

  /// No description provided for @getExtraBalance.
  ///
  /// In en, this message translates to:
  /// **'Get 20% Extra Balance'**
  String get getExtraBalance;

  /// No description provided for @promoCodeBalanceDesc.
  ///
  /// In en, this message translates to:
  /// **'Use promo code GO20 on your next top up.'**
  String get promoCodeBalanceDesc;

  /// No description provided for @enterAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter Amount'**
  String get enterAmount;

  /// No description provided for @updateProfilePhoto.
  ///
  /// In en, this message translates to:
  /// **'Update Profile Photo'**
  String get updateProfilePhoto;

  /// No description provided for @complaint.
  ///
  /// In en, this message translates to:
  /// **'Complaint'**
  String get complaint;

  /// No description provided for @suggestion.
  ///
  /// In en, this message translates to:
  /// **'Suggestion'**
  String get suggestion;

  /// No description provided for @inquiry.
  ///
  /// In en, this message translates to:
  /// **'Inquiry'**
  String get inquiry;

  /// No description provided for @technicalSupport.
  ///
  /// In en, this message translates to:
  /// **'Technical Support'**
  String get technicalSupport;

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @bookNow.
  ///
  /// In en, this message translates to:
  /// **'Book Now'**
  String get bookNow;

  /// No description provided for @smartRidesAroundCity.
  ///
  /// In en, this message translates to:
  /// **'Smart rides around your city'**
  String get smartRidesAroundCity;

  /// No description provided for @bookTrackRide.
  ///
  /// In en, this message translates to:
  /// **'Book, track, and ride with BeepGo.'**
  String get bookTrackRide;

  /// No description provided for @dailySubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Daily Subscriptions'**
  String get dailySubscriptions;

  /// No description provided for @trackYourBus.
  ///
  /// In en, this message translates to:
  /// **'Track Your Bus'**
  String get trackYourBus;

  /// No description provided for @upcomingBookings.
  ///
  /// In en, this message translates to:
  /// **'Upcoming Bookings'**
  String get upcomingBookings;

  /// No description provided for @viewAll.
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get viewAll;

  /// No description provided for @noUpcomingBookings.
  ///
  /// In en, this message translates to:
  /// **'No upcoming bookings'**
  String get noUpcomingBookings;

  /// No description provided for @bookYourNextRideNow.
  ///
  /// In en, this message translates to:
  /// **'Book your next ride now!'**
  String get bookYourNextRideNow;

  /// No description provided for @nearbyTrips.
  ///
  /// In en, this message translates to:
  /// **'Nearby Trips'**
  String get nearbyTrips;

  /// No description provided for @availableNow.
  ///
  /// In en, this message translates to:
  /// **'Available Now'**
  String get availableNow;

  /// No description provided for @noNearbyTrips.
  ///
  /// In en, this message translates to:
  /// **'No trips pass near this location'**
  String get noNearbyTrips;

  /// No description provided for @priceVaries.
  ///
  /// In en, this message translates to:
  /// **'Price varies'**
  String get priceVaries;

  /// No description provided for @dailySubscriptionsDesc.
  ///
  /// In en, this message translates to:
  /// **'Save up to 40% on daily commutes with fixed schedules and guaranteed seats.'**
  String get dailySubscriptionsDesc;

  /// No description provided for @explorePlans.
  ///
  /// In en, this message translates to:
  /// **'Explore Plans'**
  String get explorePlans;

  /// No description provided for @trackYourBusDesc.
  ///
  /// In en, this message translates to:
  /// **'Follow your ride in real-time and plan your departure perfectly.'**
  String get trackYourBusDesc;

  /// No description provided for @trackNow.
  ///
  /// In en, this message translates to:
  /// **'Track Now'**
  String get trackNow;

  /// No description provided for @confirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get confirmed;

  /// No description provided for @loginToBook.
  ///
  /// In en, this message translates to:
  /// **'Login to Book'**
  String get loginToBook;

  /// No description provided for @soldOut.
  ///
  /// In en, this message translates to:
  /// **'Sold Out'**
  String get soldOut;

  /// No description provided for @bookingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Booking unavailable'**
  String get bookingUnavailable;

  /// No description provided for @view.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get view;

  /// No description provided for @seatSelectionNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Seat selection is not available for this bus.'**
  String get seatSelectionNotAvailable;

  /// No description provided for @skipAndProceedToPayment.
  ///
  /// In en, this message translates to:
  /// **'You can skip seat selection and proceed directly to payment.'**
  String get skipAndProceedToPayment;

  /// No description provided for @tripDetailsNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Trip details are incomplete, cannot book.'**
  String get tripDetailsNotAvailable;

  /// No description provided for @proceedToPayment.
  ///
  /// In en, this message translates to:
  /// **'Proceed to Payment'**
  String get proceedToPayment;

  /// No description provided for @tripPriceNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Trip price is not available.'**
  String get tripPriceNotAvailable;

  /// No description provided for @routeMapNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Route map is not available for this trip.'**
  String get routeMapNotAvailable;

  /// No description provided for @seatsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} seats left'**
  String seatsLeft(String count);

  /// No description provided for @bookingConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Booking confirmed'**
  String get bookingConfirmed;

  /// No description provided for @paymentFailed.
  ///
  /// In en, this message translates to:
  /// **'Payment failed'**
  String get paymentFailed;

  /// No description provided for @preparingYourBooking.
  ///
  /// In en, this message translates to:
  /// **'Preparing your booking...'**
  String get preparingYourBooking;

  /// No description provided for @unableToPrepareBooking.
  ///
  /// In en, this message translates to:
  /// **'Unable to prepare booking'**
  String get unableToPrepareBooking;

  /// No description provided for @tripNotFound.
  ///
  /// In en, this message translates to:
  /// **'Trip not found'**
  String get tripNotFound;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get filterNewest;

  /// No description provided for @profileUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get profileUsername;

  /// No description provided for @developerCompanyName.
  ///
  /// In en, this message translates to:
  /// **'PeoFree ltd.'**
  String get developerCompanyName;

  /// No description provided for @searchRoutesHint.
  ///
  /// In en, this message translates to:
  /// **'Search routes'**
  String get searchRoutesHint;

  /// No description provided for @numberOfStops.
  ///
  /// In en, this message translates to:
  /// **'Number of stops'**
  String get numberOfStops;

  /// No description provided for @stopsCountSuffix.
  ///
  /// In en, this message translates to:
  /// **'stops'**
  String get stopsCountSuffix;

  /// No description provided for @routeActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get routeActive;

  /// No description provided for @viewMore.
  ///
  /// In en, this message translates to:
  /// **'View More'**
  String get viewMore;

  /// No description provided for @tryAnotherSearch.
  ///
  /// In en, this message translates to:
  /// **'Try another search'**
  String get tryAnotherSearch;

  /// No description provided for @walletBalance.
  ///
  /// In en, this message translates to:
  /// **'Wallet Balance'**
  String get walletBalance;

  /// No description provided for @useWallet.
  ///
  /// In en, this message translates to:
  /// **'Use Wallet'**
  String get useWallet;

  /// No description provided for @paymentMethods.
  ///
  /// In en, this message translates to:
  /// **'Payment Methods'**
  String get paymentMethods;

  /// No description provided for @securePaymentNote.
  ///
  /// In en, this message translates to:
  /// **'Your payment methods are secure'**
  String get securePaymentNote;

  /// No description provided for @bookTripConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Book Trip'**
  String get bookTripConfirmTitle;

  /// No description provided for @bookTripConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to book this trip?'**
  String get bookTripConfirmMessage;

  /// No description provided for @confirmBooking.
  ///
  /// In en, this message translates to:
  /// **'Confirm Booking'**
  String get confirmBooking;

  /// No description provided for @noAddress.
  ///
  /// In en, this message translates to:
  /// **'No address'**
  String get noAddress;

  /// No description provided for @addAddress.
  ///
  /// In en, this message translates to:
  /// **'Add address'**
  String get addAddress;

  /// No description provided for @oneTouchBooking.
  ///
  /// In en, this message translates to:
  /// **'One Touch Booking'**
  String get oneTouchBooking;

  /// No description provided for @oneTouchBookingDesc.
  ///
  /// In en, this message translates to:
  /// **'Book your favorite route with one touch'**
  String get oneTouchBookingDesc;

  /// No description provided for @confirmLocation.
  ///
  /// In en, this message translates to:
  /// **'Confirm Location'**
  String get confirmLocation;

  /// No description provided for @saveLocation.
  ///
  /// In en, this message translates to:
  /// **'Save Location'**
  String get saveLocation;

  /// No description provided for @locationName.
  ///
  /// In en, this message translates to:
  /// **'Location Name'**
  String get locationName;

  /// No description provided for @locationSavedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Location saved successfully'**
  String get locationSavedSuccessfully;

  /// No description provided for @bookingConfirmedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Booking confirmed successfully'**
  String get bookingConfirmedSuccessfully;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @deleteAccountConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete your account? Your account will be permanently deleted within 3 days. You will be signed out now and will not be able to sign in again during this period.'**
  String get deleteAccountConfirmMessage;

  /// No description provided for @exitTitle.
  ///
  /// In en, this message translates to:
  /// **'Exit BeepGo?'**
  String get exitTitle;

  /// No description provided for @exitMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to close the app?'**
  String get exitMessage;

  /// No description provided for @stay.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get stay;

  /// No description provided for @firstClass.
  ///
  /// In en, this message translates to:
  /// **'First Class'**
  String get firstClass;

  /// No description provided for @leavesSoon.
  ///
  /// In en, this message translates to:
  /// **'Leaves Soon'**
  String get leavesSoon;

  /// No description provided for @summerDiscount.
  ///
  /// In en, this message translates to:
  /// **'Summer Discount'**
  String get summerDiscount;

  /// No description provided for @summerDiscountDesc.
  ///
  /// In en, this message translates to:
  /// **'Enjoy 20% off on your weekend trips.'**
  String get summerDiscountDesc;

  /// No description provided for @startLabel.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get startLabel;

  /// No description provided for @endLabel.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get endLabel;

  /// No description provided for @stopLabel.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stopLabel;

  /// No description provided for @arrived.
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get arrived;

  /// No description provided for @onTheWay.
  ///
  /// In en, this message translates to:
  /// **'On the way'**
  String get onTheWay;

  /// No description provided for @plannedTime.
  ///
  /// In en, this message translates to:
  /// **'Planned Time'**
  String get plannedTime;

  /// No description provided for @actualTime.
  ///
  /// In en, this message translates to:
  /// **'Actual Time'**
  String get actualTime;

  /// No description provided for @routeDetails.
  ///
  /// In en, this message translates to:
  /// **'Route Details'**
  String get routeDetails;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @noRoutesFound.
  ///
  /// In en, this message translates to:
  /// **'No routes found'**
  String get noRoutesFound;

  /// No description provided for @deletePlaceConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this place?'**
  String get deletePlaceConfirmMessage;

  /// No description provided for @setLocation.
  ///
  /// In en, this message translates to:
  /// **'Set Location'**
  String get setLocation;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @smartTicket.
  ///
  /// In en, this message translates to:
  /// **'Smart Ticket'**
  String get smartTicket;

  /// No description provided for @anySeat.
  ///
  /// In en, this message translates to:
  /// **'Any Seat'**
  String get anySeat;

  /// No description provided for @scanQrInstructions.
  ///
  /// In en, this message translates to:
  /// **'Show this QR code to the driver upon boarding.'**
  String get scanQrInstructions;

  /// No description provided for @to.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get to;

  /// No description provided for @seat.
  ///
  /// In en, this message translates to:
  /// **'Seat'**
  String get seat;

  /// No description provided for @liveTrackingNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Live tracking is not available yet'**
  String get liveTrackingNotAvailable;

  /// No description provided for @noActiveBooking.
  ///
  /// In en, this message translates to:
  /// **'No Active Booking'**
  String get noActiveBooking;

  /// No description provided for @noActiveBookingTrackingMessage.
  ///
  /// In en, this message translates to:
  /// **'You need an active booking to track this bus.'**
  String get noActiveBookingTrackingMessage;

  /// No description provided for @viewTrips.
  ///
  /// In en, this message translates to:
  /// **'View Trips'**
  String get viewTrips;

  /// No description provided for @trackingNotAvailableYet.
  ///
  /// In en, this message translates to:
  /// **'Tracking Not Available Yet'**
  String get trackingNotAvailableYet;

  /// No description provided for @trackingAvailableOneHourBefore.
  ///
  /// In en, this message translates to:
  /// **'Live tracking will be available one hour before departure.'**
  String get trackingAvailableOneHourBefore;

  /// No description provided for @departureTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Departure time'**
  String get departureTimeLabel;

  /// No description provided for @tripEnded.
  ///
  /// In en, this message translates to:
  /// **'Trip Ended'**
  String get tripEnded;

  /// No description provided for @tripEndedTrackingMessage.
  ///
  /// In en, this message translates to:
  /// **'Live tracking is no longer available for this trip.'**
  String get tripEndedTrackingMessage;

  /// No description provided for @departure.
  ///
  /// In en, this message translates to:
  /// **'Departure'**
  String get departure;

  /// No description provided for @scheduleUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Schedule unavailable'**
  String get scheduleUnavailable;

  /// No description provided for @noScheduledTripsForRoute.
  ///
  /// In en, this message translates to:
  /// **'No scheduled trips are available for this route yet.'**
  String get noScheduledTripsForRoute;

  /// No description provided for @estimatedDuration.
  ///
  /// In en, this message translates to:
  /// **'Est. Duration'**
  String get estimatedDuration;

  /// No description provided for @viewRouteOnMap.
  ///
  /// In en, this message translates to:
  /// **'View Route on Map'**
  String get viewRouteOnMap;

  /// No description provided for @seeLivePathAndExactLocations.
  ///
  /// In en, this message translates to:
  /// **'See live path and exact locations'**
  String get seeLivePathAndExactLocations;

  /// No description provided for @direction.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get direction;

  /// No description provided for @stations.
  ///
  /// In en, this message translates to:
  /// **'Stations'**
  String get stations;

  /// No description provided for @searchForTrip.
  ///
  /// In en, this message translates to:
  /// **'Search for Trip'**
  String get searchForTrip;

  /// No description provided for @mainDepartureStation.
  ///
  /// In en, this message translates to:
  /// **'Main Departure Station'**
  String get mainDepartureStation;

  /// No description provided for @mins.
  ///
  /// In en, this message translates to:
  /// **'mins'**
  String get mins;

  /// No description provided for @arrivalWithin.
  ///
  /// In en, this message translates to:
  /// **'Arrival within'**
  String get arrivalWithin;

  /// No description provided for @startStation.
  ///
  /// In en, this message translates to:
  /// **'Start Station'**
  String get startStation;

  /// No description provided for @endStation.
  ///
  /// In en, this message translates to:
  /// **'End Station'**
  String get endStation;

  /// No description provided for @station.
  ///
  /// In en, this message translates to:
  /// **'Station'**
  String get station;

  /// No description provided for @crowded.
  ///
  /// In en, this message translates to:
  /// **'Crowded'**
  String get crowded;

  /// No description provided for @interchangeLine1.
  ///
  /// In en, this message translates to:
  /// **'Interchange Point (Line 1)'**
  String get interchangeLine1;

  /// No description provided for @noStopsFound.
  ///
  /// In en, this message translates to:
  /// **'No stops found for this route.'**
  String get noStopsFound;

  /// No description provided for @accessTimeFormat.
  ///
  /// In en, this message translates to:
  /// **'{walk} min walk / {car} min car'**
  String accessTimeFormat(String walk, String car);

  /// No description provided for @priceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Price unavailable'**
  String get priceUnavailable;

  /// No description provided for @priceUnavailableBooking.
  ///
  /// In en, this message translates to:
  /// **'Price unavailable, cannot book.'**
  String get priceUnavailableBooking;

  /// No description provided for @chooseTimePeriod.
  ///
  /// In en, this message translates to:
  /// **'Choose Time Period'**
  String get chooseTimePeriod;

  /// No description provided for @earlyDay.
  ///
  /// In en, this message translates to:
  /// **'Early Day'**
  String get earlyDay;

  /// No description provided for @midday.
  ///
  /// In en, this message translates to:
  /// **'Midday'**
  String get midday;

  /// No description provided for @lateDay.
  ///
  /// In en, this message translates to:
  /// **'Late Day'**
  String get lateDay;

  /// No description provided for @numberOfPassengers.
  ///
  /// In en, this message translates to:
  /// **'Number of Passengers'**
  String get numberOfPassengers;

  /// No description provided for @oneWayTripOnly.
  ///
  /// In en, this message translates to:
  /// **'One Way Trip Only'**
  String get oneWayTripOnly;

  /// No description provided for @showAvailableTrips.
  ///
  /// In en, this message translates to:
  /// **'Show Available Trips'**
  String get showAvailableTrips;

  /// No description provided for @selectOriginDestinationToCalculateFare.
  ///
  /// In en, this message translates to:
  /// **'Select origin and destination to calculate the fare'**
  String get selectOriginDestinationToCalculateFare;

  /// No description provided for @noSuitableStopFoundForThisRoute.
  ///
  /// In en, this message translates to:
  /// **'No suitable stop found for this route'**
  String get noSuitableStopFoundForThisRoute;

  /// No description provided for @chooseDepartureDate.
  ///
  /// In en, this message translates to:
  /// **'Choose Departure Date'**
  String get chooseDepartureDate;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @tomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get tomorrow;

  /// No description provided for @noTripsInSelectedPeriod.
  ///
  /// In en, this message translates to:
  /// **'No trips found in this time period'**
  String get noTripsInSelectedPeriod;

  /// No description provided for @selectOriginAndDestinationToCalculateFare.
  ///
  /// In en, this message translates to:
  /// **'Select origin and destination to calculate the fare'**
  String get selectOriginAndDestinationToCalculateFare;

  /// No description provided for @origin.
  ///
  /// In en, this message translates to:
  /// **'Origin'**
  String get origin;

  /// No description provided for @noTripsForSelectedDayAndPeriod.
  ///
  /// In en, this message translates to:
  /// **'No trips found for this day and time period'**
  String get noTripsForSelectedDayAndPeriod;

  /// No description provided for @routeToPickup.
  ///
  /// In en, this message translates to:
  /// **'Route to pickup'**
  String get routeToPickup;

  /// No description provided for @routeAfterDropoff.
  ///
  /// In en, this message translates to:
  /// **'Route after dropoff'**
  String get routeAfterDropoff;

  /// No description provided for @startMovingAlert.
  ///
  /// In en, this message translates to:
  /// **'Start moving now to catch your bus'**
  String get startMovingAlert;

  /// No description provided for @showRoute.
  ///
  /// In en, this message translates to:
  /// **'Show route'**
  String get showRoute;

  /// No description provided for @estimatedRoute.
  ///
  /// In en, this message translates to:
  /// **'Estimated route'**
  String get estimatedRoute;

  /// No description provided for @myTrips.
  ///
  /// In en, this message translates to:
  /// **'My Trips'**
  String get myTrips;

  /// No description provided for @cashPayment.
  ///
  /// In en, this message translates to:
  /// **'Cash Payment'**
  String get cashPayment;

  /// No description provided for @openInGoogleMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in Google Maps'**
  String get openInGoogleMaps;

  /// No description provided for @pleaseVerifyPickupAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Please verify pickup accuracy'**
  String get pleaseVerifyPickupAccuracy;

  /// No description provided for @locationDataMissing.
  ///
  /// In en, this message translates to:
  /// **'Location data missing'**
  String get locationDataMissing;

  /// No description provided for @cannotOpenGoogleMaps.
  ///
  /// In en, this message translates to:
  /// **'Cannot open Google Maps'**
  String get cannotOpenGoogleMaps;

  /// No description provided for @reservationNotFound.
  ///
  /// In en, this message translates to:
  /// **'Reservation not found'**
  String get reservationNotFound;

  /// No description provided for @tripSummary.
  ///
  /// In en, this message translates to:
  /// **'Trip Summary'**
  String get tripSummary;

  /// No description provided for @creditCard.
  ///
  /// In en, this message translates to:
  /// **'Credit Card'**
  String get creditCard;

  /// No description provided for @applePay.
  ///
  /// In en, this message translates to:
  /// **'Apple Pay'**
  String get applePay;

  /// No description provided for @fawry.
  ///
  /// In en, this message translates to:
  /// **'Fawry'**
  String get fawry;

  /// No description provided for @carBooking.
  ///
  /// In en, this message translates to:
  /// **'Car Booking'**
  String get carBooking;

  /// No description provided for @privateTrip.
  ///
  /// In en, this message translates to:
  /// **'Private Trip'**
  String get privateTrip;

  /// No description provided for @carContract.
  ///
  /// In en, this message translates to:
  /// **'Car Contract'**
  String get carContract;

  /// No description provided for @carRequests.
  ///
  /// In en, this message translates to:
  /// **'Car Requests'**
  String get carRequests;

  /// No description provided for @carTypes.
  ///
  /// In en, this message translates to:
  /// **'Car Types'**
  String get carTypes;

  /// No description provided for @chooseCarType.
  ///
  /// In en, this message translates to:
  /// **'Choose Car Type'**
  String get chooseCarType;

  /// No description provided for @chooseCar.
  ///
  /// In en, this message translates to:
  /// **'Choose Car'**
  String get chooseCar;

  /// No description provided for @noCarsAvailable.
  ///
  /// In en, this message translates to:
  /// **'No cars available'**
  String get noCarsAvailable;

  /// No description provided for @errorOccurred.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong, please try again'**
  String get errorOccurred;

  /// No description provided for @privateTripRequest.
  ///
  /// In en, this message translates to:
  /// **'Private Trip Request'**
  String get privateTripRequest;

  /// No description provided for @carContractRequest.
  ///
  /// In en, this message translates to:
  /// **'Car Contract Request'**
  String get carContractRequest;

  /// No description provided for @carType.
  ///
  /// In en, this message translates to:
  /// **'Car Type'**
  String get carType;

  /// No description provided for @car.
  ///
  /// In en, this message translates to:
  /// **'Car'**
  String get car;

  /// No description provided for @pickupAddress.
  ///
  /// In en, this message translates to:
  /// **'Pickup Address'**
  String get pickupAddress;

  /// No description provided for @dropoffAddress.
  ///
  /// In en, this message translates to:
  /// **'Dropoff Address'**
  String get dropoffAddress;

  /// No description provided for @choosePickupLocation.
  ///
  /// In en, this message translates to:
  /// **'Choose Pickup Location'**
  String get choosePickupLocation;

  /// No description provided for @chooseDropoffLocation.
  ///
  /// In en, this message translates to:
  /// **'Choose Dropoff Location'**
  String get chooseDropoffLocation;

  /// No description provided for @tripDate.
  ///
  /// In en, this message translates to:
  /// **'Trip Date'**
  String get tripDate;

  /// No description provided for @tripType.
  ///
  /// In en, this message translates to:
  /// **'Trip Type'**
  String get tripType;

  /// No description provided for @oneWay.
  ///
  /// In en, this message translates to:
  /// **'One Way'**
  String get oneWay;

  /// No description provided for @roundTrip.
  ///
  /// In en, this message translates to:
  /// **'Round Trip'**
  String get roundTrip;

  /// No description provided for @returnTime.
  ///
  /// In en, this message translates to:
  /// **'Return Time'**
  String get returnTime;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @contractDuration.
  ///
  /// In en, this message translates to:
  /// **'Contract Duration'**
  String get contractDuration;

  /// No description provided for @companyName.
  ///
  /// In en, this message translates to:
  /// **'Company Name'**
  String get companyName;

  /// No description provided for @contactPersonName.
  ///
  /// In en, this message translates to:
  /// **'Contact Person Name'**
  String get contactPersonName;

  /// No description provided for @contactPhone.
  ///
  /// In en, this message translates to:
  /// **'Contact Phone'**
  String get contactPhone;

  /// No description provided for @carsCount.
  ///
  /// In en, this message translates to:
  /// **'Cars Count'**
  String get carsCount;

  /// No description provided for @serviceArea.
  ///
  /// In en, this message translates to:
  /// **'Service Area'**
  String get serviceArea;

  /// No description provided for @contractStartDate.
  ///
  /// In en, this message translates to:
  /// **'Contract Start Date'**
  String get contractStartDate;

  /// No description provided for @contractNotes.
  ///
  /// In en, this message translates to:
  /// **'Contract Notes'**
  String get contractNotes;

  /// No description provided for @submitRequest.
  ///
  /// In en, this message translates to:
  /// **'Submit Request'**
  String get submitRequest;

  /// No description provided for @requestSuccessMsg.
  ///
  /// In en, this message translates to:
  /// **'Request sent successfully. Please wait for the admin offer.'**
  String get requestSuccessMsg;

  /// No description provided for @fillRequiredFields.
  ///
  /// In en, this message translates to:
  /// **'Please enter all required fields'**
  String get fillRequiredFields;

  /// No description provided for @chooseValidLocation.
  ///
  /// In en, this message translates to:
  /// **'Please choose a valid location'**
  String get chooseValidLocation;

  /// No description provided for @requestDetails.
  ///
  /// In en, this message translates to:
  /// **'Request Details'**
  String get requestDetails;

  /// No description provided for @tripPrice.
  ///
  /// In en, this message translates to:
  /// **'Trip Price'**
  String get tripPrice;

  /// No description provided for @offerPrice.
  ///
  /// In en, this message translates to:
  /// **'Offer Price'**
  String get offerPrice;

  /// No description provided for @payFromWallet.
  ///
  /// In en, this message translates to:
  /// **'Pay from Wallet'**
  String get payFromWallet;

  /// No description provided for @confirmPayment.
  ///
  /// In en, this message translates to:
  /// **'Confirm Payment'**
  String get confirmPayment;

  /// No description provided for @confirmPaymentMsg.
  ///
  /// In en, this message translates to:
  /// **'Do you want to pay the offer amount from your wallet?'**
  String get confirmPaymentMsg;

  /// No description provided for @paymentSuccessMsg.
  ///
  /// In en, this message translates to:
  /// **'Payment completed successfully'**
  String get paymentSuccessMsg;

  /// No description provided for @insufficientWalletBalance.
  ///
  /// In en, this message translates to:
  /// **'Insufficient wallet balance'**
  String get insufficientWalletBalance;

  /// No description provided for @paid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paid;

  /// No description provided for @unpaid.
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get unpaid;

  /// No description provided for @waitingForOffer.
  ///
  /// In en, this message translates to:
  /// **'Waiting for offer'**
  String get waitingForOffer;

  /// No description provided for @offerSent.
  ///
  /// In en, this message translates to:
  /// **'Offer sent'**
  String get offerSent;

  /// No description provided for @rejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get rejected;

  /// No description provided for @cancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get cancelled;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @howWasYourTrip.
  ///
  /// In en, this message translates to:
  /// **'How was your trip?'**
  String get howWasYourTrip;

  /// No description provided for @rateYourExperienceWithDriver.
  ///
  /// In en, this message translates to:
  /// **'Rate your experience with the driver'**
  String get rateYourExperienceWithDriver;

  /// No description provided for @rateDriver.
  ///
  /// In en, this message translates to:
  /// **'Rate Driver'**
  String get rateDriver;

  /// No description provided for @submitRating.
  ///
  /// In en, this message translates to:
  /// **'Submit Rating'**
  String get submitRating;

  /// No description provided for @addCommentOptional.
  ///
  /// In en, this message translates to:
  /// **'Add a comment (optional)'**
  String get addCommentOptional;

  /// No description provided for @shareYourOpinion.
  ///
  /// In en, this message translates to:
  /// **'Tell us about your trip and driver'**
  String get shareYourOpinion;

  /// No description provided for @thanksForRating.
  ///
  /// In en, this message translates to:
  /// **'Thanks for your rating'**
  String get thanksForRating;

  /// No description provided for @rated.
  ///
  /// In en, this message translates to:
  /// **'Rated'**
  String get rated;

  /// No description provided for @yourRating.
  ///
  /// In en, this message translates to:
  /// **'Your Rating'**
  String get yourRating;

  /// No description provided for @cannotRateTrip.
  ///
  /// In en, this message translates to:
  /// **'You can\'t rate this trip'**
  String get cannotRateTrip;

  /// No description provided for @tripAlreadyRated.
  ///
  /// In en, this message translates to:
  /// **'This trip has already been rated'**
  String get tripAlreadyRated;

  /// No description provided for @unableToSubmitRating.
  ///
  /// In en, this message translates to:
  /// **'Unable to submit rating'**
  String get unableToSubmitRating;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @veryBad.
  ///
  /// In en, this message translates to:
  /// **'Very Bad'**
  String get veryBad;

  /// No description provided for @bad.
  ///
  /// In en, this message translates to:
  /// **'Bad'**
  String get bad;

  /// No description provided for @good.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get good;

  /// No description provided for @veryGood.
  ///
  /// In en, this message translates to:
  /// **'Very Good'**
  String get veryGood;

  /// No description provided for @excellent.
  ///
  /// In en, this message translates to:
  /// **'Excellent'**
  String get excellent;

  /// No description provided for @myJourney.
  ///
  /// In en, this message translates to:
  /// **'My Journey'**
  String get myJourney;

  /// No description provided for @greetingGuest.
  ///
  /// In en, this message translates to:
  /// **'Hello 👋'**
  String get greetingGuest;

  /// No description provided for @shuttleTrips.
  ///
  /// In en, this message translates to:
  /// **'Shuttle Trips'**
  String get shuttleTrips;

  /// No description provided for @shuttleTripsSub.
  ///
  /// In en, this message translates to:
  /// **'Book your seat for daily trips'**
  String get shuttleTripsSub;

  /// No description provided for @carBookingSub.
  ///
  /// In en, this message translates to:
  /// **'Request a private car easily'**
  String get carBookingSub;

  /// No description provided for @allMyTrips.
  ///
  /// In en, this message translates to:
  /// **'All My Trips'**
  String get allMyTrips;

  /// No description provided for @trackTripLive.
  ///
  /// In en, this message translates to:
  /// **'Live Track Ride'**
  String get trackTripLive;

  /// No description provided for @searchAreaOrStop.
  ///
  /// In en, this message translates to:
  /// **'Choose your trip or search near a location'**
  String get searchAreaOrStop;

  /// No description provided for @searchAreaPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Search area or stop...'**
  String get searchAreaPlaceholder;

  /// No description provided for @useMyLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my current location'**
  String get useMyLocation;

  /// No description provided for @nearestToYou.
  ///
  /// In en, this message translates to:
  /// **'Nearest to you'**
  String get nearestToYou;

  /// No description provided for @recommendedStop.
  ///
  /// In en, this message translates to:
  /// **'Recommended stop'**
  String get recommendedStop;

  /// No description provided for @chooseBoardingStop.
  ///
  /// In en, this message translates to:
  /// **'Select Boarding Stop (From)'**
  String get chooseBoardingStop;

  /// No description provided for @chooseDestinationStop.
  ///
  /// In en, this message translates to:
  /// **'Select Drop-off Stop (To)'**
  String get chooseDestinationStop;

  /// No description provided for @availableDates.
  ///
  /// In en, this message translates to:
  /// **'Which date do you want?'**
  String get availableDates;

  /// No description provided for @availableTimes.
  ///
  /// In en, this message translates to:
  /// **'Available Times'**
  String get availableTimes;

  /// No description provided for @seatsRemaining.
  ///
  /// In en, this message translates to:
  /// **'Seats Remaining'**
  String get seatsRemaining;

  /// No description provided for @seatsCount.
  ///
  /// In en, this message translates to:
  /// **'Number of Seats'**
  String get seatsCount;

  /// No description provided for @noAvailableTrips.
  ///
  /// In en, this message translates to:
  /// **'No available trips at the moment'**
  String get noAvailableTrips;

  /// No description provided for @browseAllTrips.
  ///
  /// In en, this message translates to:
  /// **'Browse all available trips'**
  String get browseAllTrips;

  /// No description provided for @changeStop.
  ///
  /// In en, this message translates to:
  /// **'Change Stop'**
  String get changeStop;

  /// No description provided for @continueToBooking.
  ///
  /// In en, this message translates to:
  /// **'Continue to Booking'**
  String get continueToBooking;

  /// No description provided for @nearbyStopBadge.
  ///
  /// In en, this message translates to:
  /// **'Trips with a stop near location'**
  String get nearbyStopBadge;

  /// No description provided for @manualSelection.
  ///
  /// In en, this message translates to:
  /// **'Manual Selection'**
  String get manualSelection;

  /// No description provided for @mapSelection.
  ///
  /// In en, this message translates to:
  /// **'Map Selection'**
  String get mapSelection;

  /// No description provided for @chooseSubscriptionType.
  ///
  /// In en, this message translates to:
  /// **'Choose Subscription Type'**
  String get chooseSubscriptionType;

  /// No description provided for @fixedTripSubscription.
  ///
  /// In en, this message translates to:
  /// **'Fixed Trip Subscription'**
  String get fixedTripSubscription;

  /// No description provided for @flexibleSubscription.
  ///
  /// In en, this message translates to:
  /// **'Flexible Subscription'**
  String get flexibleSubscription;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming Soon'**
  String get comingSoon;

  /// No description provided for @filterTimeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterTimeAll;

  /// No description provided for @filterTimeEarly.
  ///
  /// In en, this message translates to:
  /// **'Early'**
  String get filterTimeEarly;

  /// No description provided for @filterTimeMidday.
  ///
  /// In en, this message translates to:
  /// **'Midday'**
  String get filterTimeMidday;

  /// No description provided for @filterTimeLate.
  ///
  /// In en, this message translates to:
  /// **'Late'**
  String get filterTimeLate;

  /// No description provided for @oneWaySubscription.
  ///
  /// In en, this message translates to:
  /// **'One-way Subscription'**
  String get oneWaySubscription;

  /// No description provided for @pickupPoint.
  ///
  /// In en, this message translates to:
  /// **'Pickup Point'**
  String get pickupPoint;

  /// No description provided for @expectedArrivalTime.
  ///
  /// In en, this message translates to:
  /// **'Expected Arrival Time'**
  String get expectedArrivalTime;

  /// No description provided for @noActiveSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'No active subscriptions at the moment'**
  String get noActiveSubscriptions;

  /// No description provided for @noUpcomingSubscriptionRide.
  ///
  /// In en, this message translates to:
  /// **'No upcoming subscription ride at the moment'**
  String get noUpcomingSubscriptionRide;

  /// No description provided for @refund.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get refund;

  /// No description provided for @refundRequests.
  ///
  /// In en, this message translates to:
  /// **'Refund Requests'**
  String get refundRequests;

  /// No description provided for @refundRequest.
  ///
  /// In en, this message translates to:
  /// **'Refund Request'**
  String get refundRequest;

  /// No description provided for @requestRefund.
  ///
  /// In en, this message translates to:
  /// **'Request Refund'**
  String get requestRefund;

  /// No description provided for @eligibleForRefund.
  ///
  /// In en, this message translates to:
  /// **'Eligible for refund'**
  String get eligibleForRefund;

  /// No description provided for @notEligibleForRefund.
  ///
  /// In en, this message translates to:
  /// **'Not eligible for refund currently'**
  String get notEligibleForRefund;

  /// No description provided for @maxExpectedRefundAmount.
  ///
  /// In en, this message translates to:
  /// **'Maximum expected refund amount'**
  String get maxExpectedRefundAmount;

  /// No description provided for @refundRequestUnderReview.
  ///
  /// In en, this message translates to:
  /// **'Refund request in progress'**
  String get refundRequestUnderReview;

  /// No description provided for @trackRequest.
  ///
  /// In en, this message translates to:
  /// **'Track Request'**
  String get trackRequest;

  /// No description provided for @refundCompleted.
  ///
  /// In en, this message translates to:
  /// **'Refund Executed'**
  String get refundCompleted;

  /// No description provided for @viewRefundDetails.
  ///
  /// In en, this message translates to:
  /// **'View Refund Details'**
  String get viewRefundDetails;

  /// No description provided for @bookingReview.
  ///
  /// In en, this message translates to:
  /// **'Booking Review'**
  String get bookingReview;

  /// No description provided for @refundReason.
  ///
  /// In en, this message translates to:
  /// **'Refund Reason'**
  String get refundReason;

  /// No description provided for @reviewAndSubmit.
  ///
  /// In en, this message translates to:
  /// **'Review & Submit'**
  String get reviewAndSubmit;

  /// No description provided for @refundReviewNotice.
  ///
  /// In en, this message translates to:
  /// **'Your request will be reviewed by Customer Service and the final refund amount determined according to booking status and refund policy.'**
  String get refundReviewNotice;

  /// No description provided for @refundFinalAmountNotice.
  ///
  /// In en, this message translates to:
  /// **'The final refund value is determined after Customer Service review.'**
  String get refundFinalAmountNotice;

  /// No description provided for @bookedSeats.
  ///
  /// In en, this message translates to:
  /// **'Booked Seats'**
  String get bookedSeats;

  /// No description provided for @refundReasonHelper.
  ///
  /// In en, this message translates to:
  /// **'Please explain the refund reason to assist customer service in reviewing your request.'**
  String get refundReasonHelper;

  /// No description provided for @refundReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Please enter a refund reason (at least 5 characters).'**
  String get refundReasonRequired;

  /// No description provided for @attachDocumentOrImage.
  ///
  /// In en, this message translates to:
  /// **'Attach document or image'**
  String get attachDocumentOrImage;

  /// No description provided for @removeAttachment.
  ///
  /// In en, this message translates to:
  /// **'Remove attachment'**
  String get removeAttachment;

  /// No description provided for @submitRefundRequest.
  ///
  /// In en, this message translates to:
  /// **'Submit Refund Request'**
  String get submitRefundRequest;

  /// No description provided for @backToEdit.
  ///
  /// In en, this message translates to:
  /// **'Back to edit'**
  String get backToEdit;

  /// No description provided for @refundSubmittedSuccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Refund Request Submitted Successfully'**
  String get refundSubmittedSuccessTitle;

  /// No description provided for @refundSubmittedSuccessMsg.
  ///
  /// In en, this message translates to:
  /// **'Our Customer Service team will review your request. You can track its status from the Refund Requests page.'**
  String get refundSubmittedSuccessMsg;

  /// No description provided for @returnToMyBookings.
  ///
  /// In en, this message translates to:
  /// **'Back to My Bookings'**
  String get returnToMyBookings;

  /// No description provided for @noRefundRequestsYet.
  ///
  /// In en, this message translates to:
  /// **'No refund requests yet'**
  String get noRefundRequestsYet;

  /// No description provided for @requestCode.
  ///
  /// In en, this message translates to:
  /// **'Request Code'**
  String get requestCode;

  /// No description provided for @requestDate.
  ///
  /// In en, this message translates to:
  /// **'Request Date'**
  String get requestDate;

  /// No description provided for @expectedAmount.
  ///
  /// In en, this message translates to:
  /// **'Expected Amount'**
  String get expectedAmount;

  /// No description provided for @approvedAmount.
  ///
  /// In en, this message translates to:
  /// **'Approved Amount'**
  String get approvedAmount;

  /// No description provided for @underReview.
  ///
  /// In en, this message translates to:
  /// **'Under Review'**
  String get underReview;

  /// No description provided for @decisionType.
  ///
  /// In en, this message translates to:
  /// **'Decision Type'**
  String get decisionType;

  /// No description provided for @fullRefund.
  ///
  /// In en, this message translates to:
  /// **'Full Refund'**
  String get fullRefund;

  /// No description provided for @partialRefund.
  ///
  /// In en, this message translates to:
  /// **'Partial Refund'**
  String get partialRefund;

  /// No description provided for @rejectionReason.
  ///
  /// In en, this message translates to:
  /// **'Rejection Reason'**
  String get rejectionReason;

  /// No description provided for @refundStatusSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Request Submitted'**
  String get refundStatusSubmitted;

  /// No description provided for @refundStatusCsReview.
  ///
  /// In en, this message translates to:
  /// **'Under Customer Service Review'**
  String get refundStatusCsReview;

  /// No description provided for @refundStatusSentToFinance.
  ///
  /// In en, this message translates to:
  /// **'Under Finance Review'**
  String get refundStatusSentToFinance;

  /// No description provided for @refundStatusFinanceApproved.
  ///
  /// In en, this message translates to:
  /// **'Refund Approved'**
  String get refundStatusFinanceApproved;

  /// No description provided for @refundStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Refund Request Rejected'**
  String get refundStatusRejected;

  /// No description provided for @refundStatusRefunded.
  ///
  /// In en, this message translates to:
  /// **'Refund Executed'**
  String get refundStatusRefunded;

  /// No description provided for @refundStatusCustomerNotified.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get refundStatusCustomerNotified;

  /// No description provided for @cashRefundNotice.
  ///
  /// In en, this message translates to:
  /// **'No cash was collected for this booking, so there is no monetary refund amount.'**
  String get cashRefundNotice;

  /// No description provided for @passRefundNotice.
  ///
  /// In en, this message translates to:
  /// **'The trip will be restored to your subscription quota after approval.'**
  String get passRefundNotice;

  /// No description provided for @passRefundCompleted.
  ///
  /// In en, this message translates to:
  /// **'The trip has been restored to your subscription quota.'**
  String get passRefundCompleted;

  /// No description provided for @duplicateRefundError.
  ///
  /// In en, this message translates to:
  /// **'An active refund request already exists for this booking.'**
  String get duplicateRefundError;

  /// No description provided for @requestSummary.
  ///
  /// In en, this message translates to:
  /// **'Request Summary'**
  String get requestSummary;

  /// No description provided for @financialSummary.
  ///
  /// In en, this message translates to:
  /// **'Financial Summary'**
  String get financialSummary;

  /// No description provided for @requestTimeline.
  ///
  /// In en, this message translates to:
  /// **'Request Timeline'**
  String get requestTimeline;

  /// No description provided for @attachments.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get attachments;

  /// No description provided for @noAttachments.
  ///
  /// In en, this message translates to:
  /// **'No attachments'**
  String get noAttachments;

  /// No description provided for @refundStage1.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get refundStage1;

  /// No description provided for @refundStage2.
  ///
  /// In en, this message translates to:
  /// **'CS Review'**
  String get refundStage2;

  /// No description provided for @refundStage3.
  ///
  /// In en, this message translates to:
  /// **'Finance Review'**
  String get refundStage3;

  /// No description provided for @refundStage4.
  ///
  /// In en, this message translates to:
  /// **'Execution'**
  String get refundStage4;

  /// No description provided for @refundStage5.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get refundStage5;

  /// No description provided for @invalidEmailOrPassword.
  ///
  /// In en, this message translates to:
  /// **'Invalid email or password'**
  String get invalidEmailOrPassword;

  /// No description provided for @tooManyRequests.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get tooManyRequests;

  /// No description provided for @userDisabled.
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled.'**
  String get userDisabled;

  /// No description provided for @networkRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Network error. Please check your connection.'**
  String get networkRequestFailed;

  /// No description provided for @tooManyLoginAttemptsWait.
  ///
  /// In en, this message translates to:
  /// **'Too many failed attempts. Try again in {seconds}s'**
  String tooManyLoginAttemptsWait(int seconds);

  /// No description provided for @resendInSeconds.
  ///
  /// In en, this message translates to:
  /// **'Resend in {seconds}s'**
  String resendInSeconds(int seconds);

  /// No description provided for @tooManyAttemptsRetryAfter.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts, try again in {seconds} seconds'**
  String tooManyAttemptsRetryAfter(int seconds);

  /// No description provided for @accountNotFoundSignUpFirst.
  ///
  /// In en, this message translates to:
  /// **'Account not found. Please sign up first.'**
  String get accountNotFoundSignUpFirst;

  /// No description provided for @subscriptionCashPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Subscription request created — pay cash to activate'**
  String get subscriptionCashPendingTitle;

  /// No description provided for @pendingPayment.
  ///
  /// In en, this message translates to:
  /// **'Pending payment'**
  String get pendingPayment;

  /// No description provided for @deleteAccountRequestSuccess.
  ///
  /// In en, this message translates to:
  /// **'Account deletion scheduled. Your account will be permanently deleted within 3 days, and you have been signed out.'**
  String get deleteAccountRequestSuccess;

  /// No description provided for @accountPendingDeletionLoginError.
  ///
  /// In en, this message translates to:
  /// **'This account is scheduled for permanent deletion within 3 days and cannot be accessed during this period.'**
  String get accountPendingDeletionLoginError;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'en',
    'es',
    'fr',
    'hi',
    'it',
    'pt',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'hi':
      return AppLocalizationsHi();
    case 'it':
      return AppLocalizationsIt();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
