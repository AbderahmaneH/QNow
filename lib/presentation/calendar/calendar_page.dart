import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/common_widgets.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/catalog.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../logic/calendar_cubit.dart';
import '../../logic/dashboard_cubit.dart';
import '../home/home_shell.dart';
import '../widgets/feedback.dart';
import 'appointment_sheet.dart';
import 'appointment_tile.dart';
import 'new_appointment_page.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  List<Staff> _staff = const [];

  @override
  void initState() {
    super.initState();
    context.read<CatalogRepository>().staff(context.business.id).then((list) {
      if (mounted) setState(() => _staff = list.where((s) => s.isActive).toList());
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<CalendarCubit>();
    final business = context.business;
    return BlocBuilder<CalendarCubit, CalendarState>(
      builder: (context, state) {
        final f = Formats.of(context, country: business.countryCode);
        final isToday = state.day == cubit.clock.today();
        return Scaffold(
          appBar: AppBar(
            title: Text(isToday ? '${l10n.today} · ${f.day(state.day)}' : f.longDay(state.day)),
            actions: [
              if (!isToday) TextButton(onPressed: cubit.today, child: Text(l10n.today)),
              IconButton(
                tooltip: l10n.pickDate,
                icon: const Icon(Icons.event),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: state.day,
                    firstDate: DateTime(state.day.year - 1),
                    lastDate: DateTime(state.day.year + 2),
                  );
                  if (picked != null) cubit.goTo(picked);
                },
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            tooltip: l10n.newAppointment,
            child: const Icon(Icons.add),
            onPressed: () async {
              final booked = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => NewAppointmentPage(business: business, initialDay: state.day)),
              );
              if (booked == true && context.mounted) {
                cubit.load();
                context.read<DashboardCubit>().load();
              }
            },
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    IconButton(tooltip: l10n.previousDay, icon: const Icon(Icons.chevron_left), onPressed: cubit.previousDay),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ChoiceChip(
                              label: Text(l10n.everyone),
                              selected: state.staffId == null,
                              onSelected: (_) => cubit.filterStaff(null),
                            ),
                            for (final s in _staff)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(start: 8),
                                child: ChoiceChip(
                                  avatar: CircleAvatar(backgroundColor: parseHexColor(s.color) ?? Theme.of(context).colorScheme.primary, radius: 6),
                                  label: Text(s.displayName),
                                  selected: state.staffId == s.id,
                                  onSelected: (_) => cubit.filterStaff(s.id),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(tooltip: l10n.nextDay, icon: const Icon(Icons.chevron_right), onPressed: cubit.nextDay),
                  ],
                ),
              ),
              if (state.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: AsyncBody(
                  loading: state.loading,
                  error: state.error,
                  hasData: state.appointments.isNotEmpty,
                  onRetry: cubit.load,
                  child: RefreshIndicator(
                    onRefresh: cubit.load,
                    child: state.appointments.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 80),
                              AppStates.emptyState(message: l10n.noAppointmentsDay, icon: Icons.event_available, context: context),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                            itemCount: state.appointments.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, i) {
                              final a = state.appointments[i];
                              return AppointmentTile(
                                appointment: a,
                                clock: cubit.clock,
                                onTap: () async {
                                  final updated = await showAppointmentSheet(context, a, business);
                                  if (updated != null) cubit.replace(updated);
                                  if (context.mounted) context.read<DashboardCubit>().load();
                                },
                              );
                            },
                          ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
