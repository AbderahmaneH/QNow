import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../data/repositories/auth_repository.dart';
import '../business/business_setup_page.dart';
import '../notifications/notifications_cubit.dart';
import '../notifications/notifications_page.dart';
import '../session/locale_cubit.dart';
import '../session/session_cubit.dart';
import 'info_pages.dart';

class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  Future<void> _signOut(BuildContext context) async {
    final ok = await confirmAction(
      context,
      title: context.t('sign_out_title'),
      message: context.t('sign_out_body'),
      confirmLabel: context.t('sign_out'),
    );
    if (ok && context.mounted) await context.read<SessionCubit>().signOut();
  }

  Future<void> _delete(BuildContext context) async {
    final session = context.read<SessionCubit>();
    final ok = await confirmAction(
      context,
      title: context.t('delete_account_title'),
      message: context.t(session.state.profile!.isBusiness ? 'delete_account_body_business' : 'delete_account_body'),
      confirmLabel: context.t('delete_account'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await session.deleteAccount();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionCubit>().state;
    final profile = session.profile;
    if (profile == null) return const Scaffold(body: LoadingView());
    NotificationsState? inbox;
    try {
      inbox = context.watch<NotificationsCubit>().state;
    } catch (_) {}

    return Scaffold(
      appBar: AppBar(title: Text(context.t('account'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
        children: [
          QCard(
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(color: QColors.tealSoft, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Text(profile.initials, style: QText.title.copyWith(color: QColors.tealDeep)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(profile.fullName, style: QText.heading, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(profile.email, style: QText.secondary, maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 6),
                      StatusPill(
                        context.t(profile.isBusiness ? 'role_business' : 'role_customer'),
                        background: QColors.track,
                        foreground: QColors.inkSoft,
                        dot: false,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SectionLabel(context.t('notifications')),
          const SizedBox(height: 10),
          _Group(
            children: [
              _Tile(
                icon: Icons.inbox_outlined,
                title: context.t('inbox'),
                trailing: (inbox?.unread ?? 0) > 0 ? StatusPill.called('${inbox!.unread}') : null,
                onTap: () => Navigator.push(context, routeWithInbox<void>(context, const NotificationsPage())),
              ),
              if (inbox != null)
                _Tile(
                  icon: inbox.permission == true
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined,
                  title: context.t(inbox.permission == true ? 'notifications_on' : 'notifications_off'),
                  subtitle: context.t(inbox.permission == true ? 'notifications_on_body' : 'notifications_off_body'),
                  trailing: inbox.permission == true
                      ? const Icon(Icons.check_circle_rounded, color: QColors.teal)
                      : PillButton(
                          context.t('allow'),
                          onTap: () async {
                            final ok = await context.read<NotificationsCubit>().requestPermission();
                            if (!ok && context.mounted) {
                              showToast(context, context.t('notifications_blocked'), error: true);
                            }
                          },
                        ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          SectionLabel(context.t('profile')),
          const SizedBox(height: 10),
          _Group(
            children: [
              _Tile(
                icon: Icons.person_outline_rounded,
                title: context.t('edit_profile'),
                subtitle: [profile.fullName, if (profile.phone != null) profile.phone!].join(' · '),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfilePage())),
              ),
              if (profile.isBusiness)
                _Tile(
                  icon: Icons.storefront_outlined,
                  title: context.t('business_details'),
                  subtitle: session.business?.name,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const BusinessSetupPage(firstTime: false)),
                  ),
                ),
              _Tile(
                icon: Icons.lock_outline_rounded,
                title: context.t('change_password'),
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const _ChangePasswordSheet(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SectionLabel(context.t('language')),
          const SizedBox(height: 10),
          _Group(
            children: [
              for (final code in const ['fr', 'en', 'ar'])
                _Tile(
                  icon: Icons.translate_rounded,
                  title: L10n.languageNames[code]!,
                  trailing: context.lang == code
                      ? const Icon(Icons.check_rounded, color: QColors.teal)
                      : const SizedBox.shrink(),
                  onTap: () => context.read<LocaleCubit>().set(code),
                ),
            ],
          ),
          const SizedBox(height: 22),
          SectionLabel(context.t('support')),
          const SizedBox(height: 10),
          _Group(
            children: [
              for (final (kind, icon) in const [
                (InfoKind.help, Icons.help_outline_rounded),
                (InfoKind.about, Icons.info_outline_rounded),
                (InfoKind.privacy, Icons.shield_outlined),
                (InfoKind.terms, Icons.description_outlined),
              ])
                _Tile(
                  icon: icon,
                  title: context.t(kind.titleKey),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => InfoPage(kind: kind))),
                ),
            ],
          ),
          const SizedBox(height: 26),
          QButton.secondary(context.t('sign_out'), icon: Icons.logout_rounded, onPressed: () => _signOut(context)),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _delete(context),
            child: Text(context.t('delete_account'), style: QText.secondary.copyWith(color: QColors.danger)),
          ),
          const SizedBox(height: 8),
          Text('QNow 2.0 · ${context.t('made_in')}', style: QText.caption, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => QCard(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      children: [
        for (final (i, c) in children.indexed) ...[if (i > 0) const Divider(indent: 56), c],
      ],
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, this.subtitle, this.trailing, this.onTap});
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: Icon(icon, color: QColors.ink, size: 22),
    title: Text(title, style: QText.bodyStrong),
    subtitle: subtitle == null || subtitle!.isEmpty
        ? null
        : Text(subtitle!, style: QText.secondary, maxLines: 2, overflow: TextOverflow.ellipsis),
    trailing: trailing ?? (onTap == null ? null : const Icon(Icons.chevron_right_rounded, color: QColors.muted)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    minVerticalPadding: 12,
  );
}

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _form = GlobalKey<FormState>();
  late final _profile = context.read<SessionCubit>().state.profile!;
  late final _name = TextEditingController(text: _profile.fullName);
  late final _phone = TextEditingController(text: _profile.phone ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<SessionCubit>().updateProfile(fullName: _name.text, phone: _phone.text);
      if (!mounted) return;
      showToast(context, context.t('profile_saved'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('edit_profile'))),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            QTextField(
              controller: _name,
              label: context.t('full_name'),
              prefixIcon: Icons.person_outline_rounded,
              textCapitalization: TextCapitalization.words,
              validator: Validators.name,
            ),
            const SizedBox(height: 12),
            QTextField(
              controller: _phone,
              label: context.t(_profile.isBusiness ? 'phone' : 'phone_optional'),
              prefixIcon: Icons.call_outlined,
              keyboardType: TextInputType.phone,
              validator: (v) => Validators.phone(v, required: _profile.isBusiness),
            ),
            const SizedBox(height: 12),
            QTextField(
              controller: TextEditingController(text: _profile.email),
              label: context.t('email'),
              prefixIcon: Icons.alternate_email_rounded,
              enabled: false,
            ),
            const SizedBox(height: 8),
            Text(context.t('profile_name_hint'), style: QText.caption),
            const SizedBox(height: 22),
            QButton(context.t('save'), loading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();
  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_current, _next, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<AuthRepository>().changePassword(currentPassword: _current.text, newPassword: _next.text);
      if (!mounted) return;
      showToast(context, context.t('password_updated'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(context.t('change_password'), style: QText.title),
                const SizedBox(height: 18),
                PasswordField(
                  controller: _current,
                  label: context.t('current_password'),
                  validator: Validators.required,
                ),
                const SizedBox(height: 12),
                PasswordField(
                  controller: _next,
                  label: context.t('new_password'),
                  newPassword: true,
                  validator: Validators.password,
                ),
                const SizedBox(height: 12),
                PasswordField(
                  controller: _confirm,
                  label: context.t('confirm_password'),
                  newPassword: true,
                  validator: Validators.confirm(() => _next.text),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                ),
                const SizedBox(height: 18),
                QButton(context.t('update_password'), loading: _busy, onPressed: _save),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
