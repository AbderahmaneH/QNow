import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/models.dart';
import '../../data/repositories/customer_repository.dart';
import '../../services/location_service.dart';
import '../../services/push_service.dart';
import '../account/account_page.dart';
import '../notifications/notifications_cubit.dart';
import '../session/locale_cubit.dart';
import '../session/session_cubit.dart';
import 'customer_cubit.dart';
import 'widgets/queue_map.dart';
import 'widgets/queue_rows.dart';
import 'widgets/ticket_card.dart';

class CustomerHomePage extends StatelessWidget {
  const CustomerHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = context.read<SessionCubit>().state.profile!.id;
    return BlocProvider(
      create: (ctx) =>
          CustomerCubit(repo: ctx.read<CustomerRepository>(), location: ctx.read<LocationService>(), userId: userId)
            ..start(),
      child: const CustomerHomeView(),
    );
  }
}

/// The customer's home: "Available Queues" (map + list) and "Joined Queues".
class CustomerHomeView extends StatefulWidget {
  const CustomerHomeView({super.key, this.initialTab});
  final int? initialTab;

  @override
  State<CustomerHomeView> createState() => _CustomerHomeViewState();
}

class _CustomerHomeViewState extends State<CustomerHomeView> with WidgetsBindingObserver {
  late int _tab = widget.initialTab ?? 0;
  bool _autoSwitched = false;
  final _map = MapController();
  String? _selectedQueue;
  StreamSubscription<Map<String, dynamic>>? _opened;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    try {
      _opened = context.read<PushService>().opened.listen((_) => _showJoined());
    } catch (_) {
      /* previews without PushService */
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _opened?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<CustomerCubit>().refreshAll();
      try {
        context.read<NotificationsCubit>()
          ..refresh()
          ..checkPermission();
      } catch (_) {}
    }
  }

  void _showJoined() {
    if (!mounted) return;
    setState(() => _tab = 1);
    context.read<CustomerCubit>().refreshEntries(silent: true);
  }

  Future<void> _openDetails(List<BrowseItem> items) async {
    final cubit = context.read<CustomerCubit>();
    setState(() => _selectedQueue = items.first.queueId);
    if (items.first.hasLocation) {
      try {
        _map.move(LatLng(items.first.latitude!, items.first.longitude!), _map.camera.zoom < 14 ? 14 : _map.camera.zoom);
      } catch (_) {}
    }
    final joined = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: QueueDetailsSheet(
          items: items,
          isJoined: cubit.state.isJoined,
          onJoin: cubit.join,
          onViewTicket: () {
            Navigator.pop(context);
            _showJoined();
          },
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _selectedQueue = null);
    if (joined == true) {
      _showJoined();
      await _ensurePermission();
    }
  }

  /// Ask once after joining, so the "your turn" alert can reach them.
  Future<void> _ensurePermission() async {
    try {
      final n = context.read<NotificationsCubit>();
      if (n.state.permission == true) return;
      await n.requestPermission();
    } catch (_) {}
  }

  Future<void> _turnOnAlerts(MyEntry e) async {
    final cubit = context.read<CustomerCubit>();
    try {
      final n = context.read<NotificationsCubit>();
      if (n.state.permission != true) {
        final ok = await n.requestPermission();
        if (!ok && mounted) showToast(context, context.t('notifications_blocked'), error: true);
      }
    } catch (_) {}
    await cubit.setNotify(e.entryId, true);
  }

  Future<void> _leave(MyEntry e) async {
    final ok = await confirmAction(
      context,
      title: context.t('leave_title'),
      message: context.t('leave_body', {'queue': e.queueName, 'business': e.businessName}),
      confirmLabel: context.t('leave'),
      destructive: true,
    );
    if (ok && mounted) await context.read<CustomerCubit>().leave(e.entryId);
  }

  double? _distanceTo(GeoPoint? user, double? lat, double? lng) {
    if (user == null || lat == null || lng == null) return null;
    return const Distance().as(LengthUnit.Meter, LatLng(user.lat, user.lng), LatLng(lat, lng)) / 1000;
  }

  @override
  Widget build(BuildContext context) {
    int unread = 0;
    bool? permission;
    try {
      final n = context.watch<NotificationsCubit>().state;
      unread = n.unread;
      permission = n.permission;
    } catch (_) {}

    return Scaffold(
      body: MultiBlocListener(
        listeners: [
          BlocListener<CustomerCubit, CustomerState>(
            listenWhen: (a, b) => a.flash != b.flash && b.flash != null,
            listener: (context, s) {
              final f = s.flash!;
              if (f.error != null) {
                showToast(context, context.t(f.error!.l10nKey), error: true);
              } else {
                showToast(context, context.t(f.key!));
              }
            },
          ),
          BlocListener<CustomerCubit, CustomerState>(
            listenWhen: (a, b) => !_autoSwitched && a.entriesLoading && !b.entriesLoading,
            listener: (context, s) {
              _autoSwitched = true;
              if (s.entries.isNotEmpty && widget.initialTab == null) setState(() => _tab = 1);
            },
          ),
          BlocListener<CustomerCubit, CustomerState>(
            listenWhen: (a, b) => a.location == null && b.location != null,
            listener: (context, s) {
              try {
                _map.move(LatLng(s.location!.lat, s.location!.lng), 13.5);
              } catch (_) {}
            },
          ),
          if (_hasNotifications(context))
            BlocListener<NotificationsCubit, NotificationsState>(
              listenWhen: (a, b) => b.latest != null && a.latest?.id != b.latest?.id,
              listener: (context, s) {
                showToast(context, '${s.latest!.title}\n${s.latest!.body}', icon: Icons.notifications_active_rounded);
                context.read<CustomerCubit>().refreshEntries(silent: true);
              },
            ),
        ],
        child: SafeArea(
          bottom: false,
          child: BlocBuilder<CustomerCubit, CustomerState>(
            builder: (context, state) => Column(
              children: [
                PageHeader(
                  title: context.t('app_name'),
                  badge: unread,
                  onLogo: () => Navigator.push(context, routeWithInbox<void>(context, const AccountPage())),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: PillTabs(
                    labels: [context.t('tab_available'), context.t('tab_joined')],
                    index: _tab,
                    badges: {1: state.entries.length},
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: IndexedStack(
                    index: _tab,
                    children: [
                      _AvailableView(state: state, map: _map, selectedQueue: _selectedQueue, onOpen: _openDetails),
                      _JoinedView(
                        state: state,
                        notificationsAllowed: permission ?? true,
                        distanceTo: (e) => _distanceTo(state.location, e.latitude, e.longitude),
                        onLeave: _leave,
                        onNotify: (e, on) =>
                            on ? _turnOnAlerts(e) : context.read<CustomerCubit>().setNotify(e.entryId, false),
                        onFind: () => setState(() => _tab = 0),
                        onOpen: (e) {
                          final group = state.browse.where((b) => b.businessId == e.businessId).toList();
                          if (group.isNotEmpty) _openDetails(group);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _hasNotifications(BuildContext context) {
    try {
      context.read<NotificationsCubit>();
      return true;
    } catch (_) {
      return false;
    }
  }
}

// ---------------------------------------------------------------------------
// Available: map + sheet
// ---------------------------------------------------------------------------

class _AvailableView extends StatelessWidget {
  const _AvailableView({required this.state, required this.map, required this.onOpen, this.selectedQueue});
  final CustomerState state;
  final MapController map;
  final ValueChanged<List<BrowseItem>> onOpen;
  final String? selectedQueue;

  void _openItem(BrowseItem item) {
    final group = state.browse.where((b) => b.businessId == item.businessId).toList();
    onOpen([item, ...group.where((g) => g.queueId != item.queueId)]);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CustomerCubit>();
    return LayoutBuilder(
      builder: (context, c) {
        return Stack(
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: QueueMap(
                  controller: map,
                  items: state.browse,
                  user: state.location,
                  selectedQueueId: selectedQueue,
                  onSelect: onOpen,
                  bottomPadding: c.maxHeight * 0.42 + 8,
                ),
              ),
            ),
            PositionedDirectional(
              top: 12,
              start: 14,
              end: 14,
              child: Row(
                children: [
                  Expanded(
                    child: _SearchField(initial: state.search, onChanged: cubit.setSearch),
                  ),
                  const SizedBox(width: 10),
                  _MapButton(
                    icon: Icons.my_location_rounded,
                    loading: state.locationStatus == LocationStatus.locating,
                    onTap: () async {
                      await cubit.locate();
                      final p = cubit.state.location;
                      if (p != null) {
                        try {
                          map.move(LatLng(p.lat, p.lng), 14);
                        } catch (_) {}
                        await cubit.refreshBrowse();
                      }
                    },
                  ),
                ],
              ),
            ),
            DraggableScrollableSheet(
              initialChildSize: 0.42,
              minChildSize: 0.16,
              maxChildSize: 0.94,
              snap: true,
              snapSizes: const [0.16, 0.42, 0.94],
              builder: (context, scroll) => Container(
                decoration: const BoxDecoration(
                  color: QColors.surface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: [BoxShadow(color: Color(0x1F000000), blurRadius: 24, offset: Offset(0, -4))],
                ),
                child: CustomScrollView(
                  controller: scroll,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        children: [
                          const SizedBox(height: 10),
                          Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: QColors.lineStrong,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(22, 16, 22, 6),
                            child: Row(
                              children: [
                                Expanded(child: Text(context.t('available_queues'), style: QText.title)),
                                if (!state.browseLoading)
                                  Text(context.tp('n_places', state.browse.length), style: QText.caption),
                              ],
                            ),
                          ),
                          if (state.locationStatus == LocationStatus.denied ||
                              state.locationStatus == LocationStatus.off)
                            _LocationHint(off: state.locationStatus == LocationStatus.off),
                        ],
                      ),
                    ),
                    if (state.browseLoading && state.browse.isEmpty)
                      const SliverPadding(
                        padding: EdgeInsets.all(32),
                        sliver: SliverToBoxAdapter(child: LoadingView()),
                      )
                    else if (state.browse.isEmpty)
                      SliverToBoxAdapter(
                        child: EmptyState(
                          icon: Icons.storefront_outlined,
                          title: context.t(state.search.isEmpty ? 'no_queues_nearby' : 'no_results'),
                          message: context.t(state.search.isEmpty ? 'no_queues_nearby_body' : 'no_results_body'),
                        ),
                      )
                    else
                      SliverList.builder(
                        itemCount: state.browse.length,
                        itemBuilder: (context, i) => QueueRow(
                          item: state.browse[i],
                          joined: state.isJoined(state.browse[i].queueId),
                          showDivider: i < state.browse.length - 1,
                          onTap: () => _openItem(state.browse[i]),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 32)),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SearchField extends StatefulWidget {
  const _SearchField({required this.initial, required this.onChanged});
  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: QColors.surface,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: TextField(
        controller: _c,
        onChanged: (v) {
          setState(() {});
          widget.onChanged(v);
        },
        textInputAction: TextInputAction.search,
        style: QText.body,
        decoration: InputDecoration(
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          hintText: context.t('search_hint'),
          prefixIcon: const Icon(Icons.search_rounded, color: QColors.inkSoft, size: 21),
          suffixIcon: _c.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded, size: 19, color: QColors.inkSoft),
                  onPressed: () {
                    _c.clear();
                    setState(() {});
                    widget.onChanged('');
                  },
                ),
        ),
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.icon, required this.onTap, this.loading = false});
  final IconData icon;
  final VoidCallback onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) => Material(
    color: QColors.surface,
    borderRadius: BorderRadius.circular(14),
    elevation: 0,
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: loading ? null : onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 14, offset: Offset(0, 4))],
        ),
        alignment: Alignment.center,
        child: loading
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(icon, size: 21, color: QColors.ink),
      ),
    ),
  );
}

class _LocationHint extends StatelessWidget {
  const _LocationHint({required this.off});
  final bool off;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: QColors.surfaceMuted, borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            const Icon(Icons.location_off_outlined, size: 20, color: QColors.inkSoft),
            const SizedBox(width: 10),
            Expanded(
              child: Text(context.t(off ? 'location_off_hint' : 'location_denied_hint'), style: QText.secondary),
            ),
            TextButton(
              onPressed: () =>
                  off ? context.read<CustomerCubit>().locate() : context.read<LocationService>().openSettings(),
              child: Text(
                context.t(off ? 'retry' : 'settings'),
                style: QText.secondary.copyWith(color: QColors.ink, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Joined: ticket cards
// ---------------------------------------------------------------------------

class _JoinedView extends StatelessWidget {
  const _JoinedView({
    required this.state,
    required this.notificationsAllowed,
    required this.distanceTo,
    required this.onLeave,
    required this.onNotify,
    required this.onFind,
    required this.onOpen,
  });

  final CustomerState state;
  final bool notificationsAllowed;
  final double? Function(MyEntry) distanceTo;
  final ValueChanged<MyEntry> onLeave;
  final void Function(MyEntry, bool) onNotify;
  final VoidCallback onFind;
  final ValueChanged<MyEntry> onOpen;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CustomerCubit>();
    return RefreshIndicator(
      onRefresh: cubit.refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (state.entriesLoading && state.entries.isEmpty)
            const Padding(padding: EdgeInsets.all(48), child: LoadingView())
          else if (state.entries.isEmpty)
            QCard(
              child: EmptyState(
                icon: Icons.confirmation_number_outlined,
                title: context.t('no_joined_title'),
                message: context.t('no_joined_body'),
                action: QButton(context.t('find_queue'), expand: false, icon: Icons.map_outlined, onPressed: onFind),
              ),
            )
          else ...[
            for (final e in state.entries) ...[
              TicketCard(
                entry: e,
                notificationsAllowed: notificationsAllowed,
                busy: state.busy.contains(e.entryId),
                distanceKm: distanceTo(e),
                onLeave: () => onLeave(e),
                onNotifyChanged: (on) => onNotify(e, on),
                onTap: () => onOpen(e),
              ),
              const SizedBox(height: 14),
            ],
            if (state.entries.length < 3)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  context.tp('queues_left', 3 - state.entries.length),
                  style: QText.caption,
                  textAlign: TextAlign.center,
                ),
              ),
          ],
          const SizedBox(height: 14),
          LanguageStrip(current: context.lang, onSelected: (code) => context.read<LocaleCubit>().set(code)),
        ],
      ),
    );
  }
}
