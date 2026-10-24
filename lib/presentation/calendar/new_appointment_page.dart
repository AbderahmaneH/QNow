import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/clock.dart';
import '../../core/common_widgets.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/appointment.dart';
import '../../data/models/business.dart';
import '../../data/models/catalog.dart';
import '../../data/models/customer.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../data/repositories/catalog_repository.dart';
import '../../data/repositories/customer_repository.dart';
import '../customers/customer_form_page.dart';
import '../widgets/feedback.dart';
import '../widgets/slot_picker.dart';
import '../widgets/time_inputs.dart';

/// Book an appointment from the team app: customer, service, person, time.
class NewAppointmentPage extends StatefulWidget {
  const NewAppointmentPage({super.key, required this.business, this.initialDay, this.customer});

  final Business business;
  final DateTime? initialDay;
  final Customer? customer;

  @override
  State<NewAppointmentPage> createState() => _NewAppointmentPageState();
}

class _NewAppointmentPageState extends State<NewAppointmentPage> {
  late final BusinessClock _clock = BusinessClock(widget.business.timezone);
  final _note = TextEditingController();
  List<Service>? _services;
  List<Staff> _staff = const [];
  Object? _error;

  Customer? _customer;
  Service? _service;
  String? _staffId; // null = anyone
  Slot? _slot;
  bool _manual = false;
  late DateTime _manualDay = widget.initialDay ?? _clock.today();
  int _manualTime = 9 * 60;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _customer = widget.customer;
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final catalog = context.read<CatalogRepository>();
    try {
      final results = await Future.wait([catalog.services(widget.business.id), catalog.staff(widget.business.id)]);
      if (!mounted) return;
      setState(() {
        _services = (results[0] as List<Service>).where((s) => s.isActive).toList();
        _staff = (results[1] as List<Staff>).where((s) => s.isActive).toList();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  List<Staff> get _eligibleStaff => _service == null ? const [] : _staff.where((s) => _service!.staffIds.contains(s.id)).toList();

  Future<List<Slot>> _slotsFor(DateTime day) async {
    final slots = await context.read<AppointmentRepository>().slots(
          businessId: widget.business.id,
          serviceId: _service!.id,
          from: day,
          to: day,
          staffId: _staffId,
        );
    return _staffId == null ? distinctByTime(slots) : slots;
  }

  Future<void> _pickCustomer() async {
    final picked = await showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CustomerPicker(business: widget.business, repository: context.read<CustomerRepository>()),
    );
    if (picked != null) setState(() => _customer = picked);
  }

  Future<void> _book() async {
    if (_customer == null || _service == null) return;
    final start = _manual ? _clock.at(_manualDay, _manualTime) : _slot?.startAt;
    if (start == null) return;
    setState(() => _busy = true);
    try {
      await context.read<AppointmentRepository>().book(
            businessId: widget.business.id,
            serviceId: _service!.id,
            customerId: _customer!.id,
            startAt: start,
            // A picked slot belongs to one person; book exactly them, with the
            // availability rules checked again on the server.
            staffId: _manual ? _staffId : _slot!.staffId,
            internalNote: _note.text,
            enforceAvailability: !_manual,
          );
      if (!mounted) return;
      showSnack(context, context.l10n.appointmentBooked);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showError(context, e);
        setState(() => _slot = null);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = Formats.of(context, country: widget.business.countryCode);
    final canBook = _customer != null && _service != null && (_manual ? _staffId != null : _slot != null);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.newAppointment)),
      body: _services == null
          ? AsyncBody(loading: _error == null, error: _error, onRetry: _load, child: const SizedBox.shrink())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(_customer?.fullName ?? l10n.customer),
                    subtitle: _customer?.phone == null ? null : Text(_customer!.phone!, textDirection: TextDirection.ltr),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: _pickCustomer,
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _service?.id,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.service),
                  items: [
                    for (final s in _services!)
                      DropdownMenuItem(value: s.id, child: Text('${s.name} · ${formatDuration(s.durationMinutes, l10n)}')),
                  ],
                  onChanged: (id) => setState(() {
                    _service = _services!.firstWhere((s) => s.id == id);
                    _staffId = null;
                    _slot = null;
                  }),
                ),
                if (_service != null) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String?>(
                    key: ValueKey(_service!.id),
                    initialValue: _staffId,
                    decoration: InputDecoration(labelText: l10n.withStaff),
                    items: [
                      DropdownMenuItem(value: null, child: Text(l10n.anyone)),
                      for (final s in _eligibleStaff) DropdownMenuItem(value: s.id, child: Text(s.displayName)),
                    ],
                    onChanged: (id) => setState(() {
                      _staffId = id;
                      _slot = null;
                    }),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.outsideHours),
                    subtitle: Text(l10n.outsideHoursHint),
                    value: _manual,
                    onChanged: (v) => setState(() {
                      _manual = v;
                      _slot = null;
                    }),
                  ),
                  const SizedBox(height: 8),
                  if (!_manual)
                    SlotPicker(
                      // A new loader (different service or person) reloads the slots.
                      key: ValueKey('${_service!.id}/$_staffId'),
                      clock: _clock,
                      country: widget.business.countryCode,
                      load: _slotsFor,
                      selected: _slot,
                      onPick: (slot) => setState(() => _slot = slot),
                    )
                  else
                    Row(
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.event, size: 18),
                          label: Text(f.day(_manualDay)),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _manualDay,
                              firstDate: _clock.today().subtract(const Duration(days: 7)),
                              lastDate: _clock.today().add(const Duration(days: 365)),
                            );
                            if (picked != null) setState(() => _manualDay = picked);
                          },
                        ),
                        const SizedBox(width: 8),
                        TimeButton(minutes: _manualTime, label: l10n.time, onChanged: (m) => setState(() => _manualTime = m)),
                      ],
                    ),
                  if (_manual && _staffId == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(l10n.withStaff, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: _note,
                  decoration: InputDecoration(labelText: l10n.internalNote, helperText: l10n.internalNoteHint),
                  maxLines: 2,
                ),
                const SizedBox(height: 24),
                AppButtons.primaryButton(
                  context: context,
                  text: l10n.book,
                  isLoading: _busy,
                  onPressed: canBook ? _book : () {},
                  backgroundColor: canBook ? null : Theme.of(context).disabledColor,
                ),
              ],
            ),
    );
  }
}

/// Search existing customers or create one on the spot.
class _CustomerPicker extends StatefulWidget {
  const _CustomerPicker({required this.business, required this.repository});

  final Business business;
  final CustomerRepository repository;

  @override
  State<_CustomerPicker> createState() => _CustomerPickerState();
}

class _CustomerPickerState extends State<_CustomerPicker> {
  List<Customer> _results = const [];
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  Future<void> _search(String query) async {
    final request = ++_request;
    try {
      final list = await widget.repository.search(widget.business.id, query, limit: 20);
      if (mounted && request == _request) setState(() => _results = list);
    } catch (_) {
      // Keep the previous results; the user can type again.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                autofocus: true,
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l10n.searchCustomers),
                onChanged: _search,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.person_add_alt_1_outlined),
              title: Text(l10n.newCustomer),
              onTap: () async {
                final created = await Navigator.of(context).push<Customer>(
                  MaterialPageRoute(builder: (_) => CustomerFormPage(business: widget.business)),
                );
                if (created != null && context.mounted) Navigator.pop(context, created);
              },
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                itemCount: _results.length,
                itemBuilder: (context, i) {
                  final c = _results[i];
                  return ListTile(
                    title: Text(c.fullName),
                    subtitle: c.phone == null ? null : Text(c.phone!, textDirection: TextDirection.ltr),
                    onTap: () => Navigator.pop(context, c),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
