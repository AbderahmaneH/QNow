import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../core/common_widgets.dart';
import '../../core/errors.dart';
import '../../core/l10n.dart';
import '../../data/repositories/auth_repository.dart';
import 'auth_form.dart';
import 'reset_password_page.dart';
import 'sign_up_page.dart';
import 'verify_code_page.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _visible = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthRepository>();
    try {
      await auth.signIn(_email.text, _password.text);
      // AuthGate takes over once the session arrives.
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'email_not_confirmed') {
        await auth.resendSignupCode(_email.text).catchError((_) {});
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => VerifyCodePage(email: _email.text.trim())));
      } else {
        setState(() => _error = describeError(e, context.l10n));
      }
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e, context.l10n));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AuthScaffold(
      title: l10n.signIn,
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _email,
                  decoration: InputDecoration(labelText: l10n.email),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  validator: (v) => validateEmail(v, l10n),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  decoration: InputDecoration(
                    labelText: l10n.password,
                    suffixIcon: IconButton(
                      icon: Icon(_visible ? Icons.visibility : Icons.visibility_off),
                      onPressed: () => setState(() => _visible = !_visible),
                    ),
                  ),
                  obscureText: !_visible,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) => (v ?? '').isEmpty ? l10n.required : null,
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ResetPasswordPage(initialEmail: _email.text.trim())),
            ),
            child: Text(l10n.forgotPassword),
          ),
        ),
        const SizedBox(height: 8),
        ErrorText(_error),
        AppButtons.primaryButton(context: context, text: l10n.signIn, isLoading: _busy, onPressed: _submit),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SignUpPage())),
          child: Text(l10n.noAccount),
        ),
      ],
    );
  }
}
