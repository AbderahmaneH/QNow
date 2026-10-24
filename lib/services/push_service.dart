import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../core/app_config.dart';
import '../data/repositories/device_repository.dart';

/// Push notifications for owners and staff ("New booking", "Booking
/// cancelled"), sent by the dispatch-reminders Edge Function through FCM.
///
/// Disabled unless PUSH_ENABLED=true and your Firebase config files are in
/// place (android/app/google-services.json, ios/Runner/GoogleService-Info.plist).
/// Background notifications are shown by the system; messages arriving while
/// the app is open are passed to [onForegroundMessage] for an in-app banner.
class PushService {
  PushService(this._devices);

  final DeviceRepository _devices;
  StreamSubscription<String>? _tokenRefresh;
  StreamSubscription<RemoteMessage>? _foreground;
  String? _token;

  static bool get supported => AppConfig.pushEnabled && !kIsWeb;

  Future<void> start({required void Function(String title, String body) onForegroundMessage}) async {
    if (!supported) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(alert: true, badge: true, sound: true);
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      _token = await messaging.getToken();
      if (_token != null) await _devices.register(_token!, _platform);
      _tokenRefresh = messaging.onTokenRefresh.listen((token) async {
        _token = token;
        await _devices.register(token, _platform);
      });
      _foreground = FirebaseMessaging.onMessage.listen((message) {
        final n = message.notification;
        if (n != null) onForegroundMessage(n.title ?? '', n.body ?? '');
      });
    } catch (error) {
      // Push is a convenience: never block the app because of it.
      debugPrint('Push notifications unavailable: $error');
    }
  }

  /// Call before signing out, while the session can still unregister the token.
  Future<void> stop() async {
    await _tokenRefresh?.cancel();
    await _foreground?.cancel();
    _tokenRefresh = null;
    _foreground = null;
    final token = _token;
    _token = null;
    if (token != null) {
      try {
        await _devices.unregister(token);
      } catch (_) {
        // The server drops dead tokens on its own.
      }
    }
  }

  String get _platform => defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
}
