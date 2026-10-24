import 'package:equatable/equatable.dart';

import 'enums.dart';

class Business extends Equatable {
  const Business({
    required this.id,
    required this.slug,
    required this.name,
    required this.type,
    required this.countryCode,
    required this.timezone,
    required this.currency,
    required this.defaultLanguage,
    this.description,
    this.phone,
    this.email,
    this.addressLine,
    this.city,
    this.region,
    this.postalCode,
    this.latitude,
    this.longitude,
    this.bookingEnabled = true,
    this.autoConfirm = true,
    this.slotIntervalMinutes = 15,
    this.minNoticeMinutes = 60,
    this.maxAdvanceDays = 60,
    this.cancellationNoticeMinutes = 120,
    this.maxActiveBookingsPerCustomer = 3,
    this.remindersEnabled = true,
    this.reminderOffsetsMinutes = const [1440, 120],
    this.defaultReminderChannel = ReminderChannel.sms,
  });

  final String id;
  final String slug;
  final String name;
  final BusinessType type;
  final String? description;
  final String? phone;
  final String? email;
  final String? addressLine;
  final String? city;
  final String? region;
  final String? postalCode;
  final String countryCode;
  final double? latitude;
  final double? longitude;
  final String timezone;
  final String currency;
  final String defaultLanguage;
  final bool bookingEnabled;
  final bool autoConfirm;
  final int slotIntervalMinutes;
  final int minNoticeMinutes;
  final int maxAdvanceDays;
  final int cancellationNoticeMinutes;
  final int maxActiveBookingsPerCustomer;
  final bool remindersEnabled;
  final List<int> reminderOffsetsMinutes;
  final ReminderChannel defaultReminderChannel;

  factory Business.fromJson(Map<String, dynamic> j) => Business(
        id: j['id'] as String,
        slug: j['slug'] as String,
        name: j['name'] as String,
        type: enumFromDb(BusinessType.values, j['business_type'] as String?, BusinessType.other),
        description: j['description'] as String?,
        phone: j['phone'] as String?,
        email: j['email'] as String?,
        addressLine: j['address_line'] as String?,
        city: j['city'] as String?,
        region: j['region'] as String?,
        postalCode: j['postal_code'] as String?,
        countryCode: j['country_code'] as String,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        timezone: j['timezone'] as String,
        currency: j['currency'] as String,
        defaultLanguage: j['default_language'] as String? ?? 'en',
        bookingEnabled: j['booking_enabled'] as bool? ?? true,
        autoConfirm: j['auto_confirm'] as bool? ?? true,
        slotIntervalMinutes: (j['slot_interval_minutes'] as num?)?.toInt() ?? 15,
        minNoticeMinutes: (j['min_notice_minutes'] as num?)?.toInt() ?? 60,
        maxAdvanceDays: (j['max_advance_days'] as num?)?.toInt() ?? 60,
        cancellationNoticeMinutes: (j['cancellation_notice_minutes'] as num?)?.toInt() ?? 120,
        maxActiveBookingsPerCustomer: (j['max_active_bookings_per_customer'] as num?)?.toInt() ?? 3,
        remindersEnabled: j['reminders_enabled'] as bool? ?? true,
        reminderOffsetsMinutes:
            ((j['reminder_offsets_minutes'] as List?) ?? const [1440, 120]).map((e) => (e as num).toInt()).toList(),
        defaultReminderChannel:
            enumFromDb(ReminderChannel.values, j['default_reminder_channel'] as String?, ReminderChannel.sms),
      );

  /// Columns the owner may edit (matches the column grants in the migration).
  Map<String, dynamic> toUpdateJson() => {
        'name': name,
        'business_type': type.db,
        'description': _blankToNull(description),
        'phone': _blankToNull(phone),
        'email': _blankToNull(email),
        'address_line': _blankToNull(addressLine),
        'city': _blankToNull(city),
        'region': _blankToNull(region),
        'postal_code': _blankToNull(postalCode),
        'country_code': countryCode,
        'latitude': latitude,
        'longitude': longitude,
        'timezone': timezone,
        'currency': currency,
        'default_language': defaultLanguage,
        'booking_enabled': bookingEnabled,
        'auto_confirm': autoConfirm,
        'slot_interval_minutes': slotIntervalMinutes,
        'min_notice_minutes': minNoticeMinutes,
        'max_advance_days': maxAdvanceDays,
        'cancellation_notice_minutes': cancellationNoticeMinutes,
        'max_active_bookings_per_customer': maxActiveBookingsPerCustomer,
        'reminders_enabled': remindersEnabled,
        'reminder_offsets_minutes': reminderOffsetsMinutes,
        'default_reminder_channel': defaultReminderChannel.db,
        'slug': slug,
      };

  Business copyWith({
    String? slug,
    String? name,
    BusinessType? type,
    String? description,
    String? phone,
    String? email,
    String? addressLine,
    String? city,
    String? countryCode,
    double? latitude,
    double? longitude,
    String? timezone,
    String? currency,
    String? defaultLanguage,
    bool? bookingEnabled,
    bool? autoConfirm,
    int? slotIntervalMinutes,
    int? minNoticeMinutes,
    int? maxAdvanceDays,
    int? cancellationNoticeMinutes,
    int? maxActiveBookingsPerCustomer,
    bool? remindersEnabled,
    List<int>? reminderOffsetsMinutes,
    ReminderChannel? defaultReminderChannel,
  }) =>
      Business(
        id: id,
        slug: slug ?? this.slug,
        name: name ?? this.name,
        type: type ?? this.type,
        description: description ?? this.description,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        addressLine: addressLine ?? this.addressLine,
        city: city ?? this.city,
        region: region,
        postalCode: postalCode,
        countryCode: countryCode ?? this.countryCode,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        timezone: timezone ?? this.timezone,
        currency: currency ?? this.currency,
        defaultLanguage: defaultLanguage ?? this.defaultLanguage,
        bookingEnabled: bookingEnabled ?? this.bookingEnabled,
        autoConfirm: autoConfirm ?? this.autoConfirm,
        slotIntervalMinutes: slotIntervalMinutes ?? this.slotIntervalMinutes,
        minNoticeMinutes: minNoticeMinutes ?? this.minNoticeMinutes,
        maxAdvanceDays: maxAdvanceDays ?? this.maxAdvanceDays,
        cancellationNoticeMinutes: cancellationNoticeMinutes ?? this.cancellationNoticeMinutes,
        maxActiveBookingsPerCustomer: maxActiveBookingsPerCustomer ?? this.maxActiveBookingsPerCustomer,
        remindersEnabled: remindersEnabled ?? this.remindersEnabled,
        reminderOffsetsMinutes: reminderOffsetsMinutes ?? this.reminderOffsetsMinutes,
        defaultReminderChannel: defaultReminderChannel ?? this.defaultReminderChannel,
      );

  @override
  List<Object?> get props => [id, slug, name, type, timezone, currency, toUpdateJson().toString()];
}

class Membership extends Equatable {
  const Membership({required this.id, required this.role, required this.business});

  final String id;
  final MemberRole role;
  final Business business;

  bool get isOwner => role == MemberRole.owner;

  factory Membership.fromJson(Map<String, dynamic> j) => Membership(
        id: j['id'] as String,
        role: enumFromDb(MemberRole.values, j['role'] as String?, MemberRole.staff),
        business: Business.fromJson(j['business'] as Map<String, dynamic>),
      );

  Membership withBusiness(Business b) => Membership(id: id, role: role, business: b);

  @override
  List<Object?> get props => [id, role, business];
}

String? _blankToNull(String? value) => (value == null || value.trim().isEmpty) ? null : value.trim();
