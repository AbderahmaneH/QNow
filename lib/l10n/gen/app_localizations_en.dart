// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Bookings';

  @override
  String get ok => 'OK';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get add => 'Add';

  @override
  String get close => 'Close';

  @override
  String get retry => 'Try again';

  @override
  String get back => 'Back';

  @override
  String get next => 'Next';

  @override
  String get done => 'Done';

  @override
  String get continueLabel => 'Continue';

  @override
  String get search => 'Search';

  @override
  String get loading => 'Loading…';

  @override
  String get optional => 'Optional';

  @override
  String get required => 'Required';

  @override
  String get keep => 'Keep';

  @override
  String get saved => 'Saved';

  @override
  String get copy => 'Copy';

  @override
  String get share => 'Share';

  @override
  String get today => 'Today';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String get everyone => 'Everyone';

  @override
  String get anyone => 'Anyone available';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorNetwork =>
      'No connection. Check your internet and try again.';

  @override
  String get errNotAuthorized => 'You do not have access to this.';

  @override
  String get errSlotUnavailable =>
      'That time is no longer free. Pick another one.';

  @override
  String get errPlanLimitStaff => 'Your plan does not allow more team members.';

  @override
  String get errPlanLimitAppointments =>
      'Your plan\'s monthly appointment limit is reached.';

  @override
  String get errSubscriptionInactive =>
      'Your subscription is not active. New bookings are paused.';

  @override
  String get errLastOwner => 'A business needs at least one owner.';

  @override
  String get errInvalidStart => 'That start time is not allowed.';

  @override
  String get errStaffNotAvailable => 'This person does not offer this service.';

  @override
  String get errAppointmentNotActive =>
      'This appointment can no longer be changed.';

  @override
  String get errSlugTaken => 'That link is already taken. Try another one.';

  @override
  String get errTooManyBusinesses =>
      'You have reached the number of businesses you can create.';

  @override
  String get errDuplicateCustomer =>
      'A customer with this phone or email already exists.';

  @override
  String get errInvalidValue =>
      'Some values are not valid. Please check the form.';

  @override
  String get errOverlap => 'This overlaps with another time range.';

  @override
  String get errInvalidCredentials => 'Wrong email or password.';

  @override
  String get errEmailNotConfirmed => 'Please confirm your email first.';

  @override
  String get errWeakPassword =>
      'Choose a stronger password: at least 8 characters with letters and numbers.';

  @override
  String get errEmailTaken => 'An account already exists with this email.';

  @override
  String get errInvalidCode => 'That code is wrong or has expired.';

  @override
  String get errRateLimited => 'Too many attempts. Please wait a moment.';

  @override
  String get welcomeTitle => 'Bookings and reminders for your business';

  @override
  String get welcomeSubtitle =>
      'Let customers book online, send reminders automatically and see your day at a glance.';

  @override
  String get signIn => 'Sign in';

  @override
  String get signUp => 'Create account';

  @override
  String get signOut => 'Sign out';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get fullName => 'Full name';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get noAccount => 'New here? Create an account';

  @override
  String get haveAccount => 'Already have an account? Sign in';

  @override
  String get passwordHint => 'At least 8 characters, with letters and numbers';

  @override
  String get invalidEmail => 'Enter a valid email address.';

  @override
  String get verifyTitle => 'Check your email';

  @override
  String verifyBody(String email) {
    return 'We sent a 6-digit code to $email.';
  }

  @override
  String get code => 'Code';

  @override
  String get verify => 'Verify';

  @override
  String get resendCode => 'Send a new code';

  @override
  String get codeSent => 'A new code is on its way.';

  @override
  String get resetTitle => 'Reset your password';

  @override
  String get resetBody => 'Enter your email and we will send you a code.';

  @override
  String get sendCode => 'Send code';

  @override
  String get newPassword => 'New password';

  @override
  String get setPassword => 'Save new password';

  @override
  String get passwordUpdated => 'Password updated.';

  @override
  String get onboardingTitle => 'Set up your business';

  @override
  String get onboardingStepType => 'What kind of business is it?';

  @override
  String get onboardingStepDetails => 'About your business';

  @override
  String get onboardingStepHours => 'When are you open?';

  @override
  String get businessTypeBarber => 'Barber';

  @override
  String get businessTypeSalon => 'Beauty salon';

  @override
  String get businessTypeClinic => 'Clinic';

  @override
  String get businessTypeTutor => 'Tutor';

  @override
  String get businessTypeMechanic => 'Mechanic';

  @override
  String get businessTypeOther => 'Other';

  @override
  String get businessName => 'Business name';

  @override
  String get phone => 'Phone';

  @override
  String get phoneHint => 'e.g. 0551 23 45 67 or +213 551 23 45 67';

  @override
  String get invalidPhone => 'Check the phone number.';

  @override
  String get address => 'Address';

  @override
  String get city => 'City';

  @override
  String get country => 'Country';

  @override
  String get timezone => 'Time zone';

  @override
  String get currency => 'Currency';

  @override
  String get messageLanguage => 'Language for customer messages';

  @override
  String get description => 'Description';

  @override
  String get opensAt => 'Opens';

  @override
  String get closesAt => 'Closes';

  @override
  String get closed => 'Closed';

  @override
  String get createBusiness => 'Create my business';

  @override
  String get onboardingDoneTitle => 'You are ready to take bookings';

  @override
  String get onboardingDoneBody =>
      'Share this link with your customers. We added a few services you can change in Settings.';

  @override
  String get goToDashboard => 'Go to my dashboard';

  @override
  String get pinOnMap => 'Pin on map';

  @override
  String get useMyLocation => 'Use my location';

  @override
  String get mapHint => 'Tap the map to place your business.';

  @override
  String get tabToday => 'Today';

  @override
  String get tabCalendar => 'Calendar';

  @override
  String get tabCustomers => 'Customers';

  @override
  String get tabSettings => 'Settings';

  @override
  String todayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count appointments today',
      one: '1 appointment today',
      zero: 'No appointments today',
    );
    return '$_temp0';
  }

  @override
  String remainingToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count still to come',
      one: '1 still to come',
      zero: 'Nothing left today',
    );
    return '$_temp0';
  }

  @override
  String get upcomingWeek => 'Next 7 days';

  @override
  String get noShowRate => 'No-show rate (30 days)';

  @override
  String get revenue30 => 'Revenue estimate (30 days)';

  @override
  String get pendingConfirmation => 'Waiting for your confirmation';

  @override
  String get newCustomers30 => 'New customers (30 days)';

  @override
  String failedMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages could not be sent this week',
      one: '1 message could not be sent this week',
    );
    return '$_temp0';
  }

  @override
  String get todaySchedule => 'Today\'s schedule';

  @override
  String get nothingToday => 'Nothing booked today.';

  @override
  String get yourBookingLink => 'Your booking link';

  @override
  String get linkCopied => 'Link copied';

  @override
  String shareMessage(String name, String link) {
    return 'Book with $name: $link';
  }

  @override
  String trialEndsIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Your free trial ends in $days days',
      one: 'Your free trial ends tomorrow',
      zero: 'Your free trial ends today',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionInactive =>
      'Your subscription is not active: customers cannot book online. Contact us to continue.';

  @override
  String get newAppointment => 'New appointment';

  @override
  String get noAppointmentsDay => 'No appointments on this day.';

  @override
  String get previousDay => 'Previous day';

  @override
  String get nextDay => 'Next day';

  @override
  String get pickDate => 'Pick a date';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusConfirmed => 'Confirmed';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get statusCompleted => 'Done';

  @override
  String get statusNoShow => 'No-show';

  @override
  String get bookedOnline => 'Booked online';

  @override
  String get markConfirmed => 'Confirm';

  @override
  String get markCompleted => 'Mark as done';

  @override
  String get markNoShow => 'Mark no-show';

  @override
  String get restore => 'Restore';

  @override
  String get cancelAppointment => 'Cancel appointment';

  @override
  String get cancelReason => 'Reason (optional)';

  @override
  String get cancelConfirmTitle => 'Cancel this appointment?';

  @override
  String get cancelConfirmBody =>
      'The customer will be notified if they get reminders.';

  @override
  String get reschedule => 'Reschedule';

  @override
  String get callCustomer => 'Call';

  @override
  String get whatsappCustomer => 'WhatsApp';

  @override
  String get internalNote => 'Private note';

  @override
  String get internalNoteHint => 'Only your team sees this';

  @override
  String get customerNote => 'Customer\'s note';

  @override
  String get customerConfirmed => 'The customer confirmed they will come';

  @override
  String get appointmentUpdated => 'Appointment updated';

  @override
  String get messages => 'Messages';

  @override
  String get msgBookingConfirmed => 'Confirmation';

  @override
  String get msgBookingReceived => 'Request received';

  @override
  String msgReminder(String when) {
    return 'Reminder $when before';
  }

  @override
  String get msgRescheduled => 'New time';

  @override
  String get msgCancelled => 'Cancellation';

  @override
  String get msgStaff => 'Team notification';

  @override
  String get msgStatusQueued => 'Scheduled';

  @override
  String get msgStatusSending => 'Sending';

  @override
  String get msgStatusSent => 'Sent';

  @override
  String get msgStatusDelivered => 'Delivered';

  @override
  String get msgStatusFailed => 'Failed';

  @override
  String get msgStatusCancelled => 'Not needed';

  @override
  String get history => 'History';

  @override
  String get customer => 'Customer';

  @override
  String get searchCustomers => 'Search by name or phone';

  @override
  String get newCustomer => 'New customer';

  @override
  String get service => 'Service';

  @override
  String get withStaff => 'With';

  @override
  String get date => 'Date';

  @override
  String get time => 'Time';

  @override
  String get noSlots => 'No free time on this day.';

  @override
  String get outsideHours => 'Book outside availability';

  @override
  String get outsideHoursHint =>
      'Ignores opening hours and breaks. Double booking is still prevented.';

  @override
  String get pickTime => 'Pick a time';

  @override
  String get book => 'Book';

  @override
  String get appointmentBooked => 'Appointment booked';

  @override
  String get customersEmpty => 'No customers yet';

  @override
  String get customersEmptyHint =>
      'Customers appear here when they book, or you can add them.';

  @override
  String get addCustomer => 'Add customer';

  @override
  String get editCustomer => 'Edit customer';

  @override
  String get reminderChannel => 'Reminders by';

  @override
  String get channelSms => 'SMS';

  @override
  String get channelWhatsapp => 'WhatsApp';

  @override
  String get channelEmail => 'Email';

  @override
  String get channelNone => 'No reminders';

  @override
  String get businessDefault => 'Business default';

  @override
  String get notes => 'Notes';

  @override
  String get upcoming => 'Upcoming';

  @override
  String get past => 'Past';

  @override
  String get noAppointments => 'No appointments yet.';

  @override
  String get removeCustomer => 'Remove customer';

  @override
  String removeCustomerConfirm(String name) {
    return 'Remove $name? Their past appointments are kept.';
  }

  @override
  String get channelNeedsPhone =>
      'SMS and WhatsApp reminders need a phone number.';

  @override
  String get channelNeedsEmail => 'Email reminders need an email address.';

  @override
  String get settingsBusiness => 'Business profile';

  @override
  String get settingsBookingRules => 'Online booking';

  @override
  String get settingsReminders => 'Reminders';

  @override
  String get settingsHours => 'Opening hours';

  @override
  String get settingsClosures => 'Closures and holidays';

  @override
  String get settingsServices => 'Services';

  @override
  String get settingsTeam => 'Team';

  @override
  String get settingsSubscription => 'Subscription';

  @override
  String get settingsLanguage => 'App language';

  @override
  String get settingsAccount => 'Account';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsHelp => 'Help';

  @override
  String get settingsPrivacy => 'Privacy policy';

  @override
  String get settingsTerms => 'Terms of service';

  @override
  String get switchBusiness => 'Switch business';

  @override
  String get addBusiness => 'Add another business';

  @override
  String get systemLanguage => 'Phone language';

  @override
  String get bookingEnabled => 'Accept online bookings';

  @override
  String get autoConfirm => 'Confirm online bookings automatically';

  @override
  String get autoConfirmHint => 'When off, you confirm each request yourself.';

  @override
  String get slotInterval => 'Start times every';

  @override
  String get minNotice => 'Minimum notice';

  @override
  String get maxAdvance => 'Bookable up to';

  @override
  String get cancellationNotice => 'Customers can cancel or move up to';

  @override
  String get maxActivePerCustomer => 'Upcoming bookings per customer';

  @override
  String get bookingLinkSlug => 'Booking link';

  @override
  String minutesValue(int n) {
    return '$n min';
  }

  @override
  String hoursValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String daysValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String inAdvance(String value) {
    return '$value in advance';
  }

  @override
  String beforeStart(String value) {
    return '$value before';
  }

  @override
  String get remindersEnabled => 'Send reminders';

  @override
  String get remindersEnabledHint =>
      'Customers also get a confirmation when they book, and a message if their appointment changes.';

  @override
  String get reminderTimes => 'Reminder times';

  @override
  String get addReminder => 'Add a reminder';

  @override
  String get defaultChannel => 'Default channel for new customers';

  @override
  String get addHours => 'Add hours';

  @override
  String get closedDay => 'Closed';

  @override
  String get addClosure => 'Add closure';

  @override
  String get fromDate => 'From';

  @override
  String get toDate => 'To';

  @override
  String get reason => 'Reason (optional)';

  @override
  String get noClosures => 'No closures planned.';

  @override
  String get addService => 'Add service';

  @override
  String get editService => 'Edit service';

  @override
  String get serviceName => 'Service name';

  @override
  String get duration => 'Duration';

  @override
  String get price => 'Price';

  @override
  String get priceHint => '0 = not shown';

  @override
  String get deposit => 'Deposit';

  @override
  String get bufferBefore => 'Preparation before';

  @override
  String get bufferAfter => 'Clean-up after';

  @override
  String get servicePublic => 'Show on booking page';

  @override
  String get active => 'Active';

  @override
  String get whoPerforms => 'Who does it';

  @override
  String get removeService => 'Remove service';

  @override
  String get noServices => 'No services yet.';

  @override
  String get addStaff => 'Add team member';

  @override
  String get editStaff => 'Edit team member';

  @override
  String get staffName => 'Name';

  @override
  String get staffBookable => 'Customers can choose this person';

  @override
  String get staffServices => 'Services';

  @override
  String get workingHours => 'Working hours';

  @override
  String get workingHoursHint =>
      'Without personal hours, this person works the opening hours.';

  @override
  String get usesOpeningHours => 'Works the opening hours';

  @override
  String get setPersonalHours => 'Set personal hours';

  @override
  String get breaks => 'Breaks';

  @override
  String get addBreak => 'Add break';

  @override
  String get timeOff => 'Time off';

  @override
  String get addTimeOff => 'Add time off';

  @override
  String get noTimeOff => 'No time off planned.';

  @override
  String get appAccess => 'App access';

  @override
  String get inviteToApp => 'Invite to the app';

  @override
  String get inviteEmail => 'Their email';

  @override
  String inviteSaved(String email) {
    return 'Invitation saved. Ask them to create an account with $email.';
  }

  @override
  String invitePending(String email) {
    return 'Invited: $email';
  }

  @override
  String get hasAppAccess => 'Has app access';

  @override
  String get roleOwner => 'Owner';

  @override
  String get roleStaff => 'Staff';

  @override
  String get removeStaff => 'Remove from team';

  @override
  String removeStaffConfirm(String name) {
    return 'Remove $name from the team? Their past appointments are kept.';
  }

  @override
  String get plan => 'Plan';

  @override
  String get subTrialing => 'Free trial';

  @override
  String get subActive => 'Active';

  @override
  String get subPastDue => 'Payment overdue';

  @override
  String get subCancelled => 'Cancelled';

  @override
  String get subExpired => 'Expired';

  @override
  String get trialEnds => 'Trial ends';

  @override
  String get renewsOn => 'Renews on';

  @override
  String get thisMonth => 'This month';

  @override
  String usageOf(int used, int max) {
    return '$used of $max';
  }

  @override
  String get usageAppointments => 'Appointments';

  @override
  String get usageMessages => 'Messages sent';

  @override
  String get usageStaff => 'Team members';

  @override
  String get unlimited => 'Unlimited';

  @override
  String get contactToUpgrade => 'To change your plan, contact us.';

  @override
  String get yourName => 'Your name';

  @override
  String signedInAs(String email) {
    return 'Signed in as $email';
  }

  @override
  String get aboutBody =>
      'This app helps small service businesses take bookings online, send reminders by SMS, WhatsApp or email, and run their day.';

  @override
  String get helpBody =>
      'Questions or problems? Contact your account manager. Customers can always manage their own booking from the link in their messages.';

  @override
  String get privacyBody =>
      'We store your business details and your customers\' names, contact details and appointments only to provide the booking service. Each business can only see its own data. Customers can ask the business to correct or delete their data.';

  @override
  String get termsBody =>
      'By using this app you agree to use it lawfully, to get your customers\' consent before sending them messages, and to keep your account secure.';
}
