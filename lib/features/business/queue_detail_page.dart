import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/models.dart';
import '../../data/repositories/business_repository.dart';
import 'business_cubit.dart';
import 'queue_detail_cubit.dart';
import 'queue_form_sheet.dart';
import 'widgets/queue_widgets.dart';

class QueueDetailPage extends StatelessWidget {
  const QueueDetailPage({super.key, required this.queue, required this.business});
  final ServiceQueue queue;
  final Business business;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) =>
          QueueDetailCubit(repo: ctx.read<BusinessRepository>(), queueId: queue.id, initial: queue)..start(),
      child: QueueDetailView(business: business),
    );
  }
}

enum _MenuAction { edit, pause, resume, close, delete }

/// One queue: header card, live waiting list, add walk-in.
class QueueDetailView extends StatelessWidget {
  const QueueDetailView({super.key, required this.business});
  final Business business;

  Future<void> _menu(BuildContext context, _MenuAction action, ServiceQueue q) async {
    final biz = context.read<BusinessCubit>();
    final detail = context.read<QueueDetailCubit>();
    switch (action) {
      case _MenuAction.edit:
        final r = await showQueueForm(context, queue: q);
        if (r != null) {
          await biz.update(q.id, name: r.name, description: r.description, maxSize: r.maxSize, minutes: r.minutes);
        }
      case _MenuAction.pause:
        await biz.setActive(q.id, false);
      case _MenuAction.resume:
        await biz.setActive(q.id, true);
      case _MenuAction.close:
        final ok = await confirmAction(
          context,
          title: context.t('close_queue_title'),
          message: context.t('close_queue_body'),
          confirmLabel: context.t('close_queue'),
          destructive: true,
        );
        if (ok) await biz.closeQueue(q.id);
      case _MenuAction.delete:
        final ok = await confirmAction(
          context,
          title: context.t('delete_queue_title'),
          message: context.t('delete_queue_body', {'queue': q.name}),
          confirmLabel: context.t('delete'),
          destructive: true,
        );
        if (ok && await biz.delete(q.id) && context.mounted) {
          Navigator.pop(context);
          return;
        }
    }
    await detail.refresh();
  }

  Future<void> _addWalkIn(BuildContext context) async {
    final cubit = context.read<QueueDetailCubit>();
    final result = await showModalBottomSheet<(String, String?)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _WalkInForm(),
    );
    if (result != null) await cubit.addWalkIn(result.$1, result.$2);
  }

  Future<void> _entryActions(BuildContext context, QueueEntry e) async {
    final cubit = context.read<QueueDetailCubit>();
    final called = e.status == EntryStatus.called;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.displayName, style: QText.title),
                    Text(
                      e.isWalkIn ? ctx.t('walk_in_added') : ctx.t(e.notify ? 'gets_alerts' : 'no_alerts'),
                      style: QText.secondary,
                    ),
                  ],
                ),
              ),
              _SheetAction(
                icon: Icons.campaign_outlined,
                label: ctx.t(called ? 'call_again' : 'call_now'),
                value: 'call',
              ),
              _SheetAction(icon: Icons.check_circle_outline_rounded, label: ctx.t('mark_served'), value: 'serve'),
              if (called) _SheetAction(icon: Icons.person_off_outlined, label: ctx.t('mark_no_show'), value: 'no_show'),
              if (e.phone != null)
                _SheetAction(icon: Icons.call_outlined, label: ctx.t('phone_call', {'phone': e.phone}), value: 'phone'),
              _SheetAction(
                icon: Icons.remove_circle_outline_rounded,
                label: ctx.t('remove_from_line'),
                value: 'remove',
                danger: true,
              ),
            ],
          ),
        ),
      ),
    );
    switch (action) {
      case 'call':
        await cubit.call(e);
      case 'serve':
        await cubit.serve(e);
      case 'no_show':
        await cubit.remove(e, noShow: true);
      case 'phone':
        await launchUrl(Uri(scheme: 'tel', path: e.phone));
      case 'remove':
        if (!context.mounted) return;
        final ok = await confirmAction(
          context,
          title: context.t('remove_title'),
          message: context.t('remove_body', {'name': e.displayName}),
          confirmLabel: context.t('remove'),
          destructive: true,
        );
        if (ok) await cubit.remove(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<QueueDetailCubit, QueueDetailState>(
      listenWhen: (a, b) => (a.flash != b.flash && b.flash != null) || (!a.gone && b.gone),
      listener: (context, s) {
        if (s.gone) {
          Navigator.maybePop(context);
          return;
        }
        final f = s.flash!;
        f.error != null
            ? showToast(context, context.t(f.error!.l10nKey), error: true)
            : showToast(context, context.t(f.key!));
      },
      builder: (context, state) {
        final q = state.queue;
        if (q == null) return const Scaffold(body: LoadingView());
        final cubit = context.read<QueueDetailCubit>();
        return Scaffold(
          appBar: AppBar(
            title: Text(business.name, style: QText.secondary),
            actions: [
              PopupMenuButton<_MenuAction>(
                icon: const Icon(Icons.more_horiz_rounded),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                color: QColors.surface,
                onSelected: (a) => _menu(context, a, q),
                itemBuilder: (ctx) => [
                  _item(_MenuAction.edit, Icons.edit_outlined, ctx.t('edit_queue')),
                  q.isActive
                      ? _item(_MenuAction.pause, Icons.pause_circle_outline_rounded, ctx.t('pause_queue'))
                      : _item(_MenuAction.resume, Icons.play_circle_outline_rounded, ctx.t('resume_queue')),
                  _item(_MenuAction.close, Icons.do_not_disturb_on_outlined, ctx.t('close_queue')),
                  _item(_MenuAction.delete, Icons.delete_outline_rounded, ctx.t('delete_queue'), danger: true),
                ],
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: cubit.refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                QueueSummaryCard(queue: q),
                if (!q.isActive) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: QColors.pausedBg, borderRadius: BorderRadius.circular(14)),
                    child: Row(
                      children: [
                        const Icon(Icons.pause_circle_outline_rounded, color: QColors.pausedFg, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.t('paused_hint'),
                            style: QText.secondary.copyWith(color: QColors.pausedFg),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _menu(context, _MenuAction.resume, q),
                          child: Text(
                            context.t('resume'),
                            style: QText.secondary.copyWith(color: QColors.ink, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                WaitingList(
                  entries: state.entries,
                  busy: state.busy,
                  onCall: cubit.call,
                  onServe: cubit.serve,
                  onMore: (e) => _entryActions(context, e),
                ),
                const SizedBox(height: 14),
                QButton.secondary(
                  context.t('add_customer'),
                  icon: Icons.add_rounded,
                  loading: state.busy.contains('walk-in'),
                  onPressed: () => _addWalkIn(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  PopupMenuItem<_MenuAction> _item(_MenuAction value, IconData icon, String label, {bool danger = false}) =>
      PopupMenuItem(
        value: value,
        child: Row(
          children: [
            Icon(icon, size: 20, color: danger ? QColors.danger : QColors.ink),
            const SizedBox(width: 12),
            Text(label, style: QText.body.copyWith(color: danger ? QColors.danger : QColors.ink)),
          ],
        ),
      );
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({required this.icon, required this.label, required this.value, this.danger = false});
  final IconData icon;
  final String label;
  final String value;
  final bool danger;

  @override
  Widget build(BuildContext context) => ListTile(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    leading: Icon(icon, color: danger ? QColors.danger : QColors.ink),
    title: Text(label, style: QText.bodyStrong.copyWith(color: danger ? QColors.danger : QColors.ink)),
    onTap: () => Navigator.pop(context, value),
  );
}

class _WalkInForm extends StatefulWidget {
  const _WalkInForm();
  @override
  State<_WalkInForm> createState() => _WalkInFormState();
}

class _WalkInFormState extends State<_WalkInForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, (_name.text.trim(), _phone.text.trim().isEmpty ? null : _phone.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Form(
          key: _form,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(context.t('add_customer'), style: QText.title),
                const SizedBox(height: 4),
                Text(context.t('walk_in_hint'), style: QText.secondary),
                const SizedBox(height: 18),
                QTextField(
                  controller: _name,
                  label: context.t('name'),
                  prefixIcon: Icons.person_outline_rounded,
                  textCapitalization: TextCapitalization.words,
                  validator: (v) => (v ?? '').trim().isEmpty ? 'v_required' : null,
                ),
                const SizedBox(height: 12),
                QTextField(
                  controller: _phone,
                  label: context.t('phone_optional'),
                  prefixIcon: Icons.call_outlined,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  validator: (v) => Validators.phone(v),
                  onSubmitted: (_) => _save(),
                ),
                const SizedBox(height: 18),
                QButton(context.t('add_to_line'), onPressed: _save),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
