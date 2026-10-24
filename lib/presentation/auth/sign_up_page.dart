import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/common_widgets.dart';
import '../../core/errors.dart';
import '../../core/l10n.dart';
import '../../data/repositories/auth_repository.dart';
import 'auth_form.dart';
import 'sign_in_page.dart';
import 'verify_code_page.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _visible = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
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
    try {
      final needsCode = await context.read<AuthRepository>().signUp(
            fullName: _name.text,
            email: _email.text,
            password: _password.text,
            language: Localizations.localeOf(context).languageCode,
          );
      // Without email confirmation the user is signed in and AuthGate takes over.
      if (!mounted || !needsCode) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => VerifyCodePage(email: _email.text.trim())));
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
      title: l10n.signUp,
      subtitle: l10n.welcomeTitle,
      children: [
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: InputDecoration(labelText: l10n.fullName),
                  autofillHints: const [AutofillHints.name],
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) => (v ?? '').trim().length < 2 ? l10n.required : null,
                ),
                const SizedBox(height: 16),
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
                    helperText: l10n.passwordHint,
                    suffixIcon: IconButton(
                      icon: Icon(_visible ? Icons.visibility : Icons.visibility_off),
                      onPressed: () => setState(() => _visible = !_visible),
                    ),
                  ),
                  obscureText: !_visible,
                  autofillHints: const [AutofillHints.newPassword],
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) => validatePassword(v, l10n),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        ErrorText(_error),
        AppButtons.primaryButton(context: context, text: l10n.signUp, isLoading: _busy, onPressed: _submit),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SignInPage())),
          child: Text(l10n.haveAccount),
        ),
      ],
    );
  }
}
