import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/clock.dart';
import '../../core/common_widgets.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/catalog.dart';
import '../../data/repositories/business_repository.dart';
import '../home/home_shell.dart';
import '../widgets/feedback.dart';
import '../widgets/time_inputs.dart';

class OpeningHoursPage extends StatefulWidget {
  const OpeningHoursPage({super.key});

  @override
  State<OpeningHoursPage> createState() => _OpeningHoursPageState();
}

class _OpeningHoursPageState extends State<OpeningHoursPage> {
  List<WeeklyRange>? _hours;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final hours = await context.read<BusinessRepository>().openingHours(context.business.id);
      if (mounted) setState(() => _hours = hours);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (_hours!.any((h) => !h.isValid) || hasOverlaps(_hours!)) {
      showSnack(context, l10n.errOverlap, error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<BusinessRepository>().setOpeningHours(context.business.id, _hours!);
      if (!mounted) return;
      showSnack(context, l10n.saved);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsHours)),
      body: _hours == null
          ? AsyncBody(loading: _error == null, error: _error, onRetry: _load, child: const SizedBox.shrink())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                WeeklyRangesEditor(ranges: _hours!, emptyLabel: l10n.closedDay, onChanged: (v) => setState(() => _hours = v)),
                const SizedBox(height: 24),
                AppButtons.primaryButton(context: context, text: l10n.save, isLoading: _busy, onPressed: _save),
              ],
            ),
    );
  }
}

/// Holidays and other days the whole business is closed.
class ClosuresPage extends StatefulWidget {
  const ClosuresPage({super.key});

  @override
  State<ClosuresPage> createState() => _ClosuresPageState();
}

class _ClosuresPageState extends State<ClosuresPage> {
  late final BusinessClock _clock = BusinessClock(context.business.timezone);
  List<Closure>? _closures;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<BusinessRepository>().upcomingClosures(context.business.id, _clock.today());
      if (mounted) setState(() => _closures = list);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _add() async {
    final l10n = context.l10n;
    final range = await showDateRangePicker(
      context: context,
      firstDate: _clock.today(),
      lastDate: _clock.today().add(const Duration(days: 730)),
    );
    if (range == null || !mounted) return;
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.addClosure),
        content: TextField(controller: reason, decoration: InputDecoration(labelText: l10n.reason), maxLength: 200),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.save)),
        ],
      ),
    );
    final text = reason.text;
    reason.dispose();
    if (ok != true || !mounted) return;
    try {
      await context.read<BusinessRepository>().addClosure(context.business.id, range.start, range.end, text);
      _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = Formats.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsClosures)),
      floatingActionButton: FloatingActionButton.extended(icon: const Icon(Icons.add), label: Text(l10n.addClosure), onPressed: _add),
      body: _closures == null
          ? AsyncBody(loading: _error == null, error: _error, onRetry: _load, child: const SizedBox.shrink())
          : _closures!.isEmpty
              ? AppStates.emptyState(message: l10n.noClosures, icon: Icons.event_available, context: context)
              : ListView(
                  padding: const EdgeInsets.only(bottom: 96),
                  children: [
                    for (final c in _closures!)
                      ListTile(
                        leading: const Icon(Icons.event_busy_outlined),
                        title: Text(c.startsOn == c.endsOn ? f.day(c.startsOn) : '${f.day(c.startsOn)} – ${f.day(c.endsOn)}'),
                        subtitle: c.reason == null ? null : Text(c.reason!),
                        trailing: IconButton(
                          tooltip: l10n.delete,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            try {
                              await context.read<BusinessRepository>().deleteClosure(c.id);
                              _load();
                            } catch (e) {
                              if (context.mounted) showError(context, e);
                            }
                          },
                        ),
                      ),
                  ],
                ),
    );
  }
}
