import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eye_monitoring/features/history/data/session_repository.dart';
import 'package:eye_monitoring/features/history/presentation/session_provider.dart';
import 'package:eye_monitoring/models/prediction.dart';
import 'package:eye_monitoring/models/session.dart';
import 'package:eye_monitoring/services/background/monitoring_service.dart';

PredictionResult _prediction(DateTime at) => PredictionResult(
      prediction: 'no fatigue',
      probabilities: const {},
      modelVersion: 't',
      message: '',
      qualityStatus: 'good',
      features: const {},
      windowStart: at,
      windowDurationSeconds: 10,
      createdAt: at,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late InMemorySessionRepository repo;
  late SessionProvider provider;

  setUp(() async {
    repo = InMemorySessionRepository();
    provider = SessionProvider(repository: repo);
    await provider.startSession(uid: 'u1', deviceId: 'esp32-01');
  });

  tearDown(() => provider.dispose());

  group('app moved to the background', () {
    test('without a background service the session is interrupted (as before)', () async {
      provider.didChangeAppLifecycleState(AppLifecycleState.paused);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(provider.currentSession!.status, SessionStatus.interrupted);
    });

    test('with the background service running the session continues', () async {
      provider.holdInBackground = true;
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        provider.didChangeAppLifecycleState(s);
      }
      await Future<void>.delayed(Duration.zero);
      expect(provider.hasActiveSession, isTrue);
    });

    test('the app really going away (detached) still ends the session', () async {
      provider.holdInBackground = true;
      provider.didChangeAppLifecycleState(AppLifecycleState.detached);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(provider.currentSession!.status, SessionStatus.interrupted);
    });
  });

  group('sessions orphaned by a closed app', () {
    test('an old active session is closed at its last prediction', () async {
      final started = DateTime.now().subtract(const Duration(hours: 2));
      final lastSeen = started.add(const Duration(minutes: 40));
      await repo.saveSession(
        uid: 'u1',
        session: MonitoringSession(
          id: 'orphan',
          deviceId: 'esp32-01',
          startedAt: started,
          durationSeconds: 0,
          status: SessionStatus.active,
        ),
      );
      await repo.savePrediction(uid: 'u1', sessionId: 'orphan', prediction: _prediction(lastSeen));

      await provider.closeStaleSessions('u1');

      final s = (await repo.getSession('u1', 'orphan'))!;
      expect(s.status, SessionStatus.interrupted);
      expect(s.endedAt, lastSeen);
      expect(s.durationSeconds, 40 * 60);
    });

    test('a session with a recent prediction (maybe another phone) is left alone', () async {
      final started = DateTime.now().subtract(const Duration(hours: 1));
      await repo.saveSession(
        uid: 'u1',
        session: MonitoringSession(
          id: 'live',
          deviceId: 'esp32-01',
          startedAt: started,
          durationSeconds: 0,
          status: SessionStatus.active,
        ),
      );
      await repo.savePrediction(
        uid: 'u1',
        sessionId: 'live',
        prediction: _prediction(DateTime.now().subtract(const Duration(seconds: 20))),
      );

      await provider.closeStaleSessions('u1');

      expect((await repo.getSession('u1', 'live'))!.status, SessionStatus.active);
    });

    test('the current session is never closed by the sweep', () async {
      await provider.closeStaleSessions(
        'u1',
        now: DateTime.now().add(const Duration(hours: 5)),
      );
      expect(provider.hasActiveSession, isTrue);
    });

    test('starting a new session sweeps the old ones', () async {
      final started = DateTime.now().subtract(const Duration(hours: 3));
      await repo.saveSession(
        uid: 'u2',
        session: MonitoringSession(
          id: 'old',
          deviceId: 'esp32-01',
          startedAt: started,
          durationSeconds: 0,
          status: SessionStatus.active,
        ),
      );
      await provider.stopSession();
      provider.clearSession();
      await provider.startSession(uid: 'u2', deviceId: 'esp32-01');
      expect((await repo.getSession('u2', 'old'))!.status, SessionStatus.interrupted);
    });
  });

  group('NoopBackgroundKeepAlive', () {
    test('tracks running state', () async {
      final k = NoopBackgroundKeepAlive();
      expect(k.isRunning, isFalse);
      expect(await k.start(), isTrue);
      expect(k.isRunning, isTrue);
      await k.stop();
      expect(k.isRunning, isFalse);
    });
  });
}
