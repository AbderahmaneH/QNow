import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/common_widgets.dart';
import '../../core/countries.dart';
import '../../core/errors.dart';
import '../../core/l10n.dart';
import '../../core/phone.dart';
import '../../data/models/business.dart';
import '../../data/models/catalog.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/business_repository.dart';
import '../../logic/auth_cubit.dart';
import '../../logic/session_cubit.dart';
import '../widgets/booking_link_card.dart';
import '../widgets/labels.dart';
import '../widgets/pickers.dart';
import '../widgets/time_inputs.dart';

/// Three quick steps: what kind of business, its details, its hours. Services
/// are pre-filled for the business type, so it can take bookings right away.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, this.canCancel = false});

  final bool canCancel;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _detailsForm = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();

  int _step = 0;
  BusinessType? _type;
  late CountryInfo _country;
  late String _timezone;
  late String _currency;
  late String _language;
  late List<WeeklyRange> _hours;
  bool _busy = false;
  String? _error;
  Business? _created;

  @override
  void initState() {
    super.initState();
    final deviceCountry = WidgetsBinding.instance.platformDispatcher.locale.countryCode;
    _setCountry(countryByCode(deviceCountry) ?? countries.first);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _language = Localizations.localeOf(context).languageCode;
  }

  void _setCountry(CountryInfo country) {
    _country = country;
    _timezone = country.timezone;
    _currency = country.currency;
    _hours = [
      for (final d in country.defaultOpenWeekdays) WeeklyRange(weekday: d, startMinutes: 9 * 60, endMinutes: 18 * 60),
    ];
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final l10n = context.l10n;
    if (_hours.any((h) => !h.isValid) || hasOverlaps(_hours)) {
      setState(() => _error = l10n.errOverlap);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final business = await context.read<BusinessRepository>().createBusiness(NewBusiness(
            name: _name.text,
            type: _type!,
            timezone: _timezone,
            currency: _currency,
            countryCode: _country.code,
            language: _language,
            phone: _phone.text.trim().isEmpty ? null : normalizePhone(_phone.text, countryCode: _country.code),
            city: _city.text.trim().isEmpty ? null : _city.text.trim(),
            addressLine: _address.text.trim().isEmpty ? null : _address.text.trim(),
            hours: _hours,
          ));
      if (mounted) setState(() => _created = business);
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e, l10n));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (_created != null) return _Done(business: _created!);

    final steps = [_typeStep, _detailsStep, _hoursStep];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.onboardingTitle),
        leading: _step > 0
            ? BackButton(onPressed: () => setState(() => _step--))
            : widget.canCancel
                ? CloseButton(onPressed: () => context.read<SessionCubit>().load())
                : null,
        actions: [
          if (!widget.canCancel)
            IconButton(
              tooltip: l10n.signOut,
              icon: const Icon(Icons.logout),
              onPressed: () => context.read<AuthCubit>().signOut(),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(value: (_step + 1) / steps.length),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: steps[_step](context),
          ),
        ),
      ),
    );
  }

  Widget _typeStep(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(l10n.onboardingStepType, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.4,
          children: [
            for (final type in BusinessType.values)
              Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(() {
                    _type = type;
                    _step = 1;
                  }),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(businessTypeIcon(type), size: 32, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(height: 8),
                      Text(l10n.businessType(type), textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _detailsStep(BuildContext context) {
    final l10n = context.l10n;
    return Form(
      key: _detailsForm,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(l10n.onboardingStepDetails, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          TextFormField(
            controller: _name,
            decoration: InputDecoration(labelText: l10n.businessName),
            textCapitalization: TextCapitalization.words,
            validator: (v) => (v ?? '').trim().length < 2 ? l10n.required : null,
          ),
          const SizedBox(height: 16),
          CountryDropdown(value: _country.code, onChanged: (c) => setState(() => _setCountry(c))),
          const SizedBox(height: 16),
          TextFormField(
            controller: _phone,
            decoration: InputDecoration(labelText: '${l10n.phone} (${l10n.optional})', hintText: l10n.phoneHint),
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            validator: (v) => (v ?? '').trim().isEmpty || normalizePhone(v!, countryCode: _country.code) != null
                ? null
                : l10n.invalidPhone,
          ),
          const SizedBox(height: 16),
          TextFormField(controller: _city, decoration: InputDecoration(labelText: l10n.city)),
          const SizedBox(height: 16),
          TextFormField(controller: _address, decoration: InputDecoration(labelText: '${l10n.address} (${l10n.optional})')),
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
          AppButtons.primaryButton(
            context: context,
            text: l10n.next,
            onPressed: () {
              if (_detailsForm.currentState!.validate()) setState(() => _step = 2);
            },
          ),
        ],
      ),
    );
  }

  Widget _hoursStep(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(l10n.onboardingStepHours, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        WeeklyRangesEditor(
          ranges: _hours,
          emptyLabel: l10n.closed,
          onChanged: (v) => setState(() => _hours = v),
        ),
        const SizedBox(height: 16),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        AppButtons.primaryButton(context: context, text: l10n.createBusiness, isLoading: _busy, onPressed: _create),
      ],
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.business});

  final Business business;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.check_circle, size: 64, color: Colors.green),
                  const SizedBox(height: 16),
                  Text(l10n.onboardingDoneTitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text(l10n.onboardingDoneBody, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  BookingLinkCard(business: business),
                  const SizedBox(height: 24),
                  AppButtons.primaryButton(
                    context: context,
                    text: l10n.goToDashboard,
                    onPressed: () => context.read<SessionCubit>().load(preferBusinessId: business.id),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
