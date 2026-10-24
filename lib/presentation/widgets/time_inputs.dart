import 'package:flutter/material.dart';

import '../../core/clock.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/catalog.dart';

Future<int?> pickTimeOfDay(BuildContext context, int initialMinutes) async {
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: initialMinutes ~/ 60, minute: initialMinutes % 60),
    builder: (context, child) =>
        MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
  );
  return picked == null ? null : picked.hour * 60 + picked.minute;
}

/// A tappable "09:00" that opens the time picker.
class TimeButton extends StatelessWidget {
  const TimeButton({super.key, required this.minutes, required this.onChanged, this.label});

  final int minutes;
  final ValueChanged<int> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(minimumSize: const Size(76, 40), padding: const EdgeInsets.symmetric(horizontal: 12)),
      onPressed: () async {
        final value = await pickTimeOfDay(context, minutes);
        if (value != null) onChanged(value);
      },
      child: Text(
        formatTimeOfDay(minutes),
        semanticsLabel: label == null ? null : '$label ${formatTimeOfDay(minutes)}',
        style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
      ),
    );
  }
}

/// A dropdown of common durations ("15 min", "1 hour 30 min", ...).
class DurationDropdown extends StatelessWidget {
  const DurationDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.options = const [5, 10, 15, 20, 25, 30, 40, 45, 50, 60, 75, 90, 105, 120, 150, 180, 240, 300, 360, 480],
    this.allowZero = false,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final List<int> options;
  final bool allowZero;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final values = {if (allowZero) 0, ...options, value}.toList()..sort();
    return DropdownButtonFormField<int>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final v in values)
          DropdownMenuItem(value: v, child: Text(v == 0 ? '—' : formatDuration(v, l10n))),
      ],
      onChanged: (v) => v == null ? null : onChanged(v),
    );
  }
}

/// Weekdays in the order the locale expects (Monday first in France,
/// Saturday first in Arabic). 0 = Sunday, as in the database.
List<int> weekdaysInLocaleOrder(BuildContext context) {
  final first = MaterialLocalizations.of(context).firstDayOfWeekIndex;
  return [for (var i = 0; i < 7; i++) (first + i) % 7];
}

/// Edits ranges per weekday: several ranges a day (split shifts), or none.
class WeeklyRangesEditor extends StatelessWidget {
  const WeeklyRangesEditor({
    super.key,
    required this.ranges,
    required this.onChanged,
    this.defaultStart = 9 * 60,
    this.defaultEnd = 18 * 60,
    this.emptyLabel,
  });

  final List<WeeklyRange> ranges;
  final ValueChanged<List<WeeklyRange>> onChanged;
  final int defaultStart;
  final int defaultEnd;

  /// Shown for a day without ranges ("Closed"). null hides empty days' label.
  final String? emptyLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final formats = Formats.of(context);
    return Column(
      children: [
        for (final day in weekdaysInLocaleOrder(context))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(formats.weekday(day), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final entry in ranges.indexed)
                        if (entry.$2.weekday == day) _RangeChip(
                          value: entry.$2,
                          onChanged: (v) => onChanged([...ranges]..[entry.$1] = v),
                          onRemove: () => onChanged([...ranges]..removeAt(entry.$1)),
                        ),
                      if (!ranges.any((r) => r.weekday == day) && emptyLabel != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(emptyLabel!, style: TextStyle(color: Theme.of(context).hintColor)),
                        ),
                      IconButton(
                        tooltip: l10n.addHours,
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () {
                          final dayRanges = ranges.where((r) => r.weekday == day).toList();
                          final start = dayRanges.isEmpty ? defaultStart : dayRanges.last.endMinutes + 60;
                          final end = dayRanges.isEmpty ? defaultEnd : (start + 120).clamp(start + 15, 24 * 60 - 1);
                          if (start >= 24 * 60 - 15) return;
                          onChanged([...ranges, WeeklyRange(weekday: day, startMinutes: start, endMinutes: end)]);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RangeChip extends StatelessWidget {
  const _RangeChip({required this.value, required this.onChanged, required this.onRemove});

  final WeeklyRange value;
  final ValueChanged<WeeklyRange> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final invalid = !value.isValid;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(6, 4, 0, 4),
      decoration: BoxDecoration(
        border: Border.all(color: invalid ? Theme.of(context).colorScheme.error : Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TimeButton(minutes: value.startMinutes, label: l10n.opensAt, onChanged: (m) => onChanged(value.copyWith(startMinutes: m))),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('–')),
          TimeButton(minutes: value.endMinutes, label: l10n.closesAt, onChanged: (m) => onChanged(value.copyWith(endMinutes: m))),
          IconButton(tooltip: l10n.delete, icon: const Icon(Icons.close, size: 18), onPressed: onRemove),
        ],
      ),
    );
  }
}
