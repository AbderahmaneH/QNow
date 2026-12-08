import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/models.dart';

/// A customer's place in one queue: "#4 · 3 people ahead", progress, alerts.
class TicketCard extends StatelessWidget {
  const TicketCard({
    super.key,
    required this.entry,
    required this.notificationsAllowed,
    required this.onLeave,
    required this.onNotifyChanged,
    this.busy = false,
    this.distanceKm,
    this.onTap,
  });

  final MyEntry entry;

  /// OS permission; when false the dark "Notify me" button asks for it.
  final bool notificationsAllowed;
  final VoidCallback onLeave;
  final ValueChanged<bool> onNotifyChanged;
  final bool busy;
  final double? distanceKm;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final subtitle = joinDot([
      if (e.placeLabel.isNotEmpty) e.placeLabel else e.queueName,
      if (distanceKm != null) formatDistance(context, distanceKm),
    ]);
    final alertsOn = e.notify && notificationsAllowed;

    return QCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.businessName, style: QText.heading, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(subtitle, style: QText.secondary, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (e.isCalled)
                StatusPill.called(context.t('status_your_turn'))
              else if (!e.queueActive)
                StatusPill.paused(context.t('status_paused'))
              else
                StatusPill(context.t('status_active')),
            ],
          ),
          if (e.placeLabel.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                CategoryAvatar(e.category, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(e.queueName, style: QText.secondary.copyWith(color: QColors.ink)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          if (e.isCalled) _CalledBanner(entry: e) else _Position(entry: e),
          const SizedBox(height: 14),
          _Progress(value: e.progress),
          const SizedBox(height: 16),
          if (!alertsOn && !e.isCalled)
            QButton(
              context.t('notify_me'),
              icon: Icons.notifications_active_outlined,
              onPressed: busy ? null : () => onNotifyChanged(true),
            )
          else if (!e.isCalled)
            _AlertsRow(onChanged: busy ? null : onNotifyChanged),
          const SizedBox(height: 10),
          QButton.secondary(context.t('leave_queue'), loading: busy, onPressed: onLeave),
        ],
      ),
    );
  }
}

class _Position extends StatelessWidget {
  const _Position({required this.entry});
  final MyEntry entry;

  @override
  Widget build(BuildContext context) {
    final ahead = entry.peopleAhead;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '#',
                  style: QText.ticket.copyWith(fontSize: 44, color: QColors.inkSoft),
                ),
                TextSpan(text: '${entry.position}', style: QText.ticket),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ahead == 0 ? context.t('you_are_next') : context.tp('people_ahead', ahead),
                  style: QText.body.copyWith(color: QColors.inkSoft),
                ),
                if (ahead > 0)
                  Text(
                    context.t('about_wait', {'time': formatMinutes(context, entry.estWaitMinutes)}),
                    style: QText.caption,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CalledBanner extends StatelessWidget {
  const _CalledBanner({required this.entry});
  final MyEntry entry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: QColors.tealSoft, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(color: QColors.teal, shape: BoxShape.circle),
            child: const Icon(Icons.campaign_rounded, color: QColors.onInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t('called_title'), style: QText.title.copyWith(color: QColors.tealDeep, fontSize: 20)),
                const SizedBox(height: 2),
                Text(context.t('called_body', {'queue': entry.queueName}), style: QText.secondary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 7,
        child: Stack(
          children: [
            Container(color: QColors.tealTrack),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: v,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    gradient: const LinearGradient(colors: [Color(0xFF63CFC4), QColors.teal]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AlertsRow extends StatelessWidget {
  const _AlertsRow({required this.onChanged});
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 8, 6),
      decoration: BoxDecoration(
        color: QColors.surfaceMuted,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: QColors.line),
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_active_rounded, size: 20, color: QColors.teal),
          const SizedBox(width: 10),
          Expanded(
            child: Text(context.t('alerts_on'), style: QText.secondary.copyWith(color: QColors.ink)),
          ),
          Switch(value: true, onChanged: onChanged == null ? null : (v) => onChanged!(v)),
        ],
      ),
    );
  }
}
