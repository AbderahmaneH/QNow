import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/models.dart';
import '../../data/repositories/business_repository.dart';
import '../account/account_page.dart';
import '../notifications/notifications_cubit.dart';
import 'business_cubit.dart';
import 'business_setup_page.dart';
import 'queue_detail_page.dart';
import 'queue_form_sheet.dart';
import 'widgets/queue_widgets.dart';

class BusinessHomePage extends StatelessWidget {
  const BusinessHomePage({super.key, required this.business});
  final Business business;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(business.id),
      create: (ctx) => BusinessCubit(repo: ctx.read<BusinessRepository>(), businessId: business.id)..start(),
      child: BusinessHomeView(business: business),
    );
  }
}

/// "Your Queues": every queue with its live numbers.
class BusinessHomeView extends StatelessWidget {
  const BusinessHomeView({super.key, required this.business});
  final Business business;

  Future<void> _create(BuildContext context) async {
    final cubit = context.read<BusinessCubit>();
    final r = await showQueueForm(context);
    if (r == null) return;
    await cubit.create(name: r.name, description: r.description, maxSize: r.maxSize, minutes: r.minutes);
  }

  void _open(BuildContext context, ServiceQueue q) {
    final cubit = context.read<BusinessCubit>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: QueueDetailPage(queue: q, business: business),
        ),
      ),
    ).then((_) => cubit.refresh(silent: true));
  }

  @override
  Widget build(BuildContext context) {
    int unread = 0;
    try {
      unread = context.watch<NotificationsCubit>().state.unread;
    } catch (_) {}

    return Scaffold(
      body: BlocConsumer<BusinessCubit, BusinessState>(
        listenWhen: (a, b) => a.flash != b.flash && b.flash != null,
        listener: (context, s) {
          final f = s.flash!;
          f.error != null
              ? showToast(context, context.t(f.error!.l10nKey), error: true)
              : showToast(context, context.t(f.key!));
        },
        builder: (context, state) {
          return SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: context.read<BusinessCubit>().refresh,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: PageHeader(
                      title: context.t('your_queues'),
                      subtitle: business.name,
                      badge: unread,
                      onLogo: () => Navigator.push(context, routeWithInbox<void>(context, const AccountPage())),
                    ),
                  ),
                  if (!business.hasLocation)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                      sliver: SliverToBoxAdapter(
                        child: QCard(
                          color: QColors.pausedBg,
                          padding: const EdgeInsets.all(14),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const BusinessSetupPage(firstTime: false)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.wrong_location_outlined, color: QColors.pausedFg),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(context.t('no_location_banner'), style: QText.bodyStrong),
                                    Text(context.t('no_location_banner_body'), style: QText.secondary),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded, color: QColors.pausedFg),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (state.queues.isNotEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          children: [
                            Expanded(
                              child: _Metric(value: '${state.totalWaiting}', label: context.t('in_line_now')),
                            ),
                            Expanded(
                              child: _Metric(value: '${state.servedToday}', label: context.t('served_today')),
                            ),
                            Expanded(
                              child: _Metric(
                                value: '${state.queues.where((q) => q.isActive).length}/${state.queues.length}',
                                label: context.t('queues_open'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (state.loading && state.queues.isEmpty)
                    const SliverFillRemaining(hasScrollBody: false, child: LoadingView())
                  else if (state.queues.isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverToBoxAdapter(
                        child: QCard(
                          child: EmptyState(
                            icon: Icons.format_list_numbered_rounded,
                            title: context.t('no_queues_title'),
                            message: context.t('no_queues_body'),
                            action: QButton(
                              context.t('create_first_queue'),
                              expand: false,
                              icon: Icons.add_rounded,
                              onPressed: () => _create(context),
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverList.separated(
                        itemCount: state.queues.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, i) => QueueSummaryCard(
                          queue: state.queues[i],
                          onTap: () => _open(context, state.queues[i]),
                          trailing: const Padding(
                            padding: EdgeInsetsDirectional.only(start: 4),
                            child: Icon(Icons.chevron_right_rounded, color: QColors.muted),
                          ),
                        ),
                      ),
                    ),
                  if (state.queues.isNotEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                      sliver: SliverToBoxAdapter(
                        child: QButton.secondary(
                          context.t('add_queue'),
                          icon: Icons.add_rounded,
                          onPressed: () => _create(context),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: QText.title.copyWith(fontSize: 24)),
      Text(label, style: QText.caption.copyWith(color: QColors.inkSoft)),
    ],
  );
}
