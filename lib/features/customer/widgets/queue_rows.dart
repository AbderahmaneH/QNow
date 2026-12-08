import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/models.dart';

/// One line of the "Available Queues" list.
class QueueRow extends StatelessWidget {
  const QueueRow({super.key, required this.item, required this.onTap, this.joined = false, this.showDivider = true});
  final BrowseItem item;
  final VoidCallback onTap;
  final bool joined;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final sub = joinDot([
      item.queueName,
      if (item.distanceKm != null)
        formatDistance(context, item.distanceKm)
      else if (item.placeLabel.isNotEmpty)
        item.placeLabel,
    ]);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        decoration: BoxDecoration(
          border: showDivider ? const Border(bottom: BorderSide(color: QColors.line)) : null,
        ),
        child: Row(
          children: [
            CategoryAvatar(item.category, size: 40),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.businessName, style: QText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 1),
                  Text(
                    sub,
                    style: QText.caption.copyWith(color: QColors.inkSoft),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (joined)
              StatusPill.called(context.t('joined'))
            else if (item.isFull)
              StatusPill.paused(context.t('full'))
            else
              Text(context.tp('n_waiting', item.waitingCount), style: QText.secondary),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet with a queue's details and the Join button.
class QueueDetailsSheet extends StatefulWidget {
  const QueueDetailsSheet({
    super.key,
    required this.items,
    required this.isJoined,
    required this.onJoin,
    required this.onViewTicket,
  });

  /// All queues of the tapped business (usually one).
  final List<BrowseItem> items;
  final bool Function(String queueId) isJoined;
  final Future<bool> Function(String queueId) onJoin;
  final VoidCallback onViewTicket;

  @override
  State<QueueDetailsSheet> createState() => _QueueDetailsSheetState();
}

class _QueueDetailsSheetState extends State<QueueDetailsSheet> {
  late BrowseItem _item = widget.items.first;
  bool _joining = false;

  Future<void> _join() async {
    setState(() => _joining = true);
    final ok = await widget.onJoin(_item.queueId);
    if (!mounted) return;
    setState(() => _joining = false);
    if (ok) Navigator.pop(context, true);
  }

  Future<void> _directions() async {
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${_item.latitude},${_item.longitude}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _call() async {
    await launchUrl(Uri(scheme: 'tel', path: _item.phone));
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final joined = widget.isJoined(item.queueId);
    final place = [item.address, item.placeLabel].whereType<String>().where((s) => s.isNotEmpty).join(', ');
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                CategoryAvatar(item.category, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.businessName, style: QText.title),
                      const SizedBox(height: 2),
                      Text(context.t(item.category.l10nKey), style: QText.secondary),
                    ],
                  ),
                ),
                if (item.isFull) StatusPill.paused(context.t('full')) else StatusPill(context.t('status_active')),
              ],
            ),
            if (place.isNotEmpty || item.distanceKm != null) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(Icons.place_outlined, size: 18, color: QColors.inkSoft),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      joinDot([place, if (item.distanceKm != null) formatDistance(context, item.distanceKm)]),
                      style: QText.secondary,
                    ),
                  ),
                ],
              ),
            ],
            if (widget.items.length > 1) ...[
              const SizedBox(height: 18),
              SectionLabel(context.t('choose_queue')),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final q in widget.items)
                    ChoiceChip(
                      label: Text(q.queueName),
                      selected: q.queueId == item.queueId,
                      showCheckmark: false,
                      labelStyle: QText.secondary.copyWith(
                        color: q.queueId == item.queueId ? QColors.onInk : QColors.ink,
                        fontWeight: FontWeight.w500,
                      ),
                      selectedColor: QColors.ink,
                      backgroundColor: QColors.surface,
                      side: const BorderSide(color: QColors.line),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      onSelected: (_) => setState(() => _item = q),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            Text(item.queueName, style: QText.heading),
            if (item.queueDescription != null) ...[
              const SizedBox(height: 4),
              Text(item.queueDescription!, style: QText.secondary),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: StatTile(value: '${item.waitingCount}', label: context.t('waiting')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(value: formatMinutes(context, item.estWaitMinutes), label: context.t('est_wait')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    value: item.nowServing == null ? '–' : '#${item.nowServing}',
                    label: context.t('now_serving'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (joined)
              QButton(
                context.t('view_my_place'),
                icon: Icons.confirmation_number_outlined,
                onPressed: widget.onViewTicket,
              )
            else
              QButton(
                item.isFull ? context.t('queue_full_button') : context.t('join_queue'),
                loading: _joining,
                onPressed: item.isFull ? null : _join,
              ),
            if (item.hasLocation || item.phone != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  if (item.hasLocation)
                    Expanded(
                      child: QButton.secondary(
                        context.t('directions'),
                        icon: Icons.directions_outlined,
                        height: 48,
                        onPressed: _directions,
                      ),
                    ),
                  if (item.hasLocation && item.phone != null) const SizedBox(width: 10),
                  if (item.phone != null)
                    Expanded(
                      child: QButton.secondary(
                        context.t('call'),
                        icon: Icons.call_outlined,
                        height: 48,
                        onPressed: _call,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
