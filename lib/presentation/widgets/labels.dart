import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/appointment.dart';
import '../../data/models/enums.dart';

/// Translated names for the enums shown in the UI.
extension EnumLabels on AppLocalizations {
  String businessType(BusinessType t) => switch (t) {
        BusinessType.barber => businessTypeBarber,
        BusinessType.salon => businessTypeSalon,
        BusinessType.clinic => businessTypeClinic,
        BusinessType.tutor => businessTypeTutor,
        BusinessType.mechanic => businessTypeMechanic,
        BusinessType.other => businessTypeOther,
      };

  String appointmentStatus(AppointmentStatus s) => switch (s) {
        AppointmentStatus.pending => statusPending,
        AppointmentStatus.confirmed => statusConfirmed,
        AppointmentStatus.cancelled => statusCancelled,
        AppointmentStatus.completed => statusCompleted,
        AppointmentStatus.noShow => statusNoShow,
      };

  String channel(ReminderChannel c) => switch (c) {
        ReminderChannel.sms => channelSms,
        ReminderChannel.whatsapp => channelWhatsapp,
        ReminderChannel.email => channelEmail,
        ReminderChannel.push => channelNone,
        ReminderChannel.none => channelNone,
      };

  String subscriptionStatus(SubscriptionStatus s) => switch (s) {
        SubscriptionStatus.trialing => subTrialing,
        SubscriptionStatus.active => subActive,
        SubscriptionStatus.pastDue => subPastDue,
        SubscriptionStatus.cancelled => subCancelled,
        SubscriptionStatus.expired => subExpired,
      };

  String messageKind(Reminder r) => switch (r.kind) {
        MessageKind.bookingConfirmed => msgBookingConfirmed,
        MessageKind.bookingReceived => msgBookingReceived,
        MessageKind.reminder => msgReminder(formatOffset(r.offsetMinutes ?? 0, this)),
        MessageKind.rescheduled => msgRescheduled,
        MessageKind.cancelled => msgCancelled,
        MessageKind.staffNewBooking || MessageKind.staffCancelled || MessageKind.staffRescheduled => msgStaff,
      };

  String messageStatus(MessageStatus s) => switch (s) {
        MessageStatus.queued => msgStatusQueued,
        MessageStatus.sending => msgStatusSending,
        MessageStatus.sent => msgStatusSent,
        MessageStatus.delivered => msgStatusDelivered,
        MessageStatus.failed => msgStatusFailed,
        MessageStatus.cancelled => msgStatusCancelled,
      };
}

Color statusColor(AppointmentStatus s) => switch (s) {
      AppointmentStatus.pending => AppColors.statusPending,
      AppointmentStatus.confirmed => AppColors.statusConfirmed,
      AppointmentStatus.completed => AppColors.statusCompleted,
      AppointmentStatus.cancelled => AppColors.statusCancelled,
      AppointmentStatus.noShow => AppColors.statusNoShow,
    };

IconData businessTypeIcon(BusinessType t) => switch (t) {
      BusinessType.barber => Icons.content_cut,
      BusinessType.salon => Icons.spa_outlined,
      BusinessType.clinic => Icons.medical_services_outlined,
      BusinessType.tutor => Icons.school_outlined,
      BusinessType.mechanic => Icons.build_outlined,
      BusinessType.other => Icons.storefront_outlined,
    };

IconData channelIcon(ReminderChannel c) => switch (c) {
      ReminderChannel.whatsapp => Icons.chat_outlined,
      ReminderChannel.sms => Icons.sms_outlined,
      ReminderChannel.email => Icons.mail_outline,
      ReminderChannel.push || ReminderChannel.none => Icons.notifications_off_outlined,
    };

/// Small coloured pill with the appointment status.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final AppointmentStatus status;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        context.l10n.appointmentStatus(status),
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
