import 'package:flutter/material.dart';

import '../../core/clock.dart';
import '../../core/errors.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/appointment.dart';

/// Days across the top, free start times below. Times are shown in the
/// business timezone. [load] fetches the slots of one local day; give the
/// picker a new key when what it loads changes (another service or person).
class SlotPicker extends StatefulWidget {
  const SlotPicker({
    super.key,
    required this.clock,
    required this.load,
    required this.onPick,
    this.country,
    this.days = 21,
    this.selected,
  });

  final BusinessClock clock;
  final Future<List<Slot>> Function(DateTime day) load;
  final ValueChanged<Slot> onPick;
  final String? country;
  final int days;
  final Slot? selected;

  @override
  State<SlotPicker> createState() => _SlotPickerState();
}

class _SlotPickerState extends State<SlotPicker> {
  late DateTime _day = widget.clock.today();
  List<Slot>? _slots;
  Object? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _fetch(initial: true);
  }

  Future<void> _fetch({bool initial = false}) async {
    final request = ++_request;
    if (!initial) {
      setState(() {
        _slots = null;
        _error = null;
      });
    }
    try {
      final slots = await widget.load(_day);
      if (mounted && request == _request) setState(() => _slots = slots);
    } catch (error) {
      if (mounted && request == _request) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final formats = Formats.of(context, country: widget.country);
    final today = widget.clock.today();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: widget.days,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final day = DateTime(today.year, today.month, today.day + i);
              final selected = day == _day;
              return ChoiceChip(
                label: Text(i == 0 ? l10n.today : formats.day(day)),
                selected: selected,
                onSelected: (_) {
                  if (selected) return;
                  _day = day;
                  _fetch();
                },
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        if (_error != null)
          Text(describeError(_error!, l10n), style: TextStyle(color: Theme.of(context).colorScheme.error))
        else if (_slots == null)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
        else if (_slots!.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(l10n.noSlots, style: TextStyle(color: Theme.of(context).hintColor)),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final slot in _slots!)
                ChoiceChip(
                  label: Text(
                    formats.time(widget.clock.local(slot.startAt)),
                    style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
                  ),
                  selected: widget.selected == slot,
                  onSelected: (_) => widget.onPick(slot),
                ),
            ],
          ),
      ],
    );
  }
}
