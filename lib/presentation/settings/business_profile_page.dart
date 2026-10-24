import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/common_widgets.dart';
import '../../core/l10n.dart';
import '../../core/phone.dart';
import '../../data/models/enums.dart';
import '../auth/auth_form.dart';
import '../home/home_shell.dart';
import '../widgets/labels.dart';
import '../widgets/map_location_picker.dart';
import '../widgets/pickers.dart';
import 'settings_page.dart';

class BusinessProfilePage extends StatefulWidget {
  const BusinessProfilePage({super.key});

  @override
  State<BusinessProfilePage> createState() => _BusinessProfilePageState();
}

class _BusinessProfilePageState extends State<BusinessProfilePage> {
  final _form = GlobalKey<FormState>();
  late final _b = context.business;
  late final _name = TextEditingController(text: _b.name);
  late final _description = TextEditingController(text: _b.description);
  late final _phone = TextEditingController(text: _b.phone);
  late final _email = TextEditingController(text: _b.email);
  late final _address = TextEditingController(text: _b.addressLine);
  late final _city = TextEditingController(text: _b.city);
  late final _slug = TextEditingController(text: _b.slug);
  late BusinessType _type = _b.type;
  late String _country = _b.countryCode;
  late String _timezone = _b.timezone;
  late String _currency = _b.currency;
  late String _language = _b.defaultLanguage;
  late LatLng? _location = _b.latitude == null ? null : LatLng(_b.latitude!, _b.longitude!);
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _description, _phone, _email, _address, _city, _slug]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final updated = _b.copyWith(
      name: _name.text.trim(),
      type: _type,
      description: _description.text,
      phone: _phone.text.trim().isEmpty ? '' : normalizePhone(_phone.text, countryCode: _country),
      email: _email.text,
      addressLine: _address.text,
      city: _city.text,
      countryCode: _country,
      timezone: _timezone,
      currency: _currency,
      defaultLanguage: _language,
      slug: _slug.text.trim().toLowerCase(),
      latitude: _location?.latitude,
      longitude: _location?.longitude,
    );
    final ok = await saveBusiness(context, updated);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsBusiness)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: l10n.businessName),
              validator: (v) => (v ?? '').trim().length < 2 ? l10n.required : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<BusinessType>(
              initialValue: _type,
              decoration: InputDecoration(labelText: l10n.onboardingStepType),
              items: [for (final t in BusinessType.values) DropdownMenuItem(value: t, child: Text(l10n.businessType(t)))],
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 16),
            TextFormField(controller: _description, decoration: InputDecoration(labelText: l10n.description), maxLines: 3, maxLength: 1000),
            const SizedBox(height: 8),
            TextFormField(
              controller: _slug,
              decoration: InputDecoration(labelText: l10n.bookingLinkSlug, prefixText: '…/'),
              textDirection: TextDirection.ltr,
              validator: (v) =>
                  RegExp(r'^[a-z0-9][a-z0-9-]{1,46}[a-z0-9]$').hasMatch((v ?? '').trim().toLowerCase()) ? null : l10n.errInvalidValue,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phone,
              decoration: InputDecoration(labelText: l10n.phone, hintText: l10n.phoneHint),
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              validator: (v) => (v ?? '').trim().isEmpty || normalizePhone(v!, countryCode: _country) != null ? null : l10n.invalidPhone,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              decoration: InputDecoration(labelText: l10n.email),
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              validator: (v) => (v ?? '').trim().isEmpty ? null : validateEmail(v, l10n),
            ),
            const SizedBox(height: 16),
            TextFormField(controller: _address, decoration: InputDecoration(labelText: l10n.address)),
            const SizedBox(height: 16),
            TextFormField(controller: _city, decoration: InputDecoration(labelText: l10n.city)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.place_outlined),
              label: Text(_location == null
                  ? l10n.pinOnMap
                  : '${_location!.latitude.toStringAsFixed(4)}, ${_location!.longitude.toStringAsFixed(4)}'),
              onPressed: () async {
                final picked = await Navigator.of(context).push<LatLng>(
                  MaterialPageRoute(builder: (_) => MapLocationPicker(initial: _location)),
                );
                if (picked != null) setState(() => _location = picked);
              },
            ),
            const SizedBox(height: 16),
            CountryDropdown(
              value: _country,
              onChanged: (c) => setState(() => _country = c.code),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: CurrencyDropdown(value: _currency, onChanged: (v) => setState(() => _currency = v))),
                const SizedBox(width: 12),
                Expanded(
                  child: InputDecorator(
                    decoration: InputDecoration(labelText: l10n.timezone),
                    child: InkWell(
                      onTap: () async {
                        final picked = await pickTimezone(context, _timezone);
                        if (picked != null) setState(() => _timezone = picked);
                      },
                      child: Text(_timezone.replaceAll('_', ' '), textDirection: TextDirection.ltr, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            LanguageDropdown(label: l10n.messageLanguage, value: _language, onChanged: (v) => setState(() => _language = v ?? 'en')),
            const SizedBox(height: 24),
            AppButtons.primaryButton(context: context, text: l10n.save, isLoading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
