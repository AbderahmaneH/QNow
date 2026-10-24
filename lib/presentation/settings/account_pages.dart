import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/clock.dart';
import '../../core/common_widgets.dart';
import '../../core/formatters.dart';
import '../../core/l10n.dart';
import '../../data/models/billing.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/business_repository.dart';
import '../../data/repositories/catalog_repository.dart';
import '../home/home_shell.dart';
import '../widgets/feedback.dart';
import '../widgets/labels.dart';

/// Plan, status and this month's usage. Plan changes go through the platform
/// operator (no payment provider is connected yet).
class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  Subscription? _subscription;
  Usage _usage = const Usage();
  int _staffCount = 0;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final business = context.business;
    final repo = context.read<BusinessRepository>();
    final catalog = context.read<CatalogRepository>();
    final today = BusinessClock(business.timezone).today();
    try {
      final results = await Future.wait([
        repo.subscription(business.id),
        repo.usage(business.id, DateTime(today.year, today.month)),
        catalog.staff(business.id),
      ]);
      if (!mounted) return;
      setState(() {
        _subscription = results[0] as Subscription?;
        _usage = results[1] as Usage;
        _staffCount = (results[2] as List).length;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = Formats.of(context);
    final s = _subscription;
    String usage(int used, int? max) => max == null ? '$used · ${l10n.unlimited}' : l10n.usageOf(used, max);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsSubscription)),
      body: AsyncBody(
        loading: _loading,
        error: _error,
        onRetry: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (s != null)
              SectionCard(
                children: [
                  ListTile(title: Text(l10n.plan), trailing: Text(s.plan.name)),
                  ListTile(title: Text(l10n.statusConfirmed), trailing: Text(l10n.subscriptionStatus(s.status))),
                  if (s.trialEndsAt != null) ListTile(title: Text(l10n.trialEnds), trailing: Text(f.date(s.trialEndsAt!.toLocal()))),
                  if (s.currentPeriodEnd != null)
                    ListTile(title: Text(l10n.renewsOn), trailing: Text(f.date(s.currentPeriodEnd!.toLocal()))),
                ],
              ),
            const SizedBox(height: 16),
            SectionCard(
              title: l10n.thisMonth,
              children: [
                ListTile(title: Text(l10n.usageAppointments), trailing: Text(usage(_usage.appointments, s?.plan.maxAppointmentsPerMonth))),
                ListTile(title: Text(l10n.usageMessages), trailing: Text(usage(_usage.messages, s?.plan.maxMessagesPerMonth))),
                ListTile(title: Text(l10n.usageStaff), trailing: Text(usage(_staffCount, s?.plan.maxStaff))),
              ],
            ),
            const SizedBox(height: 16),
            Text(l10n.contactToUpgrade, style: TextStyle(color: Theme.of(context).hintColor)),
          ],
        ),
      ),
    );
  }
}

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _name = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    context.read<AuthRepository>().profile().then((p) {
      if (mounted) _name.text = p.fullName;
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final email = context.read<AuthRepository>().currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsAccount)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.signedInAs(email), style: TextStyle(color: Theme.of(context).hintColor)),
          const SizedBox(height: 16),
          TextField(controller: _name, decoration: InputDecoration(labelText: l10n.yourName)),
          const SizedBox(height: 24),
          AppButtons.primaryButton(
            context: context,
            text: l10n.save,
            isLoading: _busy,
            onPressed: () async {
              if (_name.text.trim().isEmpty) return;
              setState(() => _busy = true);
              try {
                await context.read<AuthRepository>().updateProfile(fullName: _name.text);
                if (context.mounted) showSnack(context, l10n.saved);
              } catch (e) {
                if (context.mounted) showError(context, e);
              } finally {
                if (mounted) setState(() => _busy = false);
              }
            },
          ),
        ],
      ),
    );
  }
}

class InfoPage extends StatelessWidget {
  const InfoPage({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [Text(body, style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5))],
      ),
    );
  }
}
