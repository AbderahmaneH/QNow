import 'package:booking_app/data/models/catalog.dart';
import 'package:booking_app/l10n/gen/app_localizations.dart';
import 'package:booking_app/logic/locale_cubit.dart';
import 'package:booking_app/presentation/auth/welcome_page.dart';
import 'package:booking_app/presentation/widgets/time_inputs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

Widget app(Widget child, Locale locale) => BlocProvider(
      create: (_) => LocaleCubit(),
      child: MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: child,
      ),
    );

void main() {
  testWidgets('Arabic lays the app out right-to-left', (tester) async {
    await tester.pumpWidget(app(const WelcomePage(), const Locale('ar')));
    await tester.pumpAndSettle();

    expect(find.text('إنشاء حساب'), findsOneWidget);
    expect(Directionality.of(tester.element(find.byType(WelcomePage))), TextDirection.rtl);
  });

  testWidgets('French and English stay left-to-right', (tester) async {
    for (final code in ['fr', 'en']) {
      await tester.pumpWidget(app(const WelcomePage(), Locale(code)));
      await tester.pumpAndSettle();
      expect(Directionality.of(tester.element(find.byType(WelcomePage))), TextDirection.ltr, reason: code);
    }
    expect(find.text('Create account'), findsOneWidget);
  });

  testWidgets('weekdays follow the locale: Saturday first in Arabic, Monday first in French', (tester) async {
    late List<int> ar;
    late List<int> fr;
    await tester.pumpWidget(app(Builder(builder: (context) {
      ar = weekdaysInLocaleOrder(context);
      return const SizedBox();
    }), const Locale('ar')));
    await tester.pumpWidget(app(Builder(builder: (context) {
      fr = weekdaysInLocaleOrder(context);
      return const SizedBox();
    }), const Locale('fr')));
    expect(ar.first, 6);
    expect(fr.first, 1);
    expect(ar.toSet(), {0, 1, 2, 3, 4, 5, 6});
  });

  testWidgets('the hours editor adds a range on an empty day', (tester) async {
    var ranges = <WeeklyRange>[];
    await tester.pumpWidget(app(
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => SingleChildScrollView(
            child: WeeklyRangesEditor(
              ranges: ranges,
              emptyLabel: 'Closed',
              onChanged: (v) => setState(() => ranges = v),
            ),
          ),
        ),
      ),
      const Locale('en'),
    ));
    expect(find.text('Closed'), findsNWidgets(7));
    await tester.tap(find.byTooltip('Add hours').first);
    await tester.pump();
    expect(ranges, hasLength(1));
    expect(ranges.single.startMinutes, 9 * 60);
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('Closed'), findsNWidgets(6));
  });
}
