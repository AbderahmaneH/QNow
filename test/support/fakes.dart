import 'dart:async';

import 'package:qnow/data/models/models.dart';
import 'package:qnow/data/repositories/auth_repository.dart';
import 'package:qnow/data/repositories/business_repository.dart';
import 'package:qnow/data/repositories/customer_repository.dart';
import 'package:qnow/data/repositories/notification_repository.dart';
import 'package:qnow/services/location_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:qnow/core/errors.dart';

final _now = DateTime.now();
String _iso(Duration ago) => _now.subtract(ago).toUtc().toIso8601String();

/// Demo data mirroring supabase/seed.sql.
abstract final class Demo {
  static final browse = [
    BrowseItem.fromRow({
      'queue_id': 'q1',
      'queue_name': 'Counter queue',
      'queue_description': 'Prescriptions and over-the-counter',
      'max_size': 40,
      'waiting_count': 7,
      'minutes_per_person': 4,
      'now_serving': 3,
      'business_id': 'b1',
      'business_name': 'Pharmacie El Amel',
      'category': 'pharmacy',
      'address': 'Rue des Frères Bouadou',
      'area': 'Bab Ezzouar',
      'city': 'Alger',
      'phone': '0550112233',
      'latitude': 36.7213,
      'longitude': 3.1847,
      'distance_km': 0.65,
    }),
    BrowseItem.fromRow({
      'queue_id': 'q2',
      'queue_name': 'Mail & parcels',
      'max_size': 80,
      'waiting_count': 12,
      'minutes_per_person': 6,
      'business_id': 'b2',
      'business_name': 'Bureau de poste',
      'category': 'post_office',
      'area': 'Alger Centre',
      'city': 'Alger',
      'latitude': 36.7290,
      'longitude': 3.1700,
      'distance_km': 1.4,
    }),
    BrowseItem.fromRow({
      'queue_id': 'q4',
      'queue_name': 'Haircuts',
      'max_size': 15,
      'waiting_count': 3,
      'minutes_per_person': 20,
      'business_id': 'b3',
      'business_name': 'Barber Shop',
      'category': 'barber',
      'area': 'Hydra',
      'city': 'Alger',
      'latitude': 36.7150,
      'longitude': 3.1760,
      'distance_km': 2.2,
    }),
    BrowseItem.fromRow({
      'queue_id': 'q5',
      'queue_name': 'Accounts & cards',
      'max_size': 30,
      'waiting_count': 5,
      'minutes_per_person': 8,
      'business_id': 'b4',
      'business_name': 'Banque BNA',
      'category': 'bank',
      'area': 'Bab Ezzouar',
      'city': 'Alger',
      'latitude': 36.7260,
      'longitude': 3.1950,
      'distance_km': 2.9,
    }),
  ];

  static List<MyEntry> entries({bool called = false}) => [
    MyEntry.fromRow({
      'entry_id': 'e1',
      'queue_id': 'q1',
      'status': 'waiting',
      'position': 4,
      'people_ahead': 3,
      'ahead_at_join': 6,
      'est_wait_minutes': 12,
      'notify': true,
      'joined_at': _iso(const Duration(minutes: 14)),
      'queue_name': 'Counter queue',
      'queue_active': true,
      'waiting_count': 7,
      'business_id': 'b1',
      'business_name': 'Pharmacie El Amel',
      'category': 'pharmacy',
      'area': 'Bab Ezzouar',
      'city': null,
      'latitude': 36.7213,
      'longitude': 3.1847,
    }),
    if (called)
      MyEntry.fromRow({
        'entry_id': 'e2',
        'queue_id': 'q4',
        'status': 'called',
        'position': 1,
        'people_ahead': 0,
        'ahead_at_join': 2,
        'est_wait_minutes': 0,
        'notify': true,
        'joined_at': _iso(const Duration(minutes: 40)),
        'called_at': _iso(const Duration(minutes: 1)),
        'queue_name': 'Haircuts',
        'queue_active': true,
        'waiting_count': 3,
        'business_id': 'b3',
        'business_name': 'Barber Shop',
        'category': 'barber',
        'area': 'Hydra',
        'latitude': 36.7150,
        'longitude': 3.1760,
      })
    else
      MyEntry.fromRow({
        'entry_id': 'e2',
        'queue_id': 'q2',
        'status': 'waiting',
        'position': 9,
        'people_ahead': 8,
        'ahead_at_join': 9,
        'est_wait_minutes': 48,
        'notify': false,
        'joined_at': _iso(const Duration(minutes: 3)),
        'queue_name': 'Mail & parcels',
        'queue_active': true,
        'waiting_count': 12,
        'business_id': 'b2',
        'business_name': 'Bureau de poste',
        'category': 'post_office',
        'area': 'Alger Centre',
        'latitude': 36.7290,
        'longitude': 3.1700,
      }),
  ];

  static final queues = [
    ServiceQueue.fromRow({
      'id': 'q1',
      'business_id': 'b1',
      'name': 'Counter queue',
      'description': 'Prescriptions and over-the-counter',
      'max_size': 40,
      'avg_service_minutes': 4,
      'is_active': true,
      'waiting_count': 7,
      'now_serving': 12,
      'minutes_per_person': 4,
      'avg_wait_minutes': 6,
      'served_today': 23,
    }),
    ServiceQueue.fromRow({
      'id': 'q9',
      'business_id': 'b1',
      'name': 'Vaccinations',
      'description': 'Flu shots, by appointment of the day',
      'max_size': 10,
      'avg_service_minutes': 10,
      'is_active': false,
      'waiting_count': 0,
      'minutes_per_person': 10,
      'served_today': 4,
    }),
  ];

  static final waiting = [
    QueueEntry.fromRow({
      'id': 'w1',
      'queue_id': 'q1',
      'user_id': 'u1',
      'display_name': 'Yacine B.',
      'ticket': 12,
      'status': 'called',
      'notify': true,
      'joined_at': _iso(const Duration(minutes: 18)),
      'called_at': _iso(const Duration(minutes: 1)),
    }),
    QueueEntry.fromRow({
      'id': 'w2',
      'queue_id': 'q1',
      'user_id': 'u2',
      'display_name': 'Sara M.',
      'ticket': 13,
      'status': 'waiting',
      'notify': true,
      'joined_at': _iso(const Duration(minutes: 11)),
    }),
    QueueEntry.fromRow({
      'id': 'w3',
      'queue_id': 'q1',
      'user_id': null,
      'is_walk_in': true,
      'display_name': 'Omar',
      'ticket': 14,
      'status': 'waiting',
      'notify': false,
      'joined_at': _iso(const Duration(minutes: 7)),
    }),
    QueueEntry.fromRow({
      'id': 'w4',
      'queue_id': 'q1',
      'user_id': 'u4',
      'display_name': 'Amine K.',
      'ticket': 15,
      'status': 'waiting',
      'notify': false,
      'joined_at': _iso(const Duration(minutes: 2)),
    }),
  ];

  static const business = Business(
    id: 'b1',
    ownerId: 'o1',
    name: 'Pharmacie El Amel',
    category: BusinessCategory.pharmacy,
    area: 'Bab Ezzouar',
    city: 'Alger',
    latitude: 36.7213,
    longitude: 3.1847,
  );

  static const customer = Profile(
    id: 'u1',
    role: UserRole.customer,
    fullName: 'Yacine Benali',
    email: 'yacine@qnow.test',
    phone: '0555000001',
  );
  static const owner = Profile(
    id: 'o1',
    role: UserRole.business,
    fullName: 'Nadia Amel',
    email: 'owner.pharmacie@qnow.test',
  );
}

class FakeCustomerRepository implements CustomerRepository {
  FakeCustomerRepository({this.called = false, this.empty = false});
  final bool called;
  final bool empty;

  @override
  Future<List<BrowseItem>> browse({double? lat, double? lng, double radiusKm = 50, String? search}) async =>
      Demo.browse;
  @override
  Future<List<MyEntry>> myEntries() async => empty ? [] : Demo.entries(called: called);
  @override
  Future<void> join(String queueId) async {}
  @override
  Future<void> leave(String entryId) async {}
  @override
  Future<void> setNotify(String entryId, bool notify) async {}
  @override
  Stream<void> watch(String userId, List<String> queueIds) => const Stream.empty();
}

class FakeBusinessRepository implements BusinessRepository {
  @override
  Future<List<ServiceQueue>> queues(String businessId) async => Demo.queues;
  @override
  Future<ServiceQueue?> queue(String queueId) async => Demo.queues.first;
  @override
  Future<List<QueueEntry>> activeEntries(String queueId) async => Demo.waiting;
  @override
  Stream<void> watchQueues(String businessId) => const Stream.empty();
  @override
  Stream<void> watchQueue(String queueId) => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class FakeLocationService implements LocationService {
  @override
  Future<GeoPoint> current() async => const GeoPoint(36.7232, 3.1810);
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class DeniedLocationService implements LocationService {
  @override
  Future<GeoPoint> current() async => throw const AppException('location_denied');
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class FakeAuthRepository implements AuthRepository {
  @override
  Stream<sb.AuthState> get authChanges => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class FakeNotificationRepository implements NotificationRepository {
  @override
  Future<List<AppNotification>> recent({int limit = 50}) async => [];
  @override
  Stream<AppNotification> watch(String userId) => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}
