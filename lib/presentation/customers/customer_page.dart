import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_colors.dart';
import '../../core/clock.dart';
import '../../core/l10n.dart';
import '../../data/models/appointment.dart';
import '../../data/models/business.dart';
import '../../data/models/customer.dart';
import '../../data/repositories/customer_repository.dart';
import '../calendar/appointment_sheet.dart';
import '../calendar/appointment_tile.dart';
import '../calendar/new_appointment_page.dart';
import '../widgets/feedback.dart';
import '../widgets/labels.dart';
import 'customer_form_page.dart';

class CustomerPage extends StatefulWidget {
  const CustomerPage({super.key, required this.business, required this.customer});

  final Business business;
  final Customer customer;

  @override
  State<CustomerPage> createState() => _CustomerPageState();
}

class _CustomerPageState extends State<CustomerPage> {
  late Customer _customer = widget.customer;
  late final BusinessClock _clock = BusinessClock(widget.business.timezone);
  List<Appointment>? _appointments;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<CustomerRepository>().appointments(_customer.id);
      if (mounted) setState(() => _appointments = list);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _remove() async {
    final l10n = context.l10n;
    final ok = await confirmDialog(
      context,
      title: l10n.removeCustomer,
      body: l10n.removeCustomerConfirm(_customer.fullName),
      confirmLabel: l10n.removeCustomer,
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<CustomerRepository>().remove(_customer.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = DateTime.now();
    final upcoming = (_appointments ?? []).where((a) => a.startAt.isAfter(now)).toList().reversed.toList();
    final past = (_appointments ?? []).where((a) => !a.startAt.isAfter(now)).toList();
    final phone = _customer.phone;

    Widget tile(Appointment a) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppointmentTile(
            appointment: a,
            clock: _clock,
            showDate: true,
            onTap: () async {
              await showAppointmentSheet(context, a, widget.business);
              _load();
            },
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(_customer.fullName),
        actions: [
          IconButton(
            tooltip: l10n.editCustomer,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              final saved = await Navigator.of(context).push<Customer>(
                MaterialPageRoute(builder: (_) => CustomerFormPage(business: widget.business, customer: _customer)),
              );
              if (saved != null) setState(() => _customer = saved);
            },
          ),
          PopupMenuButton<String>(
            onSelected: (_) => _remove(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'remove', child: Text(l10n.removeCustomer, style: const TextStyle(color: AppColors.error))),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text(l10n.newAppointment),
        onPressed: () async {
          final booked = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => NewAppointmentPage(business: widget.business, customer: _customer)),
          );
          if (booked == true) _load();
        },
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (phone != null) Text(phone, textDirection: TextDirection.ltr),
                  if (_customer.email != null) Text(_customer.email!, textDirection: TextDirection.ltr),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(channelIcon(_customer.reminderChannel), size: 18, color: Theme.of(context).hintColor),
                      const SizedBox(width: 6),
                      Text('${l10n.reminderChannel}: ${l10n.channel(_customer.reminderChannel)}'),
                    ],
                  ),
                  if ((_customer.notes ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(_customer.notes!),
                  ],
                  if (phone != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.call, size: 18),
                          label: Text(l10n.callCustomer),
                          onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.chat_outlined, size: 18),
                          label: Text(l10n.whatsappCustomer),
                          onPressed: () => launchUrl(
                            Uri.parse('https://wa.me/${phone.replaceAll('+', '')}'),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_appointments == null)
            AsyncBody(loading: _error == null, error: _error, onRetry: _load, child: const SizedBox.shrink())
          else if (_appointments!.isEmpty)
            Text(l10n.noAppointments, style: TextStyle(color: Theme.of(context).hintColor))
          else ...[
            if (upcoming.isNotEmpty) ...[
              Text(l10n.upcoming, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              ...upcoming.map(tile),
              const SizedBox(height: 16),
            ],
            if (past.isNotEmpty) ...[
              Text(l10n.past, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              ...past.map(tile),
            ],
          ],
        ],
      ),
    );
  }
}
