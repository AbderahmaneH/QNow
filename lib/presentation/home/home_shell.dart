import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n.dart';
import '../../data/models/business.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../data/repositories/business_repository.dart';
import '../../data/repositories/customer_repository.dart';
import '../../logic/calendar_cubit.dart';
import '../../logic/customers_cubit.dart';
import '../../logic/dashboard_cubit.dart';
import '../../logic/session_cubit.dart';
import '../calendar/calendar_page.dart';
import '../customers/customers_page.dart';
import '../dashboard/dashboard_page.dart';
import '../settings/settings_page.dart';

/// The signed-in app for one business: Today, Calendar, Customers, Settings.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.membership});

  final Membership membership;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Follow edits to the business (name, timezone...) made in Settings.
    final business = context.select<SessionCubit, Business>(
      (cubit) => cubit.state is SessionReady ? (cubit.state as SessionReady).business : widget.membership.business,
    );
    return MultiBlocProvider(
      // Times depend on the timezone, so a timezone change rebuilds the cubits.
      key: ValueKey('${business.id}/${business.timezone}'),
      providers: [
        BlocProvider(
          create: (context) => DashboardCubit(
            business: business,
            businesses: context.read<BusinessRepository>(),
            appointments: context.read<AppointmentRepository>(),
          )..load(),
        ),
        BlocProvider(
          create: (context) =>
              CalendarCubit(business: business, appointments: context.read<AppointmentRepository>())..load(),
        ),
        BlocProvider(
          create: (context) =>
              CustomersCubit(businessId: business.id, customers: context.read<CustomerRepository>())..load(),
        ),
      ],
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: [
            DashboardPage(onOpenCalendar: () => setState(() => _tab = 1)),
            const CalendarPage(),
            const CustomersPage(),
            const SettingsPage(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.today_outlined), selectedIcon: const Icon(Icons.today), label: l10n.tabToday),
            NavigationDestination(
                icon: const Icon(Icons.calendar_month_outlined),
                selectedIcon: const Icon(Icons.calendar_month),
                label: l10n.tabCalendar),
            NavigationDestination(icon: const Icon(Icons.people_outline), selectedIcon: const Icon(Icons.people), label: l10n.tabCustomers),
            NavigationDestination(icon: const Icon(Icons.settings_outlined), selectedIcon: const Icon(Icons.settings), label: l10n.tabSettings),
          ],
        ),
      ),
    );
  }
}

/// The current business and the user's role in it.
extension CurrentBusiness on BuildContext {
  SessionReady get session => read<SessionCubit>().state as SessionReady;
  Business get business => session.business;
  bool get isOwner => session.current.isOwner;
}
