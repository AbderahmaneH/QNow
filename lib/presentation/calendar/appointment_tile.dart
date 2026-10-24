import 'package:flutter/material.dart';

import '../../core/clock.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/appointment.dart';
import '../../data/models/enums.dart';
import '../widgets/labels.dart';

Color? parseHexColor(String? hex) {
  if (hex == null || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(hex)) return null;
  return Color(int.parse('FF${hex.substring(1)}', radix: 16));
}

/// One appointment in a list: time, customer, service and person, status.
class AppointmentTile extends StatelessWidget {
  const AppointmentTile({super.key, required this.appointment, required this.clock, this.onTap, this.showDate = false});

  final Appointment appointment;
  final BusinessClock clock;
  final VoidCallback? onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = Formats.of(context);
    final start = clock.local(appointment.startAt);
    final end = clock.local(appointment.endAt);
    final inactive = !appointment.status.isActive && appointment.status != AppointmentStatus.completed;
    final accent = parseHexColor(appointment.staffColor) ?? Theme.of(context).colorScheme.primary;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: inactive ? Theme.of(context).disabledColor : accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 64,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showDate) Text(f.day(start), style: Theme.of(context).textTheme.labelSmall),
                            Text(f.time(start), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                            Text(f.time(end), style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              appointment.customerName,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                decoration: appointment.status == AppointmentStatus.cancelled ? TextDecoration.lineThrough : null,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${appointment.serviceName} · ${appointment.staffName}',
                              style: TextStyle(color: Theme.of(context).hintColor),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (appointment.source == AppointmentSource.public || appointment.customerConfirmedAt != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Wrap(
                                  spacing: 8,
                                  children: [
                                    if (appointment.source == AppointmentSource.public)
                                      _Badge(icon: Icons.public, text: l10n.bookedOnline),
                                    if (appointment.customerConfirmedAt != null)
                                      _Badge(icon: Icons.thumb_up_alt_outlined, text: l10n.customerConfirmed),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      StatusChip(appointment.status),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).hintColor;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(child: Text(text, style: TextStyle(fontSize: 12, color: color), overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
