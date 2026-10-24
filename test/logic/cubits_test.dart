import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:booking_app/core/clock.dart';
import 'package:booking_app/data/models/appointment.dart';
import 'package:booking_app/data/models/business.dart';
import 'package:booking_app/data/models/enums.dart';
import 'package:booking_app/data/repositories/appointment_repository.dart';
import 'package:booking_app/data/repositories/auth_repository.dart';
import 'package:booking_app/data/repositories/business_repository.dart';
import 'package:booking_app/logic/auth_cubit.dart';
import 'package:booking_app/logic/calendar_cubit.dart';
import 'package:booking_app/logic/session_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState, User;

class MockBusinessRepository extends Mock implements BusinessRepository {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockAppointmentRepository extends Mock implements AppointmentRepository {}

class MockUser extends Mock implements User {}

Business business(String id, {String timezone = 'Africa/Algiers'}) => Business(
      id: id,
      slug: 'slug-$id',
      name: 'Business $id',
      type: BusinessType.barber,
      countryCode: 'DZ',
      timezone: timezone,
      currency: 'DZD',
      defaultLanguage: 'fr',
    );

Membership membership(String id) => Membership(id: 'm-$id', role: MemberRole.owner, business: business(id));

Appointment appointment(String id, DateTime start) => Appointment(
      id: id,
      status: AppointmentStatus.confirmed,
      source: AppointmentSource.app,
      startAt: start,
      endAt: start.add(const Duration(minutes: 30)),
      staffId: 's1',
      serviceId: 'v1',
      customerId: 'c1',
      priceCents: 0,
      currency: 'DZD',
    );

void main() {
  setUpAll(initializeTimeZones);

  group('AuthCubit', () {
    test('a restored session is reported as a change, so the app loads the business on a cold start', () async {
      final auth = MockAuthRepository();
      final user = MockUser();
      when(() => user.id).thenReturn('u1');
      when(() => auth.currentUser).thenReturn(user);
      // The auth stream stays silent, as it may before the first event.
      when(() => auth.changes).thenAnswer((_) => const Stream<AuthState>.empty());

      final cubit = AuthCubit(auth);
      expect(cubit.state, isA<AuthUnknown>(), reason: 'listeners must be able to see the transition');
      final next = await cubit.stream.first;
      expect(next, isA<SignedIn>());
      await cubit.close();
    });

    test('no session means signed out', () async {
      final auth = MockAuthRepository();
      when(() => auth.currentUser).thenReturn(null);
      when(() => auth.changes).thenAnswer((_) => StreamController<AuthState>().stream);
      final cubit = AuthCubit(auth);
      expect(await cubit.stream.first, isA<SignedOut>());
      await cubit.close();
    });
  });

  group('SessionCubit', () {
    late MockBusinessRepository businesses;
    late MockAuthRepository auth;

    setUp(() {
      businesses = MockBusinessRepository();
      auth = MockAuthRepository();
      when(() => auth.acceptPendingInvitations()).thenAnswer((_) async => 0);
    });

    blocTest<SessionCubit, SessionState>(
      'a user without a business goes to onboarding',
      build: () {
        when(() => businesses.memberships()).thenAnswer((_) async => []);
        return SessionCubit(businesses, auth);
      },
      act: (cubit) => cubit.load(),
      expect: () => [const SessionLoading(), const SessionNeedsBusiness()],
      verify: (_) => verify(() => auth.acceptPendingInvitations()).called(1),
    );

    blocTest<SessionCubit, SessionState>(
      'opens the preferred business when there are several',
      build: () {
        when(() => businesses.memberships()).thenAnswer((_) async => [membership('a'), membership('b')]);
        return SessionCubit(businesses, auth);
      },
      act: (cubit) => cubit.load(preferBusinessId: 'b'),
      expect: () => [
        const SessionLoading(),
        isA<SessionReady>().having((s) => s.business.id, 'business', 'b').having((s) => s.memberships.length, 'count', 2),
      ],
    );

    blocTest<SessionCubit, SessionState>(
      'a failed invitation check does not block loading',
      build: () {
        when(() => auth.acceptPendingInvitations()).thenAnswer((_) => Future.error(Exception('offline')));
        when(() => businesses.memberships()).thenAnswer((_) async => [membership('a')]);
        return SessionCubit(businesses, auth);
      },
      act: (cubit) => cubit.load(),
      expect: () => [const SessionLoading(), isA<SessionReady>()],
    );

    blocTest<SessionCubit, SessionState>(
      'reports a failure to list businesses',
      build: () {
        when(() => businesses.memberships()).thenThrow(Exception('boom'));
        return SessionCubit(businesses, auth);
      },
      act: (cubit) => cubit.load(),
      expect: () => [const SessionLoading(), isA<SessionFailure>()],
    );

    blocTest<SessionCubit, SessionState>(
      'business edits replace the business in the session',
      build: () {
        when(() => businesses.memberships()).thenAnswer((_) async => [membership('a')]);
        return SessionCubit(businesses, auth);
      },
      act: (cubit) async {
        await cubit.load();
        cubit.businessUpdated(business('a').copyWith(name: 'Renamed'));
      },
      skip: 2,
      expect: () => [isA<SessionReady>().having((s) => s.business.name, 'name', 'Renamed')],
    );
  });

  group('CalendarCubit', () {
    late MockAppointmentRepository repo;

    setUp(() {
      repo = MockAppointmentRepository();
      when(() => repo.inRange(any(), any(), any(), staffId: any(named: 'staffId'))).thenAnswer((_) async => []);
    });

    test('loads the day in the business timezone, DST included', () async {
      final cubit = CalendarCubit(business: business('p', timezone: 'Europe/Paris'), appointments: repo);
      await cubit.goTo(DateTime(2027, 3, 28));
      verify(() => repo.inRange('p', DateTime.utc(2027, 3, 27, 23), DateTime.utc(2027, 3, 28, 22), staffId: null)).called(1);
      await cubit.close();
    });

    test('moves day by day by calendar date, not by 24 hours', () async {
      final cubit = CalendarCubit(business: business('p', timezone: 'Europe/Paris'), appointments: repo);
      await cubit.goTo(DateTime(2027, 3, 27));
      await cubit.nextDay();
      expect(cubit.state.day, DateTime(2027, 3, 28));
      await cubit.nextDay();
      expect(cubit.state.day, DateTime(2027, 3, 29));
      await cubit.previousDay();
      expect(cubit.state.day, DateTime(2027, 3, 28));
      await cubit.close();
    });

    test('filtering by staff passes the staff id', () async {
      final cubit = CalendarCubit(business: business('a'), appointments: repo);
      await cubit.filterStaff('s9');
      expect(cubit.state.staffId, 's9');
      verify(() => repo.inRange('a', any(), any(), staffId: 's9')).called(1);
      await cubit.filterStaff(null);
      expect(cubit.state.staffId, isNull);
      await cubit.close();
    });

    test('an updated appointment replaces the old one, and leaves the day if moved away', () async {
      final clock = BusinessClock('Africa/Algiers');
      final day = DateTime(2027, 1, 12);
      final a = appointment('a', clock.at(day, 9 * 60));
      final b = appointment('b', clock.at(day, 10 * 60));
      when(() => repo.inRange(any(), any(), any(), staffId: any(named: 'staffId'))).thenAnswer((_) async => [a, b]);
      final cubit = CalendarCubit(business: business('a'), appointments: repo);
      await cubit.goTo(day);

      cubit.replace(appointment('b', clock.at(day, 8 * 60)));
      expect(cubit.state.appointments.map((x) => x.id), ['b', 'a'], reason: 'kept in time order');

      cubit.replace(appointment('a', clock.at(DateTime(2027, 1, 13), 9 * 60)));
      expect(cubit.state.appointments.map((x) => x.id), ['b']);
      await cubit.close();
    });
  });
}
