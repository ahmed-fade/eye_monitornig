import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/config/app_config.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../models/prediction.dart';
import '../../../models/session.dart';
import '../../authentication/presentation/auth_provider.dart';
import '../../device/presentation/ble_provider.dart';
import '../../history/data/session_repository.dart';
import '../../history/presentation/session_provider.dart';
import '../../monitoring/presentation/monitoring_provider.dart';
import '../data/prediction_repository.dart';
import '../domain/fatigue_alert_engine.dart';
import '../domain/fatigue_label.dart';
import '../setup/signal_health.dart';
import '../../../services/background/monitoring_service.dart';
import '../../../services/notifications/notification_service.dart';
import '../../../shared/widgets/wellness_alert_card.dart';

class PredictionProvider extends ChangeNotifier {
  PredictionProvider({
    required PredictionRepository repository,
    required MonitoringProvider monitoringProvider,
    required BleProvider bleProvider,
    AuthProvider? authProvider,
    SessionProvider? sessionProvider,
    SessionRepositoryBase? sessionRepository,
    BackgroundKeepAlive? keepAlive,
  }) : _keepAlive = keepAlive ?? NoopBackgroundKeepAlive(),
       _repository = repository,
       _monitoringProvider = monitoringProvider,
       _bleProvider = bleProvider,
       _authProvider = authProvider,
       _sessionProvider = sessionProvider,
       _sessionRepository = sessionRepository {
    NotificationService.instance.onAlertAction = _onNotificationAction;
    _keepAlive.onStoppedBySystem = _onBackgroundStoppedBySystem;
  }
  // Polling used to start the instant the provider was constructed, whether
  // or not anyone had claimed the device for themselves. That meant a user
  // who was done kept quietly polling in the background and would be shown
  // "device in use by another account" the moment anybody else claimed the
  // glasses. Polling now only runs while *this* user has an active wearing
  // session they started themselves (see startWearingSession/stopWearingSession).

  final PredictionRepository _repository;
  final MonitoringProvider _monitoringProvider;
  final BleProvider _bleProvider;
  final AuthProvider? _authProvider;
  final SessionProvider? _sessionProvider;
  final SessionRepositoryBase? _sessionRepository;
  final BackgroundKeepAlive _keepAlive;
  Timer? _pollTimer;
  final FatigueAlertEngine _alertEngine = FatigueAlertEngine();

  PredictionResult? _latestResult;
  List<double> _eogSignal = const <double>[];
  bool _baselineRunning = false;
  double _baselineCollected = 0;
  double _baselineTotal = 120;
  String? _baselineError;
  List<Map<String, dynamic>> _serverHistory = const <Map<String, dynamic>>[];
  double? _adcMin;
  double? _adcMax;
  double? _serverGain;
  int _serverGaps = 0;
  bool _calibrationRunning = false;
  double _calibrationCollected = 0;
  double _calibrationTotal = 60;
  Map<String, dynamic>? _calibrationResult;
  bool _recording = false;
  String? _recordingLabel;
  double _recordingSeconds = 0;
  int _recordingGaps = 0;
  String? _errorMessage;
  bool _isLoading = false;
  bool _wearingSession = false;
  bool _isStarting = false;

  PredictionResult? get latestResult => _latestResult;
  List<double> get eogSignal => _eogSignal;
  bool get baselineRunning => _baselineRunning;
  double get baselineCollected => _baselineCollected;
  double get baselineTotal => _baselineTotal;
  String? get baselineError => _baselineError;
  List<Map<String, dynamic>> get serverHistory => _serverHistory;
  double? get adcMin => _adcMin;
  double? get adcMax => _adcMax;
  double? get serverGain => _serverGain;
  int get serverGaps => _serverGaps;
  bool get calibrationRunning => _calibrationRunning;
  double get calibrationCollected => _calibrationCollected;
  double get calibrationTotal => _calibrationTotal;
  Map<String, dynamic>? get calibrationResult => _calibrationResult;
  bool get recording => _recording;
  String? get recordingLabel => _recordingLabel;
  double get recordingSeconds => _recordingSeconds;
  int get recordingGaps => _recordingGaps;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;
  bool get isEogServerMode => _repository.isEogServerConfigured;

  /// True from the moment this user taps "Start wearing session" (claims the
  /// device + records their baseline) until they stop, or someone else
  /// claims the device out from under them. Live polling only runs while
  /// this is true, so an idle user is never shown another account's data.
  bool get isWearingSession => _wearingSession;
  bool get isStarting => _isStarting;

  int get requiredSamples =>
      (_monitoringProvider.buffer.sampleRateHz *
              _monitoringProvider.buffer.windowSeconds)
          .round();

  int get availableSamples => _monitoringProvider.buffer.samples.length;

  bool get canAnalyze =>
      !_isLoading &&
      (_repository.isEogServerConfigured ||
          (availableSamples >= requiredSamples && requiredSamples > 0));

  String? get analyzeBlockReason {
    if (_isLoading) return 'Analysis in progress';
    if (_repository.isEogServerConfigured) {
      return 'Reads the latest 10-second result produced by the EOG server.';
    }
    if (_monitoringProvider.buffer.samples.isEmpty) {
      return 'No signal data available. Connect a device and start monitoring first.';
    }
    if (availableSamples < requiredSamples) {
      return 'Collecting signal… $availableSamples of $requiredSamples samples.';
    }
    return null;
  }

  Future<bool> analyzeCurrentWindow() async {
    if (_isLoading) return false;
    if (_repository.isEogServerConfigured) {
      return refreshLatestFromEogServer();
    }
    final window = _repository.buildWindowFromBuffer(
      _monitoringProvider.buffer,
    );
    if (window == null) {
      _errorMessage = analyzeBlockReason ?? 'Not enough signal data yet.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      String? token;
      try {
        token = await _tryGetIdToken();
      } catch (_) {
        token = null;
      }
      final result = await _repository.predictWindow(
        window,
        authToken: token,
        deviceId: _bleProvider.connectedDevice?.id,
      );
      _latestResult = result;
      await _persistIfPossible(result);
      _isLoading = false;
      notifyListeners();
      return true;
    } on PredictionApiException catch (e) {
      AppLogger.error('Prediction API error', tag: 'PREDICT', error: e);
      _errorMessage = _friendlyApiError(e);
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      AppLogger.error('Unexpected prediction error', tag: 'PREDICT', error: e);
      _errorMessage = 'Something went wrong. Please try again.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> refreshLatestFromEogServer({bool silent = false}) async {
    if (_isLoading || !_repository.isEogServerConfigured) return false;
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      try {
        final rawInfo = await _repository.getEogRawInfo();
        final raw =
            (rawInfo['adc_mv'] as List?)
                ?.whereType<num>()
                .map((v) => v.toDouble())
                .toList() ??
            const <double>[];
        if (raw.isNotEmpty) {
          _adcMin = raw.reduce((a, b) => a < b ? a : b);
          _adcMax = raw.reduce((a, b) => a > b ? a : b);
        }
        _eogSignal = _normalizeForChart(raw);
      } catch (_) {
        // Keep the last chart while the server is waking up or reconnecting.
      }
      try {
        final dashboard = await _repository.getEogDashboardData();
        final activeUid = dashboard['active_uid']?.toString();
        final myUid = _authProvider?.user?.uid;
        final ownedByOther =
            activeUid != null &&
            activeUid.isNotEmpty &&
            myUid != null &&
            activeUid != myUid;
        if (ownedByOther && _wearingSession) {
          // Someone else claimed the device mid-session: end OUR session and
          // say so once, instead of quietly polling forever and showing a
          // permanent "device in use" banner. Never display their data.
          await _endSessionClaimedByOther();
          return true;
        } else if (!ownedByOther) {
          final history = dashboard['predictions'];
          _serverHistory = history is List
              ? history
                    .whereType<Map>()
                    .map((row) => row.map((k, v) => MapEntry(k.toString(), v)))
                    .toList(growable: false)
              : const <Map<String, dynamic>>[];
          _serverGaps = (dashboard['gaps'] as num?)?.toInt() ?? 0;
          if (_serverHistory.isNotEmpty) {
            _serverGain = (_serverHistory.last['gain'] as num?)?.toDouble();
          }
        }
      } catch (_) {
        // Keep the last table while the service wakes up.
      }
      await _refreshBaselineStatus();
      await _refreshServerTools();
      final result = await _repository.getLatestFromEogServer();
      _latestResult = result;
      await _notifyIfNeeded(result);
      await _persistIfPossible(result);
      if (!silent) {
        _isLoading = false;
      }
      notifyListeners();
      return true;
    } on PredictionApiException catch (e) {
      if (!silent || e.code != 'no_prediction') {
        AppLogger.error('EOG server error', tag: 'EOG_SERVER', error: e);
        _errorMessage = _friendlyApiError(e);
      }
      if (!silent) {
        _isLoading = false;
        notifyListeners();
      }
      return false;
    } catch (e) {
      if (!silent) {
        AppLogger.error(
          'Unexpected EOG server error',
          tag: 'EOG_SERVER',
          error: e,
        );
        _errorMessage = 'Could not reach the EOG server. Check the connection and try again.';
        _isLoading = false;
        notifyListeners();
      }
      return false;
    }
  }

  Future<void> _persistIfPossible(PredictionResult result) async {
    try {
      final uid = _authProvider?.user?.uid;
      final session = _sessionProvider?.currentSession;
      final repo = _sessionRepository;
      if (uid == null || session == null || repo == null) return;
      await repo.savePrediction(
        uid: uid,
        sessionId: session.id,
        prediction: result,
      );
    } catch (e) {
      AppLogger.warning(
        'Failed to persist prediction (best-effort)',
        tag: 'PREDICT',
        data: e,
      );
      // Prediction is still shown to user; persistence is best-effort.
    }
  }

  Future<String?> _tryGetIdToken() async {
    try {
      return await _authProvider?.getIdToken();
    } catch (_) {
      return null;
    }
  }

  String _friendlyApiError(PredictionApiException e) {
    if (e.isTimeout)
      return 'Request timed out. Check your connection and try again.';
    if (e.isNetwork) return 'No internet connection. Please try again.';
    if (e.isUnauthorized) return 'Your session expired. Please sign in again.';
    if (e.statusCode == 422) return 'The server rejected this signal window.';
    if (e.code == 'no_prediction') {
      return 'No result yet — it takes about 10 seconds.';
    }
    if (e.statusCode != null && e.statusCode! >= 500) {
      return 'The AI service is temporarily unavailable. Try again in a moment.';
    }
    final message = e.message.trim();
    if (message.isEmpty || message.length > 90) {
      return 'Something went wrong. Please try again.';
    }
    return message;
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void clearResult() {
    _latestResult = null;
    _eogSignal = const <double>[];
    _errorMessage = null;
    notifyListeners();
  }

  List<double> _normalizeForChart(List<double> raw) {
    if (raw.isEmpty) return const <double>[];
    final step = raw.length > 240 ? raw.length / 240 : 1.0;
    final sampled = <double>[];
    for (var i = 0; i < raw.length; i += step.ceil()) {
      sampled.add(raw[i]);
    }
    final minValue = sampled.reduce((a, b) => a < b ? a : b);
    final maxValue = sampled.reduce((a, b) => a > b ? a : b);
    final span = maxValue - minValue;
    if (span <= 0) return List<double>.filled(sampled.length, 0.5);
    return sampled
        .map((v) {
          final normalized = ((v - minValue) / span).clamp(0.0, 1.0).toDouble();
          return AppConfig.eogInvert ? 1.0 - normalized : normalized;
        })
        .toList(growable: false);
  }

  Future<void> _notifyIfNeeded(PredictionResult result) async {
    final prediction = result.prediction.toLowerCase();
    final poorSignal =
        result.qualityStatus == 'poor' || prediction.contains('bad signal');
    final state = poorSignal
        ? FatigueState.badSignal
        : fatigueStateOf(prediction);
    // The engine runs on the *server's* timestamp of the window, never on the
    // phone clock, so a sleeping phone is not mistaken for a break.
    final alert = _alertEngine.onResult(
      key: 'alert-${result.createdAt.millisecondsSinceEpoch}',
      state: state,
      now: result.createdAt,
    );
    if (alert == null) return;
    if (NotificationService.instance.isAppInForeground) {
      showWellnessAlertCard(
        alert,
        onAcknowledge: () => _alertEngine.acknowledge(kind: alert.kind),
        onSnooze: () => _alertEngine.snooze(kind: alert.kind),
      );
    } else {
      await NotificationService.instance.showEogAlert(
        id: 1000 + alert.kind.index,
        title: alert.title,
        body: alert.message,
        payload: alert.kind.name,
        withActions: true,
      );
    }
  }

  /// A tap or button press on a system notification.
  void _onNotificationAction(String payload, String action) {
    final kind = WellnessAlertKind.values.asNameMap()[payload];
    if (kind == null) return;
    if (action == AlertActions.snooze) {
      _alertEngine.snooze(kind: kind);
    } else {
      _alertEngine.acknowledge(kind: kind); // "Got it" or tapping the body
    }
  }

  void _onBackgroundStoppedBySystem() {
    _sessionProvider?.holdInBackground = false;
    NotificationService.instance.showEogAlert(
      id: 1100,
      title: 'Background monitoring paused',
      body:
          'Android limits background monitoring to about 6 hours. '
          'Open the app to continue.',
    );
  }

  /// Puts the glasses "in use": claims the device as this signed-in user,
  /// records a fresh 2-minute personal baseline (EOG drifts session to
  /// session, so a stale baseline silently produces wrong results — see the
  /// project audit), then starts polling for live results and opens the
  /// Firestore history session. This single action replaces separately
  /// tapping Baseline, then Start session, then waiting for polling to
  /// "just happen" in the background.
  Future<bool> startWearingSession({bool withBaseline = true}) async {
    if (!_repository.isEogServerConfigured || _wearingSession || _isStarting)
      return false;
    final uid = _authProvider?.user?.uid;
    if (uid == null) {
      _errorMessage = 'Please sign in again to continue.';
      notifyListeners();
      return false;
    }
    _baselineError = null;
    _latestResult = null;
    _isStarting = true;
    notifyListeners();
    try {
      if (withBaseline) {
        await startBaseline();
        if (!_baselineRunning) return false;
      }
      await _sessionProvider?.startSession(
        uid: uid,
        deviceId: AppConfig.eogDeviceId,
      );
      _wearingSession = true;
      // Keep polling and alerts alive when the screen locks or the app is
      // backgrounded. If it cannot start, behaviour is simply as before.
      final kept = await _keepAlive.start();
      _sessionProvider?.holdInBackground = kept;
    } finally {
      _isStarting = false;
      notifyListeners();
    }

    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(AppConfig.eogPollInterval, (_) {
      refreshLatestFromEogServer(silent: true);
    });
    await refreshLatestFromEogServer(silent: true);
    return true;
  }

  /// Ends the current wearing session: stops polling and closes the
  /// Firestore history session. Does not touch the device's server-side
  /// claim — the next "Start wearing session" (by anyone) reclaims it.
  Future<void> stopWearingSession() async {
    if (!_wearingSession) return;
    _pollTimer?.cancel();
    _pollTimer = null;
    _wearingSession = false;
    _alertEngine.reset();
    _sessionProvider?.holdInBackground = false;
    await _keepAlive.stop();
    await _sessionProvider?.stopSession();
    notifyListeners();
  }

  Future<void> _endSessionClaimedByOther() async {
    _pollTimer?.cancel();
    _pollTimer = null;
    _wearingSession = false;
    _alertEngine.reset();
    _sessionProvider?.holdInBackground = false;
    await _keepAlive.stop();
    _latestResult = null;
    _eogSignal = const <double>[];
    _adcMin = null;
    _adcMax = null;
    _isLoading = false;
    await _sessionProvider?.stopSession(status: SessionStatus.interrupted);
    showAppSnackBar(
      'Session ended — the glasses were claimed by another account.',
      isError: true,
    );
    notifyListeners();
  }

  Future<void> startBaseline() async {
    if (!_repository.isEogServerConfigured || _baselineRunning) return;
    _baselineError = null;
    notifyListeners();
    try {
      final idToken = await _tryGetIdToken();
      await _repository.startEogBaseline(idToken: idToken);
      _baselineRunning = true;
      _baselineCollected = 0;
      _baselineTotal = 120;
    } catch (e) {
      final why = SignalHealth.fromError(e);
      _baselineError = '${why.title}. ${why.message}';
    }
    notifyListeners();
  }

  Future<void> _refreshBaselineStatus() async {
    try {
      final idToken = await _tryGetIdToken();
      final status = await _repository.getEogBaselineStatus(idToken: idToken);
      _baselineRunning = status['running'] == true;
      _baselineCollected = (status['collected_s'] as num?)?.toDouble() ?? 0;
      _baselineTotal = (status['total_s'] as num?)?.toDouble() ?? 120;
      _baselineError = status['error'] == null ? null : "Your baseline was a bit too noisy to use. Stop the session, check the electrodes and let's try again.";
    } catch (_) {
      // Baseline status is optional; prediction and waveform remain usable.
    }
  }

  Future<void> startCalibration() async {
    try {
      await _repository.startEogCalibration();
      _calibrationRunning = true;
      _calibrationCollected = 0;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> startRecording(String label) async {
    try {
      final idToken = await _tryGetIdToken();
      await _repository.startEogRecording(label, idToken: idToken);
      _recording = true;
      _recordingLabel = label;
      _recordingSeconds = 0;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> stopRecording() async {
    try {
      final idToken = await _tryGetIdToken();
      await _repository.stopEogRecording(idToken: idToken);
      _recording = false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _refreshServerTools() async {
    try {
      final calibration = await _repository.getEogCalibrationStatus();
      _calibrationRunning = calibration['running'] == true;
      _calibrationCollected =
          (calibration['collected_s'] as num?)?.toDouble() ?? 0;
      _calibrationTotal = (calibration['total_s'] as num?)?.toDouble() ?? 60;
      _calibrationResult = calibration['result'] is Map
          ? (calibration['result'] as Map).map(
              (k, v) => MapEntry(k.toString(), v),
            )
          : null;
    } catch (_) {}
    try {
      final idToken = await _tryGetIdToken();
      final recording = await _repository.getEogRecordingStatus(
        idToken: idToken,
      );
      _recording = recording['recording'] == true;
      final current = recording['current'];
      if (current is Map) {
        _recordingLabel = current['label']?.toString();
        _recordingSeconds = (current['seconds'] as num?)?.toDouble() ?? 0;
        _recordingGaps = (current['gaps'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _keepAlive.stop();
    if (NotificationService.instance.onAlertAction == _onNotificationAction) {
      NotificationService.instance.onAlertAction = null;
    }
    _repository.dispose();
    super.dispose();
  }
}
