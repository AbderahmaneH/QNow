// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'Rendeza';

  @override
  String get ok => 'حسناً';

  @override
  String get cancel => 'إلغاء';

  @override
  String get save => 'حفظ';

  @override
  String get delete => 'حذف';

  @override
  String get edit => 'تعديل';

  @override
  String get add => 'إضافة';

  @override
  String get close => 'إغلاق';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get back => 'رجوع';

  @override
  String get next => 'التالي';

  @override
  String get done => 'تم';

  @override
  String get continueLabel => 'متابعة';

  @override
  String get search => 'بحث';

  @override
  String get loading => 'جارٍ التحميل…';

  @override
  String get optional => 'اختياري';

  @override
  String get required => 'مطلوب';

  @override
  String get keep => 'إبقاء';

  @override
  String get saved => 'تم الحفظ';

  @override
  String get copy => 'نسخ';

  @override
  String get share => 'مشاركة';

  @override
  String get today => 'اليوم';

  @override
  String get tomorrow => 'غداً';

  @override
  String get everyone => 'الجميع';

  @override
  String get anyone => 'أي شخص متاح';

  @override
  String get errorGeneric => 'حدث خطأ. يرجى المحاولة مرة أخرى.';

  @override
  String get errorNetwork => 'لا يوجد اتصال. تحقق من الإنترنت وأعد المحاولة.';

  @override
  String get errNotAuthorized => 'ليس لديك صلاحية الوصول إلى هذا.';

  @override
  String get errSlotUnavailable => 'هذا الموعد لم يعد متاحاً. اختر موعداً آخر.';

  @override
  String get errPlanLimitStaff =>
      'لا تسمح باقتك بإضافة المزيد من أعضاء الفريق.';

  @override
  String get errPlanLimitAppointments =>
      'تم بلوغ الحد الشهري للمواعيد في باقتك.';

  @override
  String get errSubscriptionInactive =>
      'اشتراكك غير نشط. تم إيقاف الحجوزات الجديدة.';

  @override
  String get errLastOwner => 'يجب أن يكون للنشاط مالك واحد على الأقل.';

  @override
  String get errInvalidStart => 'وقت البداية هذا غير مسموح.';

  @override
  String get errStaffNotAvailable => 'هذا الشخص لا يقدم هذه الخدمة.';

  @override
  String get errAppointmentNotActive => 'لم يعد من الممكن تعديل هذا الموعد.';

  @override
  String get errSlugTaken => 'هذا الرابط مستخدم. جرّب رابطاً آخر.';

  @override
  String get errTooManyBusinesses =>
      'لقد بلغت الحد الأقصى لعدد الأنشطة التي يمكنك إنشاؤها.';

  @override
  String get errDuplicateCustomer =>
      'يوجد عميل بنفس رقم الهاتف أو البريد الإلكتروني.';

  @override
  String get errInvalidValue => 'بعض القيم غير صالحة. يرجى التحقق من النموذج.';

  @override
  String get errOverlap => 'هذه الفترة تتداخل مع فترة أخرى.';

  @override
  String get errInvalidCredentials =>
      'البريد الإلكتروني أو كلمة المرور غير صحيحة.';

  @override
  String get errEmailNotConfirmed => 'يرجى تأكيد بريدك الإلكتروني أولاً.';

  @override
  String get errWeakPassword =>
      'اختر كلمة مرور أقوى: 8 أحرف على الأقل تتضمن حروفاً وأرقاماً.';

  @override
  String get errEmailTaken => 'يوجد حساب بهذا البريد الإلكتروني بالفعل.';

  @override
  String get errInvalidCode => 'الرمز غير صحيح أو منتهي الصلاحية.';

  @override
  String get errRateLimited => 'محاولات كثيرة. يرجى الانتظار قليلاً.';

  @override
  String get welcomeTitle => 'الحجوزات والتذكيرات لنشاطك';

  @override
  String get welcomeSubtitle =>
      'يحجز عملاؤك عبر الإنترنت، وتُرسل التذكيرات تلقائياً، وترى يومك بنظرة واحدة.';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get signUp => 'إنشاء حساب';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get email => 'البريد الإلكتروني';

  @override
  String get password => 'كلمة المرور';

  @override
  String get fullName => 'الاسم الكامل';

  @override
  String get forgotPassword => 'نسيت كلمة المرور؟';

  @override
  String get noAccount => 'جديد هنا؟ أنشئ حساباً';

  @override
  String get haveAccount => 'لديك حساب؟ سجّل الدخول';

  @override
  String get passwordHint => '8 أحرف على الأقل، تتضمن حروفاً وأرقاماً';

  @override
  String get invalidEmail => 'أدخل بريداً إلكترونياً صالحاً.';

  @override
  String get verifyTitle => 'تحقق من بريدك الإلكتروني';

  @override
  String verifyBody(String email) {
    return 'أرسلنا رمزاً من 6 أرقام إلى $email.';
  }

  @override
  String get code => 'الرمز';

  @override
  String get verify => 'تحقق';

  @override
  String get resendCode => 'إرسال رمز جديد';

  @override
  String get codeSent => 'رمز جديد في الطريق.';

  @override
  String get resetTitle => 'إعادة تعيين كلمة المرور';

  @override
  String get resetBody => 'أدخل بريدك الإلكتروني وسنرسل لك رمزاً.';

  @override
  String get sendCode => 'إرسال الرمز';

  @override
  String get newPassword => 'كلمة المرور الجديدة';

  @override
  String get setPassword => 'حفظ كلمة المرور';

  @override
  String get passwordUpdated => 'تم تحديث كلمة المرور.';

  @override
  String get onboardingTitle => 'إعداد نشاطك';

  @override
  String get onboardingStepType => 'ما نوع نشاطك؟';

  @override
  String get onboardingStepDetails => 'معلومات النشاط';

  @override
  String get onboardingStepHours => 'متى تفتح؟';

  @override
  String get businessTypeBarber => 'حلاق';

  @override
  String get businessTypeSalon => 'صالون تجميل';

  @override
  String get businessTypeClinic => 'عيادة';

  @override
  String get businessTypeTutor => 'دروس خصوصية';

  @override
  String get businessTypeMechanic => 'ميكانيكي';

  @override
  String get businessTypeOther => 'آخر';

  @override
  String get businessName => 'اسم النشاط';

  @override
  String get phone => 'الهاتف';

  @override
  String get phoneHint => 'مثال: 0551 23 45 67 أو 67 45 23 551 213+';

  @override
  String get invalidPhone => 'تحقق من رقم الهاتف.';

  @override
  String get address => 'العنوان';

  @override
  String get city => 'المدينة';

  @override
  String get country => 'البلد';

  @override
  String get timezone => 'المنطقة الزمنية';

  @override
  String get currency => 'العملة';

  @override
  String get messageLanguage => 'لغة الرسائل للعملاء';

  @override
  String get description => 'الوصف';

  @override
  String get opensAt => 'يفتح';

  @override
  String get closesAt => 'يغلق';

  @override
  String get closed => 'مغلق';

  @override
  String get createBusiness => 'إنشاء نشاطي';

  @override
  String get onboardingDoneTitle => 'أنت جاهز لاستقبال الحجوزات';

  @override
  String get onboardingDoneBody =>
      'شارك هذا الرابط مع عملائك. أضفنا بعض الخدمات التي يمكنك تعديلها من الإعدادات.';

  @override
  String get goToDashboard => 'الذهاب إلى لوحة التحكم';

  @override
  String get pinOnMap => 'تحديد على الخريطة';

  @override
  String get useMyLocation => 'استخدام موقعي';

  @override
  String get mapHint => 'المس الخريطة لتحديد مكان نشاطك.';

  @override
  String get tabToday => 'اليوم';

  @override
  String get tabCalendar => 'المواعيد';

  @override
  String get tabCustomers => 'العملاء';

  @override
  String get tabSettings => 'الإعدادات';

  @override
  String todayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count موعد اليوم',
      many: '$count موعداً اليوم',
      few: '$count مواعيد اليوم',
      two: 'موعدان اليوم',
      one: 'موعد واحد اليوم',
      zero: 'لا توجد مواعيد اليوم',
    );
    return '$_temp0';
  }

  @override
  String remainingToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count موعد متبقٍ',
      many: '$count موعداً متبقياً',
      few: '$count مواعيد متبقية',
      two: 'موعدان متبقيان',
      one: 'موعد واحد متبقٍ',
      zero: 'لا شيء متبقٍ اليوم',
    );
    return '$_temp0';
  }

  @override
  String get upcomingWeek => 'الأيام السبعة القادمة';

  @override
  String get noShowRate => 'نسبة الغياب (30 يوماً)';

  @override
  String get revenue30 => 'الإيرادات التقديرية (30 يوماً)';

  @override
  String get pendingConfirmation => 'في انتظار تأكيدك';

  @override
  String get newCustomers30 => 'عملاء جدد (30 يوماً)';

  @override
  String failedMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تعذر إرسال $count رسالة هذا الأسبوع',
      many: 'تعذر إرسال $count رسالة هذا الأسبوع',
      few: 'تعذر إرسال $count رسائل هذا الأسبوع',
      two: 'تعذر إرسال رسالتين هذا الأسبوع',
      one: 'تعذر إرسال رسالة واحدة هذا الأسبوع',
    );
    return '$_temp0';
  }

  @override
  String get todaySchedule => 'برنامج اليوم';

  @override
  String get nothingToday => 'لا توجد حجوزات اليوم.';

  @override
  String get yourBookingLink => 'رابط الحجز الخاص بك';

  @override
  String get linkCopied => 'تم نسخ الرابط';

  @override
  String shareMessage(String name, String link) {
    return 'احجز موعدك لدى $name: $link';
  }

  @override
  String trialEndsIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'تنتهي فترتك التجريبية بعد $days يوم',
      many: 'تنتهي فترتك التجريبية بعد $days يوماً',
      few: 'تنتهي فترتك التجريبية بعد $days أيام',
      two: 'تنتهي فترتك التجريبية بعد يومين',
      one: 'تنتهي فترتك التجريبية غداً',
      zero: 'تنتهي فترتك التجريبية اليوم',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionInactive =>
      'اشتراكك غير نشط: لا يمكن لعملائك الحجز عبر الإنترنت. تواصل معنا للمتابعة.';

  @override
  String get newAppointment => 'موعد جديد';

  @override
  String get noAppointmentsDay => 'لا توجد مواعيد في هذا اليوم.';

  @override
  String get previousDay => 'اليوم السابق';

  @override
  String get nextDay => 'اليوم التالي';

  @override
  String get pickDate => 'اختر تاريخاً';

  @override
  String get statusPending => 'قيد الانتظار';

  @override
  String get statusConfirmed => 'مؤكد';

  @override
  String get statusCancelled => 'ملغى';

  @override
  String get statusCompleted => 'تم';

  @override
  String get statusNoShow => 'لم يحضر';

  @override
  String get bookedOnline => 'حجز عبر الإنترنت';

  @override
  String get markConfirmed => 'تأكيد';

  @override
  String get markCompleted => 'تحديد كمنجز';

  @override
  String get markNoShow => 'تحديد كغائب';

  @override
  String get restore => 'استعادة';

  @override
  String get cancelAppointment => 'إلغاء الموعد';

  @override
  String get cancelReason => 'السبب (اختياري)';

  @override
  String get cancelConfirmTitle => 'إلغاء هذا الموعد؟';

  @override
  String get cancelConfirmBody => 'سيتم إعلام العميل إذا كان يتلقى التذكيرات.';

  @override
  String get reschedule => 'تغيير الموعد';

  @override
  String get callCustomer => 'اتصال';

  @override
  String get whatsappCustomer => 'واتساب';

  @override
  String get internalNote => 'ملاحظة خاصة';

  @override
  String get internalNoteHint => 'يراها فريقك فقط';

  @override
  String get customerNote => 'ملاحظة العميل';

  @override
  String get customerConfirmed => 'أكد العميل حضوره';

  @override
  String get appointmentUpdated => 'تم تحديث الموعد';

  @override
  String get messages => 'الرسائل';

  @override
  String get msgBookingConfirmed => 'تأكيد';

  @override
  String get msgBookingReceived => 'استلام الطلب';

  @override
  String msgReminder(String when) {
    return 'تذكير قبل $when';
  }

  @override
  String get msgRescheduled => 'موعد جديد';

  @override
  String get msgCancelled => 'إلغاء';

  @override
  String get msgStaff => 'إشعار للفريق';

  @override
  String get msgStatusQueued => 'مجدولة';

  @override
  String get msgStatusSending => 'جارٍ الإرسال';

  @override
  String get msgStatusSent => 'أُرسلت';

  @override
  String get msgStatusDelivered => 'وصلت';

  @override
  String get msgStatusFailed => 'فشلت';

  @override
  String get msgStatusCancelled => 'لم تعد لازمة';

  @override
  String get history => 'السجل';

  @override
  String get customer => 'العميل';

  @override
  String get searchCustomers => 'ابحث بالاسم أو رقم الهاتف';

  @override
  String get newCustomer => 'عميل جديد';

  @override
  String get service => 'الخدمة';

  @override
  String get withStaff => 'مع';

  @override
  String get date => 'التاريخ';

  @override
  String get time => 'الوقت';

  @override
  String get noSlots => 'لا توجد أوقات متاحة في هذا اليوم.';

  @override
  String get outsideHours => 'الحجز خارج أوقات التوفر';

  @override
  String get outsideHoursHint =>
      'يتجاهل أوقات العمل والاستراحات. الحجز المزدوج يبقى ممنوعاً.';

  @override
  String get pickTime => 'اختر وقتاً';

  @override
  String get book => 'حجز';

  @override
  String get appointmentBooked => 'تم حجز الموعد';

  @override
  String get customersEmpty => 'لا يوجد عملاء بعد';

  @override
  String get customersEmptyHint =>
      'يظهر العملاء هنا عند حجزهم، أو يمكنك إضافتهم بنفسك.';

  @override
  String get addCustomer => 'إضافة عميل';

  @override
  String get editCustomer => 'تعديل العميل';

  @override
  String get reminderChannel => 'التذكير عبر';

  @override
  String get channelSms => 'رسالة نصية';

  @override
  String get channelWhatsapp => 'واتساب';

  @override
  String get channelEmail => 'البريد الإلكتروني';

  @override
  String get channelNone => 'بدون تذكير';

  @override
  String get businessDefault => 'الإعداد الافتراضي للنشاط';

  @override
  String get notes => 'ملاحظات';

  @override
  String get upcoming => 'القادمة';

  @override
  String get past => 'السابقة';

  @override
  String get noAppointments => 'لا توجد مواعيد بعد.';

  @override
  String get removeCustomer => 'إزالة العميل';

  @override
  String removeCustomerConfirm(String name) {
    return 'إزالة $name؟ ستبقى مواعيده السابقة محفوظة.';
  }

  @override
  String get channelNeedsPhone =>
      'التذكير عبر الرسائل النصية أو واتساب يحتاج إلى رقم هاتف.';

  @override
  String get channelNeedsEmail => 'التذكير عبر البريد يحتاج إلى بريد إلكتروني.';

  @override
  String get settingsBusiness => 'ملف النشاط';

  @override
  String get settingsBookingRules => 'الحجز عبر الإنترنت';

  @override
  String get settingsReminders => 'التذكيرات';

  @override
  String get settingsHours => 'أوقات العمل';

  @override
  String get settingsClosures => 'الإغلاقات والعطل';

  @override
  String get settingsServices => 'الخدمات';

  @override
  String get settingsTeam => 'الفريق';

  @override
  String get settingsSubscription => 'الاشتراك';

  @override
  String get settingsLanguage => 'لغة التطبيق';

  @override
  String get settingsAccount => 'الحساب';

  @override
  String get settingsAbout => 'حول التطبيق';

  @override
  String get settingsHelp => 'المساعدة';

  @override
  String get settingsPrivacy => 'سياسة الخصوصية';

  @override
  String get settingsTerms => 'شروط الاستخدام';

  @override
  String get switchBusiness => 'تبديل النشاط';

  @override
  String get addBusiness => 'إضافة نشاط آخر';

  @override
  String get systemLanguage => 'لغة الهاتف';

  @override
  String get bookingEnabled => 'قبول الحجوزات عبر الإنترنت';

  @override
  String get autoConfirm => 'تأكيد الحجوزات عبر الإنترنت تلقائياً';

  @override
  String get autoConfirmHint => 'عند الإيقاف، تؤكد كل طلب بنفسك.';

  @override
  String get slotInterval => 'أوقات البدء كل';

  @override
  String get minNotice => 'أقل مهلة للحجز';

  @override
  String get maxAdvance => 'يمكن الحجز حتى';

  @override
  String get cancellationNotice => 'يمكن للعملاء الإلغاء أو التغيير حتى';

  @override
  String get maxActivePerCustomer => 'الحجوزات القادمة لكل عميل';

  @override
  String get bookingLinkSlug => 'رابط الحجز';

  @override
  String minutesValue(int n) {
    return '$n دقيقة';
  }

  @override
  String hoursValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ساعة',
      many: '$n ساعة',
      few: '$n ساعات',
      two: 'ساعتان',
      one: 'ساعة واحدة',
    );
    return '$_temp0';
  }

  @override
  String daysValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n يوم',
      many: '$n يوماً',
      few: '$n أيام',
      two: 'يومان',
      one: 'يوم واحد',
    );
    return '$_temp0';
  }

  @override
  String inAdvance(String value) {
    return '$value مسبقاً';
  }

  @override
  String beforeStart(String value) {
    return 'قبل $value';
  }

  @override
  String get remindersEnabled => 'إرسال التذكيرات';

  @override
  String get remindersEnabledHint =>
      'يتلقى العملاء أيضاً تأكيداً عند الحجز، ورسالة إذا تغيّر موعدهم.';

  @override
  String get reminderTimes => 'أوقات التذكير';

  @override
  String get addReminder => 'إضافة تذكير';

  @override
  String get defaultChannel => 'القناة الافتراضية للعملاء الجدد';

  @override
  String get addHours => 'إضافة فترة';

  @override
  String get closedDay => 'مغلق';

  @override
  String get addClosure => 'إضافة إغلاق';

  @override
  String get fromDate => 'من';

  @override
  String get toDate => 'إلى';

  @override
  String get reason => 'السبب (اختياري)';

  @override
  String get noClosures => 'لا توجد إغلاقات مخططة.';

  @override
  String get addService => 'إضافة خدمة';

  @override
  String get editService => 'تعديل الخدمة';

  @override
  String get serviceName => 'اسم الخدمة';

  @override
  String get duration => 'المدة';

  @override
  String get price => 'السعر';

  @override
  String get priceHint => '0 = لا يُعرض';

  @override
  String get deposit => 'العربون';

  @override
  String get bufferBefore => 'تحضير قبل';

  @override
  String get bufferAfter => 'تنظيف بعد';

  @override
  String get servicePublic => 'عرض في صفحة الحجز';

  @override
  String get active => 'نشط';

  @override
  String get whoPerforms => 'من يقدّمها';

  @override
  String get removeService => 'إزالة الخدمة';

  @override
  String get noServices => 'لا توجد خدمات بعد.';

  @override
  String get addStaff => 'إضافة عضو';

  @override
  String get editStaff => 'تعديل العضو';

  @override
  String get staffName => 'الاسم';

  @override
  String get staffBookable => 'يمكن للعملاء اختيار هذا الشخص';

  @override
  String get staffServices => 'الخدمات';

  @override
  String get workingHours => 'أوقات العمل';

  @override
  String get workingHoursHint =>
      'بدون أوقات خاصة، يعمل هذا الشخص حسب أوقات العمل العامة.';

  @override
  String get usesOpeningHours => 'يعمل حسب أوقات العمل العامة';

  @override
  String get setPersonalHours => 'تحديد أوقات خاصة';

  @override
  String get breaks => 'الاستراحات';

  @override
  String get addBreak => 'إضافة استراحة';

  @override
  String get timeOff => 'الإجازات';

  @override
  String get addTimeOff => 'إضافة إجازة';

  @override
  String get noTimeOff => 'لا توجد إجازات مخططة.';

  @override
  String get appAccess => 'الوصول إلى التطبيق';

  @override
  String get inviteToApp => 'دعوة إلى التطبيق';

  @override
  String get inviteEmail => 'بريده الإلكتروني';

  @override
  String inviteSaved(String email) {
    return 'تم حفظ الدعوة. اطلب منه إنشاء حساب بـ $email.';
  }

  @override
  String invitePending(String email) {
    return 'مدعو: $email';
  }

  @override
  String get hasAppAccess => 'لديه وصول إلى التطبيق';

  @override
  String get roleOwner => 'مالك';

  @override
  String get roleStaff => 'فريق';

  @override
  String get removeStaff => 'إزالة من الفريق';

  @override
  String removeStaffConfirm(String name) {
    return 'إزالة $name من الفريق؟ ستبقى مواعيده السابقة محفوظة.';
  }

  @override
  String get plan => 'الباقة';

  @override
  String get subTrialing => 'فترة تجريبية';

  @override
  String get subActive => 'نشط';

  @override
  String get subPastDue => 'دفعة متأخرة';

  @override
  String get subCancelled => 'ملغى';

  @override
  String get subExpired => 'منتهي';

  @override
  String get trialEnds => 'نهاية الفترة التجريبية';

  @override
  String get renewsOn => 'التجديد في';

  @override
  String get thisMonth => 'هذا الشهر';

  @override
  String usageOf(int used, int max) {
    return '$used من $max';
  }

  @override
  String get usageAppointments => 'المواعيد';

  @override
  String get usageMessages => 'الرسائل المرسلة';

  @override
  String get usageStaff => 'أعضاء الفريق';

  @override
  String get unlimited => 'غير محدود';

  @override
  String get contactToUpgrade => 'لتغيير باقتك، تواصل معنا.';

  @override
  String get yourName => 'اسمك';

  @override
  String signedInAs(String email) {
    return 'مسجل الدخول باسم $email';
  }

  @override
  String get aboutBody =>
      'يساعد هذا التطبيق الأنشطة الخدمية الصغيرة على استقبال الحجوزات عبر الإنترنت، وإرسال التذكيرات عبر الرسائل النصية أو واتساب أو البريد، وتنظيم يومها.';

  @override
  String get helpBody =>
      'لديك سؤال أو مشكلة؟ تواصل مع مسؤول حسابك. يمكن لعملائك دائماً إدارة حجزهم من الرابط الموجود في رسائلهم.';

  @override
  String get privacyBody =>
      'نحتفظ بمعلومات نشاطك وبأسماء عملائك وبيانات التواصل معهم ومواعيدهم فقط لتقديم خدمة الحجز. لا يرى كل نشاط إلا بياناته. يمكن للعملاء أن يطلبوا من النشاط تصحيح بياناتهم أو حذفها.';

  @override
  String get termsBody =>
      'باستخدامك هذا التطبيق، توافق على استخدامه بشكل قانوني، والحصول على موافقة عملائك قبل إرسال الرسائل إليهم، والحفاظ على أمان حسابك.';
}
