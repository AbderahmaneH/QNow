import 'package:flutter/material.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/app_config.dart';
import 'core/clock.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final missing = AppConfig.missingRequired();
  if (missing.isNotEmpty) {
    runApp(MissingConfigApp(missing: missing));
    return;
  }

  initializeTimeZones();
  await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabaseAnonKey);

  void start() => runApp(BookingApp(client: Supabase.instance.client));

  if (AppConfig.sentryDsn.isEmpty) {
    start();
    return;
  }
  await SentryFlutter.init(
    (options) {
      options.dsn = AppConfig.sentryDsn;
      options.environment = AppConfig.environment;
      // Never send names, emails or phone numbers with crash reports.
      options.sendDefaultPii = false;
    },
    appRunner: start,
  );
}

/// Shown to developers who forgot --dart-define-from-file=env/app.env.
class MissingConfigApp extends StatelessWidget {
  const MissingConfigApp({super.key, required this.missing});

  final List<String> missing;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Missing build configuration: ${missing.join(', ')}.\n\n'
              'Copy env/app.env.example to env/app.env, fill it in, and run:\n'
              'flutter run --dart-define-from-file=env/app.env',
            ),
          ),
        ),
      ),
    );
  }
}
