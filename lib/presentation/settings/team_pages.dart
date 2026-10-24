import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_colors.dart';
import '../../core/clock.dart';
import '../../core/common_widgets.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../core/phone.dart';
import '../../data/models/catalog.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../logic/auth_cubit.dart';
import '../auth/auth_form.dart';
import '../calendar/appointment_tile.dart';
import '../home/home_shell.dart';
import '../widgets/feedback.dart';
import '../widgets/time_inputs.dart';

const staffColors = ['#1F6FEB', '#2E86AB', '#A23B72', '#F18F01', '#3B8B5A', '#6F42C1', '#C73E1D', '#5C6773'];

class TeamPage extends StatefulWidget {
  const TeamPage({super.key});

  @override
  State<TeamPage> createState() => _TeamPageState();
}

class _TeamPageState extends State<TeamPage> {
  List<Staff>? _staff;
  List<Invitation> _invitations = const [];
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = context.read<CatalogRepository>();
    final id = context.business.id;
    try {
      final results = await Future.wait([repo.staff(id), repo.openInvitations(id)]);
      if (!mounted) return;
      setState(() {
        _staff = results[0] as List<Staff>;
        _invitations = results[1] as List<Invitation>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _open([Staff? staff]) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StaffFormPage(staff: staff, nextSortOrder: _staff?.length ?? 0)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTeam)),
      floatingActionButton: FloatingActionButton.extended(icon: const Icon(Icons.person_add_alt_1), label: Text(l10n.addStaff), onPressed: _open),
      body: _staff == null
          ? AsyncBody(loading: _error == null, error: _error, onRetry: _load, child: const SizedBox.shrink())
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                for (final s in _staff!)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: parseHexColor(s.color) ?? Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                      child: Text(s.displayName.characters.first.toUpperCase()),
                    ),
                    title: Text(s.displayName, style: TextStyle(decoration: s.isActive ? null : TextDecoration.lineThrough)),
                    subtitle: Text([
                      if (s.hasAppAccess) l10n.hasAppAccess,
                      for (final i in _invitations)
                        if (i.staffId == s.id) l10n.invitePending(i.email),
                    ].join(' · ')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(s),
                  ),
              ],
            ),
    );
  }
}

/// Add or edit a team member, their services, hours, breaks, time off and app access.
class StaffFormPage extends StatefulWidget {
  const StaffFormPage({super.key, this.staff, this.nextSortOrder = 0});

  final Staff? staff;
  final int nextSortOrder;

  @override
  State<StaffFormPage> createState() => _StaffFormPageState();
}

class _StaffFormPageState extends State<StaffFormPage> {
  final _form = GlobalKey<FormState>();
  late Staff? _s = widget.staff;
  late final _name = TextEditingController(text: _s?.displayName);
  late final _phone = TextEditingController(text: _s?.phone);
  late final _email = TextEditingController(text: _s?.email);
  late String _color = _s?.color ?? staffColors[widget.nextSortOrder % staffColors.length];
  late bool _bookable = _s?.isBookable ?? true;
  late bool _active = _s?.isActive ?? true;
  Set<String> _serviceIds = {};
  List<Service> _services = const [];
  List<WeeklyRange> _hours = const [];
  List<WeeklyRange> _breaks = const [];
  bool _personalHours = false;
  List<TimeOff> _timeOff = const [];
  List<Invitation> _invitations = const [];
  bool _loading = true;
  bool _busy = false;

  CatalogRepository get _repo => context.read<CatalogRepository>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final businessId = context.business.id;
    try {
      _services = (await _repo.services(businessId)).where((s) => s.isActive).toList();
      _serviceIds = {...(_s?.serviceIds ?? _services.map((s) => s.id))};
      if (_s != null) {
        final schedule = await _repo.staffSchedule(_s!.id);
        _hours = schedule.hours;
        _breaks = schedule.breaks;
        _personalHours = _hours.isNotEmpty;
        _timeOff = await _repo.upcomingTimeOff(_s!.id);
        _invitations = (await _repo.openInvitations(businessId)).where((i) => i.staffId == _s!.id).toList();
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (_busy || !_form.currentState!.validate()) return;
    final hours = _personalHours ? _hours : const <WeeklyRange>[];
    if ([...hours, ..._breaks].any((r) => !r.isValid) || hasOverlaps(hours) || hasOverlaps(_breaks)) {
      showSnack(context, l10n.errOverlap, error: true);
      return;
    }
    setState(() => _busy = true);
    final businessId = context.business.id;
    final staff = Staff(
      id: _s?.id ?? '',
      userId: _s?.userId,
      displayName: _name.text,
      phone: _phone.text.trim().isEmpty ? null : normalizePhone(_phone.text, countryCode: context.business.countryCode),
      email: _email.text,
      color: _color,
      isBookable: _bookable,
      isActive: _active,
      sortOrder: _s?.sortOrder ?? widget.nextSortOrder,
    );
    try {
      final id = await _repo.saveStaff(businessId, staff, id: _s?.id, serviceIds: _serviceIds.toList());
      await _repo.setStaffSchedule(id, hours, _breaks);
      if (!mounted) return;
      showSnack(context, l10n.saved);
      if (_s == null) {
        // Stay on the form so time off and app access can be set right away.
        final created = (await _repo.staff(businessId)).firstWhere((s) => s.id == id);
        if (mounted) setState(() => _s = created);
      } else {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addTimeOff() async {
    final clock = BusinessClock(context.business.timezone);
    final range = await showDateRangePicker(
      context: context,
      firstDate: clock.today(),
      lastDate: clock.today().add(const Duration(days: 730)),
    );
    if (range == null || !mounted) return;
    final businessId = context.business.id;
    try {
      // Whole local days, from the start of the first to the end of the last.
      await _repo.addTimeOff(businessId, _s!.id, clock.startOfDay(range.start), clock.endOfDay(range.end), null);
      _timeOff = await _repo.upcomingTimeOff(_s!.id);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _invite() async {
    final l10n = context.l10n;
    final email = TextEditingController(text: _email.text.trim());
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.inviteToApp),
        content: TextField(controller: email, decoration: InputDecoration(labelText: l10n.inviteEmail), keyboardType: TextInputType.emailAddress),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.inviteToApp)),
        ],
      ),
    );
    final address = email.text.trim().toLowerCase();
    email.dispose();
    if (ok != true || !mounted) return;
    if (validateEmail(address, l10n) != null) {
      showSnack(context, l10n.invalidEmail, error: true);
      return;
    }
    final businessId = context.business.id;
    try {
      await _repo.invite(businessId, address, staffId: _s!.id);
      _invitations = (await _repo.openInvitations(businessId)).where((i) => i.staffId == _s!.id).toList();
      if (!mounted) return;
      setState(() {});
      showSnack(context, l10n.inviteSaved(address));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _remove() async {
    final l10n = context.l10n;
    final ok = await confirmDialog(
      context,
      title: l10n.removeStaff,
      body: l10n.removeStaffConfirm(_s!.displayName),
      confirmLabel: l10n.removeStaff,
      destructive: true,
    );
    if (!ok || !mounted) return;
    final businessId = context.business.id;
    try {
      if (_s!.userId != null) await _repo.revokeAccess(businessId, _s!.userId!);
      await _repo.removeStaff(_s!.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = Formats.of(context);
    final clock = BusinessClock(context.business.timezone);
    final auth = context.read<AuthCubit>().state;
    // You cannot remove yourself from the team here.
    final isSelf = _s?.userId != null && auth is SignedIn && auth.user.id == _s!.userId;
    return Scaffold(
      appBar: AppBar(
        title: Text(_s == null ? l10n.addStaff : l10n.editStaff),
        actions: [
          if (_s != null && !isSelf)
            IconButton(tooltip: l10n.removeStaff, icon: const Icon(Icons.delete_outline, color: AppColors.error), onPressed: _remove),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _name,
                    decoration: InputDecoration(labelText: l10n.staffName),
                    validator: (v) => (v ?? '').trim().isEmpty ? l10n.required : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _phone,
                    decoration: InputDecoration(labelText: '${l10n.phone} (${l10n.optional})'),
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    validator: (v) => (v ?? '').trim().isEmpty ||
                            normalizePhone(v!, countryCode: context.business.countryCode) != null
                        ? null
                        : l10n.invalidPhone,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _email,
                    decoration: InputDecoration(labelText: '${l10n.email} (${l10n.optional})'),
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    validator: (v) => (v ?? '').trim().isEmpty ? null : validateEmail(v, l10n),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final c in staffColors)
                        GestureDetector(
                          onTap: () => setState(() => _color = c),
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: parseHexColor(c),
                            child: _color == c ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                          ),
                        ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.staffBookable),
                    value: _bookable,
                    onChanged: (v) => setState(() => _bookable = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.active),
                    value: _active,
                    onChanged: (v) => setState(() => _active = v),
                  ),
                  const Divider(height: 32),
                  Text(l10n.staffServices, style: Theme.of(context).textTheme.titleSmall),
                  for (final s in _services)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(s.name),
                      value: _serviceIds.contains(s.id),
                      onChanged: (v) => setState(() => v == true ? _serviceIds.add(s.id) : _serviceIds.remove(s.id)),
                    ),
                  const Divider(height: 32),
                  Text(l10n.workingHours, style: Theme.of(context).textTheme.titleSmall),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(_personalHours ? l10n.setPersonalHours : l10n.usesOpeningHours),
                    subtitle: Text(l10n.workingHoursHint),
                    value: _personalHours,
                    onChanged: (v) => setState(() => _personalHours = v),
                  ),
                  if (_personalHours)
                    WeeklyRangesEditor(ranges: _hours, emptyLabel: l10n.closedDay, onChanged: (v) => setState(() => _hours = v)),
                  const Divider(height: 32),
                  Text(l10n.breaks, style: Theme.of(context).textTheme.titleSmall),
                  WeeklyRangesEditor(
                    ranges: _breaks,
                    defaultStart: 12 * 60 + 30,
                    defaultEnd: 13 * 60 + 30,
                    onChanged: (v) => setState(() => _breaks = v),
                  ),
                  if (_s != null) ...[
                    const Divider(height: 32),
                    Row(
                      children: [
                        Expanded(child: Text(l10n.timeOff, style: Theme.of(context).textTheme.titleSmall)),
                        TextButton.icon(icon: const Icon(Icons.add), label: Text(l10n.addTimeOff), onPressed: _addTimeOff),
                      ],
                    ),
                    if (_timeOff.isEmpty)
                      Text(l10n.noTimeOff, style: TextStyle(color: Theme.of(context).hintColor))
                    else
                      for (final t in _timeOff)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.beach_access_outlined),
                          title: Text('${f.day(clock.local(t.startsAt))} – ${f.day(clock.local(t.endsAt.subtract(const Duration(minutes: 1))))}'),
                          trailing: IconButton(
                            tooltip: l10n.delete,
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              await _repo.deleteTimeOff(t.id);
                              _timeOff = await _repo.upcomingTimeOff(_s!.id);
                              if (mounted) setState(() {});
                            },
                          ),
                        ),
                    const Divider(height: 32),
                    Text(l10n.appAccess, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    if (_s!.hasAppAccess)
                      Text(l10n.hasAppAccess)
                    else ...[
                      for (final i in _invitations) Text(l10n.invitePending(i.email)),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: OutlinedButton.icon(icon: const Icon(Icons.send_outlined), label: Text(l10n.inviteToApp), onPressed: _invite),
                      ),
                    ],
                  ],
                  const SizedBox(height: 24),
                  AppButtons.primaryButton(context: context, text: l10n.save, isLoading: _busy, onPressed: _save),
                ],
              ),
            ),
    );
  }
}
