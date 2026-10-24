import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/l10n.dart';

/// Tap the map to pin the business. Uses OpenStreetMap tiles, which is fine
/// for occasional use like this; for heavy use pick a tile provider (see the
/// OpenStreetMap tile usage policy).
class MapLocationPicker extends StatefulWidget {
  const MapLocationPicker({super.key, this.initial});

  final LatLng? initial;

  @override
  State<MapLocationPicker> createState() => _MapLocationPickerState();
}

class _MapLocationPickerState extends State<MapLocationPicker> {
  // Algiers, a reasonable default for the first market.
  static const _fallback = LatLng(36.7538, 3.0588);
  final _map = MapController();
  late LatLng? _point = widget.initial;
  bool _locating = false;

  Future<void> _useMyLocation() async {
    setState(() => _locating = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return;
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      final here = LatLng(position.latitude, position.longitude);
      setState(() => _point = here);
      _map.move(here, 16);
    } catch (_) {
      // Location off or unavailable: the user can still tap the map.
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.pinOnMap),
        actions: [
          TextButton(
            onPressed: _point == null ? null : () => Navigator.pop(context, _point),
            child: Text(l10n.save),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: _locating
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.my_location),
        label: Text(l10n.useMyLocation),
        onPressed: _locating ? null : _useMyLocation,
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _point ?? _fallback,
              initialZoom: _point == null ? 12 : 16,
              onTap: (_, point) => setState(() => _point = point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.rendeza.app',
              ),
              if (_point != null)
                MarkerLayer(markers: [
                  Marker(
                    point: _point!,
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: Icon(Icons.location_pin, size: 44, color: Theme.of(context).colorScheme.error),
                  ),
                ]),
              const RichAttributionWidget(attributions: [TextSourceAttribution('OpenStreetMap contributors')]),
            ],
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Card(
              child: Padding(padding: const EdgeInsets.all(12), child: Text(l10n.mapHint, textAlign: TextAlign.center)),
            ),
          ),
        ],
      ),
    );
  }
}
