import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  String? _lastAlertKey;
  DateTime? _lastAlertAt;

  Future<void> initialize() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await _plugin.initialize(settings);
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  Future<void> showEogAlert({required String key, required String title, required String body}) async {
    if (_lastAlertKey == key) return;
    final now = DateTime.now();
    if (_lastAlertAt != null && now.difference(_lastAlertAt!) < const Duration(minutes: 3)) return;
    _lastAlertKey = key;
    _lastAlertAt = now;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'eog_alerts',
        'EOG alerts',
        channelDescription: 'Fatigue and EOG signal alerts',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    await _plugin.show(1001, title, body, details);
  }
}
