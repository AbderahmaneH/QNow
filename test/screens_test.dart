// Renders the main screens with demo data and the real fonts into
// test/goldens/*.png, so the design can be reviewed without a phone:
//   flutter test test/screens_test.dart --update-goldens
@Tags(['screens'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qnow/core/l10n/l10n.dart';
import 'package:qnow/core/theme/theme.dart';
import 'package:qnow/data/repositories/auth_repository.dart';
import 'package:qnow/features/account/account_page.dart';
import 'package:qnow/features/auth/welcome_page.dart';
import 'package:qnow/features/business/business_cubit.dart';
import 'package:qnow/features/business/business_home_page.dart';
import 'package:qnow/features/business/queue_detail_cubit.dart';
import 'package:qnow/features/business/queue_detail_page.dart';
import 'package:qnow/features/customer/customer_cubit.dart';
import 'package:qnow/features/customer/customer_home_page.dart';
import 'package:qnow/features/location/map_picker_page.dart' show mapTilesEnabled;
import 'package:qnow/features/session/locale_cubit.dart';
import 'package:qnow/features/session/session_cubit.dart';
import 'package:qnow/services/location_service.dart';
import 'package:qnow/services/push_service.dart';

import 'support/fakes.dart';

Future<void> _loadFonts() async {
  final families = <String, List<String>>{
    'Fraunces': ['Fraunces-400', 'Fraunces-500', 'Fraunces-600'],
    'FrauncesItalic': ['Fraunces-Italic-400'],
    'Geist': ['Geist-400', 'Geist-500', 'Geist-600', 'Geist-700'],
    'GeistMono': ['GeistMono-400', 'GeistMono-500'],
    'IBMPlexSansArabic': [
      'IBMPlexSansArabic-Regular',
      'IBMPlexSansArabic-Medium',
      'IBMPlexSansArabic-SemiBold',
      'IBMPlexSansArabic-Bold',
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final f in e.value) {
      loader.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
    }
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
    }
  }
}

class _TestSession extends SessionCubit {
  _TestSession(SessionState s)
    : super(
        auth: FakeAuthRepository(),
        notifications: FakeNotificationRepository(),
        push: PushService(),
        currentLanguage: () => 'en',
      ) {
    emit(s);
  }
}

Future<void> _shot(
  WidgetTester tester,
  String name,
  Widget screen, {
  String lang = 'en',
  SessionState? session,
  LocationService? location,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>.value(value: FakeAuthRepository()),
        RepositoryProvider<LocationService>.value(value: location ?? FakeLocationService()),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => LocaleCubit(null)..set(lang)),
          BlocProvider<SessionCubit>(
            create: (_) =>
                _TestSession(session ?? const SessionState(status: SessionStatus.signedIn, profile: Demo.customer)),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildQTheme(),
          locale: Locale(lang),
          supportedLocales: L10n.supported,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: screen,
        ),
      ),
    ),
  );
  // Asset images decode outside the fake clock.
  // (A load left pending by an earlier test's fake clock would never finish: start clean.)
  imageCache
    ..clear()
    ..clearLiveImages();
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e).timeout(const Duration(seconds: 5), onTimeout: () {});
    }
  });
  // Let futures resolve and entrance animations finish.
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

Future<CustomerCubit> _customer({bool called = false, bool empty = false}) async {
  final c = CustomerCubit(
    repo: FakeCustomerRepository(called: called, empty: empty),
    location: FakeLocationService(),
    userId: 'u1',
  );
  await c.locate(silent: true);
  await Future.wait([c.refreshEntries(silent: true), c.refreshBrowse(silent: true)]);
  return c;
}

void main() {
  setUpAll(() async {
    mapTilesEnabled = false;
    await _loadFonts();
  });

  // Map tiles are network images; tests have no network.
  setUp(() {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.exceptionAsString();
      if (text.contains('HTTP') ||
          text.contains('NetworkImage') ||
          text.contains('tile') ||
          text.contains('ClientException')) {
        return;
      }
      previous?.call(details);
    };
    addTearDown(() => FlutterError.onError = previous);
  });

  testWidgets('welcome', (tester) async {
    await _shot(tester, 'welcome', const WelcomePage(), session: const SessionState(status: SessionStatus.signedOut));
  });

  testWidgets('customer joined', (tester) async {
    final cubit = await tester.runAsync(() => _customer(called: true));
    await _shot(
      tester,
      'customer_joined',
      BlocProvider.value(value: cubit!, child: const CustomerHomeView(initialTab: 1)),
    );
    await tester.runAsync(cubit.close);
  });

  testWidgets('customer joined (Arabic)', (tester) async {
    final cubit = await tester.runAsync(() => _customer());
    await _shot(
      tester,
      'customer_joined_ar',
      BlocProvider.value(value: cubit!, child: const CustomerHomeView(initialTab: 1)),
      lang: 'ar',
    );
    await tester.runAsync(cubit.close);
  });

  testWidgets('customer available', (tester) async {
    final cubit = await tester.runAsync(() => _customer());
    await _shot(
      tester,
      'customer_available',
      BlocProvider.value(value: cubit!, child: const CustomerHomeView(initialTab: 0)),
      lang: 'fr',
    );
    await tester.runAsync(cubit.close);
  });

  testWidgets('customer empty', (tester) async {
    final cubit = await tester.runAsync(() => _customer(empty: true));
    await _shot(
      tester,
      'customer_empty',
      BlocProvider.value(value: cubit!, child: const CustomerHomeView(initialTab: 1)),
    );
    await tester.runAsync(cubit.close);
  });

  testWidgets('business home', (tester) async {
    final cubit = BusinessCubit(repo: FakeBusinessRepository(), businessId: 'b1');
    await tester.runAsync(cubit.refresh);
    await _shot(
      tester,
      'business_home',
      BlocProvider.value(
        value: cubit,
        child: const BusinessHomeView(business: Demo.business),
      ),
      session: const SessionState(status: SessionStatus.signedIn, profile: Demo.owner, business: Demo.business),
    );
    await tester.runAsync(cubit.close);
  });

  testWidgets('business queue', (tester) async {
    final biz = BusinessCubit(repo: FakeBusinessRepository(), businessId: 'b1');
    final detail = QueueDetailCubit(repo: FakeBusinessRepository(), queueId: 'q1');
    await tester.runAsync(detail.refresh);
    await _shot(
      tester,
      'business_queue',
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: biz),
          BlocProvider.value(value: detail),
        ],
        child: const QueueDetailView(business: Demo.business),
      ),
      session: const SessionState(status: SessionStatus.signedIn, profile: Demo.owner, business: Demo.business),
    );
    await tester.runAsync(detail.close);
    await tester.runAsync(biz.close);
  });

  testWidgets('account', (tester) async {
    await _shot(tester, 'account', const AccountPage());
  });
}
