import 'package:cloud_firestore/cloud_firestore.dart';

class PredictionResult {
  final String? id;
  final String prediction;
  final Map<String, double> probabilities;
  final String modelVersion;
  final String message;
  final String qualityStatus;
  final Map<String, dynamic> features;
  final DateTime windowStart;
  final double windowDurationSeconds;
  final DateTime createdAt;

  const PredictionResult({
    this.id,
    required this.prediction,
    required this.probabilities,
    required this.modelVersion,
    required this.message,
    required this.qualityStatus,
    required this.features,
    required this.windowStart,
    required this.windowDurationSeconds,
    required this.createdAt,
  });

  factory PredictionResult.fromApiJson(
    Map<String, dynamic> json, {
    required DateTime windowStart,
    required double windowDurationSeconds,
  }) {
    final rawProbs = json['probabilities'];
    final probs = <String, double>{};
    if (rawProbs is Map) {
      for (final entry in rawProbs.entries) {
        final v = entry.value;
        if (v is num) probs[entry.key.toString()] = v.toDouble();
      }
    }
    final rawFeatures = json['features'];
    return PredictionResult(
      prediction: (json['prediction'] as String?) ?? 'unknown',
      probabilities: probs,
      modelVersion: (json['model_version'] as String?) ?? 'unknown',
      message: (json['message'] as String?) ?? '',
      qualityStatus: (json['quality_status'] as String?) ?? 'unknown',
      features: rawFeatures is Map<String, dynamic>
          ? rawFeatures
          : rawFeatures is Map
              ? rawFeatures.map((k, v) => MapEntry(k.toString(), v))
              : const <String, dynamic>{},
      windowStart: windowStart,
      windowDurationSeconds: windowDurationSeconds,
      createdAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'prediction': prediction,
      'probabilities': probabilities,
      'modelVersion': modelVersion,
      'message': message,
      'qualityStatus': qualityStatus,
      'features': features,
      'windowStart': Timestamp.fromDate(windowStart),
      'windowDurationSeconds': windowDurationSeconds,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory PredictionResult.fromEogServerJson(
    Map<String, dynamic> json, {
    required String deviceId,
  }) {
    final predictions = json['predictions'];
    if (predictions is! List || predictions.isEmpty) {
      throw const PredictionApiException(
        'The EOG server has not produced a prediction yet.',
        code: 'no_prediction',
      );
    }

    final raw = predictions.last is Map
        ? (predictions.last as Map).map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};
    final features = <String, dynamic>{};
    final rawFeatures = raw['features'];
    if (rawFeatures is Map) {
      features.addAll(rawFeatures.map((k, v) => MapEntry(k.toString(), v)));
    }

    final receivedAt = (raw['received_at'] as num?)?.toDouble();
    final startSeconds = (raw['window_start_s'] as num?)?.toDouble() ?? 0;
    final endSeconds = (raw['window_end_s'] as num?)?.toDouble() ?? startSeconds;
    final received = receivedAt == null
        ? DateTime.now()
        : DateTime.fromMillisecondsSinceEpoch((receivedAt * 1000).round());
    final duration = (endSeconds - startSeconds).clamp(0, 120).toDouble();
    final problems = raw['quality_problems'] is List
        ? (raw['quality_problems'] as List).map((e) => e.toString()).toList()
        : const <String>[];
    final status = raw['status']?.toString() ?? 'unknown';
    final prediction = raw['predicted_class']?.toString() ?? status;
    final readableProblems = problems.map(_readableEogProblem).toList(growable: false);

    return PredictionResult(
      prediction: prediction,
      probabilities: const {},
      modelVersion: 'EOG server / $deviceId',
      message: readableProblems.isEmpty
          ? (status == 'ok'
              ? 'Signal received and analysed by the server.'
              : 'The signal is not usable. Check the electrodes and wiring.')
          : readableProblems.join(' • '),
      qualityStatus: status == 'ok' ? 'good' : status == 'bad_signal' ? 'poor' : status,
      features: features,
      windowStart: received.subtract(
        Duration(milliseconds: (duration * 1000).round()),
      ),
      windowDurationSeconds: duration,
      createdAt: received,
    );
  }

  static String _readableEogProblem(String problem) {
    final p = problem.toLowerCase();
    if (p.contains('flat')) return 'Signal is nearly flat — check the electrode connections';
    if (p.contains('clipped') || p.contains('range')) return 'Signal is out of range — check the wiring';
    if (p.contains('noise')) return 'High noise — secure the electrodes and stay still';
    if (p.contains('rms')) return 'Signal strength is not suitable — secure the electrodes';
    if (p.contains('blink')) return 'Not enough blinks detected in the analysis window';
    return problem;
  }

  factory PredictionResult.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return PredictionResult.fromMap(doc.id, doc.data() ?? const <String, dynamic>{});
  }

  factory PredictionResult.fromMap(String id, Map<String, dynamic> data) {
    DateTime parseDate(dynamic v) {
      if (v is Timestamp) return v.toDate();
      if (v is DateTime) return v;
      if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
      return DateTime.now();
    }

    final rawProbs = data['probabilities'];
    final probs = <String, double>{};
    if (rawProbs is Map) {
      for (final entry in rawProbs.entries) {
        final v = entry.value;
        if (v is num) probs[entry.key.toString()] = v.toDouble();
      }
    }
    final rawFeatures = data['features'];
    return PredictionResult(
      id: id,
      prediction: (data['prediction'] as String?) ?? 'unknown',
      probabilities: probs,
      modelVersion: (data['modelVersion'] as String?) ?? 'unknown',
      message: (data['message'] as String?) ?? '',
      qualityStatus: (data['qualityStatus'] as String?) ?? 'unknown',
      features: rawFeatures is Map<String, dynamic>
          ? rawFeatures
          : rawFeatures is Map
              ? rawFeatures.map((k, v) => MapEntry(k.toString(), v))
              : const <String, dynamic>{},
      windowStart: parseDate(data['windowStart']),
      windowDurationSeconds:
          (data['windowDurationSeconds'] as num?)?.toDouble() ?? 0.0,
      createdAt: parseDate(data['createdAt']),
    );
  }

  PredictionResult copyWith({String? id}) {
    return PredictionResult(
      id: id ?? this.id,
      prediction: prediction,
      probabilities: probabilities,
      modelVersion: modelVersion,
      message: message,
      qualityStatus: qualityStatus,
      features: features,
      windowStart: windowStart,
      windowDurationSeconds: windowDurationSeconds,
      createdAt: createdAt,
    );
  }

  bool get isInsufficient => prediction == 'insufficient_evidence';

  double get confidence {
    if (probabilities.isEmpty) return 0.0;
    return probabilities.values.reduce((a, b) => a > b ? a : b);
  }
}

class PredictionApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;

  const PredictionApiException(this.message, {this.statusCode, this.code});

  bool get isNetwork => statusCode == null && code == 'network';
  bool get isTimeout => code == 'timeout';
  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => 'PredictionApiException($statusCode, $code): $message';
}
