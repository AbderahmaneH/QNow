import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../data/models/models.dart';
import '../data/repositories/notification_repository.dart';

/// System notifications for QNow.
///
/// Two delivery paths, so alerts work even before Firebase is set up:
///  * FCM push (app closed or in background) when google-services.json is
///    present and the send-push Edge Function is deployed;
///  * the app's Realtime inbox listener, which shows a local notification
///    when the app is running (see [NotificationsCubit]).
class PushService {
  static const channelId = 'qnow_queue';

  final _local = FlutterLocalNotificationsPlugin();
  final _opened = StreamController<Map<String, dynamic>>.broadcast();
  StreamSubscription<String>? _tokenRefresh;
  bool _initialised = false;

  /// True when Firebase initialised (google-services.json was bundled).
  bool fcmAvailable = false;

  /// Notification taps (data payload), to open the right screen.
  Stream<Map<String, dynamic>> get opened => _opened.stream;

  bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> init() async {
    if (_initialised || !_supported) return;
    _initialised = true;

    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_qnow'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) => _opened.add({'payload': r.payload}),
    );
    await _local
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            channelId,
            'Queue updates',
            description: 'Your turn and almost-your-turn alerts',
            importance: Importance.max,
          ),
        );

    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      scheduleMicrotask(() => _opened.add({'payload': launch!.notificationResponse?.payload}));
    }

    try {
      await Firebase.initializeApp();
      fcmAvailable = true;
      // Foreground FCM messages are shown by the Realtime path; taps on
      // system notifications land here.
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _opened.add(m.data));
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) scheduleMicrotask(() => _opened.add(initial.data));
    } catch (e) {
      fcmAvailable = false;
      debugPrint('QNow: Firebase not configured, push disabled ($e)');
    }
  }

  /// Whether the OS lets the app show notifications.
  Future<bool> enabled() async {
    if (!_supported) return false;
    if (Platform.isAndroid) {
      return await _local
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.areNotificationsEnabled() ??
          false;
    }
    if (fcmAvailable) {
      final s = await FirebaseMessaging.instance.getNotificationSettings();
      return s.authorizationStatus == AuthorizationStatus.authorized ||
          s.authorizationStatus == AuthorizationStatus.provisional;
    }
    return false;
  }

  /// Asks for permission (Android 13+ and iOS). Returns the result.
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    if (Platform.isAndroid) {
      final ok =
          await _local
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
      return ok;
    }
    if (fcmAvailable) {
      final s = await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
      return s.authorizationStatus == AuthorizationStatus.authorized ||
          s.authorizationStatus == AuthorizationStatus.provisional;
    }
    return await _local.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        ) ??
        false;
  }

  /// Registers this device's FCM token for the signed-in user.
  ///
  /// Uses classic registration tokens on purpose: the send-push Edge Function
  /// talks to the FCM HTTP v1 `messages:send` API, which takes these tokens.
  /// (firebase_messaging 17 deprecates them in favour of installation IDs.)
  Future<void> attach(NotificationRepository repo) async {
    if (!fcmAvailable) return;
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await repo.registerToken(token, Platform.isIOS ? 'ios' : 'android');
      await _tokenRefresh?.cancel();
      // ignore: deprecated_member_use
      _tokenRefresh = FirebaseMessaging.instance.onTokenRefresh.listen((t) {
        repo.registerToken(t, Platform.isIOS ? 'ios' : 'android').catchError((_) {});
      });
    } catch (e) {
      debugPrint('QNow: could not register push token ($e)');
    }
  }

  /// Stops pushes to this device for the user who is signing out.
  Future<void> detach(NotificationRepository repo) async {
    await _tokenRefresh?.cancel();
    _tokenRefresh = null;
    if (!fcmAvailable) return;
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await repo.unregisterToken(token);
    } catch (_) {
      /* best effort */
    }
  }

  Future<void> show(AppNotification n) async {
    if (!_initialised) return;
    final tag = (n.data['entry_id'] ?? n.id).toString();
    await _local.show(
      id: n.id & 0x7fffffff,
      title: n.title,
      body: n.body,
      payload: n.data['queue_id']?.toString(),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'Queue updates',
          channelDescription: 'Your turn and almost-your-turn alerts',
          importance: Importance.max,
          priority: n.isUrgent ? Priority.max : Priority.high,
          tag: tag,
          icon: '@drawable/ic_stat_qnow',
          color: const Color(0xFF3DBDB1),
          styleInformation: BigTextStyleInformation(n.body),
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.public,
        ),
        iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
      ),
    );
  }

  bool get appInForeground => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
}
