import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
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
    Locale('ar'),
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Bookings'**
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

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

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

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @optional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get optional;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @keep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get keep;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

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

  /// No description provided for @everyone.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get everyone;

  /// No description provided for @anyone.
  ///
  /// In en, this message translates to:
  /// **'Anyone available'**
  String get anyone;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet and try again.'**
  String get errorNetwork;

  /// No description provided for @errNotAuthorized.
  ///
  /// In en, this message translates to:
  /// **'You do not have access to this.'**
  String get errNotAuthorized;

  /// No description provided for @errSlotUnavailable.
  ///
  /// In en, this message translates to:
  /// **'That time is no longer free. Pick another one.'**
  String get errSlotUnavailable;

  /// No description provided for @errPlanLimitStaff.
  ///
  /// In en, this message translates to:
  /// **'Your plan does not allow more team members.'**
  String get errPlanLimitStaff;

  /// No description provided for @errPlanLimitAppointments.
  ///
  /// In en, this message translates to:
  /// **'Your plan\'s monthly appointment limit is reached.'**
  String get errPlanLimitAppointments;

  /// No description provided for @errSubscriptionInactive.
  ///
  /// In en, this message translates to:
  /// **'Your subscription is not active. New bookings are paused.'**
  String get errSubscriptionInactive;

  /// No description provided for @errLastOwner.
  ///
  /// In en, this message translates to:
  /// **'A business needs at least one owner.'**
  String get errLastOwner;

  /// No description provided for @errInvalidStart.
  ///
  /// In en, this message translates to:
  /// **'That start time is not allowed.'**
  String get errInvalidStart;

  /// No description provided for @errStaffNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'This person does not offer this service.'**
  String get errStaffNotAvailable;

  /// No description provided for @errAppointmentNotActive.
  ///
  /// In en, this message translates to:
  /// **'This appointment can no longer be changed.'**
  String get errAppointmentNotActive;

  /// No description provided for @errSlugTaken.
  ///
  /// In en, this message translates to:
  /// **'That link is already taken. Try another one.'**
  String get errSlugTaken;

  /// No description provided for @errTooManyBusinesses.
  ///
  /// In en, this message translates to:
  /// **'You have reached the number of businesses you can create.'**
  String get errTooManyBusinesses;

  /// No description provided for @errDuplicateCustomer.
  ///
  /// In en, this message translates to:
  /// **'A customer with this phone or email already exists.'**
  String get errDuplicateCustomer;

  /// No description provided for @errInvalidValue.
  ///
  /// In en, this message translates to:
  /// **'Some values are not valid. Please check the form.'**
  String get errInvalidValue;

  /// No description provided for @errOverlap.
  ///
  /// In en, this message translates to:
  /// **'This overlaps with another time range.'**
  String get errOverlap;

  /// No description provided for @errInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong email or password.'**
  String get errInvalidCredentials;

  /// No description provided for @errEmailNotConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Please confirm your email first.'**
  String get errEmailNotConfirmed;

  /// No description provided for @errWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'Choose a stronger password: at least 8 characters with letters and numbers.'**
  String get errWeakPassword;

  /// No description provided for @errEmailTaken.
  ///
  /// In en, this message translates to:
  /// **'An account already exists with this email.'**
  String get errEmailTaken;

  /// No description provided for @errInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'That code is wrong or has expired.'**
  String get errInvalidCode;

  /// No description provided for @errRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please wait a moment.'**
  String get errRateLimited;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Bookings and reminders for your business'**
  String get welcomeTitle;

  /// No description provided for @welcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Let customers book online, send reminders automatically and see your day at a glance.'**
  String get welcomeSubtitle;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get signUp;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @noAccount.
  ///
  /// In en, this message translates to:
  /// **'New here? Create an account'**
  String get noAccount;

  /// No description provided for @haveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get haveAccount;

  /// No description provided for @passwordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters, with letters and numbers'**
  String get passwordHint;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get invalidEmail;

  /// No description provided for @verifyTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your email'**
  String get verifyTitle;

  /// No description provided for @verifyBody.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to {email}.'**
  String verifyBody(String email);

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get code;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Send a new code'**
  String get resendCode;

  /// No description provided for @codeSent.
  ///
  /// In en, this message translates to:
  /// **'A new code is on its way.'**
  String get codeSent;

  /// No description provided for @resetTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset your password'**
  String get resetTitle;

  /// No description provided for @resetBody.
  ///
  /// In en, this message translates to:
  /// **'Enter your email and we will send you a code.'**
  String get resetBody;

  /// No description provided for @sendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get sendCode;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @setPassword.
  ///
  /// In en, this message translates to:
  /// **'Save new password'**
  String get setPassword;

  /// No description provided for @passwordUpdated.
  ///
  /// In en, this message translates to:
  /// **'Password updated.'**
  String get passwordUpdated;

  /// No description provided for @onboardingTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up your business'**
  String get onboardingTitle;

  /// No description provided for @onboardingStepType.
  ///
  /// In en, this message translates to:
  /// **'What kind of business is it?'**
  String get onboardingStepType;

  /// No description provided for @onboardingStepDetails.
  ///
  /// In en, this message translates to:
  /// **'About your business'**
  String get onboardingStepDetails;

  /// No description provided for @onboardingStepHours.
  ///
  /// In en, this message translates to:
  /// **'When are you open?'**
  String get onboardingStepHours;

  /// No description provided for @businessTypeBarber.
  ///
  /// In en, this message translates to:
  /// **'Barber'**
  String get businessTypeBarber;

  /// No description provided for @businessTypeSalon.
  ///
  /// In en, this message translates to:
  /// **'Beauty salon'**
  String get businessTypeSalon;

  /// No description provided for @businessTypeClinic.
  ///
  /// In en, this message translates to:
  /// **'Clinic'**
  String get businessTypeClinic;

  /// No description provided for @businessTypeTutor.
  ///
  /// In en, this message translates to:
  /// **'Tutor'**
  String get businessTypeTutor;

  /// No description provided for @businessTypeMechanic.
  ///
  /// In en, this message translates to:
  /// **'Mechanic'**
  String get businessTypeMechanic;

  /// No description provided for @businessTypeOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get businessTypeOther;

  /// No description provided for @businessName.
  ///
  /// In en, this message translates to:
  /// **'Business name'**
  String get businessName;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @phoneHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 0551 23 45 67 or +213 551 23 45 67'**
  String get phoneHint;

  /// No description provided for @invalidPhone.
  ///
  /// In en, this message translates to:
  /// **'Check the phone number.'**
  String get invalidPhone;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get city;

  /// No description provided for @country.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get country;

  /// No description provided for @timezone.
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get timezone;

  /// No description provided for @currency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currency;

  /// No description provided for @messageLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language for customer messages'**
  String get messageLanguage;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @opensAt.
  ///
  /// In en, this message translates to:
  /// **'Opens'**
  String get opensAt;

  /// No description provided for @closesAt.
  ///
  /// In en, this message translates to:
  /// **'Closes'**
  String get closesAt;

  /// No description provided for @closed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get closed;

  /// No description provided for @createBusiness.
  ///
  /// In en, this message translates to:
  /// **'Create my business'**
  String get createBusiness;

  /// No description provided for @onboardingDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'You are ready to take bookings'**
  String get onboardingDoneTitle;

  /// No description provided for @onboardingDoneBody.
  ///
  /// In en, this message translates to:
  /// **'Share this link with your customers. We added a few services you can change in Settings.'**
  String get onboardingDoneBody;

  /// No description provided for @goToDashboard.
  ///
  /// In en, this message translates to:
  /// **'Go to my dashboard'**
  String get goToDashboard;

  /// No description provided for @pinOnMap.
  ///
  /// In en, this message translates to:
  /// **'Pin on map'**
  String get pinOnMap;

  /// No description provided for @useMyLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get useMyLocation;

  /// No description provided for @mapHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the map to place your business.'**
  String get mapHint;

  /// No description provided for @tabToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get tabToday;

  /// No description provided for @tabCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get tabCalendar;

  /// No description provided for @tabCustomers.
  ///
  /// In en, this message translates to:
  /// **'Customers'**
  String get tabCustomers;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @todayCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No appointments today} =1{1 appointment today} other{{count} appointments today}}'**
  String todayCount(int count);

  /// No description provided for @remainingToday.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing left today} =1{1 still to come} other{{count} still to come}}'**
  String remainingToday(int count);

  /// No description provided for @upcomingWeek.
  ///
  /// In en, this message translates to:
  /// **'Next 7 days'**
  String get upcomingWeek;

  /// No description provided for @noShowRate.
  ///
  /// In en, this message translates to:
  /// **'No-show rate (30 days)'**
  String get noShowRate;

  /// No description provided for @revenue30.
  ///
  /// In en, this message translates to:
  /// **'Revenue estimate (30 days)'**
  String get revenue30;

  /// No description provided for @pendingConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your confirmation'**
  String get pendingConfirmation;

  /// No description provided for @newCustomers30.
  ///
  /// In en, this message translates to:
  /// **'New customers (30 days)'**
  String get newCustomers30;

  /// No description provided for @failedMessages.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 message could not be sent this week} other{{count} messages could not be sent this week}}'**
  String failedMessages(int count);

  /// No description provided for @todaySchedule.
  ///
  /// In en, this message translates to:
  /// **'Today\'s schedule'**
  String get todaySchedule;

  /// No description provided for @nothingToday.
  ///
  /// In en, this message translates to:
  /// **'Nothing booked today.'**
  String get nothingToday;

  /// No description provided for @yourBookingLink.
  ///
  /// In en, this message translates to:
  /// **'Your booking link'**
  String get yourBookingLink;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @shareMessage.
  ///
  /// In en, this message translates to:
  /// **'Book with {name}: {link}'**
  String shareMessage(String name, String link);

  /// No description provided for @trialEndsIn.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{Your free trial ends today} =1{Your free trial ends tomorrow} other{Your free trial ends in {days} days}}'**
  String trialEndsIn(int days);

  /// No description provided for @subscriptionInactive.
  ///
  /// In en, this message translates to:
  /// **'Your subscription is not active: customers cannot book online. Contact us to continue.'**
  String get subscriptionInactive;

  /// No description provided for @newAppointment.
  ///
  /// In en, this message translates to:
  /// **'New appointment'**
  String get newAppointment;

  /// No description provided for @noAppointmentsDay.
  ///
  /// In en, this message translates to:
  /// **'No appointments on this day.'**
  String get noAppointmentsDay;

  /// No description provided for @previousDay.
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get previousDay;

  /// No description provided for @nextDay.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get nextDay;

  /// No description provided for @pickDate.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get pickDate;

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

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @statusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get statusCompleted;

  /// No description provided for @statusNoShow.
  ///
  /// In en, this message translates to:
  /// **'No-show'**
  String get statusNoShow;

  /// No description provided for @bookedOnline.
  ///
  /// In en, this message translates to:
  /// **'Booked online'**
  String get bookedOnline;

  /// No description provided for @markConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get markConfirmed;

  /// No description provided for @markCompleted.
  ///
  /// In en, this message translates to:
  /// **'Mark as done'**
  String get markCompleted;

  /// No description provided for @markNoShow.
  ///
  /// In en, this message translates to:
  /// **'Mark no-show'**
  String get markNoShow;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @cancelAppointment.
  ///
  /// In en, this message translates to:
  /// **'Cancel appointment'**
  String get cancelAppointment;

  /// No description provided for @cancelReason.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get cancelReason;

  /// No description provided for @cancelConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel this appointment?'**
  String get cancelConfirmTitle;

  /// No description provided for @cancelConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The customer will be notified if they get reminders.'**
  String get cancelConfirmBody;

  /// No description provided for @reschedule.
  ///
  /// In en, this message translates to:
  /// **'Reschedule'**
  String get reschedule;

  /// No description provided for @callCustomer.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get callCustomer;

  /// No description provided for @whatsappCustomer.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get whatsappCustomer;

  /// No description provided for @internalNote.
  ///
  /// In en, this message translates to:
  /// **'Private note'**
  String get internalNote;

  /// No description provided for @internalNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Only your team sees this'**
  String get internalNoteHint;

  /// No description provided for @customerNote.
  ///
  /// In en, this message translates to:
  /// **'Customer\'s note'**
  String get customerNote;

  /// No description provided for @customerConfirmed.
  ///
  /// In en, this message translates to:
  /// **'The customer confirmed they will come'**
  String get customerConfirmed;

  /// No description provided for @appointmentUpdated.
  ///
  /// In en, this message translates to:
  /// **'Appointment updated'**
  String get appointmentUpdated;

  /// No description provided for @messages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get messages;

  /// No description provided for @msgBookingConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmation'**
  String get msgBookingConfirmed;

  /// No description provided for @msgBookingReceived.
  ///
  /// In en, this message translates to:
  /// **'Request received'**
  String get msgBookingReceived;

  /// No description provided for @msgReminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder {when} before'**
  String msgReminder(String when);

  /// No description provided for @msgRescheduled.
  ///
  /// In en, this message translates to:
  /// **'New time'**
  String get msgRescheduled;

  /// No description provided for @msgCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancellation'**
  String get msgCancelled;

  /// No description provided for @msgStaff.
  ///
  /// In en, this message translates to:
  /// **'Team notification'**
  String get msgStaff;

  /// No description provided for @msgStatusQueued.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get msgStatusQueued;

  /// No description provided for @msgStatusSending.
  ///
  /// In en, this message translates to:
  /// **'Sending'**
  String get msgStatusSending;

  /// No description provided for @msgStatusSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get msgStatusSent;

  /// No description provided for @msgStatusDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get msgStatusDelivered;

  /// No description provided for @msgStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get msgStatusFailed;

  /// No description provided for @msgStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Not needed'**
  String get msgStatusCancelled;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @customer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get customer;

  /// No description provided for @searchCustomers.
  ///
  /// In en, this message translates to:
  /// **'Search by name or phone'**
  String get searchCustomers;

  /// No description provided for @newCustomer.
  ///
  /// In en, this message translates to:
  /// **'New customer'**
  String get newCustomer;

  /// No description provided for @service.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get service;

  /// No description provided for @withStaff.
  ///
  /// In en, this message translates to:
  /// **'With'**
  String get withStaff;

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

  /// No description provided for @noSlots.
  ///
  /// In en, this message translates to:
  /// **'No free time on this day.'**
  String get noSlots;

  /// No description provided for @outsideHours.
  ///
  /// In en, this message translates to:
  /// **'Book outside availability'**
  String get outsideHours;

  /// No description provided for @outsideHoursHint.
  ///
  /// In en, this message translates to:
  /// **'Ignores opening hours and breaks. Double booking is still prevented.'**
  String get outsideHoursHint;

  /// No description provided for @pickTime.
  ///
  /// In en, this message translates to:
  /// **'Pick a time'**
  String get pickTime;

  /// No description provided for @book.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get book;

  /// No description provided for @appointmentBooked.
  ///
  /// In en, this message translates to:
  /// **'Appointment booked'**
  String get appointmentBooked;

  /// No description provided for @customersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No customers yet'**
  String get customersEmpty;

  /// No description provided for @customersEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Customers appear here when they book, or you can add them.'**
  String get customersEmptyHint;

  /// No description provided for @addCustomer.
  ///
  /// In en, this message translates to:
  /// **'Add customer'**
  String get addCustomer;

  /// No description provided for @editCustomer.
  ///
  /// In en, this message translates to:
  /// **'Edit customer'**
  String get editCustomer;

  /// No description provided for @reminderChannel.
  ///
  /// In en, this message translates to:
  /// **'Reminders by'**
  String get reminderChannel;

  /// No description provided for @channelSms.
  ///
  /// In en, this message translates to:
  /// **'SMS'**
  String get channelSms;

  /// No description provided for @channelWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get channelWhatsapp;

  /// No description provided for @channelEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get channelEmail;

  /// No description provided for @channelNone.
  ///
  /// In en, this message translates to:
  /// **'No reminders'**
  String get channelNone;

  /// No description provided for @businessDefault.
  ///
  /// In en, this message translates to:
  /// **'Business default'**
  String get businessDefault;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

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

  /// No description provided for @noAppointments.
  ///
  /// In en, this message translates to:
  /// **'No appointments yet.'**
  String get noAppointments;

  /// No description provided for @removeCustomer.
  ///
  /// In en, this message translates to:
  /// **'Remove customer'**
  String get removeCustomer;

  /// No description provided for @removeCustomerConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}? Their past appointments are kept.'**
  String removeCustomerConfirm(String name);

  /// No description provided for @channelNeedsPhone.
  ///
  /// In en, this message translates to:
  /// **'SMS and WhatsApp reminders need a phone number.'**
  String get channelNeedsPhone;

  /// No description provided for @channelNeedsEmail.
  ///
  /// In en, this message translates to:
  /// **'Email reminders need an email address.'**
  String get channelNeedsEmail;

  /// No description provided for @settingsBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business profile'**
  String get settingsBusiness;

  /// No description provided for @settingsBookingRules.
  ///
  /// In en, this message translates to:
  /// **'Online booking'**
  String get settingsBookingRules;

  /// No description provided for @settingsReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get settingsReminders;

  /// No description provided for @settingsHours.
  ///
  /// In en, this message translates to:
  /// **'Opening hours'**
  String get settingsHours;

  /// No description provided for @settingsClosures.
  ///
  /// In en, this message translates to:
  /// **'Closures and holidays'**
  String get settingsClosures;

  /// No description provided for @settingsServices.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get settingsServices;

  /// No description provided for @settingsTeam.
  ///
  /// In en, this message translates to:
  /// **'Team'**
  String get settingsTeam;

  /// No description provided for @settingsSubscription.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get settingsSubscription;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get settingsLanguage;

  /// No description provided for @settingsAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccount;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get settingsHelp;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get settingsPrivacy;

  /// No description provided for @settingsTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms of service'**
  String get settingsTerms;

  /// No description provided for @switchBusiness.
  ///
  /// In en, this message translates to:
  /// **'Switch business'**
  String get switchBusiness;

  /// No description provided for @addBusiness.
  ///
  /// In en, this message translates to:
  /// **'Add another business'**
  String get addBusiness;

  /// No description provided for @systemLanguage.
  ///
  /// In en, this message translates to:
  /// **'Phone language'**
  String get systemLanguage;

  /// No description provided for @bookingEnabled.
  ///
  /// In en, this message translates to:
  /// **'Accept online bookings'**
  String get bookingEnabled;

  /// No description provided for @autoConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm online bookings automatically'**
  String get autoConfirm;

  /// No description provided for @autoConfirmHint.
  ///
  /// In en, this message translates to:
  /// **'When off, you confirm each request yourself.'**
  String get autoConfirmHint;

  /// No description provided for @slotInterval.
  ///
  /// In en, this message translates to:
  /// **'Start times every'**
  String get slotInterval;

  /// No description provided for @minNotice.
  ///
  /// In en, this message translates to:
  /// **'Minimum notice'**
  String get minNotice;

  /// No description provided for @maxAdvance.
  ///
  /// In en, this message translates to:
  /// **'Bookable up to'**
  String get maxAdvance;

  /// No description provided for @cancellationNotice.
  ///
  /// In en, this message translates to:
  /// **'Customers can cancel or move up to'**
  String get cancellationNotice;

  /// No description provided for @maxActivePerCustomer.
  ///
  /// In en, this message translates to:
  /// **'Upcoming bookings per customer'**
  String get maxActivePerCustomer;

  /// No description provided for @bookingLinkSlug.
  ///
  /// In en, this message translates to:
  /// **'Booking link'**
  String get bookingLinkSlug;

  /// No description provided for @minutesValue.
  ///
  /// In en, this message translates to:
  /// **'{n} min'**
  String minutesValue(int n);

  /// No description provided for @hoursValue.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 hour} other{{n} hours}}'**
  String hoursValue(int n);

  /// No description provided for @daysValue.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 day} other{{n} days}}'**
  String daysValue(int n);

  /// No description provided for @inAdvance.
  ///
  /// In en, this message translates to:
  /// **'{value} in advance'**
  String inAdvance(String value);

  /// No description provided for @beforeStart.
  ///
  /// In en, this message translates to:
  /// **'{value} before'**
  String beforeStart(String value);

  /// No description provided for @remindersEnabled.
  ///
  /// In en, this message translates to:
  /// **'Send reminders'**
  String get remindersEnabled;

  /// No description provided for @remindersEnabledHint.
  ///
  /// In en, this message translates to:
  /// **'Customers also get a confirmation when they book, and a message if their appointment changes.'**
  String get remindersEnabledHint;

  /// No description provided for @reminderTimes.
  ///
  /// In en, this message translates to:
  /// **'Reminder times'**
  String get reminderTimes;

  /// No description provided for @addReminder.
  ///
  /// In en, this message translates to:
  /// **'Add a reminder'**
  String get addReminder;

  /// No description provided for @defaultChannel.
  ///
  /// In en, this message translates to:
  /// **'Default channel for new customers'**
  String get defaultChannel;

  /// No description provided for @addHours.
  ///
  /// In en, this message translates to:
  /// **'Add hours'**
  String get addHours;

  /// No description provided for @closedDay.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get closedDay;

  /// No description provided for @addClosure.
  ///
  /// In en, this message translates to:
  /// **'Add closure'**
  String get addClosure;

  /// No description provided for @fromDate.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get fromDate;

  /// No description provided for @toDate.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get toDate;

  /// No description provided for @reason.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get reason;

  /// No description provided for @noClosures.
  ///
  /// In en, this message translates to:
  /// **'No closures planned.'**
  String get noClosures;

  /// No description provided for @addService.
  ///
  /// In en, this message translates to:
  /// **'Add service'**
  String get addService;

  /// No description provided for @editService.
  ///
  /// In en, this message translates to:
  /// **'Edit service'**
  String get editService;

  /// No description provided for @serviceName.
  ///
  /// In en, this message translates to:
  /// **'Service name'**
  String get serviceName;

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// No description provided for @price.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get price;

  /// No description provided for @priceHint.
  ///
  /// In en, this message translates to:
  /// **'0 = not shown'**
  String get priceHint;

  /// No description provided for @deposit.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get deposit;

  /// No description provided for @bufferBefore.
  ///
  /// In en, this message translates to:
  /// **'Preparation before'**
  String get bufferBefore;

  /// No description provided for @bufferAfter.
  ///
  /// In en, this message translates to:
  /// **'Clean-up after'**
  String get bufferAfter;

  /// No description provided for @servicePublic.
  ///
  /// In en, this message translates to:
  /// **'Show on booking page'**
  String get servicePublic;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @whoPerforms.
  ///
  /// In en, this message translates to:
  /// **'Who does it'**
  String get whoPerforms;

  /// No description provided for @removeService.
  ///
  /// In en, this message translates to:
  /// **'Remove service'**
  String get removeService;

  /// No description provided for @noServices.
  ///
  /// In en, this message translates to:
  /// **'No services yet.'**
  String get noServices;

  /// No description provided for @addStaff.
  ///
  /// In en, this message translates to:
  /// **'Add team member'**
  String get addStaff;

  /// No description provided for @editStaff.
  ///
  /// In en, this message translates to:
  /// **'Edit team member'**
  String get editStaff;

  /// No description provided for @staffName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get staffName;

  /// No description provided for @staffBookable.
  ///
  /// In en, this message translates to:
  /// **'Customers can choose this person'**
  String get staffBookable;

  /// No description provided for @staffServices.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get staffServices;

  /// No description provided for @workingHours.
  ///
  /// In en, this message translates to:
  /// **'Working hours'**
  String get workingHours;

  /// No description provided for @workingHoursHint.
  ///
  /// In en, this message translates to:
  /// **'Without personal hours, this person works the opening hours.'**
  String get workingHoursHint;

  /// No description provided for @usesOpeningHours.
  ///
  /// In en, this message translates to:
  /// **'Works the opening hours'**
  String get usesOpeningHours;

  /// No description provided for @setPersonalHours.
  ///
  /// In en, this message translates to:
  /// **'Set personal hours'**
  String get setPersonalHours;

  /// No description provided for @breaks.
  ///
  /// In en, this message translates to:
  /// **'Breaks'**
  String get breaks;

  /// No description provided for @addBreak.
  ///
  /// In en, this message translates to:
  /// **'Add break'**
  String get addBreak;

  /// No description provided for @timeOff.
  ///
  /// In en, this message translates to:
  /// **'Time off'**
  String get timeOff;

  /// No description provided for @addTimeOff.
  ///
  /// In en, this message translates to:
  /// **'Add time off'**
  String get addTimeOff;

  /// No description provided for @noTimeOff.
  ///
  /// In en, this message translates to:
  /// **'No time off planned.'**
  String get noTimeOff;

  /// No description provided for @appAccess.
  ///
  /// In en, this message translates to:
  /// **'App access'**
  String get appAccess;

  /// No description provided for @inviteToApp.
  ///
  /// In en, this message translates to:
  /// **'Invite to the app'**
  String get inviteToApp;

  /// No description provided for @inviteEmail.
  ///
  /// In en, this message translates to:
  /// **'Their email'**
  String get inviteEmail;

  /// No description provided for @inviteSaved.
  ///
  /// In en, this message translates to:
  /// **'Invitation saved. Ask them to create an account with {email}.'**
  String inviteSaved(String email);

  /// No description provided for @invitePending.
  ///
  /// In en, this message translates to:
  /// **'Invited: {email}'**
  String invitePending(String email);

  /// No description provided for @hasAppAccess.
  ///
  /// In en, this message translates to:
  /// **'Has app access'**
  String get hasAppAccess;

  /// No description provided for @roleOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get roleOwner;

  /// No description provided for @roleStaff.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get roleStaff;

  /// No description provided for @removeStaff.
  ///
  /// In en, this message translates to:
  /// **'Remove from team'**
  String get removeStaff;

  /// No description provided for @removeStaffConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from the team? Their past appointments are kept.'**
  String removeStaffConfirm(String name);

  /// No description provided for @plan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get plan;

  /// No description provided for @subTrialing.
  ///
  /// In en, this message translates to:
  /// **'Free trial'**
  String get subTrialing;

  /// No description provided for @subActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get subActive;

  /// No description provided for @subPastDue.
  ///
  /// In en, this message translates to:
  /// **'Payment overdue'**
  String get subPastDue;

  /// No description provided for @subCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get subCancelled;

  /// No description provided for @subExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get subExpired;

  /// No description provided for @trialEnds.
  ///
  /// In en, this message translates to:
  /// **'Trial ends'**
  String get trialEnds;

  /// No description provided for @renewsOn.
  ///
  /// In en, this message translates to:
  /// **'Renews on'**
  String get renewsOn;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get thisMonth;

  /// No description provided for @usageOf.
  ///
  /// In en, this message translates to:
  /// **'{used} of {max}'**
  String usageOf(int used, int max);

  /// No description provided for @usageAppointments.
  ///
  /// In en, this message translates to:
  /// **'Appointments'**
  String get usageAppointments;

  /// No description provided for @usageMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages sent'**
  String get usageMessages;

  /// No description provided for @usageStaff.
  ///
  /// In en, this message translates to:
  /// **'Team members'**
  String get usageStaff;

  /// No description provided for @unlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get unlimited;

  /// No description provided for @contactToUpgrade.
  ///
  /// In en, this message translates to:
  /// **'To change your plan, contact us.'**
  String get contactToUpgrade;

  /// No description provided for @yourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get yourName;

  /// No description provided for @signedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {email}'**
  String signedInAs(String email);

  /// No description provided for @aboutBody.
  ///
  /// In en, this message translates to:
  /// **'This app helps small service businesses take bookings online, send reminders by SMS, WhatsApp or email, and run their day.'**
  String get aboutBody;

  /// No description provided for @helpBody.
  ///
  /// In en, this message translates to:
  /// **'Questions or problems? Contact your account manager. Customers can always manage their own booking from the link in their messages.'**
  String get helpBody;

  /// No description provided for @privacyBody.
  ///
  /// In en, this message translates to:
  /// **'We store your business details and your customers\' names, contact details and appointments only to provide the booking service. Each business can only see its own data. Customers can ask the business to correct or delete their data.'**
  String get privacyBody;

  /// No description provided for @termsBody.
  ///
  /// In en, this message translates to:
  /// **'By using this app you agree to use it lawfully, to get your customers\' consent before sending them messages, and to keep your account secure.'**
  String get termsBody;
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
      <String>['ar', 'en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
