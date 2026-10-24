import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/common_widgets.dart';
import '../../core/l10n.dart';
import '../../core/phone.dart';
import '../../data/models/business.dart';
import '../../data/models/customer.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/customer_repository.dart';
import '../auth/auth_form.dart';
import '../widgets/feedback.dart';
import '../widgets/labels.dart';
import '../widgets/pickers.dart';

/// Add or edit a customer. Pops with the saved customer.
class CustomerFormPage extends StatefulWidget {
  const CustomerFormPage({super.key, required this.business, this.customer});

  final Business business;
  final Customer? customer;

  @override
  State<CustomerFormPage> createState() => _CustomerFormPageState();
}

class _CustomerFormPageState extends State<CustomerFormPage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.customer?.fullName);
  late final _phone = TextEditingController(text: widget.customer?.phone);
  late final _email = TextEditingController(text: widget.customer?.email);
  late final _notes = TextEditingController(text: widget.customer?.notes);
  late ReminderChannel _channel = widget.customer?.reminderChannel ?? widget.business.defaultReminderChannel;
  late String? _language = widget.customer?.language;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final phone = _phone.text.trim().isEmpty ? null : normalizePhone(_phone.text, countryCode: widget.business.countryCode);
    final customer = Customer(
      id: widget.customer?.id ?? '',
      fullName: _name.text,
      phone: phone,
      email: _email.text,
      notes: _notes.text,
      reminderChannel: _channel,
      language: _language,
    );
    final repo = context.read<CustomerRepository>();
    try {
      final saved = widget.customer == null ? await repo.create(widget.business.id, customer) : await repo.update(customer);
      if (mounted) Navigator.pop(context, saved);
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
      appBar: AppBar(title: Text(widget.customer == null ? l10n.addCustomer : l10n.editCustomer)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: l10n.fullName),
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v ?? '').trim().isEmpty ? l10n.required : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phone,
              decoration: InputDecoration(labelText: l10n.phone, hintText: l10n.phoneHint),
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              validator: (v) {
                if ((v ?? '').trim().isEmpty) {
                  return _channel == ReminderChannel.sms || _channel == ReminderChannel.whatsapp ? l10n.channelNeedsPhone : null;
                }
                return normalizePhone(v!, countryCode: widget.business.countryCode) == null ? l10n.invalidPhone : null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              decoration: InputDecoration(labelText: l10n.email),
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              validator: (v) {
                if ((v ?? '').trim().isEmpty) return _channel == ReminderChannel.email ? l10n.channelNeedsEmail : null;
                return validateEmail(v, l10n);
              },
            ),
            const SizedBox(height: 16),
            Text(l10n.reminderChannel, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final c in customerChannels)
                  ChoiceChip(
                    avatar: Icon(channelIcon(c), size: 18),
                    label: Text(l10n.channel(c)),
                    selected: _channel == c,
                    onSelected: (_) => setState(() => _channel = c),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            LanguageDropdown(
              label: l10n.messageLanguage,
              value: _language,
              allowNone: true,
              onChanged: (v) => setState(() => _language = v),
            ),
            const SizedBox(height: 16),
            TextFormField(controller: _notes, decoration: InputDecoration(labelText: l10n.notes), maxLines: 3, maxLength: 2000),
            const SizedBox(height: 16),
            AppButtons.primaryButton(context: context, text: l10n.save, isLoading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
