import '../../../core/config/app_config.dart';
import '../../../features/monitoring/data/signal_buffer.dart';
import '../../../models/prediction.dart';
import '../../../services/ai_api/api_client.dart';

class SignalWindow {
  final List<double> samples;
  final int sampleRateHz;
  final DateTime windowStart;
  final double windowDurationSeconds;
  final double? ambientLightLux;

  const SignalWindow({
    required this.samples,
    required this.sampleRateHz,
    required this.windowStart,
    required this.windowDurationSeconds,
    this.ambientLightLux,
  });
}

class PredictionRepository {
  PredictionRepository({AiApiClient? apiClient})
      : _apiClient = apiClient ?? AiApiClient();

  final AiApiClient _apiClient;

  /// Builds a contiguous window from the end of the signal buffer using the
  /// app/model contract (sample rate + duration). Returns null if insufficient.
  SignalWindow? buildWindowFromBuffer(SignalBuffer buffer) {
    if (buffer.samples.isEmpty) return null;

    final expectedSamples = (AppConfig.sampleRateHz * AppConfig.windowDurationSeconds)
        .round();
    if (expectedSamples <= 0) return null;
    if (buffer.samples.length < expectedSamples) return null;

    final windowSamples = buffer.samples.sublist(buffer.samples.length - expectedSamples);
    final values = windowSamples.map((s) => s.normalizedValue).toList(growable: false);
    final start = windowSamples.first.timestamp;
    final duration = windowSamples.length / AppConfig.sampleRateHz;
    final lux = buffer.latestLight?.lux;

    return SignalWindow(
      samples: values,
      sampleRateHz: AppConfig.sampleRateHz,
      windowStart: start,
      windowDurationSeconds: duration,
      ambientLightLux: lux,
    );
  }

  Future<PredictionResult> predictWindow(
    SignalWindow window, {
    String? authToken,
    String? deviceId,
  }) async {
    return _apiClient.predictFromWindow(
      samples: window.samples,
      sampleRateHz: window.sampleRateHz,
      windowStart: window.windowStart,
      windowDurationSeconds: window.windowDurationSeconds,
      deviceId: deviceId,
      ambientLightLux: window.ambientLightLux,
      authToken: authToken,
    );
  }

  Future<PredictionResult> getLatestFromEogServer({
    String deviceId = AppConfig.eogDeviceId,
    int limit = 1,
  }) async {
    final json = await _apiClient.getLatestEogPrediction(deviceId: deviceId, limit: limit);
    return PredictionResult.fromEogServerJson(json, deviceId: deviceId);
  }

  Future<Map<String, dynamic>> getEogDashboardData({String deviceId = AppConfig.eogDeviceId}) =>
      _apiClient.getLatestEogPrediction(deviceId: deviceId, limit: 10);

  Future<List<double>> getEogRawSignal({
    String deviceId = AppConfig.eogDeviceId,
  }) async {
    final json = await getEogRawInfo(deviceId: deviceId);
    final raw = json['adc_mv'];
    if (raw is! List) return const <double>[];
    return raw.whereType<num>().map((value) => value.toDouble()).toList(growable: false);
  }

  Future<Map<String, dynamic>> getEogRawInfo({String deviceId = AppConfig.eogDeviceId}) =>
      _apiClient.getEogRawSignal(deviceId: deviceId);

  Future<Map<String, dynamic>> startEogBaseline({String deviceId = AppConfig.eogDeviceId, String? idToken}) =>
      _apiClient.startEogBaseline(deviceId: deviceId, idToken: idToken);

  Future<Map<String, dynamic>> getEogBaselineStatus({String deviceId = AppConfig.eogDeviceId, String? idToken}) =>
      _apiClient.getEogBaselineStatus(deviceId: deviceId, idToken: idToken);

  Future<Map<String, dynamic>> startEogCalibration({String deviceId = AppConfig.eogDeviceId}) =>
      _apiClient.startEogCalibration(deviceId: deviceId);

  Future<Map<String, dynamic>> getEogCalibrationStatus({String deviceId = AppConfig.eogDeviceId}) =>
      _apiClient.getEogCalibrationStatus(deviceId: deviceId);

  Future<Map<String, dynamic>> startEogRecording(String label, {String deviceId = AppConfig.eogDeviceId, String? idToken}) =>
      _apiClient.startEogRecording(label, deviceId: deviceId, idToken: idToken);

  Future<Map<String, dynamic>> stopEogRecording({String deviceId = AppConfig.eogDeviceId, String? idToken}) =>
      _apiClient.stopEogRecording(deviceId: deviceId, idToken: idToken);

  Future<Map<String, dynamic>> getEogRecordingStatus({String deviceId = AppConfig.eogDeviceId, String? idToken}) =>
      _apiClient.getEogRecordingStatus(deviceId: deviceId, idToken: idToken);

  bool get isEogServerConfigured => _apiClient.isEogServerConfigured;

  void dispose() => _apiClient.dispose();
}
