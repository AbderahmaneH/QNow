import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/models.dart';
import '../../data/repositories/auth_repository.dart';
import '../account/info_pages.dart';
import '../business/business_fields.dart';
import 'login_page.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key, this.business = false});
  final bool business;

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _business = BusinessDraft();
  late bool _isBusiness = widget.business;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_isBusiness && _business.latitude == null) {
      final go = await confirmAction(
        context,
        title: context.t('no_location_title'),
        message: context.t('no_location_body'),
        confirmLabel: context.t('continue_anyway'),
      );
      if (!go || !mounted) return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final signedIn = await context.read<AuthRepository>().signUp(
        email: _email.text,
        password: _password.text,
        fullName: _name.text,
        role: _isBusiness ? UserRole.business : UserRole.customer,
        locale: context.lang,
        phone: _phone.text,
        business: _isBusiness ? _business : null,
      );
      if (!mounted) return;
      if (!signedIn) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(ctx.t('confirm_email_title')),
            content: Text(ctx.t('confirm_email_body', {'email': _email.text.trim()})),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.t('ok')))],
          ),
        );
        if (!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => LoginPage(email: _email.text.trim())));
      }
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
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
              children: [
                Text(context.t('signup_title'), style: QText.displayLarge),
                const SizedBox(height: 8),
                Text(
                  context.t(_isBusiness ? 'signup_subtitle_business' : 'signup_subtitle_customer'),
                  style: QText.body.copyWith(color: QColors.inkSoft),
                ),
                const SizedBox(height: 22),
                PillTabs(
                  labels: [context.t('role_customer'), context.t('role_business')],
                  index: _isBusiness ? 1 : 0,
                  onChanged: (i) => setState(() => _isBusiness = i == 1),
                ),
                const SizedBox(height: 24),
                SectionLabel(context.t('about_you')),
                const SizedBox(height: 12),
                QTextField(
                  controller: _name,
                  label: context.t('full_name'),
                  prefixIcon: Icons.person_outline_rounded,
                  autofillHints: const [AutofillHints.name],
                  textCapitalization: TextCapitalization.words,
                  validator: Validators.name,
                ),
                const SizedBox(height: 12),
                QTextField(
                  controller: _email,
                  label: context.t('email'),
                  prefixIcon: Icons.alternate_email_rounded,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  validator: Validators.email,
                ),
                const SizedBox(height: 12),
                QTextField(
                  controller: _phone,
                  label: context.t(_isBusiness ? 'phone' : 'phone_optional'),
                  hint: '05 50 12 34 56',
                  prefixIcon: Icons.call_outlined,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  validator: (v) => Validators.phone(v, required: _isBusiness),
                ),
                const SizedBox(height: 12),
                PasswordField(
                  controller: _password,
                  label: context.t('password'),
                  newPassword: true,
                  validator: Validators.password,
                ),
                const SizedBox(height: 12),
                PasswordField(
                  controller: _confirm,
                  label: context.t('confirm_password'),
                  newPassword: true,
                  validator: Validators.confirm(() => _password.text),
                  textInputAction: _isBusiness ? TextInputAction.next : TextInputAction.done,
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: _isBusiness
                      ? Padding(
                          padding: const EdgeInsets.only(top: 28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SectionLabel(context.t('your_business')),
                              const SizedBox(height: 12),
                              BusinessFields(draft: _business),
                            ],
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
                const SizedBox(height: 26),
                QButton(context.t('create_account'), loading: _busy, onPressed: _submit),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    Text(context.t('signup_terms_prefix'), style: QText.caption),
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const InfoPage(kind: InfoKind.terms)),
                      ),
                      child: Text(
                        context.t('terms'),
                        style: QText.caption.copyWith(color: QColors.ink, decoration: TextDecoration.underline),
                      ),
                    ),
                    Text(context.t('and'), style: QText.caption),
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const InfoPage(kind: InfoKind.privacy)),
                      ),
                      child: Text(
                        context.t('privacy'),
                        style: QText.caption.copyWith(color: QColors.ink, decoration: TextDecoration.underline),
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
