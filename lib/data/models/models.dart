import 'package:characters/characters.dart';
import 'package:equatable/equatable.dart';

import 'category.dart';

export 'category.dart';

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String).toLocal();
int _int(Object? v, [int fallback = 0]) => v == null ? fallback : (v as num).toInt();
double? _double(Object? v) => v == null ? null : (v as num).toDouble();
String? _str(Object? v) {
  final s = v as String?;
  return s == null || s.trim().isEmpty ? null : s;
}

enum UserRole {
  customer,
  business;

  static UserRole parse(Object? v) => v == 'business' ? business : customer;
}

class Profile extends Equatable {
  const Profile({
    required this.id,
    required this.role,
    required this.fullName,
    required this.email,
    this.phone,
    this.locale = 'en',
  });

  final String id;
  final UserRole role;
  final String fullName;
  final String email;
  final String? phone;
  final String locale;

  bool get isBusiness => role == UserRole.business;

  String get firstName => fullName.trim().split(RegExp(r'\s+')).first;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first).toUpperCase();
  }

  factory Profile.fromRow(Map<String, dynamic> row, {required String email}) => Profile(
    id: row['id'] as String,
    role: UserRole.parse(row['role']),
    fullName: row['full_name'] as String,
    email: email,
    phone: _str(row['phone']),
    locale: (row['locale'] as String?) ?? 'en',
  );

  Profile copyWith({String? fullName, String? phone, String? locale, bool clearPhone = false}) => Profile(
    id: id,
    role: role,
    fullName: fullName ?? this.fullName,
    email: email,
    phone: clearPhone ? null : (phone ?? this.phone),
    locale: locale ?? this.locale,
  );

  @override
  List<Object?> get props => [id, role, fullName, email, phone, locale];
}

class Business extends Equatable {
  const Business({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.category,
    this.phone,
    this.address,
    this.area,
    this.city,
    this.wilaya,
    this.postalCode,
    this.landmark,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String ownerId;
  final String name;
  final BusinessCategory category;
  final String? phone;
  final String? address;
  final String? area;
  final String? city;
  final String? wilaya;
  final String? postalCode;
  final String? landmark;
  final double? latitude;
  final double? longitude;

  bool get hasLocation => latitude != null && longitude != null;

  /// "Bab Ezzouar, Alger"
  String get shortAddress => [area, city].whereType<String>().where((s) => s.isNotEmpty).join(', ');

  String get fullAddress =>
      [address, area, city, wilaya, postalCode].whereType<String>().where((s) => s.isNotEmpty).join(', ');

  factory Business.fromRow(Map<String, dynamic> row) => Business(
    id: row['id'] as String,
    ownerId: row['owner_id'] as String,
    name: row['name'] as String,
    category: BusinessCategory.parse(row['category']),
    phone: _str(row['phone']),
    address: _str(row['address']),
    area: _str(row['area']),
    city: _str(row['city']),
    wilaya: _str(row['wilaya']),
    postalCode: _str(row['postal_code']),
    landmark: _str(row['landmark']),
    latitude: _double(row['latitude']),
    longitude: _double(row['longitude']),
  );

  @override
  List<Object?> get props => [
    id,
    ownerId,
    name,
    category,
    phone,
    address,
    area,
    city,
    wilaya,
    postalCode,
    landmark,
    latitude,
    longitude,
  ];
}

/// Editable business details (sign-up and profile screens).
class BusinessDraft {
  BusinessDraft({
    this.name = '',
    this.category = BusinessCategory.other,
    this.phone,
    this.address,
    this.area,
    this.city,
    this.wilaya,
    this.postalCode,
    this.landmark,
    this.latitude,
    this.longitude,
  });

  String name;
  BusinessCategory category;
  String? phone;
  String? address;
  String? area;
  String? city;
  String? wilaya;
  String? postalCode;
  String? landmark;
  double? latitude;
  double? longitude;

  factory BusinessDraft.fromBusiness(Business b) => BusinessDraft(
    name: b.name,
    category: b.category,
    phone: b.phone,
    address: b.address,
    area: b.area,
    city: b.city,
    wilaya: b.wilaya,
    postalCode: b.postalCode,
    landmark: b.landmark,
    latitude: b.latitude,
    longitude: b.longitude,
  );

  Map<String, dynamic> toRow() => {
    'name': name.trim(),
    'category': category.dbValue,
    'phone': _str(phone),
    'address': _str(address),
    'area': _str(area),
    'city': _str(city),
    'wilaya': _str(wilaya),
    'postal_code': _str(postalCode),
    'landmark': _str(landmark),
    'latitude': latitude,
    'longitude': longitude,
  };
}

class ServiceQueue extends Equatable {
  const ServiceQueue({
    required this.id,
    required this.businessId,
    required this.name,
    this.description,
    this.maxSize = 50,
    this.avgServiceMinutes = 5,
    this.isActive = true,
    this.waitingCount = 0,
    this.nowServing,
    this.minutesPerPerson = 5,
    this.avgWaitMinutes,
    this.servedToday = 0,
  });

  final String id;
  final String businessId;
  final String name;
  final String? description;
  final int maxSize;
  final int avgServiceMinutes;
  final bool isActive;
  final int waitingCount;
  final int? nowServing;
  final int minutesPerPerson;
  final int? avgWaitMinutes;
  final int servedToday;

  bool get isFull => waitingCount >= maxSize;

  /// What the business sees as "average wait": the real one today, else the estimate for a newcomer.
  int get displayWaitMinutes => avgWaitMinutes ?? waitingCount * minutesPerPerson;

  factory ServiceQueue.fromRow(Map<String, dynamic> row) => ServiceQueue(
    id: row['id'] as String,
    businessId: row['business_id'] as String,
    name: row['name'] as String,
    description: _str(row['description']),
    maxSize: _int(row['max_size'], 50),
    avgServiceMinutes: _int(row['avg_service_minutes'], 5),
    isActive: row['is_active'] as bool? ?? true,
    waitingCount: _int(row['waiting_count']),
    nowServing: row['now_serving'] == null ? null : _int(row['now_serving']),
    minutesPerPerson: _int(row['minutes_per_person'], 5),
    avgWaitMinutes: row['avg_wait_minutes'] == null ? null : _int(row['avg_wait_minutes']),
    servedToday: _int(row['served_today']),
  );

  @override
  List<Object?> get props => [
    id,
    businessId,
    name,
    description,
    maxSize,
    avgServiceMinutes,
    isActive,
    waitingCount,
    nowServing,
    minutesPerPerson,
    avgWaitMinutes,
    servedToday,
  ];
}

enum EntryStatus {
  waiting,
  called,
  served,
  left,
  removed,
  noShow;

  static EntryStatus parse(Object? v) => switch (v) {
    'called' => called,
    'served' => served,
    'left' => left,
    'removed' => removed,
    'no_show' => noShow,
    _ => waiting,
  };

  bool get isActive => this == waiting || this == called;
}

/// A row of a queue's waiting list, as the business sees it.
class QueueEntry extends Equatable {
  const QueueEntry({
    required this.id,
    required this.queueId,
    required this.displayName,
    required this.ticket,
    required this.status,
    required this.joinedAt,
    this.userId,
    this.isWalkIn = false,
    this.phone,
    this.notify = true,
    this.calledAt,
    this.servedAt,
  });

  final String id;
  final String queueId;
  final String? userId;
  final bool isWalkIn;
  final String displayName;
  final String? phone;
  final int ticket;
  final EntryStatus status;
  final bool notify;
  final DateTime joinedAt;
  final DateTime? calledAt;
  final DateTime? servedAt;

  factory QueueEntry.fromRow(Map<String, dynamic> row) => QueueEntry(
    id: row['id'] as String,
    queueId: row['queue_id'] as String,
    userId: row['user_id'] as String?,
    isWalkIn: row['is_walk_in'] as bool? ?? false,
    displayName: row['display_name'] as String,
    phone: _str(row['phone']),
    ticket: _int(row['ticket']),
    status: EntryStatus.parse(row['status']),
    notify: row['notify'] as bool? ?? true,
    joinedAt: _date(row['joined_at']) ?? DateTime.now(),
    calledAt: _date(row['called_at']),
    servedAt: _date(row['served_at']),
  );

  @override
  List<Object?> get props => [
    id,
    queueId,
    userId,
    isWalkIn,
    displayName,
    phone,
    ticket,
    status,
    notify,
    joinedAt,
    calledAt,
    servedAt,
  ];
}

/// A customer's own place in a queue (from the my_entries RPC).
class MyEntry extends Equatable {
  const MyEntry({
    required this.entryId,
    required this.queueId,
    required this.status,
    required this.position,
    required this.peopleAhead,
    required this.aheadAtJoin,
    required this.estWaitMinutes,
    required this.notify,
    required this.joinedAt,
    required this.queueName,
    required this.queueActive,
    required this.waitingCount,
    required this.businessId,
    required this.businessName,
    required this.category,
    this.calledAt,
    this.queueDescription,
    this.address,
    this.area,
    this.city,
    this.latitude,
    this.longitude,
  });

  final String entryId;
  final String queueId;
  final EntryStatus status;
  final int position;
  final int peopleAhead;
  final int aheadAtJoin;
  final int estWaitMinutes;
  final bool notify;
  final DateTime joinedAt;
  final DateTime? calledAt;
  final String queueName;
  final String? queueDescription;
  final bool queueActive;
  final int waitingCount;
  final String businessId;
  final String businessName;
  final BusinessCategory category;
  final String? address;
  final String? area;
  final String? city;
  final double? latitude;
  final double? longitude;

  bool get isCalled => status == EntryStatus.called;

  /// 0..1: how far the line has moved since joining.
  double get progress {
    if (isCalled) return 1;
    final total = aheadAtJoin + 1;
    return ((total - (peopleAhead + 1)) / total).clamp(0.04, 0.96);
  }

  String get placeLabel => [area, city].whereType<String>().where((s) => s.isNotEmpty).join(', ');

  MyEntry copyWith({bool? notify}) => MyEntry(
    entryId: entryId,
    queueId: queueId,
    status: status,
    position: position,
    peopleAhead: peopleAhead,
    aheadAtJoin: aheadAtJoin,
    estWaitMinutes: estWaitMinutes,
    notify: notify ?? this.notify,
    joinedAt: joinedAt,
    calledAt: calledAt,
    queueName: queueName,
    queueDescription: queueDescription,
    queueActive: queueActive,
    waitingCount: waitingCount,
    businessId: businessId,
    businessName: businessName,
    category: category,
    address: address,
    area: area,
    city: city,
    latitude: latitude,
    longitude: longitude,
  );

  factory MyEntry.fromRow(Map<String, dynamic> row) => MyEntry(
    entryId: row['entry_id'] as String,
    queueId: row['queue_id'] as String,
    status: EntryStatus.parse(row['status']),
    position: _int(row['position'], 1),
    peopleAhead: _int(row['people_ahead']),
    aheadAtJoin: _int(row['ahead_at_join']),
    estWaitMinutes: _int(row['est_wait_minutes']),
    notify: row['notify'] as bool? ?? true,
    joinedAt: _date(row['joined_at']) ?? DateTime.now(),
    calledAt: _date(row['called_at']),
    queueName: row['queue_name'] as String,
    queueDescription: _str(row['queue_description']),
    queueActive: row['queue_active'] as bool? ?? true,
    waitingCount: _int(row['waiting_count']),
    businessId: row['business_id'] as String,
    businessName: row['business_name'] as String,
    category: BusinessCategory.parse(row['category']),
    address: _str(row['address']),
    area: _str(row['area']),
    city: _str(row['city']),
    latitude: _double(row['latitude']),
    longitude: _double(row['longitude']),
  );

  @override
  List<Object?> get props => [
    entryId,
    status,
    position,
    peopleAhead,
    aheadAtJoin,
    estWaitMinutes,
    notify,
    queueActive,
    waitingCount,
    calledAt,
    queueName,
    businessName,
  ];
}

/// A queue in the "Available" list / map (from the browse_queues RPC).
class BrowseItem extends Equatable {
  const BrowseItem({
    required this.queueId,
    required this.queueName,
    required this.maxSize,
    required this.waitingCount,
    required this.minutesPerPerson,
    required this.businessId,
    required this.businessName,
    required this.category,
    this.queueDescription,
    this.nowServing,
    this.address,
    this.area,
    this.city,
    this.phone,
    this.latitude,
    this.longitude,
    this.distanceKm,
  });

  final String queueId;
  final String queueName;
  final String? queueDescription;
  final int maxSize;
  final int waitingCount;
  final int minutesPerPerson;
  final int? nowServing;
  final String businessId;
  final String businessName;
  final BusinessCategory category;
  final String? address;
  final String? area;
  final String? city;
  final String? phone;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;

  bool get hasLocation => latitude != null && longitude != null;
  bool get isFull => waitingCount >= maxSize;
  int get estWaitMinutes => waitingCount * minutesPerPerson;
  String get placeLabel => [area, city].whereType<String>().where((s) => s.isNotEmpty).join(', ');

  factory BrowseItem.fromRow(Map<String, dynamic> row) => BrowseItem(
    queueId: row['queue_id'] as String,
    queueName: row['queue_name'] as String,
    queueDescription: _str(row['queue_description']),
    maxSize: _int(row['max_size'], 50),
    waitingCount: _int(row['waiting_count']),
    minutesPerPerson: _int(row['minutes_per_person'], 5),
    nowServing: row['now_serving'] == null ? null : _int(row['now_serving']),
    businessId: row['business_id'] as String,
    businessName: row['business_name'] as String,
    category: BusinessCategory.parse(row['category']),
    address: _str(row['address']),
    area: _str(row['area']),
    city: _str(row['city']),
    phone: _str(row['phone']),
    latitude: _double(row['latitude']),
    longitude: _double(row['longitude']),
    distanceKm: _double(row['distance_km']),
  );

  @override
  List<Object?> get props => [queueId, queueName, waitingCount, minutesPerPerson, nowServing, distanceKm, businessName];
}

class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.data = const {},
    this.readAt,
  });

  final int id;
  final String kind;
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;
  bool get isUrgent => kind == 'your_turn' || kind == 'almost_turn';

  factory AppNotification.fromRow(Map<String, dynamic> row) => AppNotification(
    id: _int(row['id']),
    kind: row['kind'] as String,
    title: row['title'] as String,
    body: row['body'] as String,
    data: Map<String, dynamic>.from((row['data'] as Map?) ?? const {}),
    createdAt: _date(row['created_at']) ?? DateTime.now(),
    readAt: _date(row['read_at']),
  );

  AppNotification markRead() => AppNotification(
    id: id,
    kind: kind,
    title: title,
    body: body,
    createdAt: createdAt,
    data: data,
    readAt: DateTime.now(),
  );

  @override
  List<Object?> get props => [id, readAt];
}
