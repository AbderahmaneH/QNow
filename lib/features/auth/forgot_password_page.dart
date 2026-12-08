import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../data/repositories/auth_repository.dart';
import '../session/session_cubit.dart';

/// Asks for the account email and sends a reset link. The link opens QNow on
/// this phone, where [NewPasswordPage] takes over.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.email});
  final String? email;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  bool _sent = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await context.read<AuthRepository>().sendResetLink(_email.text);
      if (mounted) setState(() => _sent = true);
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
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
            children: [
              Text(context.t('reset_title'), style: QText.displayLarge),
              const SizedBox(height: 8),
              Text(context.t('reset_body'), style: QText.body.copyWith(color: QColors.inkSoft)),
              const SizedBox(height: 28),
              QTextField(
                controller: _email,
                label: context.t('email'),
                enabled: !_sent,
                prefixIcon: Icons.alternate_email_rounded,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                validator: Validators.email,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _send(),
              ),
              const SizedBox(height: 20),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _sent
                    ? QCard(
                        key: const ValueKey('sent'),
                        color: QColors.tealSoft,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.mark_email_read_outlined, color: QColors.tealDeep),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(context.t('reset_link_sent'), style: QText.bodyStrong),
                                  const SizedBox(height: 4),
                                  Text(
                                    context.t('reset_link_body', {'email': _email.text.trim()}),
                                    style: QText.secondary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    : QButton(key: const ValueKey('send'), context.t('send_link'), loading: _busy, onPressed: _send),
              ),
              if (_sent) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _busy ? null : _send,
                  child: Text(context.t('resend_link'), style: QText.secondary.copyWith(color: QColors.ink)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown when a reset link opened the app: choose the new password.
class NewPasswordPage extends StatefulWidget {
  const NewPasswordPage({super.key});

  @override
  State<NewPasswordPage> createState() => _NewPasswordPageState();
}

class _NewPasswordPageState extends State<NewPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<SessionCubit>().finishRecovery(_password.text);
      if (mounted) showToast(context, context.t('password_updated'));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: () => context.read<SessionCubit>().signOut(),
            child: Text(context.t('cancel'), style: QText.secondary.copyWith(color: QColors.ink)),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
            children: [
              Text(context.t('new_password_title'), style: QText.displayLarge),
              const SizedBox(height: 8),
              Text(context.t('new_password_body'), style: QText.body.copyWith(color: QColors.inkSoft)),
              const SizedBox(height: 28),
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
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 22),
              QButton(context.t('reset_password'), loading: _busy, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
