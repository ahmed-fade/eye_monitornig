import '../../core/config/app_config.dart';

class AiApiEndpoints {
  AiApiEndpoints._();

  static String get baseUrl => AppConfig.aiApiBaseUrl;

  static Uri get health => Uri.parse('$baseUrl/health');
  static Uri get model => Uri.parse('$baseUrl/v1/model');
  static Uri get predict => Uri.parse('$baseUrl/v1/predict');

  static String get eogBaseUrl => AppConfig.eogServerBaseUrl;

  static Uri get eogHealth => Uri.parse('$eogBaseUrl/health');

  static Uri eogLatest(String deviceId, {int limit = 1}) => Uri.parse(
    '$eogBaseUrl/latest/${Uri.encodeComponent(deviceId)}?limit=$limit',
  );

  static Uri eogRaw(String deviceId) =>
      Uri.parse('$eogBaseUrl/raw/${Uri.encodeComponent(deviceId)}');
}
