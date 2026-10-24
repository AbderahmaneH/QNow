import 'package:flutter/material.dart';

import '../../core/common_widgets.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/business.dart';
import '../../data/models/enums.dart';
import '../home/home_shell.dart';
import '../widgets/labels.dart';
import 'settings_page.dart';

/// Rules for the public booking page.
class BookingRulesPage extends StatefulWidget {
  const BookingRulesPage({super.key});

  @override
  State<BookingRulesPage> createState() => _BookingRulesPageState();
}

class _BookingRulesPageState extends State<BookingRulesPage> {
  late Business _b = context.business;
  bool _busy = false;

  Widget _dropdown(String label, int value, List<int> options, String Function(int) text, ValueChanged<int> onChanged) {
    final values = {...options, value}.toList()..sort();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<int>(
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        items: [for (final v in values) DropdownMenuItem(value: v, child: Text(text(v)))],
        onChanged: (v) => v == null ? null : onChanged(v),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String offset(int minutes) => minutes == 0 ? '—' : formatOffset(minutes, l10n);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsBookingRules)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.bookingEnabled),
            value: _b.bookingEnabled,
            onChanged: (v) => setState(() => _b = _b.copyWith(bookingEnabled: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.autoConfirm),
            subtitle: Text(l10n.autoConfirmHint),
            value: _b.autoConfirm,
            onChanged: (v) => setState(() => _b = _b.copyWith(autoConfirm: v)),
          ),
          const SizedBox(height: 16),
          _dropdown(l10n.slotInterval, _b.slotIntervalMinutes, const [5, 10, 15, 20, 30, 45, 60], l10n.minutesValue,
              (v) => setState(() => _b = _b.copyWith(slotIntervalMinutes: v))),
          _dropdown(l10n.minNotice, _b.minNoticeMinutes, const [0, 15, 30, 60, 120, 180, 360, 720, 1440, 2880], (v) => l10n.inAdvance(offset(v)),
              (v) => setState(() => _b = _b.copyWith(minNoticeMinutes: v))),
          _dropdown(l10n.maxAdvance, _b.maxAdvanceDays, const [7, 14, 30, 60, 90, 180, 365], l10n.daysValue,
              (v) => setState(() => _b = _b.copyWith(maxAdvanceDays: v))),
          _dropdown(l10n.cancellationNotice, _b.cancellationNoticeMinutes, const [0, 60, 120, 180, 360, 720, 1440, 2880],
              (v) => l10n.beforeStart(offset(v)), (v) => setState(() => _b = _b.copyWith(cancellationNoticeMinutes: v))),
          _dropdown(l10n.maxActivePerCustomer, _b.maxActiveBookingsPerCustomer, const [1, 2, 3, 5, 10], (v) => '$v',
              (v) => setState(() => _b = _b.copyWith(maxActiveBookingsPerCustomer: v))),
          const SizedBox(height: 8),
          AppButtons.primaryButton(
            context: context,
            text: l10n.save,
            isLoading: _busy,
            onPressed: () async {
              setState(() => _busy = true);
              final ok = await saveBusiness(context, _b);
              if (!context.mounted) return;
              setState(() => _busy = false);
              if (ok) Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}

/// When reminders go out and through which channel by default.
class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key});

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  static const _presets = [15, 30, 60, 120, 180, 360, 720, 1440, 2880, 4320, 10080];
  late Business _b = context.business;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final offsets = [..._b.reminderOffsetsMinutes]..sort((a, b) => b.compareTo(a));
    final available = _presets.where((p) => !offsets.contains(p)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsReminders)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.remindersEnabled),
            subtitle: Text(l10n.remindersEnabledHint),
            value: _b.remindersEnabled,
            onChanged: (v) => setState(() => _b = _b.copyWith(remindersEnabled: v)),
          ),
          const SizedBox(height: 16),
          Text(l10n.reminderTimes, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in offsets)
                InputChip(
                  label: Text(l10n.beforeStart(formatOffset(o, l10n))),
                  onDeleted: () => setState(
                      () => _b = _b.copyWith(reminderOffsetsMinutes: offsets.where((x) => x != o).toList())),
                ),
              if (offsets.length < 5 && available.isNotEmpty)
                PopupMenuButton<int>(
                  onSelected: (v) => setState(() => _b = _b.copyWith(reminderOffsetsMinutes: [...offsets, v])),
                  itemBuilder: (_) => [
                    for (final p in available) PopupMenuItem(value: p, child: Text(l10n.beforeStart(formatOffset(p, l10n)))),
                  ],
                  child: Chip(avatar: const Icon(Icons.add, size: 18), label: Text(l10n.addReminder)),
                ),
            ],
          ),
          const SizedBox(height: 24),
          DropdownButtonFormField<ReminderChannel>(
            initialValue: _b.defaultReminderChannel,
            decoration: InputDecoration(labelText: l10n.defaultChannel),
            items: [for (final c in customerChannels) DropdownMenuItem(value: c, child: Text(l10n.channel(c)))],
            onChanged: (v) => setState(() => _b = _b.copyWith(defaultReminderChannel: v)),
          ),
          const SizedBox(height: 24),
          AppButtons.primaryButton(
            context: context,
            text: l10n.save,
            isLoading: _busy,
            onPressed: () async {
              setState(() => _busy = true);
              final ok = await saveBusiness(context, _b);
              if (!context.mounted) return;
              setState(() => _busy = false);
              if (ok) Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
