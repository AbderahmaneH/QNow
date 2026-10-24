import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/common_widgets.dart';
import '../../core/errors.dart';
import '../../core/l10n.dart';
import '../../data/repositories/auth_repository.dart';
import '../widgets/feedback.dart';
import 'auth_form.dart';

/// Enter the 6-digit code from the signup email.
class VerifyCodePage extends StatefulWidget {
  const VerifyCodePage({super.key, required this.email});

  final String email;

  @override
  State<VerifyCodePage> createState() => _VerifyCodePageState();
}

class _VerifyCodePageState extends State<VerifyCodePage> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthRepository>().verifySignupCode(widget.email, _code.text);
      // Signed in: AuthGate moves on to onboarding.
    } catch (e) {
      if (mounted) setState(() => _error = describeError(e, context.l10n));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await context.read<AuthRepository>().resendSignupCode(widget.email);
      if (mounted) showSnack(context, context.l10n.codeSent);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AuthScaffold(
      title: l10n.verifyTitle,
      subtitle: l10n.verifyBody(widget.email),
      children: [
        Form(
          key: _form,
          child: TextFormField(
            controller: _code,
            autofocus: true,
            decoration: InputDecoration(labelText: l10n.code),
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            style: const TextStyle(fontSize: 24, letterSpacing: 8),
            textAlign: TextAlign.center,
            onChanged: (v) {
              if (v.length == 6) _verify();
            },
            validator: (v) => validateCode(v, l10n),
          ),
        ),
        const SizedBox(height: 24),
        ErrorText(_error),
        AppButtons.primaryButton(context: context, text: l10n.verify, isLoading: _busy, onPressed: _verify),
        const SizedBox(height: 12),
        TextButton(onPressed: _resend, child: Text(l10n.resendCode)),
      ],
    );
  }
}
