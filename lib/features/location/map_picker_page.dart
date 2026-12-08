import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';
import '../../services/location_service.dart';

class PickedLocation {
  const PickedLocation(this.lat, this.lng, this.address);
  final double lat;
  final double lng;
  final AddressParts? address;
}

/// Tests turn network tiles off (no network in `flutter test`).
bool mapTilesEnabled = true;

/// Shared tile layer + attribution (OpenStreetMap data, CARTO light tiles).
List<Widget> baseMapLayers(BuildContext context) => [
  if (!mapTilesEnabled) const ColoredBox(color: Color(0xFFE9ECEE)),
  if (mapTilesEnabled)
    TileLayer(
      urlTemplate: AppConfig.mapTilesUrl,
      subdomains: const ['a', 'b', 'c', 'd'],
      userAgentPackageName: 'com.qnow.app',
      retinaMode: RetinaMode.isHighDensity(context),
      maxNativeZoom: 19,
    ),
];

Widget mapAttribution() => const RichAttributionWidget(
  alignment: AttributionAlignment.bottomLeft,
  showFlutterMapAttribution: false,
  attributions: [TextSourceAttribution('OpenStreetMap contributors'), TextSourceAttribution('CARTO')],
);

/// Drag the map under the pin; returns the chosen point and its address.
class MapPickerPage extends StatefulWidget {
  const MapPickerPage({super.key, this.initialLat, this.initialLng});
  final double? initialLat;
  final double? initialLng;

  @override
  State<MapPickerPage> createState() => _MapPickerPageState();
}

class _MapPickerPageState extends State<MapPickerPage> {
  final _map = MapController();
  late LatLng _center = LatLng(widget.initialLat ?? AppConfig.defaultLat, widget.initialLng ?? AppConfig.defaultLng);
  AddressParts? _address;
  bool _resolving = false;
  bool _locating = false;
  bool _moving = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialLat == null) {
        _myLocation(silent: true);
      } else {
        _resolve();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _myLocation({bool silent = false}) async {
    setState(() => _locating = true);
    try {
      final p = await context.read<LocationService>().current();
      if (!mounted) return;
      _center = LatLng(p.lat, p.lng);
      _map.move(_center, 16.5);
      _resolve();
    } catch (e) {
      if (!silent && mounted) showError(context, AppException.from(e));
      if (silent) _resolve();
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _onMoved(MapCamera camera, bool hasGesture) {
    _center = camera.center;
    if (!_moving) setState(() => _moving = true);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _moving = false);
      _resolve();
    });
  }

  Future<void> _resolve() async {
    setState(() => _resolving = true);
    final lang = context.lang;
    final parts = await context.read<LocationService>().reverse(_center.latitude, _center.longitude, lang);
    if (!mounted) return;
    setState(() {
      _address = parts;
      _resolving = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final line1 = _address?.address ?? _address?.area ?? context.t('picker_unnamed');
    final line2 = [
      _address?.area,
      _address?.city,
      _address?.wilaya,
    ].whereType<String>().where((s) => s != line1).toSet().join(', ');
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: widget.initialLat == null ? 13 : 16.5,
              onPositionChanged: _onMoved,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            ),
            children: [...baseMapLayers(context), mapAttribution()],
          ),
          // The pin sits above the exact map centre.
          IgnorePointer(
            child: Center(
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 160),
                offset: Offset(0, _moving ? -0.62 : -0.5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: QColors.ink,
                        shape: BoxShape.circle,
                        border: Border.all(color: QColors.surface, width: 3),
                        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 6))],
                      ),
                      child: const Icon(Icons.storefront_rounded, color: QColors.onInk, size: 20),
                    ),
                    Container(width: 3, height: 14, color: QColors.ink),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  _RoundIcon(icon: Icons.arrow_back_rounded, onTap: () => Navigator.pop(context)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: QColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [BoxShadow(color: Color(0x18000000), blurRadius: 12)],
                      ),
                      child: Text(context.t('picker_title'), style: QText.bodyStrong),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _RoundIcon(
                      icon: Icons.my_location_rounded,
                      loading: _locating,
                      onTap: _locating ? null : () => _myLocation(),
                    ),
                    const SizedBox(height: 12),
                    QCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SectionLabel(context.t('picker_selected')),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(Icons.place_rounded, color: QColors.teal),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _resolving
                                    ? Text(context.t('picker_finding'), style: QText.secondary)
                                    : Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            line1,
                                            style: QText.bodyStrong,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (line2.isNotEmpty)
                                            Text(
                                              line2,
                                              style: QText.secondary,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                        ],
                                      ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          QButton(
                            context.t('picker_confirm'),
                            onPressed: () =>
                                Navigator.pop(context, PickedLocation(_center.latitude, _center.longitude, _address)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap, this.loading = false});
  final IconData icon;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) => Material(
    color: QColors.surface,
    shape: const CircleBorder(),
    elevation: 3,
    shadowColor: const Color(0x33000000),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: loading
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(icon, color: QColors.ink, size: 22),
        ),
      ),
    ),
  );
}
