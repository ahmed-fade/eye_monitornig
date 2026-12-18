import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Action ids used on wellness notifications.
class AlertActions {
  AlertActions._();
  static const gotIt = 'got_it';
  static const snooze = 'snooze';

  /// The notification body itself was tapped.
  static const tap = 'tap';
}

/// Name of the port that carries notification responses to the main isolate.
const String _alertPortName = 'eog_wellness_alert_port';

/// Android may run a notification *button* callback in a background isolate.
/// It cannot touch app state, so it forwards the response to the main
/// isolate through a named port. Must be top-level.
@pragma('vm:entry-point')
void wellnessNotificationBackgroundHandler(NotificationResponse response) {
  final port = IsolateNameServer.lookupPortByName(_alertPortName);
  port?.send(<String?>[response.payload, response.actionId]);
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  ReceivePort? _port;

  /// Called when the user taps a wellness notification or one of its buttons.
  /// `payload` is the alert kind name, `action` one of [AlertActions].
  void Function(String payload, String action)? onAlertAction;

  Future<void> initialize() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _onResponse,
      onDidReceiveBackgroundNotificationResponse:
          wellnessNotificationBackgroundHandler,
    );

    IsolateNameServer.removePortNameMapping(_alertPortName);
    _port?.close();
    _port = ReceivePort()
      ..listen((message) {
        if (message is List && message.length == 2) {
          _dispatch(message[0] as String?, message[1] as String?);
        }
      });
    IsolateNameServer.registerPortWithName(_port!.sendPort, _alertPortName);

    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  }

  void _onResponse(NotificationResponse response) =>
      _dispatch(response.payload, response.actionId);

  void _dispatch(String? payload, String? actionId) {
    if (payload == null || payload.isEmpty) return;
    final action = (actionId == null || actionId.isEmpty)
        ? AlertActions.tap
        : actionId;
    onAlertAction?.call(payload, action);
  }

  /// True when the user is looking at the app, so an in-app card is the
  /// better channel than a system notification.
  bool get isAppInForeground =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  /// Throttling lives in `FatigueAlertEngine`; this only displays. [id] lets a
  /// newer alert of the same type replace the previous one instead of piling up.
  /// [payload] identifies the alert kind when the user responds. With
  /// [withActions] the notification carries "Got it" / "Remind me later".
  Future<void> showEogAlert({
    required int id,
    required String title,
    required String body,
    String? payload,
    bool withActions = false,
  }) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'eog_alerts',
        'Eye health reminders',
        channelDescription: 'Break reminders and signal alerts',
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(body),
        actions: withActions
            ? const [
                AndroidNotificationAction(AlertActions.gotIt, 'Got it'),
                AndroidNotificationAction(
                  AlertActions.snooze,
                  'Remind me later',
                ),
              ]
            : null,
      ),
    );
    await _plugin.show(id, title, body, details, payload: payload);
  }
}
