import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../session/locale_cubit.dart';
import 'login_page.dart';
import 'signup_page.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final steps = [
      (Icons.map_outlined, 'welcome_step1_title', 'welcome_step1_body'),
      (Icons.hourglass_bottom_rounded, 'welcome_step2_title', 'welcome_step2_body'),
      (Icons.notifications_active_outlined, 'welcome_step3_title', 'welcome_step3_body'),
    ];
    return Scaffold(
      body: Stack(
        children: [
          // Soft teal glow, as on the case-study page.
          PositionedDirectional(
            top: -120,
            end: -140,
            child: IgnorePointer(
              child: Container(
                width: 380,
                height: 380,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Color(0x553DBDB1), Color(0x003DBDB1)]),
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, c) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: c.maxHeight - 44),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: QColors.ink,
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: const [
                                BoxShadow(color: Color(0x26000000), blurRadius: 24, offset: Offset(0, 10)),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.asset('assets/images/qnow_logo.png', fit: BoxFit.cover),
                          ),
                          const SizedBox(height: 28),
                          Row(
                            children: [
                              Container(width: 28, height: 1.5, color: QColors.teal),
                              const SizedBox(width: 10),
                              Text(
                                context.lang == 'ar'
                                    ? context.t('welcome_kicker')
                                    : context.t('welcome_kicker').toUpperCase(),
                                style: QText.label.copyWith(color: QColors.tealDeep),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Wordmark(size: 68),
                          const SizedBox(height: 6),
                          Text(
                            context.t('tagline'),
                            style: TextStyle(
                              fontFamily: context.lang == 'ar' ? QFonts.arabic : QFonts.displayItalic,
                              fontFamilyFallback: QFonts.fallback,
                              fontStyle: context.lang == 'ar' ? FontStyle.normal : FontStyle.italic,
                              fontSize: 24,
                              height: 1.25,
                              color: QColors.ink,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(context.t('welcome_body'), style: QText.body.copyWith(color: QColors.inkSoft)),
                          const SizedBox(height: 26),
                          for (final (i, s) in steps.indexed) ...[
                            _Step(number: i + 1, icon: s.$1, title: context.t(s.$2), body: context.t(s.$3)),
                            if (i < steps.length - 1) const SizedBox(height: 10),
                          ],
                          const Spacer(),
                          const SizedBox(height: 28),
                          QButton(
                            context.t('create_account'),
                            onPressed: () =>
                                Navigator.push(context, MaterialPageRoute(builder: (_) => const SignupPage())),
                          ),
                          const SizedBox(height: 10),
                          QButton.secondary(
                            context.t('have_account'),
                            onPressed: () =>
                                Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage())),
                          ),
                          const SizedBox(height: 18),
                          LanguageStrip(
                            current: context.lang,
                            onSelected: (code) => context.read<LocaleCubit>().set(code),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.icon, required this.title, required this.body});
  final int number;
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('0$number', style: QText.label.copyWith(color: QColors.teal, letterSpacing: 1)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: QText.bodyStrong),
              const SizedBox(height: 2),
              Text(body, style: QText.secondary),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Icon(icon, size: 20, color: QColors.inkSoft),
      ],
    );
  }
}
