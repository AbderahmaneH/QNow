import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/config.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/typography.dart';
import '../../../data/models/models.dart';
import '../../../services/location_service.dart';
import '../../location/map_picker_page.dart';

/// Map of nearby queues: one numbered pin per business (people waiting).
class QueueMap extends StatelessWidget {
  const QueueMap({
    super.key,
    required this.controller,
    required this.items,
    required this.onSelect,
    this.user,
    this.selectedQueueId,
    this.bottomPadding = 0,
  });

  final MapController controller;
  final List<BrowseItem> items;
  final ValueChanged<List<BrowseItem>> onSelect;
  final GeoPoint? user;
  final String? selectedQueueId;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    // Several queues of one business share a single pin.
    final byBusiness = <String, List<BrowseItem>>{};
    for (final i in items.where((i) => i.hasLocation)) {
      byBusiness.putIfAbsent(i.businessId, () => []).add(i);
    }

    final center = user != null
        ? LatLng(user!.lat, user!.lng)
        : byBusiness.isNotEmpty
        ? LatLng(byBusiness.values.first.first.latitude!, byBusiness.values.first.first.longitude!)
        : const LatLng(AppConfig.defaultLat, AppConfig.defaultLng);

    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: center,
        initialZoom: user != null ? 13.5 : 12,
        minZoom: 4,
        maxZoom: 19,
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      ),
      children: [
        ...baseMapLayers(context),
        if (user != null)
          MarkerLayer(
            markers: [Marker(point: LatLng(user!.lat, user!.lng), width: 34, height: 34, child: const _UserDot())],
          ),
        MarkerLayer(
          markers: [
            for (final group in byBusiness.values)
              Marker(
                point: LatLng(group.first.latitude!, group.first.longitude!),
                width: 64,
                height: 64,
                child: _QueuePin(
                  count: group.fold(0, (s, i) => s + i.waitingCount),
                  category: group.first.category,
                  selected: group.any((i) => i.queueId == selectedQueueId),
                  onTap: () => onSelect(group),
                ),
              ),
          ],
        ),
        Padding(
          padding: EdgeInsets.only(bottom: bottomPadding),
          child: mapAttribution(),
        ),
      ],
    );
  }
}

class _QueuePin extends StatelessWidget {
  const _QueuePin({required this.count, required this.category, required this.selected, required this.onTap});
  final int count;
  final BusinessCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Busy places read dark, quiet ones take their category colour.
    final color = count >= 10 ? QColors.ink : category.palette.foreground;
    final size = selected ? 40.0 : 34.0;
    return GestureDetector(
      onTap: onTap,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: size + 18,
          height: size + 18,
          decoration: BoxDecoration(
            color: color.withValues(alpha: selected ? 0.28 : 0.18),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: QColors.surface, width: 2.5),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3))],
            ),
            alignment: Alignment.center,
            child: Text(
              '$count',
              style: QText.bodyStrong.copyWith(
                color: QColors.onInk,
                fontSize: count > 99 ? 11 : 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UserDot extends StatelessWidget {
  const _UserDot();
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: QColors.userDot.withValues(alpha: 0.16), shape: BoxShape.circle),
    alignment: Alignment.center,
    child: Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: QColors.userDot,
        shape: BoxShape.circle,
        border: Border.all(color: QColors.surface, width: 2.5),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4)],
      ),
    ),
  );
}
