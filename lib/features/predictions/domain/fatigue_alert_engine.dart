import 'fatigue_label.dart';

enum WellnessAlertKind { fatigueBreak, fatigueUrgent, screenTime, weakSignal }

extension WellnessAlertKindX on WellnessAlertKind {
  bool get isFatigue =>
      this == WellnessAlertKind.fatigueBreak ||
      this == WellnessAlertKind.fatigueUrgent;
}

/// A user-facing alert decided by [FatigueAlertEngine]. Presentation-agnostic:
/// the UI turns it into an in-app card or a system notification.
class WellnessAlert {
  const WellnessAlert({
    required this.kind,
    required this.title,
    required this.message,
    this.breakMinutes,
  });

  final WellnessAlertKind kind;
  final String title;
  final String message;

  /// Suggested break length, when the alert recommends one.
  final int? breakMinutes;
}

/// Decides *when* the user is actually told something.
///
/// A single fatigued 10-second window is not worth interrupting anyone for,
/// so individual fatigue signs are only recorded. An alert fires when:
///  * fatigue is **sustained** — [triggerCount] of the last [windowSize]
///    windows were fatigued (about a minute of evidence), or
///  * the user has been on screen continuously for [screenTimeInterval], or
///  * the signal has been unusable for [badSignalStreak] windows in a row.
///
/// ## Clock
/// The engine never reads the phone clock. Every time value is the **server
/// timestamp of the result** being processed, so a gap means "the glasses
/// stopped sending data", not "the app stopped polling" (phone asleep, no
/// network, app backgrounded). [snooze] and [acknowledge] use the timestamp of
/// the latest result as "now" for the same reason.
///
/// ## Fatigue alerts, escalation and back-off
/// The first fatigue alert is gentle, every later one is urgent. Between
/// fatigue alerts there is a cooldown taken from [fatigueGaps] (10, 10, 10,
/// 20, 30 minutes by default; the last value is the cap). So an ignored user
/// is nagged every 10 minutes at first and never more than every 30 minutes
/// later on.
///
/// ## Resets
///  * a gap of [breakGap] with no new result — the user really took a break:
///    everything resets (a snooze is kept);
///  * [windowSize] rested windows in a row — escalation and back-off reset;
///  * [reset] — the wearing session ended.
///
/// Pure Dart, no Flutter — easy to unit test.
class FatigueAlertEngine {
  FatigueAlertEngine({
    this.windowSize = 6,
    this.triggerCount = 4,
    this.fatigueGaps = defaultFatigueGaps,
    this.screenTimeInterval = const Duration(minutes: 30),
    this.breakGap = const Duration(minutes: 5),
    this.badSignalStreak = 3,
    this.badSignalCooldown = const Duration(minutes: 15),
    this.minGapBetweenAlerts = const Duration(minutes: 3),
    this.snoozeDuration = const Duration(minutes: 30),
  }) : assert(fatigueGaps.length > 0);

  /// Minutes to wait after the 1st, 2nd, 3rd… fatigue alert before another one
  /// may fire. The last entry is the cap and is reused forever.
  static const List<Duration> defaultFatigueGaps = [
    Duration(minutes: 10),
    Duration(minutes: 10),
    Duration(minutes: 10),
    Duration(minutes: 20),
    Duration(minutes: 30),
  ];

  final int windowSize;
  final int triggerCount;
  final List<Duration> fatigueGaps;
  final Duration screenTimeInterval;
  final Duration breakGap;
  final int badSignalStreak;
  final Duration badSignalCooldown;
  final Duration minGapBetweenAlerts;
  final Duration snoozeDuration;

  final List<FatigueState> _recent = <FatigueState>[];
  String? _lastKey;
  DateTime? _lastResultAt;
  DateTime? _screenStart;
  DateTime? _nextScreenAlert;
  DateTime? _cooldownStart; // last fatigue alert, or the user's last response
  Duration _cooldown = Duration.zero;
  DateTime? _lastWeakAlertAt;
  DateTime? _lastAnyAlertAt;
  DateTime? _snoozedUntil;
  bool _snoozeEnded = false;
  int _fatigueAlerts = 0; // since the last reset / recovery
  int _badStreak = 0;
  int _restedStreak = 0;
  bool _weakAlerted = false;

  /// How many fatigue alerts have fired since the last reset or recovery.
  int get fatigueAlertCount => _fatigueAlerts;

  /// Cooldown that currently applies after the last fatigue alert.
  Duration get currentCooldown => _cooldown;

  /// Minutes of continuous screen time so far (0 before the first result).
  int screenMinutes(DateTime now) =>
      _screenStart == null ? 0 : now.difference(_screenStart!).inMinutes;

  DateTime _clock(DateTime? explicit) =>
      explicit ?? _lastResultAt ?? DateTime.now();

  /// "Remind me later". Mutes every alert for [snoozeDuration]. A snooze is a
  /// deferral, not a refusal, so the alert it deferred is repeated at the
  /// **same level** afterwards instead of escalating, and the next one needs
  /// fresh evidence (see [onResult]).
  void snooze({WellnessAlertKind? kind, Duration? duration, DateTime? now}) {
    _snoozedUntil = _clock(now).add(duration ?? snoozeDuration);
    _snoozeEnded = false;
    if (kind != null && kind.isFatigue && _fatigueAlerts > 0) _fatigueAlerts--;
  }

  /// The user responded (tapped "Got it" or the notification). Restarts the
  /// fatigue cooldown from this moment so nothing fires right after they
  /// reacted. It deliberately does **not** reset the back-off: tapping "Got it"
  /// every time must not unlock a faster nagging rate.
  void acknowledge({WellnessAlertKind? kind, DateTime? now}) {
    if (kind != null && !kind.isFatigue) return;
    if (_cooldownStart != null) _cooldownStart = _clock(now);
  }

  /// Forget everything — call when a wearing session ends.
  void reset() {
    _recent.clear();
    _lastKey = null;
    _lastResultAt = null;
    _screenStart = null;
    _nextScreenAlert = null;
    _cooldownStart = null;
    _cooldown = Duration.zero;
    _lastWeakAlertAt = null;
    _lastAnyAlertAt = null;
    _snoozedUntil = null;
    _snoozeEnded = false;
    _fatigueAlerts = 0;
    _badStreak = 0;
    _restedStreak = 0;
    _weakAlerted = false;
  }

  /// Feed one prediction. [key] identifies the result so the same window,
  /// re-polled every few seconds, is only counted once. [now] is the result's
  /// **server** timestamp. Returns an alert to show, or null.
  WellnessAlert? onResult({
    required String key,
    required FatigueState state,
    required DateTime now,
  }) {
    if (key == _lastKey) return null;
    _lastKey = key;

    // A long silence from the glasses means the user stepped away: a real break.
    if (_lastResultAt != null && now.difference(_lastResultAt!) >= breakGap) {
      final keepSnooze = _snoozedUntil;
      reset();
      _snoozedUntil = keepSnooze;
      _lastKey = key;
    }
    _lastResultAt = now;
    _screenStart ??= now;
    _nextScreenAlert ??= now.add(screenTimeInterval);

    switch (state) {
      case FatigueState.fatigued:
        _push(state);
        _badStreak = 0;
        _weakAlerted = false;
        _restedStreak = 0;
      case FatigueState.rested:
        _push(state);
        _badStreak = 0;
        _weakAlerted = false;
        _restedStreak++;
        if (_restedStreak >= windowSize) {
          // Recovered: escalation and back-off start over, and the cooldown
          // is no longer longer than the base one.
          _fatigueAlerts = 0;
          if (_cooldown > fatigueGaps.first) _cooldown = fatigueGaps.first;
        }
      case FatigueState.badSignal:
        _badStreak++;
      case FatigueState.needsBaseline:
      case FatigueState.unknown:
        break;
    }

    if (_snoozedUntil != null) {
      if (now.isBefore(_snoozedUntil!)) return null;
      // Snooze over: forget what was recorded while muted so the next alert
      // is based on fresh evidence, not on a minute-old backlog.
      _snoozedUntil = null;
      if (!_snoozeEnded) {
        _snoozeEnded = true;
        _recent.clear();
      }
    }

    // 1. Weak signal — independent of the wellness cooldowns.
    if (_badStreak >= badSignalStreak &&
        !_weakAlerted &&
        _past(_lastWeakAlertAt, badSignalCooldown, now)) {
      _weakAlerted = true;
      _lastWeakAlertAt = now;
      return const WellnessAlert(
        kind: WellnessAlertKind.weakSignal,
        title: 'We\u2019re losing your signal',
        message:
            'Make sure the glasses sit snugly and the electrodes touch '
            'your skin. Monitoring resumes automatically.',
      );
    }

    // Wellness alerts share a minimum gap so the user is never stacked.
    if (!_past(_lastAnyAlertAt, minGapBetweenAlerts, now)) return null;

    // 2. Sustained fatigue.
    final fatiguedCount = _recent
        .where((s) => s == FatigueState.fatigued)
        .length;
    if (fatiguedCount >= triggerCount &&
        _past(_cooldownStart, _cooldown, now)) {
      final urgent = _fatigueAlerts >= 1;
      _fatigueAlerts++;
      _cooldown =
          fatigueGaps[(_fatigueAlerts - 1).clamp(0, fatigueGaps.length - 1)];
      _cooldownStart = now;
      _lastAnyAlertAt = now;
      _recent.clear();
      return urgent
          ? const WellnessAlert(
              kind: WellnessAlertKind.fatigueUrgent,
              title: 'Your eyes still need a rest',
              message:
                  'Signs of eye fatigue keep coming back. Step away from '
                  'the screen for 10 minutes, look at something far away, '
                  'and drink some water.',
              breakMinutes: 10,
            )
          : const WellnessAlert(
              kind: WellnessAlertKind.fatigueBreak,
              title: 'Time to rest your eyes',
              message:
                  'You\u2019ve shown signs of eye fatigue for the past '
                  'minute. Look away from the screen for 5 minutes \u2014 focus '
                  'on something far away and blink slowly.',
              breakMinutes: 5,
            );
    }

    // 3. Long continuous screen time. A fatigue alert does not postpone it:
    // it fires on the first result where the minimum spacing allows.
    if (_nextScreenAlert != null && !now.isBefore(_nextScreenAlert!)) {
      final minutes = screenMinutes(now);
      _nextScreenAlert = now.add(screenTimeInterval);
      _lastAnyAlertAt = now;
      return WellnessAlert(
        kind: WellnessAlertKind.screenTime,
        title: 'You\u2019ve been on screen for $minutes minutes',
        message:
            'Give your eyes a 5-minute break. Look into the distance, '
            'stretch, and come back refreshed.',
        breakMinutes: 5,
      );
    }
    return null;
  }

  void _push(FatigueState s) {
    _recent.add(s);
    if (_recent.length > windowSize) _recent.removeAt(0);
  }

  bool _past(DateTime? last, Duration gap, DateTime now) =>
      last == null || now.difference(last) >= gap;
}
