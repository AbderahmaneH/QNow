import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_colors.dart';
import '../../core/clock.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/appointment.dart';
import '../../data/models/business.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/appointment_repository.dart';
import '../widgets/feedback.dart';
import '../widgets/labels.dart';
import '../widgets/slot_picker.dart';

/// Details and actions for one appointment. Returns the updated appointment
/// if anything changed, however the sheet was closed.
Future<Appointment?> showAppointmentSheet(BuildContext context, Appointment appointment, Business business) async {
  Appointment? latest;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AppointmentSheet(
      appointment: appointment,
      business: business,
      repository: context.read(),
      onChanged: (a) => latest = a,
    ),
  );
  return latest;
}

class _AppointmentSheet extends StatefulWidget {
  const _AppointmentSheet({
    required this.appointment,
    required this.business,
    required this.repository,
    required this.onChanged,
  });

  final Appointment appointment;
  final Business business;
  final AppointmentRepository repository;
  final ValueChanged<Appointment> onChanged;

  @override
  State<_AppointmentSheet> createState() => _AppointmentSheetState();
}

class _AppointmentSheetState extends State<_AppointmentSheet> {
  late Appointment _appt = widget.appointment;
  late final BusinessClock _clock = BusinessClock(widget.business.timezone);
  late final _note = TextEditingController(text: widget.appointment.internalNote ?? '');
  List<Reminder>? _messages;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    try {
      final list = await widget.repository.messages(_appt.id);
      if (mounted) setState(() => _messages = list);
    } catch (_) {
      if (mounted) setState(() => _messages = const []);
    }
  }

  Future<void> _run(Future<Appointment> Function() action, {String? success}) async {
    setState(() => _busy = true);
    try {
      final updated = await action();
      if (!mounted) return;
      setState(() => _appt = updated);
      widget.onChanged(updated);
      showSnack(context, success ?? context.l10n.appointmentUpdated);
      _loadMessages();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setStatus(AppointmentStatus status) => _run(() => widget.repository.setStatus(_appt.id, status));

  Future<void> _cancel() async {
    final l10n = context.l10n;
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.cancelConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.cancelConfirmBody),
            const SizedBox(height: 12),
            TextField(controller: reason, decoration: InputDecoration(labelText: l10n.cancelReason), maxLength: 500),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.keep)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.cancelAppointment),
          ),
        ],
      ),
    );
    final text = reason.text;
    reason.dispose();
    if (confirmed == true) {
      await _run(() => widget.repository.setStatus(_appt.id, AppointmentStatus.cancelled, reason: text));
    }
  }

  Future<void> _reschedule() async {
    final slot = await showModalBottomSheet<Slot>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.l10n.reschedule, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            SlotPicker(
              clock: _clock,
              country: widget.business.countryCode,
              load: (day) async => distinctByTime(await widget.repository.slots(
                businessId: widget.business.id,
                serviceId: _appt.serviceId,
                from: day,
                to: day,
                ignoreAppointmentId: _appt.id,
              )),
              onPick: (slot) => Navigator.pop(context, slot),
            ),
          ],
        ),
      ),
    );
    if (slot != null) {
      await _run(() => widget.repository.reschedule(_appt.id, slot.startAt, staffId: slot.staffId));
    }
  }

  Future<void> _open(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      showSnack(context, context.l10n.errorGeneric, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = Formats.of(context, country: widget.business.countryCode);
    final start = _clock.local(_appt.startAt);
    final end = _clock.local(_appt.endAt);
    final phone = _appt.customerPhone;

    return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (context, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Row(
              children: [
                Expanded(child: Text(_appt.customerName, style: Theme.of(context).textTheme.titleLarge)),
                StatusChip(_appt.status),
              ],
            ),
            const SizedBox(height: 4),
            Text('${f.longDay(start)} · ${f.time(start)}–${f.time(end)}'),
            const SizedBox(height: 4),
            Text(
              [
                _appt.serviceName,
                _appt.staffName,
                if (_appt.priceCents > 0) f.money(_appt.priceCents, _appt.currency),
              ].join(' · '),
              style: TextStyle(color: Theme.of(context).hintColor),
            ),
            if (_appt.source == AppointmentSource.public) ...[
              const SizedBox(height: 4),
              Text(l10n.bookedOnline, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13)),
            ],
            if (_appt.customerConfirmedAt != null) ...[
              const SizedBox(height: 4),
              Text('✓ ${l10n.customerConfirmed}', style: const TextStyle(color: AppColors.success, fontSize: 13)),
            ],
            if (_appt.status == AppointmentStatus.cancelled && (_appt.cancellationReason ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('${l10n.cancelReason}: ${_appt.cancellationReason}'),
            ],
            if (phone != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.call, size: 18),
                    label: Text(l10n.callCustomer),
                    onPressed: () => _open(Uri(scheme: 'tel', path: phone)),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.chat_outlined, size: 18),
                    label: Text(l10n.whatsappCustomer),
                    onPressed: () => _open(Uri.parse('https://wa.me/${phone.replaceAll('+', '')}')),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_appt.status == AppointmentStatus.pending)
                  FilledButton(onPressed: _busy ? null : () => _setStatus(AppointmentStatus.confirmed), child: Text(l10n.markConfirmed)),
                if (_appt.status.isActive) ...[
                  FilledButton.tonal(
                    onPressed: _busy ? null : () => _setStatus(AppointmentStatus.completed),
                    child: Text(l10n.markCompleted),
                  ),
                  OutlinedButton(onPressed: _busy ? null : () => _setStatus(AppointmentStatus.noShow), child: Text(l10n.markNoShow)),
                  OutlinedButton(onPressed: _busy ? null : _reschedule, child: Text(l10n.reschedule)),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: AppColors.error),
                    onPressed: _busy ? null : _cancel,
                    child: Text(l10n.cancelAppointment),
                  ),
                ] else
                  OutlinedButton(onPressed: _busy ? null : () => _setStatus(AppointmentStatus.confirmed), child: Text(l10n.restore)),
              ],
            ),
            if ((_appt.customerNote ?? '').isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(l10n.customerNote, style: Theme.of(context).textTheme.titleSmall),
              Text(_appt.customerNote!),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _note,
              minLines: 1,
              maxLines: 4,
              maxLength: 2000,
              decoration: InputDecoration(
                labelText: l10n.internalNote,
                helperText: l10n.internalNoteHint,
                suffixIcon: IconButton(
                  tooltip: l10n.save,
                  icon: const Icon(Icons.check),
                  onPressed: _busy ? null : () => _run(() => widget.repository.setInternalNote(_appt.id, _note.text), success: l10n.saved),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.messages, style: Theme.of(context).textTheme.titleSmall),
            if (_messages == null)
              const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator())
            else
              for (final m in _messages!)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(channelIcon(m.channel), size: 20),
                  title: Text(l10n.messageKind(m)),
                  subtitle: Text('${f.day(_clock.local(m.scheduledFor))} ${f.time(_clock.local(m.scheduledFor))}'
                      '${m.status == MessageStatus.failed && m.lastError != null ? ' · ${m.lastError}' : ''}'),
                  trailing: Text(
                    l10n.messageStatus(m.status),
                    style: TextStyle(color: m.status == MessageStatus.failed ? AppColors.error : Theme.of(context).hintColor),
                  ),
                ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.close)),
            ),
          ],
        ),
    );
  }
}
