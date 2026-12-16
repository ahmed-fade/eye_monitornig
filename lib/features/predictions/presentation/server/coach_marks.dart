import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';

class CoachStep {
  const CoachStep({required this.target, required this.title, required this.body});

  final GlobalKey target;
  final String title;
  final String body;
}

/// Dims [child] and spotlights one target at a time with an explanation card.
class CoachMarks extends StatefulWidget {
  const CoachMarks({
    super.key,
    required this.steps,
    required this.active,
    required this.onFinished,
    required this.child,
  });

  final List<CoachStep> steps;
  final bool active;
  final VoidCallback onFinished;
  final Widget child;

  @override
  State<CoachMarks> createState() => _CoachMarksState();
}

class _CoachMarksState extends State<CoachMarks> {
  final _stackKey = GlobalKey();
  int _index = 0;
  Rect? _hole;
  // Targets can move after we first measure them (fonts loading, a status
  // message changing height, rotation), so keep the spotlight on them.
  void _measure() {
    if (!mounted || !widget.active || _hole == null) return;
    final box = widget.steps[_index].target.currentContext?.findRenderObject();
    final stack = _stackKey.currentContext?.findRenderObject();
    if (box is! RenderBox || stack is! RenderBox || !box.attached) return;
    final rect = (box.localToGlobal(Offset.zero, ancestor: stack) & box.size).inflate(6);
    if (rect != _hole) setState(() => _hole = rect);
  }

  @override
  void initState() {
    super.initState();
    if (widget.active) _focus(0);
  }

  @override
  void didUpdateWidget(CoachMarks old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _focus(0);
  }

  Future<void> _focus(int index) async {
    setState(() {
      _index = index;
      _hole = null;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final target = widget.steps[index].target.currentContext;
    if (target == null || !target.mounted) return widget.onFinished();
    await Scrollable.ensureVisible(
      target,
      alignment: 0.12,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || _index != index || !target.mounted) return;
    final box = target.findRenderObject() as RenderBox;
    final stack = _stackKey.currentContext!.findRenderObject() as RenderBox;
    setState(() {
      _hole = (box.localToGlobal(Offset.zero, ancestor: stack) & box.size).inflate(6);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    }
    return Stack(
      key: _stackKey,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
            return false;
          },
          child: widget.child,
        ),
        if (widget.active)
          Positioned.fill(
            child: LayoutBuilder(builder: (context, constraints) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
              final hole = _hole;
              return Stack(children: [
                // Swallows taps and drags so the spotlight stays on its target.
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    onVerticalDragUpdate: (_) {},
                    child: CustomPaint(painter: _SpotlightPainter(hole)),
                  ),
                ),
                if (hole != null) _card(context, hole, constraints.biggest),
              ]);
            }),
          ),
      ],
    );
  }

  Widget _card(BuildContext context, Rect hole, Size size) {
    final theme = Theme.of(context);
    final step = widget.steps[_index];
    final last = _index == widget.steps.length - 1;
    final below = size.height - hole.bottom;
    final placeBelow = below >= hole.top;
    final space = (placeBelow ? below : hole.top) - 20;
    // A tall target can leave no room on either side: pin the card to the bottom.
    final pinned = space < 210;

    final card = Material(
      color: theme.colorScheme.surface,
      elevation: 8,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                for (var i = 0; i < widget.steps.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.only(right: 6),
                    height: 6,
                    width: i == _index ? 22 : 6,
                    decoration: BoxDecoration(
                      color: i == _index ? AppColors.primary300 : AppColors.primary50,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ]),
              const SizedBox(height: AppSpacing.md),
              Text(step.title, style: AppTypography.heading3(color: theme.colorScheme.onSurface)),
              const SizedBox(height: 6),
              Text(step.body, style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: AppSpacing.sm,
                  children: [
                    TextButton(onPressed: widget.onFinished, child: const Text('Skip tour')),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      if (_index > 0)
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => _focus(_index - 1),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary300,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(88, 44),
                        ),
                        onPressed: last ? widget.onFinished : () => _focus(_index + 1),
                        child: Text(last ? "I'm ready" : 'Next'),
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Positioned(
      left: 16,
      right: 16,
      top: !pinned && placeBelow ? hole.bottom + 12 : null,
      bottom: pinned ? 12 : (placeBelow ? null : size.height - hole.top + 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: pinned ? size.height * 0.55 : space),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: card),
        ),
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter(this.hole);

  final Rect? hole;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = AppColors.grey900.withValues(alpha: 0.72);
    final h = hole;
    if (h == null) {
      canvas.drawRect(Offset.zero & size, dim);
      return;
    }
    final rounded = RRect.fromRectAndRadius(h, const Radius.circular(24));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(rounded),
      dim,
    );
    canvas.drawRRect(
      rounded,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = AppColors.primary200,
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) => old.hole != hole;
}
