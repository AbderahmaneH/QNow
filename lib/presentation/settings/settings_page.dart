import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_colors.dart';
import '../../core/l10n.dart';
import '../../data/models/business.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/business_repository.dart';
import '../../logic/auth_cubit.dart';
import '../../logic/locale_cubit.dart';
import '../../logic/session_cubit.dart';
import '../../services/push_service.dart';
import '../widgets/booking_link_card.dart';
import '../widgets/feedback.dart';
import '../widgets/pickers.dart';
import 'account_pages.dart';
import 'booking_settings_pages.dart';
import 'business_profile_page.dart';
import 'hours_pages.dart';
import 'services_pages.dart';
import 'team_pages.dart';

/// Saves business settings and tells the rest of the app about the change.
Future<bool> saveBusiness(BuildContext context, Business updated) async {
  try {
    final saved = await context.read<BusinessRepository>().update(updated);
    if (!context.mounted) return false;
    context.read<SessionCubit>().businessUpdated(saved);
    showSnack(context, context.l10n.saved);
    return true;
  } catch (e) {
    if (context.mounted) showError(context, e);
    return false;
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = context.watch<SessionCubit>().state;
    if (state is! SessionReady) return const SizedBox.shrink();
    final business = state.business;
    final owner = state.current.isOwner;

    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabSettings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (owner) ...[
            SectionCard(
              title: business.name,
              children: [
                _Item(Icons.storefront_outlined, l10n.settingsBusiness, () => open(const BusinessProfilePage())),
                _Item(Icons.public, l10n.settingsBookingRules, () => open(const BookingRulesPage())),
                _Item(Icons.notifications_active_outlined, l10n.settingsReminders, () => open(const RemindersPage())),
                _Item(Icons.schedule, l10n.settingsHours, () => open(const OpeningHoursPage())),
                _Item(Icons.event_busy_outlined, l10n.settingsClosures, () => open(const ClosuresPage())),
                _Item(Icons.design_services_outlined, l10n.settingsServices, () => open(const ServicesPage())),
                _Item(Icons.groups_outlined, l10n.settingsTeam, () => open(const TeamPage())),
                _Item(Icons.workspace_premium_outlined, l10n.settingsSubscription, () => open(const SubscriptionPage())),
              ],
            ),
            const SizedBox(height: 16),
            BookingLinkCard(business: business),
            const SizedBox(height: 16),
          ],
          SectionCard(
            children: [
              ListTile(
                leading: const Icon(Icons.language),
                title: Text(l10n.settingsLanguage),
                trailing: Text(LanguageDropdown.names[Localizations.localeOf(context).languageCode] ?? ''),
                onTap: () => _pickLanguage(context),
              ),
              if (state.memberships.length > 1)
                _Item(Icons.swap_horiz, l10n.switchBusiness, () => _pickBusiness(context, state)),
              if (owner) _Item(Icons.add_business_outlined, l10n.addBusiness, () => context.read<SessionCubit>().startNewBusiness()),
              _Item(Icons.person_outline, l10n.settingsAccount, () => open(const AccountPage())),
            ],
          ),
          const SizedBox(height: 16),
          SectionCard(
            children: [
              _Item(Icons.info_outline, l10n.settingsAbout, () => open(InfoPage(title: l10n.settingsAbout, body: l10n.aboutBody))),
              _Item(Icons.help_outline, l10n.settingsHelp, () => open(InfoPage(title: l10n.settingsHelp, body: l10n.helpBody))),
              _Item(Icons.privacy_tip_outlined, l10n.settingsPrivacy,
                  () => open(InfoPage(title: l10n.settingsPrivacy, body: l10n.privacyBody))),
              _Item(Icons.description_outlined, l10n.settingsTerms, () => open(InfoPage(title: l10n.settingsTerms, body: l10n.termsBody))),
            ],
          ),
          const SizedBox(height: 16),
          SectionCard(
            children: [
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.error),
                title: Text(l10n.signOut, style: const TextStyle(color: AppColors.error)),
                onTap: () async {
                  await context.read<PushService>().stop();
                  if (context.mounted) await context.read<AuthCubit>().signOut();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickLanguage(BuildContext context) async {
    final code = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final e in LanguageDropdown.names.entries)
              ListTile(title: Text(e.value), onTap: () => Navigator.pop(context, e.key)),
          ],
        ),
      ),
    );
    if (code == null || !context.mounted) return;
    context.read<LocaleCubit>().setLanguage(code);
    // Remember it on the account so it follows the user to other devices.
    context.read<AuthRepository>().updateProfile(language: code).catchError((_) {});
  }

  Future<void> _pickBusiness(BuildContext context, SessionReady state) async {
    final id = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in state.memberships)
              ListTile(
                title: Text(m.business.name),
                trailing: m.business.id == state.business.id ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, m.business.id),
              ),
          ],
        ),
      ),
    );
    if (id != null && context.mounted) context.read<SessionCubit>().select(id);
  }
}

class _Item extends StatelessWidget {
  const _Item(this.icon, this.title, this.onTap);

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );
}
