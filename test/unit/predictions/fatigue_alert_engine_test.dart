import 'package:flutter_test/flutter_test.dart';
import 'package:eye_monitoring/features/predictions/domain/fatigue_alert_engine.dart';
import 'package:eye_monitoring/features/predictions/domain/fatigue_label.dart';

/// Drives the engine with one result per 10 s of *server* time.
///
/// By default the screen-time reminder is pushed a day away so the fatigue /
/// back-off tests see only fatigue alerts. The screen-time group passes a
/// default `FatigueAlertEngine()` to test the real interplay.
class Driver {
  Driver([FatigueAlertEngine? engine])
      : e = engine ??
            FatigueAlertEngine(screenTimeInterval: const Duration(days: 1));

  final FatigueAlertEngine e;
  DateTime now = DateTime.utc(2026, 1, 1, 9);
  int _n = 0;

  /// One window of [state]; returns the alert, if any.
  WellnessAlert? step(FatigueState state) {
    now = now.add(const Duration(seconds: 10));
    return e.onResult(key: 'k${_n++}', state: state, now: now);
  }

  /// Feeds [state] until an alert appears (max [limit] windows).
  WellnessAlert? until(FatigueState state, {int limit = 1000}) {
    for (var i = 0; i < limit; i++) {
      final a = step(state);
      if (a != null) return a;
    }
    return null;
  }

  /// Feeds [state] for [minutes] of server time; returns every alert fired.
  List<WellnessAlert> run(FatigueState state, int minutes) {
    final out = <WellnessAlert>[];
    for (var i = 0; i < minutes * 6; i++) {
      final a = step(state);
      if (a != null) out.add(a);
    }
    return out;
  }

  /// Server time passes with no results at all (glasses silent).
  void silence(Duration d) => now = now.add(d);
}

const fatigued = FatigueState.fatigued;
const rested = FatigueState.rested;
const bad = FatigueState.badSignal;

void main() {
  group('sustained fatigue', () {
    test('a single fatigued window does not alert', () {
      expect(Driver().step(fatigued), isNull);
    });

    test('the same result polled repeatedly is counted once', () {
      final e = FatigueAlertEngine();
      final t = DateTime.utc(2026, 1, 1);
      for (var i = 0; i < 10; i++) {
        expect(e.onResult(key: 'same', state: fatigued, now: t), isNull);
      }
    });

    test('4 fatigued windows give the gentle first alert', () {
      final d = Driver();
      final a = d.until(fatigued, limit: 4);
      expect(a?.kind, WellnessAlertKind.fatigueBreak);
      expect(d.e.fatigueAlertCount, 1);
    });
  });

  group('escalation and back-off', () {
    test('alerts 2, 3 and 4 are urgent and 10 minutes apart', () {
      final d = Driver();
      final alerts = d.run(fatigued, 35); // first at ~40 s, then every 10 min
      expect(alerts.map((a) => a.kind), [
        WellnessAlertKind.fatigueBreak,
        WellnessAlertKind.fatigueUrgent,
        WellnessAlertKind.fatigueUrgent,
        WellnessAlertKind.fatigueUrgent,
      ]);
    });

    test('after the 3rd urgent alert the gap grows 20 then 30 minutes', () {
      final d = Driver();
      final times = <DateTime>[];
      for (var i = 0; i < 6 * 60 * 6; i++) {
        // 6 hours of continuous fatigue
        if (d.step(fatigued) != null) times.add(d.now);
      }
      final gaps = [
        for (var i = 1; i < times.length; i++)
          times[i].difference(times[i - 1]).inMinutes
      ];
      expect(gaps.take(6).toList(), [10, 10, 10, 20, 30, 30]);
    });

    test('the gap never goes beyond the cap', () {
      final d = Driver();
      final times = <DateTime>[];
      for (var i = 0; i < 8 * 60 * 6; i++) {
        if (d.step(fatigued) != null) times.add(d.now);
      }
      final gaps = [
        for (var i = 1; i < times.length; i++)
          times[i].difference(times[i - 1]).inMinutes
      ];
      expect(gaps.skip(4), everyElement(30));
      expect(d.e.currentCooldown, const Duration(minutes: 30));
    });

    test('back-off values are tunable', () {
      final d = Driver(FatigueAlertEngine(
        fatigueGaps: const [Duration(minutes: 5), Duration(minutes: 8)],
      ));
      final times = <DateTime>[];
      for (var i = 0; i < 60 * 6; i++) {
        if (d.step(fatigued) != null) times.add(d.now);
      }
      final gaps = [
        for (var i = 1; i < times.length; i++)
          times[i].difference(times[i - 1]).inMinutes
      ];
      expect(gaps.take(4).toList(), [5, 8, 8, 8]);
    });
  });

  group('acknowledgement', () {
    test('restarts the cooldown from the tap but keeps the back-off step', () {
      final d = Driver();
      expect(d.until(fatigued)?.kind, WellnessAlertKind.fatigueBreak);
      d.run(fatigued, 8); // 8 minutes pass, user then taps "Got it"
      d.e.acknowledge(kind: WellnessAlertKind.fatigueBreak);
      // Without the tap the next alert is due ~2 minutes from now.
      expect(d.run(fatigued, 9), isEmpty);
      expect(d.until(fatigued, limit: 60)?.kind, WellnessAlertKind.fatigueUrgent);
      expect(d.e.fatigueAlertCount, 2); // back-off was not reset
    });

    test('acknowledging a screen-time alert changes nothing', () {
      final d = Driver();
      d.until(fatigued);
      d.e.acknowledge(kind: WellnessAlertKind.screenTime);
      expect(d.run(fatigued, 9), isEmpty);
      expect(d.until(fatigued, limit: 30), isNotNull); // due at 10 min as before
    });
  });

  group('snooze', () {
    test('mutes alerts for 30 minutes', () {
      final d = Driver();
      d.e.snooze(now: d.now);
      expect(d.run(fatigued, 29), isEmpty);
    });

    test('the deferred alert comes back at the same level, not escalated', () {
      final d = Driver();
      expect(d.until(fatigued)?.kind, WellnessAlertKind.fatigueBreak);
      d.e.snooze(kind: WellnessAlertKind.fatigueBreak);
      expect(d.run(fatigued, 29), isEmpty);
      expect(d.until(fatigued, limit: 60)?.kind, WellnessAlertKind.fatigueBreak);
    });

    test('after an urgent alert, snooze keeps it urgent', () {
      final d = Driver();
      d.until(fatigued);
      d.run(fatigued, 10);
      d.e.snooze(kind: WellnessAlertKind.fatigueUrgent);
      d.run(fatigued, 29);
      expect(d.until(fatigued, limit: 60)?.kind, WellnessAlertKind.fatigueUrgent);
    });

    test('evidence collected while muted is dropped', () {
      final d = Driver();
      d.e.snooze(now: d.now);
      d.run(fatigued, 30); // muted the whole time, window full of fatigue
      // First result after the snooze must not fire from the old backlog.
      expect(d.step(fatigued), isNull);
      expect(d.step(fatigued), isNull);
      expect(d.step(fatigued), isNull);
      expect(d.step(fatigued)?.kind, WellnessAlertKind.fatigueBreak);
    });
  });

  group('reset paths', () {
    test('a gap of 5 minutes in server time resets escalation and back-off', () {
      final d = Driver();
      d.until(fatigued);
      d.run(fatigued, 10); // 2nd alert fires inside
      expect(d.e.fatigueAlertCount, greaterThanOrEqualTo(2));
      d.silence(const Duration(minutes: 5));
      d.step(fatigued);
      expect(d.e.fatigueAlertCount, 0);
      expect(d.until(fatigued, limit: 10)?.kind, WellnessAlertKind.fatigueBreak);
    });

    test('a gap shorter than 5 minutes does not reset', () {
      final d = Driver();
      d.until(fatigued);
      d.silence(const Duration(minutes: 4));
      d.step(fatigued);
      expect(d.e.fatigueAlertCount, 1);
    });

    test('a gap keeps an active snooze', () {
      final d = Driver();
      d.e.snooze(now: d.now);
      d.silence(const Duration(minutes: 6));
      expect(d.run(fatigued, 10), isEmpty);
    });

    test('6 rested windows in a row reset escalation and back-off', () {
      final d = Driver();
      d.until(fatigued);
      d.run(fatigued, 10);
      expect(d.e.fatigueAlertCount, greaterThanOrEqualTo(2));
      for (var i = 0; i < 6; i++) {
        d.step(rested);
      }
      expect(d.e.fatigueAlertCount, 0);
      expect(d.e.currentCooldown, const Duration(minutes: 10));
    });

    test('5 rested windows are not enough', () {
      final d = Driver();
      d.until(fatigued);
      for (var i = 0; i < 5; i++) {
        d.step(rested);
      }
      expect(d.e.fatigueAlertCount, 1);
    });

    test('session end (reset) forgets everything, even a snooze', () {
      final d = Driver();
      d.until(fatigued);
      d.e.snooze(now: d.now);
      d.e.reset();
      expect(d.e.fatigueAlertCount, 0);
      expect(d.until(fatigued, limit: 20)?.kind, WellnessAlertKind.fatigueBreak);
    });
  });

  group('server-time clock', () {
    test('the engine never looks at the phone clock', () {
      // Results stamped in 2001: nothing about "now" on this machine matters.
      final e = FatigueAlertEngine();
      var t = DateTime.utc(2001, 1, 1);
      WellnessAlert? first;
      for (var i = 0; i < 4; i++) {
        t = t.add(const Duration(seconds: 10));
        first = e.onResult(key: 'a$i', state: fatigued, now: t);
      }
      expect(first?.kind, WellnessAlertKind.fatigueBreak);
    });

    test('a phone that stopped polling is not a break: results 10 s apart in '
        'server time keep escalating', () {
      // Whatever wall time passed on the phone, the engine sees consecutive
      // windows 10 s apart and keeps its state.
      final d = Driver();
      d.until(fatigued);
      d.run(fatigued, 10);
      expect(d.e.fatigueAlertCount, greaterThanOrEqualTo(2));
    });

    test('snooze and acknowledge use the latest result time as "now"', () {
      final d = Driver();
      d.until(fatigued);
      d.e.snooze(); // no explicit time
      expect(d.run(fatigued, 29), isEmpty);
    });
  });

  group('screen-time reminder', () {
    test('fires after 30 minutes of continuous use', () {
      final a = Driver(FatigueAlertEngine()).until(rested);
      expect(a?.kind, WellnessAlertKind.screenTime);
      expect(a!.title, contains('30 minutes'));
    });

    test('is not blocked by fatigue alerts', () {
      final d = Driver(FatigueAlertEngine());
      final alerts = d.run(fatigued, 35);
      expect(alerts.any((a) => a.kind == WellnessAlertKind.screenTime), isTrue);
      expect(alerts.where((a) => a.kind.isFatigue), isNotEmpty);
    });

    test('never closer than 3 minutes to another alert', () {
      final d = Driver(FatigueAlertEngine());
      final times = <DateTime>[];
      for (var i = 0; i < 4 * 60 * 6; i++) {
        if (d.step(fatigued) != null) times.add(d.now);
      }
      for (var i = 1; i < times.length; i++) {
        expect(times[i].difference(times[i - 1]).inMinutes, greaterThanOrEqualTo(3));
      }
    });
  });

  group('weak signal', () {
    test('alerts after 3 bad windows, once', () {
      final d = Driver();
      d.step(bad);
      d.step(bad);
      expect(d.step(bad)?.kind, WellnessAlertKind.weakSignal);
      expect(d.step(bad), isNull);
    });

    test('is muted by a snooze', () {
      final d = Driver();
      d.e.snooze(now: d.now);
      d.step(bad);
      d.step(bad);
      expect(d.step(bad), isNull);
    });
  });
}
