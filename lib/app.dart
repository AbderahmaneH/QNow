import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/l10n/l10n.dart';
import 'core/theme/colors.dart';
import 'core/theme/theme.dart';
import 'core/theme/typography.dart';
import 'core/widgets/widgets.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/business_repository.dart';
import 'data/repositories/customer_repository.dart';
import 'data/repositories/notification_repository.dart';
import 'features/auth/forgot_password_page.dart';
import 'features/auth/welcome_page.dart';
import 'features/business/business_home_page.dart';
import 'features/business/business_setup_page.dart';
import 'features/customer/customer_home_page.dart';
import 'features/notifications/notifications_cubit.dart';
import 'features/session/locale_cubit.dart';
import 'features/session/session_cubit.dart';
import 'services/location_service.dart';
import 'services/push_service.dart';

class QNowApp extends StatelessWidget {
  const QNowApp({super.key, required this.client, required this.prefs, required this.push});

  final SupabaseClient client;
  final SharedPreferences? prefs;
  final PushService push;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider(create: (_) => AuthRepository(client)),
        RepositoryProvider(create: (_) => CustomerRepository(client)),
        RepositoryProvider(create: (_) => BusinessRepository(client)),
        RepositoryProvider(create: (_) => NotificationRepository(client)),
        RepositoryProvider(create: (_) => LocationService()),
        RepositoryProvider.value(value: push),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => LocaleCubit(prefs)),
          BlocProvider(
            create: (ctx) => SessionCubit(
              auth: ctx.read<AuthRepository>(),
              notifications: ctx.read<NotificationRepository>(),
              push: push,
              currentLanguage: () => ctx.read<LocaleCubit>().state.languageCode,
            )..start(),
          ),
        ],
        child: const QNowMaterialApp(home: AuthGate()),
      ),
    );
  }
}

/// MaterialApp with the QNow theme and the selected language.
class QNowMaterialApp extends StatelessWidget {
  const QNowMaterialApp({super.key, required this.home});
  final Widget home;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LocaleCubit, Locale>(
      listener: (context, locale) {
        try {
          context.read<SessionCubit>().syncLanguage(locale.languageCode);
        } catch (_) {
          /* no session (previews and tests) */
        }
      },
      builder: (context, locale) => MaterialApp(
        title: 'QNow',
        debugShowCheckedModeBanner: false,
        theme: buildQTheme(),
        locale: locale,
        supportedLocales: L10n.supported,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: home,
      ),
    );
  }
}

/// Routes between welcome, setup and the two homes as the session changes.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SessionCubit, SessionState>(
      listenWhen: (a, b) => a.status != b.status,
      listener: (context, state) {
        // Drop login/sign-up/account pages pushed on top of the gate.
        Navigator.of(context).popUntil((r) => r.isFirst);
      },
      builder: (context, state) {
        switch (state.status) {
          case SessionStatus.loading:
            return const _Splash();
          case SessionStatus.signedOut:
            return const WelcomePage();
          case SessionStatus.recovery:
            return const NewPasswordPage();
          case SessionStatus.failed:
            return _SessionError(state: state);
          case SessionStatus.needsBusiness:
            return const BusinessSetupPage(firstTime: true);
          case SessionStatus.signedIn:
            final profile = state.profile!;
            return BlocProvider(
              key: ValueKey(profile.id),
              create: (ctx) => NotificationsCubit(
                repo: ctx.read<NotificationRepository>(),
                push: ctx.read<PushService>(),
                userId: profile.id,
              )..start(),
              child: profile.isBusiness ? BusinessHomePage(business: state.business!) : const CustomerHomePage(),
            );
        }
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wordmark(size: 52),
          SizedBox(height: 28),
          SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2)),
        ],
      ),
    ),
  );
}

class _SessionError extends StatelessWidget {
  const _SessionError({required this.state});
  final SessionState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SessionCubit>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: EmptyState(
            icon: Icons.cloud_off_rounded,
            title: context.t('session_error_title'),
            message: context.t(state.error?.l10nKey ?? 'err_unknown'),
            action: Column(
              children: [
                QButton(context.t('retry'), onPressed: cubit.retry, expand: false),
                const SizedBox(height: 8),
                TextButton(onPressed: cubit.signOut, child: Text(context.t('sign_out'))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown when the app was built without SUPABASE_URL / SUPABASE_ANON_KEY.
class ConfigMissingApp extends StatelessWidget {
  const ConfigMissingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildQTheme(),
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Wordmark(size: 48),
                const SizedBox(height: 24),
                const Text('Supabase is not configured', style: QText.title),
                const SizedBox(height: 10),
                Text(
                  'Copy env/qnow.env.example to env/qnow.env, fill in your project URL and '
                  'publishable key, then run:\n\nflutter run --dart-define-from-file=env/qnow.env',
                  style: QText.body.copyWith(color: QColors.inkSoft),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
