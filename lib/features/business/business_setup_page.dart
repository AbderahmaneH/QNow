import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/models.dart';
import '../session/session_cubit.dart';
import 'business_fields.dart';

/// Create (first time) or edit the business profile.
class BusinessSetupPage extends StatefulWidget {
  const BusinessSetupPage({super.key, required this.firstTime});
  final bool firstTime;

  @override
  State<BusinessSetupPage> createState() => _BusinessSetupPageState();
}

class _BusinessSetupPageState extends State<BusinessSetupPage> {
  final _form = GlobalKey<FormState>();
  late final BusinessDraft _draft;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final b = context.read<SessionCubit>().state.business;
    _draft = b == null
        ? BusinessDraft(name: context.read<SessionCubit>().state.profile?.fullName ?? '')
        : BusinessDraft.fromBusiness(b);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<SessionCubit>().saveBusiness(_draft);
      if (!mounted) return;
      showToast(context, context.t('business_saved'));
      if (!widget.firstTime) Navigator.pop(context);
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
        automaticallyImplyLeading: !widget.firstTime,
        actions: [
          if (widget.firstTime)
            TextButton(
              onPressed: () => context.read<SessionCubit>().signOut(),
              child: Text(context.t('sign_out'), style: QText.secondary.copyWith(color: QColors.ink)),
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            children: [
              Text(context.t(widget.firstTime ? 'setup_title' : 'business_details'), style: QText.displayLarge),
              const SizedBox(height: 8),
              Text(context.t('setup_body'), style: QText.body.copyWith(color: QColors.inkSoft)),
              const SizedBox(height: 24),
              BusinessFields(draft: _draft),
              const SizedBox(height: 26),
              QButton(context.t(widget.firstTime ? 'finish_setup' : 'save'), loading: _busy, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
