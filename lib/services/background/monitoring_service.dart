import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/logging/app_logger.dart';

/// Keeps the app alive while the phone is locked or the app is in the
/// background, so polling and fatigue alerts keep working.
abstract class BackgroundKeepAlive {
  bool get isRunning;

  /// Called when Android ends the service on its own (e.g. the Android 15
  /// six-hour limit for `dataSync` services).
  void Function()? onStoppedBySystem;

  /// Starts keeping the app alive. Returns false when it is not possible
  /// (not Android, permission denied…); the app then simply behaves as before.
  Future<bool> start();
  Future<void> stop();
}

/// Used on non-Android platforms and in tests.
class NoopBackgroundKeepAlive implements BackgroundKeepAlive {
  @override
  void Function()? onStoppedBySystem;
  bool _running = false;

  @override
  bool get isRunning => _running;

  @override
  Future<bool> start() async => _running = true;

  @override
  Future<void> stop() async => _running = false;
}

/// Entry point of the service's own isolate. It deliberately does nothing:
/// all polling stays in the main isolate (which the running service keeps
/// alive), so no state has to be shared between isolates.
@pragma('vm:entry-point')
void monitoringStartCallback() {
  FlutterForegroundTask.setTaskHandler(_KeepAliveTaskHandler());
}

class _KeepAliveTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    if (isTimeout) FlutterForegroundTask.sendDataToMain('timeout');
  }

  @override
  void onNotificationPressed() => FlutterForegroundTask.launchApp();
}

/// Android foreground service (type `dataSync`) with a persistent
/// notification.
///
/// While it runs, the system Back button on the root screen *minimizes* the
/// app instead of closing it. Closing the activity would destroy the Dart
/// side (and the polling) while the service kept showing "monitoring".
/// Swiping the app away from recents stops the service (`stopWithTask`).
class AndroidForegroundKeepAlive
    with WidgetsBindingObserver
    implements BackgroundKeepAlive {
  static const _batteryPromptKey = 'battery_optimization_prompted';

  bool _running = false;

  @override
  void Function()? onStoppedBySystem;

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Call once from `main()` before `runApp`.
  static void init() {
    if (!isSupported) return;
    FlutterForegroundTask.initCommunicationPort();
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'eog_monitoring_service',
        channelName: 'Eye monitoring',
        channelDescription:
            'Shown while monitoring keeps running in the background.',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        // Without Dart code in the main isolate a restarted service is useless.
        allowAutoRestart: false,
        allowWakeLock: true,
        allowWifiLock: true,
        stopWithTask: true,
      ),
    );
  }

  @override
  bool get isRunning => _running;

  @override
  Future<bool> start() async {
    if (!isSupported) return false;
    if (_running) return true;
    try {
      if (await FlutterForegroundTask.checkNotificationPermission() !=
          NotificationPermission.granted) {
        await FlutterForegroundTask.requestNotificationPermission();
      }
      final result = await FlutterForegroundTask.startService(
        serviceTypes: const [ForegroundServiceTypes.dataSync],
        notificationTitle: 'Eye monitoring is running',
        notificationText: 'Watching for signs of eye fatigue. Tap to open.',
        callback: monitoringStartCallback,
      );
      if (result is ServiceRequestFailure) {
        AppLogger.warning(
          'Background service did not start',
          tag: 'BACKGROUND',
          data: result.error,
        );
        return false;
      }
      _running = true;
      FlutterForegroundTask.addTaskDataCallback(_onTaskData);
      WidgetsBinding.instance.addObserver(this);
      await _promptBatteryOptimizationOnce();
      return true;
    } catch (e) {
      AppLogger.warning(
        'Background service failed',
        tag: 'BACKGROUND',
        data: e,
      );
      return false;
    }
  }

  @override
  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    WidgetsBinding.instance.removeObserver(this);
    FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    try {
      await FlutterForegroundTask.stopService();
    } catch (e) {
      AppLogger.warning(
        'Background service did not stop cleanly',
        tag: 'BACKGROUND',
        data: e,
      );
    }
  }

  void _onTaskData(Object data) {
    if (data == 'timeout' && _running) {
      _running = false;
      WidgetsBinding.instance.removeObserver(this);
      onStoppedBySystem?.call();
    }
  }

  /// Back on the root screen: keep the app (and the polling) alive.
  @override
  Future<bool> didPopRoute() async {
    if (!_running) return false;
    FlutterForegroundTask.minimizeApp();
    return true;
  }

  /// Some phone makers kill background services unless the app is exempt from
  /// battery optimization. Open the system page once, never nag.
  Future<void> _promptBatteryOptimizationOnce() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_batteryPromptKey) == true) return;
      if (await FlutterForegroundTask.isIgnoringBatteryOptimizations) return;
      await prefs.setBool(_batteryPromptKey, true);
      await FlutterForegroundTask.openIgnoreBatteryOptimizationSettings();
    } catch (_) {}
  }
}
