import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../models/prediction.dart';
import '../data/prediction_repository.dart';
import 'setup_store.dart';
import 'signal_health.dart';

/// Drives the Server tab: watches signal health, runs the baseline and the
/// rested / tired recordings, and remembers which first-time steps are done.
class SetupController extends ChangeNotifier {
  SetupController({
    required PredictionRepository repository,
    required SetupStore store,
    required this.uid,
    required Future<String?> Function() idToken,
    DateTime Function()? now,
  })  : _repo = repository,
        _store = store,
        _idToken = idToken,
        _now = now ?? DateTime.now,
        _tracker = SignalHealthTracker(now: now);

  final PredictionRepository _repo;
  final SetupStore _store;
  final Future<String?> Function() _idToken;
  final DateTime Function() _now;
  final SignalHealthTracker _tracker;
  final String uid;

  static const recordingTargetS = 180.0;
  static const badSignalLimit = Duration(seconds: 20);

  Timer? _timer;
  bool _polling = false;
  bool _disposed = false;

  bool loaded = false;
  Set<SetupStep> done = {};
  SignalHealth health = SignalHealth.connecting;

  /// The step being recorded right now, or null.
  SetupStep? active;
  double activeSeconds = 0;
  double activeTotal = recordingTargetS;
  bool busy = false;

  /// Why the last attempt didn't work, shown until the user tries again.
  String? problem;

  /// True when the server holds this user's baseline *and* is using it.
  bool baselineReady = false;

  /// True once the server has told us about the baseline at least once.
  bool baselineKnown = false;

  DateTime? _unhealthySince;

  bool get setupComplete => done.length == SetupStep.values.length;
  bool get canStartStep => health.canRecord && active == null && !busy;

  Future<void> init() async {
    done = await _store.load(uid);
    if (_disposed) return;
    loaded = true;
    notifyListeners();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => poll());
    await poll();
  }

  @visibleForTesting
  Future<void> poll() async {
    if (_polling || busy || _disposed) return;
    _polling = true;
    try {
      health = _tracker.update(await _repo.getEogDashboardData());
    } catch (e) {
      health = SignalHealth.fromError(e);
    }
    try {
      final token = await _idToken();
      final base = await _repo.getEogBaselineStatus(idToken: token);
      baselineKnown = true;
      baselineReady = base['baseline'] != null && base['active_uid'] == uid;
      if (active == null && base['running'] == true && base['active_uid'] == uid) {
        active = SetupStep.baseline;
        problem = null;
      }
      if (active == SetupStep.baseline) await _followBaseline(base);
      final rec = await _repo.getEogRecordingStatus(idToken: token);
      await _followRecording(rec, token);
    } catch (_) {
      // Already reflected in `health`; try again on the next tick.
    } finally {
      _polling = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> _followBaseline(Map<String, dynamic> status) async {
    if (status['active_uid'] != uid) {
      active = null;
      problem = 'Someone else started using these glasses, so your baseline stopped. Try again when they are free.';
    } else if (status['running'] == true) {
      activeSeconds = (status['collected_s'] as num?)?.toDouble() ?? 0;
      activeTotal = (status['total_s'] as num?)?.toDouble() ?? 120;
    } else if (status['baseline'] != null) {
      active = null;
      await _complete(SetupStep.baseline);
    } else {
      active = null;
      problem = status['error'] != null
          ? "That one was a bit too noisy to use. Check the electrodes, get comfy and let's try again."
          : 'The baseline was interrupted before it finished. Please try again.';
    }
  }

  Future<void> _followRecording(Map<String, dynamic> status, String? token) async {
    final current = status['current'];
    final mine = status['recording'] == true && current is Map && current['uid'] == uid;
    final label = mine ? current['label']?.toString() : null;
    final step = label == 'rest'
        ? SetupStep.rest
        : label == 'tired'
            ? SetupStep.tired
            : null;

    if (active == null && step != null) {
      // The app was closed or left mid-recording: pick it back up.
      active = step;
      activeTotal = recordingTargetS;
    }
    if (active != SetupStep.rest && active != SetupStep.tired) return;

    if (step != active) {
      active = null;
      problem = 'The recording was interrupted before it finished. Please try again.';
      return;
    }
    activeSeconds = ((current as Map)['seconds'] as num?)?.toDouble() ?? 0;

    if (activeSeconds >= recordingTargetS) {
      await _repo.stopEogRecording(idToken: token);
      final finished = active!;
      active = null;
      await _complete(finished);
      return;
    }

    if (health.level == SignalLevel.bad || health.level == SignalLevel.notSending) {
      _unhealthySince ??= _now();
      if (_now().difference(_unhealthySince!) >= badSignalLimit) {
        final why = health.message;
        await _repo.stopEogRecording(idToken: token);
        active = null;
        _unhealthySince = null;
        problem = "We stopped the recording because the signal wasn't good enough. $why";
      }
    } else {
      _unhealthySince = null;
    }
  }

  Future<void> _complete(SetupStep step) async {
    await _store.markDone(uid, step);
    done = {...done, step};
  }

  Future<void> start(SetupStep step) async {
    if (!canStartStep) return;
    busy = true;
    problem = null;
    _unhealthySince = null;
    notifyListeners();
    try {
      final token = await _idToken();
      if (step == SetupStep.baseline) {
        await _repo.startEogBaseline(idToken: token);
        activeTotal = 120;
      } else {
        // The server has one recording slot per device; don't cut someone off.
        final rec = await _repo.getEogRecordingStatus(idToken: token);
        if (rec['recording'] == true) {
          problem = 'These glasses are already recording for someone. Give it a few minutes, then try again.';
          return;
        }
        await _repo.startEogRecording(step.name, idToken: token);
        activeTotal = recordingTargetS;
      }
      active = step;
      activeSeconds = 0;
    } catch (e) {
      final h = SignalHealth.fromError(e);
      problem = '${h.title}. ${h.message}';
      if (e is! PredictionApiException) problem = 'That didn\'t start. Please try again.';
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Stops a rested / tired recording early. It doesn't count as done.
  /// (The server has no way to cancel a baseline; it ends by itself.)
  Future<void> cancelRecording() async {
    if (active != SetupStep.rest && active != SetupStep.tired) return;
    busy = true;
    notifyListeners();
    try {
      await _repo.stopEogRecording(idToken: await _idToken());
      active = null;
    } catch (_) {
      problem = "We couldn't stop the recording. Check your connection and try again.";
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
