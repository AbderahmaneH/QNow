import 'package:flutter/widgets.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../core/errors.dart';

class GeoPoint {
  const GeoPoint(this.lat, this.lng);
  final double lat;
  final double lng;
}

/// Address parts from reverse geocoding (all optional).
class AddressParts {
  const AddressParts({this.address, this.area, this.city, this.wilaya, this.postalCode});
  final String? address;
  final String? area;
  final String? city;
  final String? wilaya;
  final String? postalCode;
}

class LocationService {
  /// Current position, or throws AppException('location_off' | 'location_denied').
  Future<GeoPoint> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) throw const AppException('location_off');
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw const AppException('location_denied');
    }
    final last = await Geolocator.getLastKnownPosition();
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 12)),
      );
      return GeoPoint(p.latitude, p.longitude);
    } catch (_) {
      if (last != null) return GeoPoint(last.latitude, last.longitude);
      rethrow;
    }
  }

  Future<void> openSettings() => Geolocator.openAppSettings();

  Future<AddressParts?> reverse(double lat, double lng, String languageCode) async {
    try {
      final places = await Geocoding(
        locale: Locale(languageCode == 'ar' ? 'ar' : languageCode),
      ).placemarkFromCoordinates(lat, lng);
      if (places.isEmpty) return null;
      final p = places.first;
      String? clean(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();
      final street = clean(p.street) ?? clean(p.thoroughfare) ?? clean(p.name);
      return AddressParts(
        address: street,
        area: clean(p.subLocality) ?? clean(p.subAdministrativeArea),
        city: clean(p.locality),
        wilaya: clean(p.administrativeArea),
        postalCode: clean(p.postalCode),
      );
    } catch (_) {
      return null;
    }
  }
}
