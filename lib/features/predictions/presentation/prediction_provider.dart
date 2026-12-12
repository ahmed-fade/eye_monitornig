import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/config/app_config.dart';
import '../../../core/logging/app_logger.dart';
import '../../../models/prediction.dart';
import '../../authentication/presentation/auth_provider.dart';
import '../../device/presentation/ble_provider.dart';
import '../../history/data/session_repository.dart';
import '../../history/presentation/session_provider.dart';
import '../../monitoring/presentation/monitoring_provider.dart';
import '../data/prediction_repository.dart';
import '../../../services/notifications/notification_service.dart';

class PredictionProvider extends ChangeNotifier {
  PredictionProvider({
    required PredictionRepository repository,
    required MonitoringProvider monitoringProvider,
    required BleProvider bleProvider,
    AuthProvider? authProvider,
    SessionProvider? sessionProvider,
    SessionRepositoryBase? sessionRepository,
  })  : _repository = repository,
        _monitoringProvider = monitoringProvider,
        _bleProvider = bleProvider,
        _authProvider = authProvider,
        _sessionProvider = sessionProvider,
        _sessionRepository = sessionRepository {
    if (_repository.isEogServerConfigured) {
      _pollTimer = Timer.periodic(AppConfig.eogPollInterval, (_) {
        refreshLatestFromEogServer(silent: true);
      });
      refreshLatestFromEogServer(silent: true);
    }
  }

  final PredictionRepository _repository;
  final MonitoringProvider _monitoringProvider;
  final BleProvider _bleProvider;
  final AuthProvider? _authProvider;
  final SessionProvider? _sessionProvider;
  final SessionRepositoryBase? _sessionRepository;
  Timer? _pollTimer;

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

  int get requiredSamples =>
      (_monitoringProvider.buffer.sampleRateHz *
              _monitoringProvider.buffer.windowSeconds)
          .round();

  int get availableSamples => _monitoringProvider.buffer.samples.length;

  bool get canAnalyze => !_isLoading &&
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
    final window = _repository.buildWindowFromBuffer(_monitoringProvider.buffer);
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
        final raw = (rawInfo['adc_mv'] as List?)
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
        AppLogger.error('Unexpected EOG server error', tag: 'EOG_SERVER', error: e);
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
      AppLogger.warning('Failed to persist prediction (best-effort)', tag: 'PREDICT', data: e);
      // Prediction is still shown to user; persistence is best-effort.
    }
  }

  Future<String?> _tryGetIdToken() async {
    try {
      final user = _authProvider?.user;
      // If user model exposes Firebase token in future, prefer it; avoid hard dependency.
      return null;
    } catch (_) {
      return null;
    }
  }

  String _friendlyApiError(PredictionApiException e) {
    if (e.isTimeout) return 'Request timed out. Check your connection and try again.';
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
    final poorSignal = result.qualityStatus == 'poor' || prediction.contains('bad signal');
    final fatigue = prediction.contains('fatigue') ||
        prediction.contains('tired') ||
        prediction.contains('drowsy');
    final resultKey = 'alert-${result.createdAt.millisecondsSinceEpoch}';
    if (poorSignal) {
      await NotificationService.instance.showEogAlert(
        key: resultKey,
        title: 'Weak signal',
        body: 'Check that the electrodes and wires are fixed properly.',
      );
    } else if (fatigue) {
      await NotificationService.instance.showEogAlert(
        key: resultKey,
        title: 'Eye fatigue detected',
        body: 'Take a short break and rest your eyes.',
      );
    }
  }

  Future<void> startBaseline() async {
    if (!_repository.isEogServerConfigured || _baselineRunning) return;
    _baselineError = null;
    notifyListeners();
    try {
      await _repository.startEogBaseline();
      _baselineRunning = true;
      _baselineCollected = 0;
      _baselineTotal = 120;
    } catch (_) {
      _baselineError = 'Could not start the baseline. Make sure the ESP32 is sending data.';
    }
    notifyListeners();
  }

  Future<void> _refreshBaselineStatus() async {
    try {
      final status = await _repository.getEogBaselineStatus();
      _baselineRunning = status['running'] == true;
      _baselineCollected = (status['collected_s'] as num?)?.toDouble() ?? 0;
      _baselineTotal = (status['total_s'] as num?)?.toDouble() ?? 120;
      _baselineError = status['error']?.toString();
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
      await _repository.startEogRecording(label);
      _recording = true;
      _recordingLabel = label;
      _recordingSeconds = 0;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> stopRecording() async {
    try {
      await _repository.stopEogRecording();
      _recording = false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _refreshServerTools() async {
    try {
      final calibration = await _repository.getEogCalibrationStatus();
      _calibrationRunning = calibration['running'] == true;
      _calibrationCollected = (calibration['collected_s'] as num?)?.toDouble() ?? 0;
      _calibrationTotal = (calibration['total_s'] as num?)?.toDouble() ?? 60;
      _calibrationResult = calibration['result'] is Map
          ? (calibration['result'] as Map).map((k, v) => MapEntry(k.toString(), v))
          : null;
    } catch (_) {}
    try {
      final recording = await _repository.getEogRecordingStatus();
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
    _repository.dispose();
    super.dispose();
  }
}
