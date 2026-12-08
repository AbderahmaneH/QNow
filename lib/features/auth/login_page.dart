import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../data/repositories/auth_repository.dart';
import 'forgot_password_page.dart';
import 'signup_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.email});
  final String? email;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await context.read<AuthRepository>().signIn(email: _email.text, password: _password.text);
      // AuthGate takes over from here.
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Form(
          key: _form,
          child: AutofillGroup(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
              children: [
                Text(context.t('login_title'), style: QText.displayLarge),
                const SizedBox(height: 8),
                Text(context.t('login_subtitle'), style: QText.body.copyWith(color: QColors.inkSoft)),
                const SizedBox(height: 28),
                QTextField(
                  controller: _email,
                  label: context.t('email'),
                  prefixIcon: Icons.alternate_email_rounded,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  validator: Validators.email,
                ),
                const SizedBox(height: 14),
                PasswordField(
                  controller: _password,
                  label: context.t('password'),
                  validator: Validators.required,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ForgotPasswordPage(email: _email.text.trim())),
                    ),
                    child: Text(context.t('forgot_password'), style: QText.secondary.copyWith(color: QColors.ink)),
                  ),
                ),
                const SizedBox(height: 12),
                QButton(context.t('sign_in'), loading: _busy, onPressed: _submit),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(context.t('no_account'), style: QText.secondary),
                    TextButton(
                      onPressed: () =>
                          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SignupPage())),
                      child: Text(
                        context.t('create_account'),
                        style: QText.secondary.copyWith(color: QColors.ink, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
