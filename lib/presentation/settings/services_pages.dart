import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_colors.dart';
import '../../core/common_widgets.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/catalog.dart';
import '../../data/repositories/catalog_repository.dart';
import '../home/home_shell.dart';
import '../widgets/feedback.dart';
import '../widgets/time_inputs.dart';

/// "800" or "800,50" -> 80000 minor units. null when not a number.
int? parseMoney(String input) {
  final text = input.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (text.isEmpty) return 0;
  final value = double.tryParse(text);
  return value == null || value < 0 ? null : (value * 100).round();
}

String moneyInput(int cents) => cents % 100 == 0 ? '${cents ~/ 100}' : (cents / 100).toStringAsFixed(2);

class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key});

  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  List<Service>? _services;
  List<Staff> _staff = const [];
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
      final results = await Future.wait([repo.services(id), repo.staff(id)]);
      if (!mounted) return;
      setState(() {
        _services = results[0] as List<Service>;
        _staff = results[1] as List<Staff>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _edit([Service? service]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ServiceFormPage(service: service, staff: _staff, nextSortOrder: _services?.length ?? 0)),
    );
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = Formats.of(context, country: context.business.countryCode);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsServices)),
      floatingActionButton: FloatingActionButton.extended(icon: const Icon(Icons.add), label: Text(l10n.addService), onPressed: _edit),
      body: _services == null
          ? AsyncBody(loading: _error == null, error: _error, onRetry: _load, child: const SizedBox.shrink())
          : _services!.isEmpty
              ? AppStates.emptyState(message: l10n.noServices, icon: Icons.design_services_outlined, context: context)
              : ListView(
                  padding: const EdgeInsets.only(bottom: 96),
                  children: [
                    for (final s in _services!)
                      ListTile(
                        title: Text(s.name),
                        subtitle: Text([
                          formatDuration(s.durationMinutes, l10n),
                          if (s.priceCents > 0) f.money(s.priceCents, context.business.currency),
                          if (!s.isPublic) '🔒',
                        ].join(' · ')),
                        trailing: s.isActive ? const Icon(Icons.chevron_right) : Text(l10n.active, style: const TextStyle(decoration: TextDecoration.lineThrough)),
                        onTap: () => _edit(s),
                      ),
                  ],
                ),
    );
  }
}

class ServiceFormPage extends StatefulWidget {
  const ServiceFormPage({super.key, this.service, required this.staff, this.nextSortOrder = 0});

  final Service? service;
  final List<Staff> staff;
  final int nextSortOrder;

  @override
  State<ServiceFormPage> createState() => _ServiceFormPageState();
}

class _ServiceFormPageState extends State<ServiceFormPage> {
  final _form = GlobalKey<FormState>();
  late final _s = widget.service;
  late final _name = TextEditingController(text: _s?.name);
  late final _description = TextEditingController(text: _s?.description);
  late final _price = TextEditingController(text: _s == null ? '' : moneyInput(_s.priceCents));
  late final _deposit = TextEditingController(text: _s?.depositCents == null ? '' : moneyInput(_s!.depositCents!));
  late int _duration = _s?.durationMinutes ?? 30;
  late int _before = _s?.bufferBeforeMinutes ?? 0;
  late int _after = _s?.bufferAfterMinutes ?? 0;
  late bool _public = _s?.isPublic ?? true;
  late bool _active = _s?.isActive ?? true;
  late final Set<String> _staffIds = {...(_s?.staffIds ?? widget.staff.map((s) => s.id))};
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _deposit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final service = Service(
      id: _s?.id ?? '',
      name: _name.text,
      description: _description.text,
      durationMinutes: _duration,
      priceCents: parseMoney(_price.text) ?? 0,
      depositCents: parseMoney(_deposit.text),
      bufferBeforeMinutes: _before,
      bufferAfterMinutes: _after,
      isPublic: _public,
      isActive: _active,
      sortOrder: _s?.sortOrder ?? widget.nextSortOrder,
    );
    try {
      await context.read<CatalogRepository>().saveService(context.business.id, service, id: _s?.id, staffIds: _staffIds.toList());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final l10n = context.l10n;
    if (!await confirmDialog(context, title: l10n.removeService, confirmLabel: l10n.removeService, destructive: true)) return;
    if (!mounted) return;
    try {
      await context.read<CatalogRepository>().removeService(_s!.id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final currency = context.business.currency;
    final money = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
    return Scaffold(
      appBar: AppBar(
        title: Text(_s == null ? l10n.addService : l10n.editService),
        actions: [
          if (_s != null)
            IconButton(tooltip: l10n.removeService, icon: const Icon(Icons.delete_outline, color: AppColors.error), onPressed: _remove),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: l10n.serviceName),
              validator: (v) => (v ?? '').trim().isEmpty ? l10n.required : null,
            ),
            const SizedBox(height: 16),
            TextFormField(controller: _description, decoration: InputDecoration(labelText: l10n.description), maxLines: 2, maxLength: 1000),
            const SizedBox(height: 8),
            DurationDropdown(label: l10n.duration, value: _duration, onChanged: (v) => setState(() => _duration = v)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _price,
                    decoration: InputDecoration(labelText: l10n.price, suffixText: currency, helperText: l10n.priceHint),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: money,
                    validator: (v) => parseMoney(v ?? '') == null ? l10n.errInvalidValue : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _deposit,
                    decoration: InputDecoration(labelText: '${l10n.deposit} (${l10n.optional})', suffixText: currency),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: money,
                    validator: (v) {
                      final deposit = parseMoney(v ?? '');
                      if (deposit == null) return l10n.errInvalidValue;
                      return deposit > (parseMoney(_price.text) ?? 0) ? l10n.errInvalidValue : null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DurationDropdown(
                    label: l10n.bufferBefore,
                    value: _before,
                    allowZero: true,
                    options: const [5, 10, 15, 20, 30, 45, 60],
                    onChanged: (v) => setState(() => _before = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DurationDropdown(
                    label: l10n.bufferAfter,
                    value: _after,
                    allowZero: true,
                    options: const [5, 10, 15, 20, 30, 45, 60],
                    onChanged: (v) => setState(() => _after = v),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.servicePublic),
              value: _public,
              onChanged: (v) => setState(() => _public = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.active),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 8),
            Text(l10n.whoPerforms, style: Theme.of(context).textTheme.titleSmall),
            for (final s in widget.staff)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.displayName),
                value: _staffIds.contains(s.id),
                onChanged: (v) => setState(() => v == true ? _staffIds.add(s.id) : _staffIds.remove(s.id)),
              ),
            const SizedBox(height: 24),
            AppButtons.primaryButton(context: context, text: l10n.save, isLoading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
