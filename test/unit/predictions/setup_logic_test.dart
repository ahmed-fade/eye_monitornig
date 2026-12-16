import 'package:eye_monitoring/features/predictions/data/prediction_repository.dart';
import 'package:eye_monitoring/features/predictions/domain/fatigue_label.dart';
import 'package:eye_monitoring/features/predictions/setup/setup_controller.dart';
import 'package:eye_monitoring/features/predictions/setup/setup_store.dart';
import 'package:eye_monitoring/features/predictions/setup/signal_health.dart';
import 'package:eye_monitoring/models/prediction.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store implements SetupStore {
  final saved = <SetupStep>{};
  @override
  Future<Set<SetupStep>> load(String uid) async => {...saved};
  @override
  Future<void> markDone(String uid, SetupStep step) async => saved.add(step);
}

class _Repo extends PredictionRepository {
  double seen = 100;
  List<String> problems = [];
  Object? latestError;
  Map<String, dynamic> baseline = {'running': false, 'baseline': null, 'active_uid': null};
  Map<String, dynamic> recording = {'recording': false, 'current': null};
  final calls = <String>[];

  @override
  Future<Map<String, dynamic>> getEogDashboardData({String deviceId = ''}) async {
    if (latestError != null) throw latestError!;
    seen += 2;
    return {
      'last_seen': seen,
      'predictions': [
        {'received_at': seen - 3, 'quality_problems': problems},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> getEogBaselineStatus({String deviceId = '', String? idToken}) async => baseline;
  @override
  Future<Map<String, dynamic>> getEogRecordingStatus({String deviceId = '', String? idToken}) async => recording;
  @override
  Future<Map<String, dynamic>> startEogBaseline({String deviceId = '', String? idToken}) async {
    calls.add('baseline');
    baseline = {'running': true, 'baseline': null, 'active_uid': 'me', 'collected_s': 0, 'total_s': 120};
    return {};
  }

  @override
  Future<Map<String, dynamic>> startEogRecording(String label, {String deviceId = '', String? idToken}) async {
    calls.add('record:$label');
    recording = rec(label, 0);
    return {};
  }

  @override
  Future<Map<String, dynamic>> stopEogRecording({String deviceId = '', String? idToken}) async {
    calls.add('stop');
    recording = {'recording': false, 'current': null};
    return {};
  }
}

Map<String, dynamic> rec(String label, num seconds, {String uid = 'me'}) => {
      'recording': true,
      'current': {'label': label, 'uid': uid, 'seconds': seconds},
    };

void main() {
  group('fatigueStateOf', () {
    test('"no fatigue" is rested, not fatigued', () {
      expect(fatigueStateOf('no fatigue'), FatigueState.rested);
      expect(fatigueStateOf('no_fatigue'), FatigueState.rested);
      expect(fatigueStateOf('not tired'), FatigueState.rested);
    });
    test('other labels', () {
      expect(fatigueStateOf('fatigue'), FatigueState.fatigued);
      expect(fatigueStateOf('bad signal'), FatigueState.badSignal);
      expect(fatigueStateOf('needs baseline'), FatigueState.needsBaseline);
      expect(fatigueStateOf('unknown'), FatigueState.unknown);
    });
  });

  group('SignalHealthTracker', () {
    var now = DateTime(2026);
    Map<String, dynamic> latest(double seen, {double? at, List<String> problems = const []}) => {
          'last_seen': seen,
          'predictions': at == null
              ? []
              : [
                  {'received_at': at, 'quality_problems': problems},
                ],
        };

    test('needs moving data and a recent clean window to go green', () {
      final t = SignalHealthTracker(now: () => now);
      expect(t.update(latest(10, at: 9)).level, SignalLevel.checking);
      expect(t.update(latest(12, at: 9)).level, SignalLevel.good);
      expect(t.update(latest(40, at: 9)).level, SignalLevel.checking);
    });
    test('data that stops arriving is reported', () {
      now = DateTime(2026);
      final t = SignalHealthTracker(now: () => now);
      t.update(latest(10, at: 9));
      t.update(latest(12, at: 9));
      now = now.add(const Duration(seconds: 8));
      expect(t.update(latest(12, at: 9)).level, SignalLevel.notSending);
    });
    test('server quality problems block', () {
      final t = SignalHealthTracker(now: () => now);
      t.update(latest(10));
      expect(t.update(latest(12, at: 11, problems: ['flat signal'])).level, SignalLevel.bad);
    });
    test('errors are told apart', () {
      SignalLevel of(Object e) => SignalHealth.fromError(e).level;
      expect(of(const PredictionApiException('unknown device', statusCode: 404)), SignalLevel.notSending);
      expect(of(const PredictionApiException('invalid API key', statusCode: 401)), SignalLevel.appProblem);
      expect(of(const PredictionApiException('x', code: 'network')), SignalLevel.serverDown);
    });
  });

  group('SetupController', () {
    late _Repo repo;
    late _Store store;
    late DateTime now;
    late SetupController c;

    setUp(() async {
      repo = _Repo();
      store = _Store();
      now = DateTime(2026);
      c = SetupController(repository: repo, store: store, uid: 'me', idToken: () async => 't', now: () => now);
      addTearDown(c.dispose);
      await c.init();
    });

    Future<void> goGreen() async {
      repo.problems = [];
      await c.poll();
      expect(c.health.level, SignalLevel.good);
    }

    test('nothing can start before the signal is good', () async {
      for (final s in SetupStep.values) {
        await c.start(s);
      }
      expect(repo.calls, isEmpty);
    });

    test('nothing can start on a bad signal', () async {
      repo.problems = ['flat signal (sensor not connected?)'];
      await c.poll();
      expect(c.health.level, SignalLevel.bad);
      for (final s in SetupStep.values) {
        await c.start(s);
      }
      expect(repo.calls, isEmpty);
    });

    test('nothing can start while the glasses are silent', () async {
      repo.latestError = const PredictionApiException('unknown device', statusCode: 404);
      await c.poll();
      await c.start(SetupStep.rest);
      expect(repo.calls, isEmpty);
    });

    test('a full-length recording is stopped and marked done', () async {
      await goGreen();
      await c.start(SetupStep.rest);
      repo.recording = rec('rest', 181);
      await c.poll();
      expect(repo.calls, ['record:rest', 'stop']);
      expect(store.saved, {SetupStep.rest});
      expect(c.active, isNull);
    });

    test('a recording stops itself if the signal stays bad, and does not count', () async {
      await goGreen();
      await c.start(SetupStep.tired);
      repo.problems = ['very large swings'];
      await c.poll();
      expect(c.active, SetupStep.tired);
      now = now.add(const Duration(seconds: 21));
      await c.poll();
      expect(c.active, isNull);
      expect(repo.calls, contains('stop'));
      expect(store.saved, isEmpty);
      expect(c.problem, contains('signal'));
    });

    test('a recording cancelled by the user does not count', () async {
      await goGreen();
      await c.start(SetupStep.rest);
      await c.cancelRecording();
      expect(store.saved, isEmpty);
    });

    test("another user's recording is not interrupted", () async {
      await goGreen();
      repo.recording = rec('rest', 40, uid: 'someone');
      await c.start(SetupStep.tired);
      expect(repo.calls, isEmpty);
      expect(c.problem, contains('already recording'));
    });

    test('a recording lost on the server is reported', () async {
      await goGreen();
      await c.start(SetupStep.rest);
      repo.recording = {'recording': false, 'current': null};
      await c.poll();
      expect(c.problem, contains('interrupted'));
      expect(store.saved, isEmpty);
    });

    test('baseline: success marks it done', () async {
      await goGreen();
      await c.start(SetupStep.baseline);
      await c.poll();
      expect(c.active, SetupStep.baseline);
      repo.baseline = {'running': false, 'baseline': {'ok': 1}, 'active_uid': 'me'};
      await c.poll();
      expect(store.saved, {SetupStep.baseline});
      expect(c.baselineReady, isTrue);
    });

    test('baseline: a noisy result is explained and does not count', () async {
      await goGreen();
      await c.start(SetupStep.baseline);
      repo.baseline = {'running': false, 'baseline': null, 'active_uid': 'me', 'error': 'only 2 of 12'};
      await c.poll();
      expect(store.saved, isEmpty);
      expect(c.problem, contains('noisy'));
    });

    test('a saved baseline only counts as ready if the server is using it for me', () async {
      repo.baseline = {'running': false, 'baseline': {'ok': 1}, 'active_uid': 'someone'};
      await c.poll();
      expect(c.baselineReady, isFalse);
    });
  });
}
