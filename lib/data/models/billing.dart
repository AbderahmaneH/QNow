import 'package:equatable/equatable.dart';

import 'enums.dart';

class DashboardStats extends Equatable {
  const DashboardStats({
    required this.currency,
    this.todayTotal = 0,
    this.todayRemaining = 0,
    this.upcoming7d = 0,
    this.pendingConfirmation = 0,
    this.periodHappened = 0,
    this.periodNoShows = 0,
    this.periodCancelled = 0,
    this.noShowRate,
    this.periodRevenueCents = 0,
    this.todayRevenueCents = 0,
    this.upcoming7dRevenueCents = 0,
    this.totalCustomers = 0,
    this.newCustomers = 0,
    this.failedMessages7d = 0,
  });

  final String currency;
  final int todayTotal;
  final int todayRemaining;
  final int upcoming7d;
  final int pendingConfirmation;
  final int periodHappened;
  final int periodNoShows;
  final int periodCancelled;
  final double? noShowRate;
  final int periodRevenueCents;
  final int todayRevenueCents;
  final int upcoming7dRevenueCents;
  final int totalCustomers;
  final int newCustomers;
  final int failedMessages7d;

  factory DashboardStats.fromJson(Map<String, dynamic> j) {
    int i(String k) => (j[k] as num?)?.toInt() ?? 0;
    return DashboardStats(
      currency: j['currency'] as String? ?? '',
      todayTotal: i('today_total'),
      todayRemaining: i('today_remaining'),
      upcoming7d: i('upcoming_7d'),
      pendingConfirmation: i('pending_confirmation'),
      periodHappened: i('period_happened'),
      periodNoShows: i('period_no_shows'),
      periodCancelled: i('period_cancelled'),
      noShowRate: (j['no_show_rate'] as num?)?.toDouble(),
      periodRevenueCents: i('period_revenue_cents'),
      todayRevenueCents: i('today_revenue_cents'),
      upcoming7dRevenueCents: i('upcoming_7d_revenue_cents'),
      totalCustomers: i('total_customers'),
      newCustomers: i('new_customers'),
      failedMessages7d: i('failed_messages_7d'),
    );
  }

  @override
  List<Object?> get props => [currency, todayTotal, todayRemaining, upcoming7d, pendingConfirmation, periodHappened,
        periodNoShows, periodCancelled, noShowRate, periodRevenueCents, totalCustomers, newCustomers, failedMessages7d];
}

class Plan extends Equatable {
  const Plan({required this.id, required this.name, this.maxStaff, this.maxAppointmentsPerMonth, this.maxMessagesPerMonth});

  final String id;
  final String name;
  final int? maxStaff;
  final int? maxAppointmentsPerMonth;
  final int? maxMessagesPerMonth;

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
        id: j['id'] as String,
        name: j['name'] as String,
        maxStaff: (j['max_staff'] as num?)?.toInt(),
        maxAppointmentsPerMonth: (j['max_appointments_per_month'] as num?)?.toInt(),
        maxMessagesPerMonth: (j['max_messages_per_month'] as num?)?.toInt(),
      );

  @override
  List<Object?> get props => [id, name, maxStaff, maxAppointmentsPerMonth, maxMessagesPerMonth];
}

class Subscription extends Equatable {
  const Subscription({required this.status, required this.plan, this.trialEndsAt, this.currentPeriodEnd});

  final SubscriptionStatus status;
  final Plan plan;
  final DateTime? trialEndsAt;
  final DateTime? currentPeriodEnd;

  factory Subscription.fromJson(Map<String, dynamic> j) => Subscription(
        status: enumFromDb(SubscriptionStatus.values, j['status'] as String?, SubscriptionStatus.expired),
        plan: Plan.fromJson(j['plan'] as Map<String, dynamic>),
        trialEndsAt: j['trial_ends_at'] == null ? null : DateTime.parse(j['trial_ends_at'] as String),
        currentPeriodEnd: j['current_period_end'] == null ? null : DateTime.parse(j['current_period_end'] as String),
      );

  /// Mirrors private.business_limits: can customers book right now?
  bool canOperate(DateTime now) {
    switch (status) {
      case SubscriptionStatus.trialing:
        return trialEndsAt != null && trialEndsAt!.isAfter(now);
      case SubscriptionStatus.active:
      case SubscriptionStatus.pastDue:
        return currentPeriodEnd == null || currentPeriodEnd!.add(const Duration(days: 7)).isAfter(now);
      case SubscriptionStatus.cancelled:
      case SubscriptionStatus.expired:
        return false;
    }
  }

  @override
  List<Object?> get props => [status, plan, trialEndsAt, currentPeriodEnd];
}

class Usage extends Equatable {
  const Usage({this.appointments = 0, this.messages = 0});

  final int appointments;
  final int messages;

  @override
  List<Object?> get props => [appointments, messages];
}
