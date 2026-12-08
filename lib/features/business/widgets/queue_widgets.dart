import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/models.dart';

/// Queue header card: name, status, "7 waiting" and "~6 min average wait".
class QueueSummaryCard extends StatelessWidget {
  const QueueSummaryCard({super.key, required this.queue, this.onTap, this.trailing});
  final ServiceQueue queue;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final q = queue;
    final footer = joinDot([
      context.tp('n_served_today', q.servedToday),
      if (q.nowServing != null) context.t('now_serving_n', {'n': q.nowServing}),
    ]);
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
                    Text(q.name, style: QText.heading, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(
                      q.description ?? context.t('queue_capacity', {'n': q.maxSize}),
                      style: QText.secondary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (q.isActive) StatusPill(context.t('status_active')) else StatusPill.paused(context.t('status_paused')),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  value: '${q.waitingCount}',
                  label: context.t(q.isFull ? 'waiting_full' : 'waiting'),
                  highlight: q.waitingCount > 0,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  value: q.avgWaitMinutes == null && q.waitingCount == 0
                      ? '–'
                      : formatMinutes(context, q.displayWaitMinutes),
                  label: context.t(q.avgWaitMinutes == null ? 'est_wait' : 'avg_wait'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(footer, style: QText.caption),
        ],
      ),
    );
  }
}

/// "WAITING LIST" with Serve / Next actions.
class WaitingList extends StatelessWidget {
  const WaitingList({
    super.key,
    required this.entries,
    required this.busy,
    required this.onCall,
    required this.onServe,
    required this.onMore,
  });

  final List<QueueEntry> entries;
  final Set<String> busy;
  final ValueChanged<QueueEntry> onCall;
  final ValueChanged<QueueEntry> onServe;
  final ValueChanged<QueueEntry> onMore;

  @override
  Widget build(BuildContext context) {
    return QCard(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: SectionLabel(
              context.t('waiting_list'),
              trailing: entries.isEmpty ? null : Text('${entries.length}', style: QText.label),
            ),
          ),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
              child: Column(
                children: [
                  const Icon(Icons.event_seat_outlined, color: QColors.muted, size: 28),
                  const SizedBox(height: 8),
                  Text(context.t('line_empty'), style: QText.bodyStrong),
                  const SizedBox(height: 2),
                  Text(context.t('line_empty_body'), style: QText.secondary, textAlign: TextAlign.center),
                ],
              ),
            )
          else
            for (final (i, e) in entries.indexed)
              _EntryRow(
                entry: e,
                place: i + 1,
                head: i == 0,
                busy: busy.contains(e.id),
                last: i == entries.length - 1,
                action: _actionFor(context, i, e),
                onTap: () => onMore(e),
              ),
        ],
      ),
    );
  }

  Widget? _actionFor(BuildContext context, int index, QueueEntry e) {
    final loading = busy.contains(e.id);
    if (e.status == EntryStatus.called) {
      return PillButton(context.t('serve'), loading: loading, onTap: () => onServe(e));
    }
    final firstWaiting = entries.indexWhere((x) => x.status == EntryStatus.waiting);
    if (index != firstWaiting) return null;
    // Nobody at the counter: "Call". Someone is being served: "Next" gets the following person ready.
    return index == 0
        ? PillButton(context.t('call'), loading: loading, onTap: () => onCall(e))
        : PillButton(context.t('next'), dark: false, loading: loading, onTap: () => onCall(e));
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.entry,
    required this.place,
    required this.head,
    required this.busy,
    required this.last,
    required this.onTap,
    this.action,
  });

  final QueueEntry entry;
  final int place;
  final bool head;
  final bool busy;
  final bool last;
  final Widget? action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final called = e.status == EntryStatus.called;
    final String sub;
    if (called) {
      sub = context.t('called_ago', {'ago': formatAgo(context, e.calledAt ?? e.joinedAt)});
    } else if (e.isWalkIn) {
      sub = context.t('walk_in_added');
    } else {
      sub = context.t('joined_ago', {'ago': formatAgo(context, e.joinedAt)});
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: head ? QColors.tealSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            decoration: BoxDecoration(
              border: head || last ? null : const Border(bottom: BorderSide(color: QColors.line)),
            ),
            child: Row(
              children: [
                PlaceBadge(place, highlight: head),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              e.displayName,
                              style: QText.bodyStrong,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!e.isWalkIn && e.notify) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.notifications_active_outlined, size: 14, color: QColors.teal),
                          ],
                        ],
                      ),
                      Text(
                        sub,
                        style: QText.caption.copyWith(color: called ? QColors.tealDeep : QColors.inkSoft),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (action != null) ...[const SizedBox(width: 8), action!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
