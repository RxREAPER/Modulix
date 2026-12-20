import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/modulix_theme.dart';
import '../animations/rolling_digit_text.dart';

/// Pure, tagless, full-circle draggable radial dial for setting the user's
/// overall daily study target. No separate slider, no presets, no blocks,
/// no finish estimates, no steppers, and no extra tags.
class GoalTargetDial extends StatefulWidget {
  final int? targetMinutes;
  final Color accent;
  final ValueChanged<int?> onChanged;
  final double size;

  const GoalTargetDial({
    super.key,
    required this.targetMinutes,
    required this.accent,
    required this.onChanged,
    this.size = 248,
  });

  static const int maxMinutes = 480; // 8h
  static const int stepMinutes = 15;

  @override
  State<GoalTargetDial> createState() => _GoalTargetDialState();
}

class _GoalTargetDialState extends State<GoalTargetDial>
    with SingleTickerProviderStateMixin {
  static const double _startAngle = -math.pi / 2; // 12 o'clock
  static const double _fullTurn = 2 * math.pi;

  late final AnimationController _ambientController;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ambientController.dispose();
    super.dispose();
  }

  double get _fraction {
    final mins = widget.targetMinutes;
    if (mins == null || mins <= 0) return 0;
    return (mins / GoalTargetDial.maxMinutes).clamp(0.0, 1.0);
  }

  void _updateFromLocal(Offset local, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final vec = local - center;
    if (vec.distance < 24) return;

    var delta = math.atan2(vec.dy, vec.dx) - _startAngle;
    while (delta < 0) {
      delta += _fullTurn;
    }
    final rawFrac = (delta / _fullTurn).clamp(0.0, 1.0);
    // Snap cleanly across 0..8h in 15-minute detents; crossing 12 o'clock wraps smartly.
    final currentFrac = _fraction;
    double resolvedFrac = rawFrac;
    if (_dragging && currentFrac > 0.85 && rawFrac < 0.15) {
      resolvedFrac = 1.0;
    } else if (_dragging && currentFrac < 0.15 && rawFrac > 0.85) {
      resolvedFrac = 0.0;
    }

    final rawMins = resolvedFrac * GoalTargetDial.maxMinutes;
    final snapped = (rawMins / GoalTargetDial.stepMinutes).round() *
        GoalTargetDial.stepMinutes;
    final int? next =
        snapped <= 0 ? null : snapped.clamp(15, GoalTargetDial.maxMinutes);
    if (next != widget.targetMinutes) {
      HapticFeedback.selectionClick();
      widget.onChanged(next);
    }
  }

  String _formatDuration(int mins) {
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final mins = widget.targetMinutes;
    final hasTarget = mins != null && mins > 0;
    final accent = widget.accent;

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : widget.size;
        final dialSize = math.min(widget.size, available).clamp(160.0, 268.0);

        return Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (d) {
              setState(() => _dragging = true);
              _updateFromLocal(d.localPosition, Size(dialSize, dialSize));
            },
            onPanUpdate: (d) =>
                _updateFromLocal(d.localPosition, Size(dialSize, dialSize)),
            onPanEnd: (_) => setState(() => _dragging = false),
            onPanCancel: () => setState(() => _dragging = false),
            onTapDown: (d) =>
                _updateFromLocal(d.localPosition, Size(dialSize, dialSize)),
            child: SizedBox(
              width: dialSize,
              height: dialSize,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: _fraction),
                duration: _dragging
                    ? const Duration(milliseconds: 55)
                    : const Duration(milliseconds: 340),
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                builder: (context, animFraction, child) {
                  return AnimatedBuilder(
                    animation: _ambientController,
                    builder: (context, _) {
                      return CustomPaint(
                        painter: _PureCircleDialPainter(
                          fraction: animFraction,
                          accent: accent,
                          trackColor: theme.borderSubtle,
                          surfaceColor: theme.cardBackground,
                          pulse: _ambientController.value,
                          isDragging: _dragging,
                          isDark: theme.isDark,
                        ),
                        child: child,
                      );
                    },
                  );
                },
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(dialSize * 0.24),
                    child: AnimatedCrossFade(
                      duration: const Duration(milliseconds: 180),
                      crossFadeState: hasTarget
                          ? CrossFadeState.showFirst
                          : CrossFadeState.showSecond,
                      alignment: Alignment.center,
                      firstChild: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: RollingDigitText(
                          text: _formatDuration(mins ?? 60),
                          style: TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.2,
                            color: theme.inkForeground,
                          ),
                        ),
                      ),
                      secondChild: Text(
                        '0h',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.0,
                          color: theme.mutedText.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PureCircleDialPainter extends CustomPainter {
  final double fraction;
  final Color accent;
  final Color trackColor;
  final Color surfaceColor;
  final double pulse;
  final bool isDragging;
  final bool isDark;

  const _PureCircleDialPainter({
    required this.fraction,
    required this.accent,
    required this.trackColor,
    required this.surfaceColor,
    required this.pulse,
    required this.isDragging,
    required this.isDark,
  });

  static const double _startAngle = -math.pi / 2;
  static const double _fullTurn = 2 * math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringRadius = (math.min(size.width, size.height) / 2) - 22;
    final ringRect = Rect.fromCircle(center: center, radius: ringRadius);

    // Sculpted recessed dial disc
    final discRadius = ringRadius - 22;
    final discPaint = Paint()
      ..color = surfaceColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, discRadius, discPaint);

    final discGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withValues(
            alpha: isDragging ? 0.16 : 0.06 + pulse * 0.04,
          ),
          surfaceColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: discRadius));
    canvas.drawCircle(center, discRadius, discGlow);

    canvas.drawCircle(
      center,
      discRadius,
      Paint()
        ..color = trackColor.withValues(alpha: isDark ? 0.35 : 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Outer recessed track channel (where the handle slides directly inside)
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = trackColor.withValues(alpha: isDark ? 0.42 : 0.58)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22,
    );

    // Subtle precision detent ticks inside the ring
    const tickCount = 32;
    for (var i = 0; i < tickCount; i++) {
      final t = i / tickCount;
      final angle = _startAngle + t * _fullTurn;
      final major = i % 4 == 0;
      final active = fraction > 0 && t <= fraction + 0.002;
      final rIn = ringRadius - (major ? 6.5 : 3.5);
      final rOut = ringRadius + (major ? 6.5 : 3.5);
      final p1 = Offset(
        center.dx + math.cos(angle) * rIn,
        center.dy + math.sin(angle) * rIn,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * rOut,
        center.dy + math.sin(angle) * rOut,
      );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = active
              ? Colors.white.withValues(alpha: major ? 0.52 : 0.25)
              : (isDark ? Colors.white : Colors.black)
                  .withValues(alpha: major ? 0.14 : 0.07)
          ..strokeWidth = major ? 1.8 : 1.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // Active luminous sweep arc filling the track directly
    final sweep = _fullTurn * fraction;
    if (sweep > 0.001) {
      canvas.drawArc(
        ringRect,
        _startAngle,
        sweep,
        false,
        Paint()
          ..color = accent.withValues(alpha: isDragging ? 0.34 : 0.20)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 28
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );

      final arcPaint = Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22
        ..strokeCap = StrokeCap.round;
      if (fraction > 0.08) {
        arcPaint.shader = SweepGradient(
          startAngle: 0,
          endAngle: _fullTurn,
          colors: [
            accent.withValues(alpha: 0.72),
            accent,
            Color.lerp(accent, Colors.white, 0.22)!,
            accent,
          ],
          stops: const [0.0, 0.45, 0.85, 1.0],
          transform: const GradientRotation(_startAngle),
        ).createShader(ringRect);
      }
      canvas.drawArc(ringRect, _startAngle, sweep, false, arcPaint);
    }

    // Tactile integrated slider thumb moving right inside the time circle
    final knobAngle = _startAngle + sweep;
    final knobCenter = Offset(
      center.dx + math.cos(knobAngle) * ringRadius,
      center.dy + math.sin(knobAngle) * ringRadius,
    );
    canvas.drawCircle(
      knobCenter,
      isDragging ? 21 : 17 + pulse * 1.5,
      Paint()..color = accent.withValues(alpha: isDragging ? 0.28 : 0.14),
    );
    canvas.drawCircle(
      knobCenter,
      isDragging ? 14 : 12.5,
      Paint()..color = isDark ? const Color(0xFF0F172A) : Colors.white,
    );
    canvas.drawCircle(
      knobCenter,
      isDragging ? 14 : 12.5,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );
    canvas.drawCircle(
      knobCenter,
      isDragging ? 4.5 : 3.5,
      Paint()..color = accent,
    );
  }

  @override
  bool shouldRepaint(covariant _PureCircleDialPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.accent != accent ||
        oldDelegate.pulse != pulse ||
        oldDelegate.isDragging != isDragging ||
        oldDelegate.isDark != isDark ||
        oldDelegate.trackColor != trackColor;
  }
}
