import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/common_widgets.dart';
import 'core/errors.dart';
import 'core/l10n.dart';
import 'core/theme.dart';
import 'data/repositories/appointment_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/business_repository.dart';
import 'data/repositories/catalog_repository.dart';
import 'data/repositories/customer_repository.dart';
import 'data/repositories/device_repository.dart';
import 'logic/auth_cubit.dart';
import 'logic/locale_cubit.dart';
import 'logic/session_cubit.dart';
import 'presentation/auth/welcome_page.dart';
import 'presentation/home/home_shell.dart';
import 'presentation/onboarding/onboarding_page.dart';
import 'services/push_service.dart';

final navigatorKey = GlobalKey<NavigatorState>();
final messengerKey = GlobalKey<ScaffoldMessengerState>();

class BookingApp extends StatelessWidget {
  const BookingApp({super.key, required this.client});

  final SupabaseClient client;

  @override
  Widget build(BuildContext context) {
    final auth = AuthRepository(client);
    final businesses = BusinessRepository(client);
    final devices = DeviceRepository(client);
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: auth),
        RepositoryProvider.value(value: businesses),
        RepositoryProvider(create: (_) => CatalogRepository(client)),
        RepositoryProvider(create: (_) => CustomerRepository(client)),
        RepositoryProvider(create: (_) => AppointmentRepository(client)),
        RepositoryProvider.value(value: devices),
        RepositoryProvider(create: (_) => PushService(devices)),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => AuthCubit(auth)),
          BlocProvider(create: (_) => LocaleCubit()),
          BlocProvider(create: (_) => SessionCubit(businesses, auth)),
        ],
        child: BlocBuilder<LocaleCubit, Locale?>(
          builder: (context, locale) => MaterialApp(
            navigatorKey: navigatorKey,
            scaffoldMessengerKey: messengerKey,
            debugShowCheckedModeBanner: false,
            onGenerateTitle: (context) => context.l10n.appTitle,
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: const AuthGate(),
          ),
        ),
      ),
    );
  }
}

/// Signed out -> welcome; signed in -> the session (onboarding or home).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthCubit, AuthStatus>(
      listenWhen: (previous, current) => previous.runtimeType != current.runtimeType,
      listener: (context, status) async {
        // Whatever auth screens were open, start from the root again.
        navigatorKey.currentState?.popUntil((route) => route.isFirst);
        if (status is SignedIn) {
          await _onSignedIn(context);
        } else if (status is SignedOut) {
          context.read<SessionCubit>().reset();
          context.read<LocaleCubit>().setLanguage(null);
        }
      },
      builder: (context, status) => switch (status) {
        AuthUnknown() => const SplashPage(),
        SignedOut() => const WelcomePage(),
        SignedIn() => const SessionGate(),
      },
    );
  }

  Future<void> _onSignedIn(BuildContext context) async {
    final session = context.read<SessionCubit>();
    final locale = context.read<LocaleCubit>();
    final auth = context.read<AuthRepository>();
    final push = context.read<PushService>();
    session.load();
    try {
      locale.setLanguage((await auth.profile()).language);
    } catch (_) {
      // Keep the phone language if the profile cannot be read right now.
    }
    push.start(onForegroundMessage: (title, body) {
      messengerKey.currentState?.showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(body.isEmpty ? title : '$title\n$body'),
      ));
    });
  }
}

class SessionGate extends StatelessWidget {
  const SessionGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SessionCubit, SessionState>(
      builder: (context, state) => switch (state) {
        SessionLoading() => const SplashPage(),
        SessionNeedsBusiness(:final canCancel) => OnboardingPage(canCancel: canCancel),
        SessionReady() => HomeShell(key: ValueKey(state.business.id), membership: state.current),
        SessionFailure(:final error) => Scaffold(
            body: SafeArea(
              child: AppStates.errorState(
                message: describeError(error, context.l10n),
                onRetry: () => context.read<SessionCubit>().load(),
                context: context,
              ),
            ),
          ),
      },
    );
  }
}

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
