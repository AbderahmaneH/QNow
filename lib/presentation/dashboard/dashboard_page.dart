import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_colors.dart';
import '../../core/clock.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/billing.dart';
import '../../data/models/enums.dart';
import '../../logic/calendar_cubit.dart';
import '../../logic/dashboard_cubit.dart';
import '../../logic/session_cubit.dart';
import '../calendar/appointment_sheet.dart';
import '../calendar/appointment_tile.dart';
import '../calendar/new_appointment_page.dart';
import '../home/home_shell.dart';
import '../widgets/booking_link_card.dart';
import '../widgets/feedback.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.onOpenCalendar});

  final VoidCallback onOpenCalendar;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final business = context.watch<SessionCubit>().state is SessionReady ? context.business : null;
    if (business == null) return const SizedBox.shrink();
    final clock = BusinessClock(business.timezone);
    final f = Formats.of(context, country: business.countryCode);

    return Scaffold(
      appBar: AppBar(title: Text(business.name), actions: const [BusinessSwitcher()]),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text(l10n.newAppointment),
        onPressed: () async {
          final booked = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => NewAppointmentPage(business: business)),
          );
          if (booked == true && context.mounted) {
            context.read<DashboardCubit>().load();
            context.read<CalendarCubit>().load();
          }
        },
      ),
      body: BlocBuilder<DashboardCubit, DashboardState>(
        builder: (context, state) => AsyncBody(
          loading: state.loading,
          error: state.error,
          hasData: state.stats != null,
          onRetry: () => context.read<DashboardCubit>().load(),
          child: RefreshIndicator(
            onRefresh: () => context.read<DashboardCubit>().load(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                if (state.subscription != null) _SubscriptionBanner(subscription: state.subscription!),
                if ((state.stats?.failedMessages7d ?? 0) > 0)
                  _Banner(
                    color: AppColors.warning,
                    icon: Icons.sms_failed_outlined,
                    text: l10n.failedMessages(state.stats!.failedMessages7d),
                  ),
                if (state.stats != null) _Stats(stats: state.stats!, formats: f),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(child: Text(l10n.todaySchedule, style: Theme.of(context).textTheme.titleMedium)),
                    TextButton(onPressed: onOpenCalendar, child: Text(l10n.tabCalendar)),
                  ],
                ),
                const SizedBox(height: 8),
                if (state.today.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(l10n.nothingToday, style: TextStyle(color: Theme.of(context).hintColor)),
                  )
                else
                  for (final a in state.today)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppointmentTile(
                        appointment: a,
                        clock: clock,
                        onTap: () async {
                          await showAppointmentSheet(context, a, business);
                          if (context.mounted) context.read<DashboardCubit>().load();
                        },
                      ),
                    ),
                const SizedBox(height: 20),
                BookingLinkCard(business: business),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.stats, required this.formats});

  final DashboardStats stats;
  final Formats formats;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tiles = [
      _Stat(value: '${stats.todayTotal}', label: l10n.todayCount(stats.todayTotal), detail: l10n.remainingToday(stats.todayRemaining)),
      _Stat(value: '${stats.upcoming7d}', label: l10n.upcomingWeek),
      _Stat(
        value: stats.noShowRate == null ? '—' : formats.percent(stats.noShowRate!),
        label: l10n.noShowRate,
        warn: (stats.noShowRate ?? 0) >= 0.15,
      ),
      _Stat(value: formats.money(stats.periodRevenueCents, stats.currency), label: l10n.revenue30),
      if (stats.pendingConfirmation > 0)
        _Stat(value: '${stats.pendingConfirmation}', label: l10n.pendingConfirmation, warn: true),
      _Stat(value: '${stats.newCustomers}', label: l10n.newCustomers30),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 600 ? 3 : 2;
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [for (final t in tiles) SizedBox(width: width, child: t)],
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.detail, this.warn = false});

  final String value;
  final String label;
  final String? detail;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: warn ? AppColors.statusPending : null,
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13), maxLines: 2),
            if (detail != null) Text(detail!, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _SubscriptionBanner extends StatelessWidget {
  const _SubscriptionBanner({required this.subscription});

  final Subscription subscription;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = DateTime.now();
    if (!subscription.canOperate(now)) {
      return _Banner(color: AppColors.error, icon: Icons.block, text: l10n.subscriptionInactive);
    }
    if (subscription.status == SubscriptionStatus.trialing && subscription.trialEndsAt != null) {
      final days = subscription.trialEndsAt!.difference(now).inDays;
      if (days <= 7) return _Banner(color: AppColors.info, icon: Icons.hourglass_bottom, text: l10n.trialEndsIn(days));
    }
    return const SizedBox.shrink();
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.color, required this.icon, required this.text});

  final Color color;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

/// Switch between businesses, for people who belong to several.
class BusinessSwitcher extends StatelessWidget {
  const BusinessSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SessionCubit>().state;
    if (state is! SessionReady || state.memberships.length < 2) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      tooltip: context.l10n.switchBusiness,
      icon: const Icon(Icons.swap_horiz),
      onSelected: (id) => context.read<SessionCubit>().select(id),
      itemBuilder: (_) => [
        for (final m in state.memberships)
          CheckedPopupMenuItem(value: m.business.id, checked: m.business.id == state.business.id, child: Text(m.business.name)),
      ],
    );
  }
}
