import 'package:equatable/equatable.dart';

import '../../core/clock.dart';
import 'enums.dart';

class Service extends Equatable {
  const Service({
    required this.id,
    required this.name,
    required this.durationMinutes,
    this.description,
    this.priceCents = 0,
    this.depositCents,
    this.bufferBeforeMinutes = 0,
    this.bufferAfterMinutes = 0,
    this.isActive = true,
    this.isPublic = true,
    this.sortOrder = 0,
    this.staffIds = const [],
  });

  final String id;
  final String name;
  final String? description;
  final int durationMinutes;
  final int priceCents;
  final int? depositCents;
  final int bufferBeforeMinutes;
  final int bufferAfterMinutes;
  final bool isActive;
  final bool isPublic;
  final int sortOrder;
  final List<String> staffIds;

  factory Service.fromJson(Map<String, dynamic> j) => Service(
        id: j['id'] as String,
        name: j['name'] as String,
        description: j['description'] as String?,
        durationMinutes: (j['duration_minutes'] as num).toInt(),
        priceCents: (j['price_cents'] as num?)?.toInt() ?? 0,
        depositCents: (j['deposit_cents'] as num?)?.toInt(),
        bufferBeforeMinutes: (j['buffer_before_minutes'] as num?)?.toInt() ?? 0,
        bufferAfterMinutes: (j['buffer_after_minutes'] as num?)?.toInt() ?? 0,
        isActive: j['is_active'] as bool? ?? true,
        isPublic: j['is_public'] as bool? ?? true,
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
        staffIds: ((j['staff_services'] as List?) ?? const [])
            .map((e) => (e as Map<String, dynamic>)['staff_id'] as String)
            .toList(),
      );

  Map<String, dynamic> toJson(String businessId) => {
        'business_id': businessId,
        'name': name.trim(),
        'description': (description?.trim().isEmpty ?? true) ? null : description!.trim(),
        'duration_minutes': durationMinutes,
        'price_cents': priceCents,
        'deposit_cents': (depositCents ?? 0) > 0 ? depositCents : null,
        'buffer_before_minutes': bufferBeforeMinutes,
        'buffer_after_minutes': bufferAfterMinutes,
        'is_active': isActive,
        'is_public': isPublic,
        'sort_order': sortOrder,
      };

  @override
  List<Object?> get props => [id, name, description, durationMinutes, priceCents, depositCents,
        bufferBeforeMinutes, bufferAfterMinutes, isActive, isPublic, sortOrder, staffIds];
}

class Staff extends Equatable {
  const Staff({
    required this.id,
    required this.displayName,
    this.userId,
    this.email,
    this.phone,
    this.bio,
    this.color,
    this.isActive = true,
    this.isBookable = true,
    this.sortOrder = 0,
    this.serviceIds = const [],
  });

  final String id;
  final String? userId;
  final String displayName;
  final String? email;
  final String? phone;
  final String? bio;
  final String? color;
  final bool isActive;
  final bool isBookable;
  final int sortOrder;
  final List<String> serviceIds;

  bool get hasAppAccess => userId != null;

  factory Staff.fromJson(Map<String, dynamic> j) => Staff(
        id: j['id'] as String,
        userId: j['user_id'] as String?,
        displayName: j['display_name'] as String,
        email: j['email'] as String?,
        phone: j['phone'] as String?,
        bio: j['bio'] as String?,
        color: j['color'] as String?,
        isActive: j['is_active'] as bool? ?? true,
        isBookable: j['is_bookable'] as bool? ?? true,
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
        serviceIds: ((j['staff_services'] as List?) ?? const [])
            .map((e) => (e as Map<String, dynamic>)['service_id'] as String)
            .toList(),
      );

  Map<String, dynamic> toJson(String businessId) => {
        'business_id': businessId,
        'display_name': displayName.trim(),
        'email': (email?.trim().isEmpty ?? true) ? null : email!.trim().toLowerCase(),
        'phone': (phone?.trim().isEmpty ?? true) ? null : phone,
        'bio': (bio?.trim().isEmpty ?? true) ? null : bio!.trim(),
        'color': color,
        'is_active': isActive,
        'is_bookable': isBookable,
        'sort_order': sortOrder,
      };

  @override
  List<Object?> get props =>
      [id, userId, displayName, email, phone, bio, color, isActive, isBookable, sortOrder, serviceIds];
}

/// A weekly time range: opening hours, personal hours or a break.
class WeeklyRange extends Equatable {
  const WeeklyRange({required this.weekday, required this.startMinutes, required this.endMinutes, this.label});

  /// 0 = Sunday ... 6 = Saturday, as in the database.
  final int weekday;
  final int startMinutes;
  final int endMinutes;
  final String? label;

  factory WeeklyRange.fromJson(Map<String, dynamic> j, {String start = 'starts_at', String end = 'ends_at'}) =>
      WeeklyRange(
        weekday: (j['weekday'] as num).toInt(),
        startMinutes: parseTimeOfDay(j[start] as String),
        endMinutes: parseTimeOfDay(j[end] as String),
        label: j['label'] as String?,
      );

  Map<String, dynamic> toJson({String start = 'starts_at', String end = 'ends_at'}) => {
        'weekday': weekday,
        start: formatTimeOfDay(startMinutes),
        end: formatTimeOfDay(endMinutes),
        if (label != null) 'label': label,
      };

  WeeklyRange copyWith({int? startMinutes, int? endMinutes}) => WeeklyRange(
        weekday: weekday,
        startMinutes: startMinutes ?? this.startMinutes,
        endMinutes: endMinutes ?? this.endMinutes,
        label: label,
      );

  bool get isValid => endMinutes > startMinutes;

  @override
  List<Object?> get props => [weekday, startMinutes, endMinutes, label];
}

/// Check a set of ranges for the overlaps the database would reject.
bool hasOverlaps(List<WeeklyRange> ranges) {
  for (var i = 0; i < ranges.length; i++) {
    for (var j = i + 1; j < ranges.length; j++) {
      final a = ranges[i];
      final b = ranges[j];
      if (a.weekday == b.weekday && a.startMinutes < b.endMinutes && b.startMinutes < a.endMinutes) return true;
    }
  }
  return false;
}

class TimeOff extends Equatable {
  const TimeOff({required this.id, required this.staffId, required this.startsAt, required this.endsAt, this.reason});

  final String id;
  final String staffId;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? reason;

  factory TimeOff.fromJson(Map<String, dynamic> j) => TimeOff(
        id: j['id'] as String,
        staffId: j['staff_id'] as String,
        startsAt: DateTime.parse(j['starts_at'] as String),
        endsAt: DateTime.parse(j['ends_at'] as String),
        reason: j['reason'] as String?,
      );

  @override
  List<Object?> get props => [id, staffId, startsAt, endsAt, reason];
}

/// Whole-business closure on local calendar dates (inclusive).
class Closure extends Equatable {
  const Closure({required this.id, required this.startsOn, required this.endsOn, this.reason});

  final String id;
  final DateTime startsOn;
  final DateTime endsOn;
  final String? reason;

  factory Closure.fromJson(Map<String, dynamic> j) => Closure(
        id: j['id'] as String,
        startsOn: DateTime.parse(j['starts_on'] as String),
        endsOn: DateTime.parse(j['ends_on'] as String),
        reason: j['reason'] as String?,
      );

  @override
  List<Object?> get props => [id, startsOn, endsOn, reason];
}

class Invitation extends Equatable {
  const Invitation({required this.id, required this.email, required this.role, this.staffId, this.acceptedAt});

  final String id;
  final String email;
  final MemberRole role;
  final String? staffId;
  final DateTime? acceptedAt;

  factory Invitation.fromJson(Map<String, dynamic> j) => Invitation(
        id: j['id'] as String,
        email: j['email'] as String,
        role: enumFromDb(MemberRole.values, j['role'] as String?, MemberRole.staff),
        staffId: j['staff_id'] as String?,
        acceptedAt: j['accepted_at'] == null ? null : DateTime.parse(j['accepted_at'] as String),
      );

  @override
  List<Object?> get props => [id, email, role, staffId, acceptedAt];
}
