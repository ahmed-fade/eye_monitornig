import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../models/prediction.dart';
import '../../../../shared/utils/formatters.dart';
import '../../../../shared/widgets/signal_eye.dart';
import '../../domain/fatigue_label.dart';
import '../../setup/setup_controller.dart';
import '../../setup/setup_store.dart';
import '../../setup/signal_health.dart';
import '../prediction_provider.dart';
import 'coach_marks.dart';

const _maxWidth = 640.0;

ButtonStyle _primaryStyle() => FilledButton.styleFrom(
      backgroundColor: AppColors.primary300,
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );

ButtonStyle _secondaryStyle() => OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );

/// Hero + rounded sheet layout shared by every screen of the Server tab.
class _Scene extends StatelessWidget {
  const _Scene({
    required this.title,
    required this.subtitle,
    required this.children,
    this.eyeSize = 116,
    this.action,
    this.confetti = false,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final double eyeSize;
  final Widget? action;
  final bool confetti;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      child: Stack(
        children: [
          Container(
            height: eyeSize + 230,
            decoration: const BoxDecoration(gradient: AppColors.heroGradient),
            child: confetti ? const CustomPaint(painter: _ConfettiPainter(), size: Size.infinite) : null,
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                SizedBox(
                  height: 48,
                  child: Align(alignment: Alignment.centerRight, child: action),
                ),
                SignalEye(size: eyeSize),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
                  child: Column(children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppTypography.heading2(color: Colors.white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: AppTypography.body(color: Colors.white.withValues(alpha: 0.82)),
                    ),
                  ]),
                ),
                const SizedBox(height: AppSpacing.xl),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 420),
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: _maxWidth),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(7);
    const colors = [
      AppColors.primary100,
      AppColors.primary200,
      AppColors.secondary50,
      AppColors.secondary25,
      Colors.white,
    ];
    for (var i = 0; i < 70; i++) {
      canvas.save();
      canvas.translate(r.nextDouble() * size.width, r.nextDouble() * size.height);
      canvas.rotate(r.nextDouble() * math.pi);
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 9, 5), const Radius.circular(2)),
        Paint()..color = colors[r.nextInt(colors.length)].withValues(alpha: 0.85),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.highlight = false});

  final Widget child;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: highlight ? AppColors.primary100 : theme.colorScheme.outline,
          width: highlight ? 1.5 : 1,
        ),
        boxShadow: AppShadows.soft,
      ),
      child: child,
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile(this.icon, {this.color = AppColors.secondary200, this.background = AppColors.secondary0});

  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16)),
        child: Icon(icon, color: color, size: 28),
      );
}

/// Always-visible answer to "is it working?".
class SignalStatusCard extends StatelessWidget {
  const SignalStatusCard({super.key, required this.health});

  final SignalHealth health;

  @override
  Widget build(BuildContext context) {
    final (icon, color, background) = switch (health.level) {
      SignalLevel.good => (Icons.check_circle_rounded, AppColors.successText, AppColors.successBg),
      SignalLevel.bad => (Icons.sensors_rounded, AppColors.warningText, AppColors.warningBg),
      SignalLevel.connecting || SignalLevel.checking => (Icons.hourglass_top_rounded, AppColors.infoText, AppColors.infoBg),
      SignalLevel.notSending => (Icons.sensors_off_rounded, AppColors.errorText, AppColors.errorBg),
      SignalLevel.serverDown => (Icons.cloud_off_rounded, AppColors.errorText, AppColors.errorBg),
      SignalLevel.appProblem => (Icons.lock_outline_rounded, AppColors.errorText, AppColors.errorBg),
    };
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: _Card(
        child: Row(children: [
          _IconTile(icon, color: color, background: background),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                health.title,
                style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(health.message, style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: AppSpacing.md),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.warningBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.warningBorder),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline_rounded, size: 20, color: AppColors.warningText),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: AppTypography.caption(color: AppColors.grey800))),
        ]),
      );
}

// ── 1. Welcome note ──────────────────────────────────────────────────────────

class SetupIntroView extends StatelessWidget {
  const SetupIntroView({super.key, required this.onGuide, required this.onSkipTour});

  final VoidCallback onGuide;
  final VoidCallback onSkipTour;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(IconData icon, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: _Card(
            child: Row(children: [
              _IconTile(icon),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface)
                          .copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(body, style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
                ]),
              ),
            ]),
          ),
        );
    return _Scene(
      eyeSize: 150,
      title: "Hi! Let's get to know your eyes",
      subtitle: "Everyone blinks a little differently. Three short steps and we'll know yours.",
      children: [
        row(Icons.spa_outlined, 'Your baseline · 2 min', 'Sit and relax, so we learn what normal looks like for you.'),
        row(Icons.wb_sunny_outlined, 'Feeling rested · 3 min', 'Do it when you feel fresh, like after a good sleep.'),
        row(Icons.bedtime_outlined, 'Feeling tired · 3 min', "Do it when you're worn out. No rush, you can come back tonight."),
        const SizedBox(height: AppSpacing.sm),
        FilledButton.icon(
          style: _primaryStyle(),
          onPressed: onGuide,
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('Guide me'),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(onPressed: onSkipTour, child: const Text('I know what to do')),
      ],
    );
  }
}

// ── 2. Setup steps (with spotlight tour) ─────────────────────────────────────

class _StepCopy {
  const _StepCopy(this.icon, this.title, this.why, this.how, this.button);

  final IconData icon;
  final String title;
  final String why;
  final String how;
  final String button;
}

const _copy = {
  SetupStep.baseline: _StepCopy(
    Icons.spa_outlined,
    'Your baseline',
    'Why? This is your "normal". We compare every reading with it.',
    'Get comfy, keep your eyes open and blink like you always do. Two quiet minutes, that\'s all.',
    'Record my baseline',
  ),
  SetupStep.rest: _StepCopy(
    Icons.wb_sunny_outlined,
    'Feeling rested',
    'Why? It shows us what your eyes look like on a good day.',
    'Pick a moment when you feel fresh. Look around the room, blink naturally and try not to talk.',
    "I feel fresh, let's record",
  ),
  SetupStep.tired: _StepCopy(
    Icons.bedtime_outlined,
    'Feeling tired',
    'Why? It shows us how your eyes change when they need a break.',
    "Come back after a long day or lots of screen time. Don't force it, real sleepy eyes are best.",
    "I feel tired, let's record",
  ),
};

class SetupStepsView extends StatefulWidget {
  const SetupStepsView({
    super.key,
    required this.controller,
    required this.startWithTour,
    this.onClose,
  });

  final SetupController controller;
  final bool startWithTour;

  /// Set when the user came back here after finishing setup.
  final VoidCallback? onClose;

  @override
  State<SetupStepsView> createState() => _SetupStepsViewState();
}

class _SetupStepsViewState extends State<SetupStepsView> {
  late bool _tour = widget.startWithTour;
  final _signalKey = GlobalKey();
  final _keys = {for (final s in SetupStep.values) s: GlobalKey()};

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final count = c.done.length;
    return CoachMarks(
      active: _tour,
      onFinished: () => setState(() => _tour = false),
      steps: [
        CoachStep(
          target: _signalKey,
          title: 'First, look here',
          body: "This tells you if your glasses are talking to us. When it turns green you can record. Until then the buttons wait for you, and we'll tell you what to fix.",
        ),
        CoachStep(
          target: _keys[SetupStep.baseline]!,
          title: '1. Your baseline',
          body: "Start with this one. Tap the button, then just sit and blink for two minutes. We'll count for you.",
        ),
        CoachStep(
          target: _keys[SetupStep.rest]!,
          title: '2. You, feeling fresh',
          body: "When you feel awake and comfortable, tap this. It runs for three minutes and stops by itself.",
        ),
        CoachStep(
          target: _keys[SetupStep.tired]!,
          title: '3. You, feeling tired',
          body: "Save this for when your eyes feel heavy, even if that's tonight. Your progress is saved, so you can close the app and come back.",
        ),
      ],
      child: _Scene(
        eyeSize: 92,
        title: c.setupComplete ? 'Your recordings' : "Let's set you up",
        subtitle: c.setupComplete
            ? 'All done already. You can redo any of these whenever you like.'
            : '$count of 3 done${count == 2 ? '. Just one more!' : ''}',
        action: widget.onClose != null
            ? IconButton(
                tooltip: 'Close',
                onPressed: widget.onClose,
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              )
            : TextButton.icon(
                onPressed: () => setState(() => _tour = true),
                icon: const Icon(Icons.help_outline_rounded, color: Colors.white, size: 20),
                label: const Text('Show me how', style: TextStyle(color: Colors.white)),
              ),
        children: [
          SignalStatusCard(key: _signalKey, health: c.health),
          if (c.problem != null) _Notice(c.problem!),
          for (final step in SetupStep.values) ...[
            const SizedBox(height: AppSpacing.md),
            _StepCard(key: _keys[step], step: step, controller: c),
          ],
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({super.key, required this.step, required this.controller});

  final SetupStep step;
  final SetupController controller;

  String _clock(double seconds) {
    final s = seconds.round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = controller;
    final copy = _copy[step]!;
    final done = c.done.contains(step);
    final running = c.active == step;
    final next = !done && SetupStep.values.firstWhere((s) => !c.done.contains(s)) == step;

    final String? lockReason = c.active != null && !running
        ? 'One at a time. This unlocks when the current recording ends.'
        : !c.health.canRecord
            ? 'Unlocks as soon as your signal is green.'
            : null;

    return _Card(
      highlight: running || (next && c.active == null),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          done
              ? const _IconTile(Icons.check_rounded, color: AppColors.successText, background: AppColors.successBg)
              : _IconTile(copy.icon),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(copy.title, style: AppTypography.heading3(color: theme.colorScheme.onSurface)),
              Text(
                running ? 'In progress…' : done ? 'Done, nice work' : next ? 'Up next' : 'Whenever you are ready',
                style: AppTypography.caption(
                  color: done ? AppColors.successText : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpacing.md),
        Text(
          copy.why,
          style: AppTypography.body(color: theme.colorScheme.onSurface).copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: AppSpacing.md),
        if (running) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              minHeight: 10,
              value: (c.activeSeconds / c.activeTotal).clamp(0.0, 1.0),
              color: AppColors.primary300,
              backgroundColor: AppColors.primary25,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '${_clock(c.activeSeconds)} of ${_clock(c.activeTotal)}',
            textAlign: TextAlign.center,
            style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface),
          ),
          if (c.health.level == SignalLevel.bad || c.health.level == SignalLevel.notSending)
            _Notice(c.health.message),
          if (step != SetupStep.baseline) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              style: _secondaryStyle(),
              onPressed: c.busy ? null : c.cancelRecording,
              icon: const Icon(Icons.close_rounded),
              label: const Text('Stop for now'),
            ),
          ],
        ] else if (done)
          OutlinedButton.icon(
            style: _secondaryStyle(),
            onPressed: c.canStartStep ? () => c.start(step) : null,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Record again'),
          )
        else
          FilledButton(
            style: _primaryStyle(),
            onPressed: c.canStartStep ? () => c.start(step) : null,
            child: Text(copy.button),
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          running ? copy.how : (lockReason ?? copy.how),
          textAlign: TextAlign.center,
          style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant),
        ),
      ]),
    );
  }
}

// ── 3. Celebration ───────────────────────────────────────────────────────────

class SetupDoneView extends StatelessWidget {
  const SetupDoneView({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Scene(
      eyeSize: 170,
      confetti: true,
      title: 'Congratulations!',
      subtitle: 'You finished all three steps.',
      children: [
        const SizedBox(height: AppSpacing.lg),
        Text(
          "We know your eyes now. From here on, just put your glasses on and we'll let you know when it's time for a break.",
          textAlign: TextAlign.center,
          style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface),
        ),
        const SizedBox(height: AppSpacing.xxxl),
        FilledButton(style: _primaryStyle(), onPressed: onContinue, child: const Text("Let's go")),
      ],
    );
  }
}

// ── 4. Everyday page ─────────────────────────────────────────────────────────

class LiveView extends StatelessWidget {
  const LiveView({
    super.key,
    required this.controller,
    required this.provider,
    required this.onManageRecordings,
  });

  final SetupController controller;
  final PredictionProvider provider;
  final VoidCallback onManageRecordings;

  Future<void> _start(BuildContext context, {required bool withBaseline}) async {
    final c = controller;
    if (withBaseline && c.baselineReady) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Record a fresh baseline?'),
          content: const Text(
            "It takes 2 minutes and replaces your current one. Sit still and blink normally, and we'll do the rest.",
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Let's do it")),
          ],
        ),
      );
      if (ok != true) return;
    }
    await provider.startWearingSession(withBaseline: withBaseline);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = controller;
    final wearing = provider.isWearingSession;
    final caption = AppTypography.caption(color: theme.colorScheme.onSurfaceVariant);
    final canStart = c.health.canRecord && c.baselineKnown && c.active == null && !provider.isStarting;
    final measuring = c.active == SetupStep.baseline;

    return _Scene(
      eyeSize: 104,
      title: wearing ? "We're watching out for you" : 'Ready when you are',
      subtitle: wearing
          ? "Carry on with your day. We'll tell you if your eyes need a break."
          : 'Put your glasses on and start a session.',
      children: [
        SignalStatusCard(health: c.health),
        if (c.problem != null) _Notice(c.problem!),
        if (provider.baselineError != null) _Notice(provider.baselineError!),
        const SizedBox(height: AppSpacing.md),
        if (measuring)
          _StepCard(step: SetupStep.baseline, controller: c)
        else if (wearing) ...[
          if (!c.baselineReady && c.baselineKnown)
            const _Notice("We don't have a working baseline for you right now, so we can't read fatigue. Stop the session and record a quick baseline.")
          else
            ResultTile(result: provider.latestResult, health: c.health),
          const SizedBox(height: AppSpacing.md),
          _WaveCard(values: provider.eogSignal),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            style: _secondaryStyle(),
            onPressed: provider.stopWearingSession,
            icon: const Icon(Icons.stop_circle_outlined),
            label: const Text('Stop session'),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Taking the glasses off? Stop here so we save your session to History.',
              textAlign: TextAlign.center, style: caption),
        ] else ...[
          if (c.baselineReady) ...[
            FilledButton.icon(
              style: _primaryStyle(),
              onPressed: canStart ? () => _start(context, withBaseline: false) : null,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Start now'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('We already have your baseline, so you can jump straight in.',
                textAlign: TextAlign.center, style: caption),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              style: _secondaryStyle(),
              onPressed: canStart ? () => _start(context, withBaseline: true) : null,
              icon: const Icon(Icons.spa_outlined),
              label: const Text('Fresh baseline first (optional)'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text("Eyes change from day to day. Two minutes now can make today's readings more accurate.",
                textAlign: TextAlign.center, style: caption),
          ] else ...[
            FilledButton.icon(
              style: _primaryStyle(),
              onPressed: canStart ? () => _start(context, withBaseline: true) : null,
              icon: const Icon(Icons.spa_outlined),
              label: const Text('Record baseline & start'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              c.baselineKnown
                  ? "We need a new baseline this time (the glasses were used by someone else, or the server restarted). It's just 2 minutes."
                  : 'Checking whether we already have your baseline…',
              textAlign: TextAlign.center,
              style: caption,
            ),
          ],
          if (!c.health.canRecord) ...[
            const SizedBox(height: AppSpacing.sm),
            Text('The buttons unlock as soon as your signal is green.', textAlign: TextAlign.center, style: caption),
          ],
          const SizedBox(height: AppSpacing.lg),
          TextButton.icon(
            onPressed: onManageRecordings,
            icon: const Icon(Icons.tune_rounded),
            label: const Text('My recordings'),
          ),
        ],
      ],
    );
  }
}

class ResultTile extends StatelessWidget {
  const ResultTile({super.key, required this.result, required this.health});

  final PredictionResult? result;
  final SignalHealth health;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = result;
    var state = r == null ? null : fatigueStateOf(r.prediction);
    // Never show an old verdict as if it were current while the signal is broken.
    if (!health.canRecord) state = null;

    final (icon, color, background, title, body) = switch (state) {
      FatigueState.rested => (Icons.sentiment_very_satisfied_rounded, AppColors.successText, AppColors.successBg,
        'Your eyes look fresh', 'No signs of fatigue right now. Keep going!'),
      FatigueState.fatigued => (Icons.bedtime_rounded, AppColors.errorText, AppColors.errorBg,
        'Your eyes seem tired', 'Try looking at something far away for 20 seconds, or take a short break.'),
      FatigueState.needsBaseline => (Icons.spa_outlined, AppColors.warningText, AppColors.warningBg,
        'We need your baseline first', 'Stop the session and record a quick 2-minute baseline.'),
      _ => (Icons.hourglass_top_rounded, AppColors.infoText, AppColors.infoBg,
        'No reading right now', health.canRecord ? 'Your first result will appear here in a few seconds.' : 'We will show your result again as soon as the signal is clear.'),
    };

    return _Card(
      child: Column(children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          child: Icon(icon, size: 48, color: color),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(title, textAlign: TextAlign.center, style: AppTypography.heading3(color: theme.colorScheme.onSurface)),
        const SizedBox(height: 6),
        Text(body, textAlign: TextAlign.center, style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant)),
        if (r != null && state != null && state != FatigueState.unknown) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Updated ${AppFormatters.formatTime(r.createdAt)}',
              style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ]),
    );
  }
}

class _WaveCard extends StatelessWidget {
  const _WaveCard({required this.values});

  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Your eyes, live',
            style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface).copyWith(fontWeight: FontWeight.w600)),
        Text('Each bump is a blink or an eye movement.',
            style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 140,
          child: values.length < 2
              ? Center(child: Text('Waiting for the signal…', style: AppTypography.body(color: AppColors.secondary100)))
              : LineChart(
                  LineChartData(
                    minY: 0,
                    maxY: 1,
                    minX: 0,
                    maxX: (values.length - 1).toDouble(),
                    titlesData: const FlTitlesData(show: false),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    lineTouchData: const LineTouchData(enabled: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i])],
                        isCurved: true,
                        color: AppColors.primary300,
                        barWidth: 2,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(show: true, color: AppColors.primary300.withValues(alpha: 0.08)),
                      ),
                    ],
                  ),
                  duration: Duration.zero,
                ),
        ),
      ]),
    );
  }
}
