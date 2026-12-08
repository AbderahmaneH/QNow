import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/models.dart';
import 'notifications_cubit.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  @override
  void dispose() {
    // Leaving the inbox marks everything read.
    _cubit?.markAllRead();
    super.dispose();
  }

  NotificationsCubit? _cubit;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cubit ??= context.read<NotificationsCubit>()..refresh();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          title: Text(context.t('inbox')),
          actions: [
            if (state.items.isNotEmpty)
              TextButton(
                onPressed: () async {
                  final ok = await confirmAction(
                    context,
                    title: context.t('clear_inbox_title'),
                    message: context.t('clear_inbox_body'),
                    confirmLabel: context.t('clear'),
                  );
                  if (ok && context.mounted) await context.read<NotificationsCubit>().clearAll();
                },
                child: Text(context.t('clear'), style: QText.secondary.copyWith(color: QColors.ink)),
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: context.read<NotificationsCubit>().refresh,
          child: state.loading && state.items.isEmpty
              ? const LoadingView()
              : state.items.isEmpty
              ? ListView(
                  children: [
                    const SizedBox(height: 80),
                    EmptyState(
                      icon: Icons.notifications_none_rounded,
                      title: context.t('inbox_empty'),
                      message: context.t('inbox_empty_body'),
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                  itemCount: state.items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _NotificationTile(n: state.items[i]),
                ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.n});
  final AppNotification n;

  @override
  Widget build(BuildContext context) {
    final (icon, bg, fg) = switch (n.kind) {
      'your_turn' => (Icons.campaign_rounded, QColors.teal, QColors.onInk),
      'almost_turn' => (Icons.directions_walk_rounded, QColors.tealSoft, QColors.tealDeep),
      'queue_closed' => (Icons.do_not_disturb_on_outlined, QColors.pausedBg, QColors.pausedFg),
      _ => (Icons.info_outline_rounded, QColors.dangerBg, QColors.danger),
    };
    return QCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, size: 20, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(n.title, style: QText.bodyStrong)),
                    if (!n.isRead)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(color: QColors.teal, shape: BoxShape.circle),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(n.body, style: QText.secondary),
                const SizedBox(height: 6),
                Text(formatAgo(context, n.createdAt), style: QText.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
