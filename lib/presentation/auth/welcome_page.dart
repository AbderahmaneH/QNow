import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/common_widgets.dart';
import '../../core/l10n.dart';
import '../../logic/locale_cubit.dart';
import 'sign_in_page.dart';
import 'sign_up_page.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(actions: const [LanguageMenu()]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LogoHeader(title: l10n.appTitle, subtitle: l10n.welcomeTitle, icon: Icons.event_available),
                  const SizedBox(height: 12),
                  Text(l10n.welcomeSubtitle, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor)),
                  const SizedBox(height: 40),
                  AppButtons.primaryButton(
                    context: context,
                    text: l10n.signUp,
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignUpPage())),
                  ),
                  const SizedBox(height: 12),
                  AppButtons.secondaryButton(
                    context: context,
                    text: l10n.signIn,
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignInPage())),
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

/// Language switch before sign-in (afterwards it lives in Settings).
class LanguageMenu extends StatelessWidget {
  const LanguageMenu({super.key});

  static const names = {'en': 'English', 'fr': 'Français', 'ar': 'العربية'};

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.language),
      tooltip: context.l10n.settingsLanguage,
      onSelected: (code) => context.read<LocaleCubit>().setLanguage(code),
      itemBuilder: (_) => [
        for (final entry in names.entries) PopupMenuItem(value: entry.key, child: Text(entry.value)),
      ],
    );
  }
}
