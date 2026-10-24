import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/common_widgets.dart';
import '../../core/errors.dart';
import '../../core/l10n.dart';
import '../../data/repositories/auth_repository.dart';
import 'auth_form.dart';

/// Two steps on one screen: ask for a code, then enter it with a new password.
class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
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
      if (!_codeSent) {
        await auth.sendPasswordResetCode(_email.text);
        if (mounted) setState(() => _codeSent = true);
      } else {
        // Signs in with the code and sets the password; AuthGate takes over.
        await auth.resetPassword(_email.text, _code.text, _password.text);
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
      title: l10n.resetTitle,
      subtitle: _codeSent ? l10n.verifyBody(_email.text.trim()) : l10n.resetBody,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _email,
                enabled: !_codeSent,
                decoration: InputDecoration(labelText: l10n.email),
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: (v) => validateEmail(v, l10n),
              ),
              if (_codeSent) ...[
                const SizedBox(height: 16),
                TextFormField(
                  controller: _code,
                  decoration: InputDecoration(labelText: l10n.code),
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                  validator: (v) => validateCode(v, l10n),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  decoration: InputDecoration(labelText: l10n.newPassword, helperText: l10n.passwordHint),
                  autofillHints: const [AutofillHints.newPassword],
                  validator: (v) => validatePassword(v, l10n),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        ErrorText(_error),
        AppButtons.primaryButton(
          context: context,
          text: _codeSent ? l10n.setPassword : l10n.sendCode,
          isLoading: _busy,
          onPressed: _submit,
        ),
      ],
    );
  }
}
