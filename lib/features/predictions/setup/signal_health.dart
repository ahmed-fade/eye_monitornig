import '../../../models/prediction.dart';

enum SignalLevel { connecting, serverDown, appProblem, notSending, checking, bad, good }

/// What is going on with the glasses right now, in words a user can act on.
class SignalHealth {
  const SignalHealth(this.level, this.title, this.message);

  final SignalLevel level;
  final String title;
  final String message;

  bool get canRecord => level == SignalLevel.good;

  static const connecting = SignalHealth(
    SignalLevel.connecting,
    'Saying hello to your glasses…',
    'This takes a few seconds. If the server was asleep it can take up to a minute.',
  );

  static const notSending = SignalHealth(
    SignalLevel.notSending,
    "We can't hear your glasses",
    'Check that they are switched on and connected to WiFi. This updates by itself.',
  );

  static const checking = SignalHealth(
    SignalLevel.checking,
    'Checking your signal…',
    'Sit comfortably and blink naturally. We need about 10 seconds to be sure.',
  );

  static const good = SignalHealth(
    SignalLevel.good,
    'Your signal looks great',
    "Everything is ready. Start whenever you're comfortable.",
  );

  factory SignalHealth.fromError(Object error) {
    if (error is PredictionApiException) {
      if (error.statusCode == 404) return notSending;
      if (error.statusCode == 401) {
        return error.message.toLowerCase().contains('api key')
            ? const SignalHealth(
                SignalLevel.appProblem,
                "This app isn't allowed to reach the server",
                'The app was set up with the wrong server key. Please contact support.',
              )
            : const SignalHealth(
                SignalLevel.appProblem,
                'Please sign in again',
                'Your login has expired. Sign out from Settings, then sign back in.',
              );
      }
      if (error.isTimeout) {
        return const SignalHealth(
          SignalLevel.serverDown,
          'The server is waking up',
          'This can take up to a minute. Stay on this page and we will keep trying.',
        );
      }
      if (error.isNetwork) {
        return const SignalHealth(
          SignalLevel.serverDown,
          "We can't reach the server",
          'Check that your phone is connected to the internet. We will keep trying.',
        );
      }
    }
    return const SignalHealth(
      SignalLevel.serverDown,
      'The server is having a moment',
      'Nothing you did wrong. We will keep trying automatically.',
    );
  }

  /// Friendly version of the first problem reported by eog_quality.py.
  factory SignalHealth.fromProblems(List<String> problems) {
    final p = problems.join(' ').toLowerCase();
    String message;
    if (p.contains('flat')) {
      message = 'The sensor seems disconnected. Check that every wire is plugged in.';
    } else if (p.contains('adc limits') || p.contains('large swings')) {
      message = 'An electrode looks loose. Press each one gently onto your skin and hold still.';
    } else if (p.contains('mains')) {
      message = "There's electrical noise. Press the electrodes down and move away from chargers or cables.";
    } else if (p.contains('no blinks')) {
      message = "We can't see your blinks yet. Blink a few times. Still nothing? Check the electrodes near your eyes.";
    } else {
      message = 'Adjust the electrodes so they sit firmly on clean, dry skin.';
    }
    return SignalHealth(SignalLevel.bad, "The signal isn't clear yet", message);
  }
}

/// Turns successive `/latest` responses into a [SignalHealth].
///
/// "Is data arriving" is judged by `last_seen` changing between polls, and
/// "is the verdict recent" by comparing two server timestamps, so a wrong
/// clock on the phone doesn't matter.
class SignalHealthTracker {
  SignalHealthTracker({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  double? _lastSeen;
  DateTime? _changedAt;
  bool _hasMoved = false;

  static const silenceLimit = Duration(seconds: 7);
  static const verdictMaxAgeS = 16.0;

  SignalHealth update(Map<String, dynamic> latest) {
    final seen = (latest['last_seen'] as num?)?.toDouble();
    if (seen == null) return SignalHealth.notSending;
    final now = _now();
    if (_lastSeen != seen) {
      if (_lastSeen != null) _hasMoved = true;
      _lastSeen = seen;
      _changedAt = now;
    }
    if (now.difference(_changedAt!) > silenceLimit) {
      _hasMoved = false;
      return SignalHealth.notSending;
    }
    if (!_hasMoved) return SignalHealth.checking;

    final rows = latest['predictions'];
    if (rows is! List || rows.isEmpty || rows.last is! Map) return SignalHealth.checking;
    final row = rows.last as Map;
    final at = (row['received_at'] as num?)?.toDouble();
    if (at == null || seen - at > verdictMaxAgeS) return SignalHealth.checking;

    final problems = row['quality_problems'];
    if (problems is List && problems.isNotEmpty) {
      return SignalHealth.fromProblems([for (final p in problems) p.toString()]);
    }
    return SignalHealth.good;
  }
}
