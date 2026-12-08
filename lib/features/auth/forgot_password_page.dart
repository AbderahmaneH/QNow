import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../data/repositories/auth_repository.dart';

/// Two steps: email -> 6-digit code + new password. Uses Supabase's recovery
/// OTP, so it works without deep links.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.email});
  final String? email;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailForm = GlobalKey<FormState>();
  final _resetForm = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_email, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    if (!_emailForm.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<AuthRepository>().sendResetCode(_email.text);
      if (!mounted) return;
      setState(() => _codeSent = true);
      showToast(context, context.t('reset_code_sent'), icon: Icons.mark_email_read_outlined);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (!_resetForm.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<AuthRepository>().resetWithCode(
        email: _email.text,
        code: _code.text,
        newPassword: _password.text,
      );
      if (!mounted) return;
      showToast(context, context.t('password_updated'));
      // Verifying the code signs the user in; AuthGate routes to the home.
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
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          children: [
            Text(context.t('reset_title'), style: QText.displayLarge),
            const SizedBox(height: 8),
            Text(
              context.t(_codeSent ? 'reset_code_body' : 'reset_body', {'email': _email.text.trim()}),
              style: QText.body.copyWith(color: QColors.inkSoft),
            ),
            const SizedBox(height: 28),
            Form(
              key: _emailForm,
              child: QTextField(
                controller: _email,
                label: context.t('email'),
                enabled: !_codeSent,
                prefixIcon: Icons.alternate_email_rounded,
                keyboardType: TextInputType.emailAddress,
                validator: Validators.email,
              ),
            ),
            if (!_codeSent) ...[
              const SizedBox(height: 20),
              QButton(context.t('send_code'), loading: _busy, onPressed: _send),
            ] else
              Form(
                key: _resetForm,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 14),
                    QTextField(
                      controller: _code,
                      label: context.t('reset_code'),
                      prefixIcon: Icons.pin_outlined,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                      validator: Validators.otp,
                      autofillHints: const [AutofillHints.oneTimeCode],
                    ),
                    const SizedBox(height: 14),
                    PasswordField(
                      controller: _password,
                      label: context.t('new_password'),
                      newPassword: true,
                      validator: Validators.password,
                    ),
                    const SizedBox(height: 14),
                    PasswordField(
                      controller: _confirm,
                      label: context.t('confirm_password'),
                      newPassword: true,
                      validator: Validators.confirm(() => _password.text),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _reset(),
                    ),
                    const SizedBox(height: 20),
                    QButton(context.t('reset_password'), loading: _busy, onPressed: _reset),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _busy ? null : _send,
                      child: Text(context.t('resend_code'), style: QText.secondary.copyWith(color: QColors.ink)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
