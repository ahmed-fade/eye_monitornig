import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/config/app_config.dart';
import '../../core/logging/app_logger.dart';
import '../../models/prediction.dart';
import 'api_endpoints.dart';

class AiApiClient {
  AiApiClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final http.Client _http;

  static const Duration _timeout = AppConfig.apiTimeout;

  Future<Map<String, dynamic>> getHealth() async {
    final res = await _get(AiApiEndpoints.health, authToken: null);
    return res;
  }

  bool get isEogServerConfigured =>
      AppConfig.eogServerBaseUrl.trim().isNotEmpty;

  Future<Map<String, dynamic>> getEogHealth() async {
    return _getEog(AiApiEndpoints.eogHealth);
  }

  Future<Map<String, dynamic>> getLatestEogPrediction({
    String deviceId = AppConfig.eogDeviceId,
    int limit = 1,
  }) async {
    return _getEog(AiApiEndpoints.eogLatest(deviceId, limit: limit));
  }

  Future<Map<String, dynamic>> getEogRawSignal({
    String deviceId = AppConfig.eogDeviceId,
  }) async {
    final uri = Uri.parse(
      '${AppConfig.eogServerBaseUrl.replaceAll(RegExp(r'/$'), '')}/raw/$deviceId',
    );
    return _getEog(uri);
  }

  Future<Map<String, dynamic>> startEogBaseline({String deviceId = AppConfig.eogDeviceId, String? idToken}) async {
    final uri = Uri.parse(
      '${AppConfig.eogServerBaseUrl.replaceAll(RegExp(r'/$'), '')}/baseline/$deviceId/start',
    );
    return _postEog(uri, const <String, dynamic>{}, idToken: idToken);
  }

  Future<Map<String, dynamic>> getEogBaselineStatus({String deviceId = AppConfig.eogDeviceId, String? idToken}) async {
    final uri = Uri.parse(
      '${AppConfig.eogServerBaseUrl.replaceAll(RegExp(r'/$'), '')}/baseline/$deviceId',
    );
    return _getEog(uri, idToken: idToken);
  }

  Future<Map<String, dynamic>> startEogCalibration({String deviceId = AppConfig.eogDeviceId}) =>
      _postEog(Uri.parse('${AppConfig.eogServerBaseUrl.replaceAll(RegExp(r'/$'), '')}/calibrate/$deviceId/start'), const <String, dynamic>{});

  Future<Map<String, dynamic>> getEogCalibrationStatus({String deviceId = AppConfig.eogDeviceId}) =>
      _getEog(Uri.parse('${AppConfig.eogServerBaseUrl.replaceAll(RegExp(r'/$'), '')}/calibrate/$deviceId'));

  Future<Map<String, dynamic>> startEogRecording(String label, {String deviceId = AppConfig.eogDeviceId, String? idToken}) =>
      _postEog(Uri.parse('${AppConfig.eogServerBaseUrl.replaceAll(RegExp(r'/$'), '')}/record/$deviceId/start?label=$label'), const <String, dynamic>{}, idToken: idToken);

  Future<Map<String, dynamic>> stopEogRecording({String deviceId = AppConfig.eogDeviceId, String? idToken}) =>
      _postEog(Uri.parse('${AppConfig.eogServerBaseUrl.replaceAll(RegExp(r'/$'), '')}/record/$deviceId/stop'), const <String, dynamic>{}, idToken: idToken);

  Future<Map<String, dynamic>> getEogRecordingStatus({String deviceId = AppConfig.eogDeviceId, String? idToken}) =>
      _getEog(Uri.parse('${AppConfig.eogServerBaseUrl.replaceAll(RegExp(r'/$'), '')}/record/$deviceId'), idToken: idToken);

  Future<PredictionResult> predictFromWindow({
    required List<double> samples,
    required int sampleRateHz,
    required DateTime windowStart,
    required double windowDurationSeconds,
    String channel = 'vertical_eog',
    String unit = 'adc_normalized',
    String? deviceId,
    double? ambientLightLux,
    String? authToken,
  }) async {
    final body = <String, dynamic>{
      'sample_rate_hz': sampleRateHz,
      'samples': samples,
      'channel': channel,
      'unit': unit,
      'window_start': windowStart.toUtc().toIso8601String(),
      'window_duration_seconds': windowDurationSeconds,
      if (deviceId != null) 'device_id': deviceId,
      if (ambientLightLux != null) 'ambient_light_lux': ambientLightLux,
    };

    final json = await _post(
      AiApiEndpoints.predict,
      body,
      authToken: authToken,
    );
    return PredictionResult.fromApiJson(
      json,
      windowStart: windowStart,
      windowDurationSeconds: windowDurationSeconds,
    );
  }

  Future<Map<String, dynamic>> _get(Uri uri, {String? authToken}) async {
    return _withRetry(() async {
      try {
        final res = await _http
            .get(uri, headers: _headers(authToken))
            .timeout(_timeout);
        return _decodeResponse(res);
      } on TimeoutException {
        throw const PredictionApiException('Request timed out. Check your connection and try again.', code: 'timeout');
      } on SocketException catch (e) {
        throw PredictionApiException('Network unavailable: ${e.message}', code: 'network');
      } on http.ClientException catch (e) {
        throw PredictionApiException('Network error: ${e.message}', code: 'network');
      }
    }, tag: 'API_GET');
  }

  Future<Map<String, dynamic>> _getEog(Uri uri, {String? idToken}) async {
    return _withRetry(() async {
      try {
        final res = await _http
            .get(uri, headers: _eogHeaders(idToken))
            .timeout(_timeout);
        return _decodeResponse(res);
      } on TimeoutException {
        throw const PredictionApiException(
          'EOG server request timed out. Check the server and network.',
          code: 'timeout',
        );
      } on SocketException catch (e) {
        throw PredictionApiException(
          'EOG server is unreachable: ${e.message}',
          code: 'network',
        );
      } on http.ClientException catch (e) {
        throw PredictionApiException(
          'EOG server network error: ${e.message}',
          code: 'network',
        );
      }
    }, tag: 'EOG_GET');
  }

  Future<Map<String, dynamic>> _post(
    Uri uri,
    Map<String, dynamic> body, {
    String? authToken,
  }) async {
    return _withRetry(() async {
      try {
        final res = await _http
            .post(uri, headers: _headers(authToken), body: jsonEncode(body))
            .timeout(_timeout);
        return _decodeResponse(res);
      } on TimeoutException {
        throw const PredictionApiException('Request timed out. Check your connection and try again.', code: 'timeout');
      } on SocketException catch (e) {
        throw PredictionApiException('Network unavailable: ${e.message}', code: 'network');
      } on http.ClientException catch (e) {
        throw PredictionApiException('Network error: ${e.message}', code: 'network');
      }
    }, tag: 'API_POST');
  }

  Future<Map<String, dynamic>> _postEog(Uri uri, Map<String, dynamic> body, {String? idToken}) async {
    return _withRetry(() async {
      try {
        final res = await _http
            .post(uri, headers: {..._eogHeaders(idToken), 'Content-Type': 'application/json'}, body: jsonEncode(body))
            .timeout(_timeout);
        return _decodeResponse(res);
      } on TimeoutException {
        throw const PredictionApiException('EOG server request timed out.', code: 'timeout');
      } on SocketException catch (e) {
        throw PredictionApiException('EOG server is unreachable: ${e.message}', code: 'network');
      } on http.ClientException catch (e) {
        throw PredictionApiException('EOG server network error: ${e.message}', code: 'network');
      }
    }, tag: 'EOG_POST');
  }

  Future<T> _withRetry<T>(Future<T> Function() op, {required String tag}) async {
    Object? lastError;
    var delay = AppConfig.networkRetryInitialDelay;
    for (var i = 0; i < AppConfig.networkRetryMaxAttempts; i++) {
      try {
        return await op();
      } catch (e) {
        lastError = e;
        final retryable = e is PredictionApiException && (e.isTimeout || e.isNetwork);
        AppLogger.error('API attempt ${i + 1} failed', tag: tag, error: e);
        if (!retryable || i == AppConfig.networkRetryMaxAttempts - 1) rethrow;
        await Future<void>.delayed(delay);
        delay *= 2;
      }
    }
    // ignore: only_throw_errors
    throw lastError!;
  }

  Map<String, String> _headers(String? authToken) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (authToken != null && authToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $authToken';
    }
    return headers;
  }

  /// [idToken] is the signed-in user's Firebase ID token, verified by the
  /// server (Authorization: Bearer). This replaces the old X-User-Id header,
  /// which the server could not verify and any client could spoof.
  Map<String, String> _eogHeaders([String? idToken]) {
    return {
      'Accept': 'application/json',
      if (idToken != null && idToken.isNotEmpty) 'Authorization': 'Bearer $idToken',
      if (AppConfig.eogApiKey.isNotEmpty) 'X-API-Key': AppConfig.eogApiKey,
    };
  }

  Map<String, dynamic> _decodeResponse(http.Response res) {
    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      } else if (decoded is Map) {
        data = decoded.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {
      data = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return data ?? <String, dynamic>{};
    }

    final detail = data?['detail']?.toString() ?? res.body;
    final code = data?['code']?.toString();
    final msg = detail.isNotEmpty ? detail : 'API error (${res.statusCode})';
    AppLogger.warning('API error response', tag: 'API', data: {'status': res.statusCode, 'code': code, 'detail': msg});
    throw PredictionApiException(msg, statusCode: res.statusCode, code: code);
  }

  void dispose() {
    _http.close();
  }
}
