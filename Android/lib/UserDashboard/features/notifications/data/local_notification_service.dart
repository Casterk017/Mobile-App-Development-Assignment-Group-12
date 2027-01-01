import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Platform-agnostic interface for showing native OS heads-up notifications.
/// Kept injectable so widget/unit tests run without platform plugins.
abstract interface class StudentSystemNotifier {
  Future<void> ensurePermission();
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  });
}

/// Native Android/iOS local heads-up notification presenter powered by
/// `flutter_local_notifications`. Works while the app is open/resumed without
/// requiring Firebase Cloud Messaging.
class LocalNotificationService implements StudentSystemNotifier {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String androidChannelId = 'campussafe_alerts';
  static const String androidChannelName = 'CampusSafe Alerts';
  static const String androidChannelDescription =
      'Real-time alerts for incident report updates and campus chat messages.';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _permissionRequested = false;

  bool get _isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> initialize() async {
    if (_initialized || !_isSupportedPlatform) return;
    try {
      const androidSettings = AndroidInitializationSettings(
        '@drawable/ic_stat_campussafe',
      );
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      await _plugin.initialize(
        const InitializationSettings(
          android: androidSettings,
          iOS: darwinSettings,
        ),
      );

      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          androidChannelId,
          androidChannelName,
          description: androidChannelDescription,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );
      _initialized = true;
    } catch (_) {
      // Never crash app startup if the platform plugin is unavailable.
    }
  }

  @override
  Future<void> ensurePermission() async {
    if (!_isSupportedPlatform || _permissionRequested) return;
    _permissionRequested = true;
    try {
      await initialize();
      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidImpl?.requestNotificationsPermission();

      final iosImpl = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await iosImpl?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (_) {
      // Ignore permission prompt failures on older/headless environments.
    }
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_isSupportedPlatform) return;
    try {
      await initialize();
      if (!_initialized) return;

      const androidDetails = AndroidNotificationDetails(
        androidChannelId,
        androidChannelName,
        channelDescription: androidChannelDescription,
        icon: '@drawable/ic_stat_campussafe',
        importance: Importance.high,
        priority: Priority.high,
        ticker: 'CampusSafe',
        styleInformation: BigTextStyleInformation(''),
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      await _plugin.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: androidDetails,
          iOS: darwinDetails,
        ),
        payload: payload,
      );
    } catch (_) {
      // Best-effort OS popup; the in-app banner still displays cleanly.
    }
  }
}
