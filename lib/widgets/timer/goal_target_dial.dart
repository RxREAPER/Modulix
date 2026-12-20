import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../animations/apple_pressable.dart';
import '../animations/rolling_digit_text.dart';

/// Precision tactile target-time instrument for Study Goals.
/// Supports dragging/tapping along a 270° radial arc dial, fine +/- 15m steppers,
/// quick-snap presets, and live session/finish-time projections.
/// Intentionally has no end date / deadline semantics.
class GoalTargetDial extends StatefulWidget {
  final int? targetMinutes;
  final Color accent;
  final ValueChanged<int?> onChanged;

  const GoalTargetDial({
    super.key,
    required this.targetMinutes,
    required this.accent,
    required this.onChanged,
  });

  static const int maxMinutes = 480; // 8h
  static const int stepMinutes = 15;
  static const List<int?> presets = [null, 30, 60, 120, 180, 240];

  @override
  State<GoalTargetDial> createState() => _GoalTargetDialState();
}

class _GoalTargetDialState extends State<GoalTargetDial>
    with SingleTickerProviderStateMixin {
  static const double _startAngle = 135 * math.pi / 180;
  static const double _sweepTotal = 270 * math.pi / 180;

  late final AnimationController _pulseController;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  double get _fraction {
    final mins = widget.targetMinutes;
    if (mins == null || mins <= 0) return 0;
    return (mins / GoalTargetDial.maxMinutes).clamp(0.0, 1.0);
  }

  void _updateFromLocalPosition(Offset local, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final vec = local - center;
    if (vec.distance < 26) return;

    // Angle normalized clockwise from _startAngle (135°).
    var angle = math.atan2(vec.dy, vec.dx);
    var delta = angle - _startAngle;
    while (delta < 0) {
      delta += 2 * math.pi;
    }
    // Clamp the dead zone (bottom 90°) to either Open-ended (0) or Max (8h).
    double rawFraction;
    if (delta > _sweepTotal) {
      final pastEnd = delta - _sweepTotal;
      const remaining = (2 * math.pi) - _sweepTotal;
      rawFraction = pastEnd < remaining / 2 ? 1.0 : 0.0;
    } else {
      rawFraction = (delta / _sweepTotal).clamp(0.0, 1.0);
    }

    final rawMins = rawFraction * GoalTargetDial.maxMinutes;
    final snapped = (rawMins / GoalTargetDial.stepMinutes).round() *
        GoalTargetDial.stepMinutes;
    final int? next = snapped <= 0 ? null : snapped.clamp(15, GoalTargetDial.maxMinutes);
    if (next != widget.targetMinutes) {
      HapticFeedback.selectionClick();
      widget.onChanged(next);
    }
  }

  void _stepBy(int deltaMins) {
    HapticFeedback.selectionClick();
    final current = widget.targetMinutes ?? 0;
    final next = current + deltaMins;
    if (next <= 0) {
      widget.onChanged(null);
    } else {
      widget.onChanged(next.clamp(15, GoalTargetDial.maxMinutes));
    }
  }

  String _formatDuration(int? mins) {
    if (mins == null) return 'Open';
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h 00m';
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  String _formatFinish(BuildContext context, int mins) {
    final finish = DateTime.now().add(Duration(minutes: mins));
    final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
    if (use24) {
      return '${finish.hour.toString().padLeft(2, '0')}:${finish.minute.toString().padLeft(2, '0')}';
    }
    final period = finish.hour >= 12 ? 'PM' : 'AM';
    final h = finish.hour % 12 == 0 ? 12 : finish.hour % 12;
    return '$h:${finish.minute.toString().padLeft(2, '0')} $period';
  }

  String _presetLabel(int? mins) {
    if (mins == null) return 'Open';
    if (mins >= 60) return '${mins ~/ 60}h';
    return '${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final mins = widget.targetMinutes;
    final isOpen = mins == null;
    final accent = widget.accent;
    final blocks = mins == null ? 0 : (mins / 25).ceil();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      decoration: BoxDecoration(
        color: theme.cardBackground,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _dragging
              ? accent.withValues(alpha: 0.65)
              : theme.borderSubtle,
          width: _dragging ? 1.6 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: _dragging ? 0.16 : 0.06),
            blurRadius: _dragging ? 24 : 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header strip
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'TARGET TIME DIAL',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.15,
                    color: theme.mutedText,
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Container(
                  key: ValueKey(isOpen),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: isOpen ? 0.10 : 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isOpen ? 'NO LIMIT' : 'DRAG ARC',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Dial + Stepper cluster
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _StepperOrb(
                icon: Icons.remove_rounded,
                semanticLabel: 'Subtract 15 minutes',
                enabled: mins != null,
                accent: accent,
                onTap: () => _stepBy(-15),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Center(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final dialSize =
                          math.min(constraints.maxWidth, 188.0).clamp(132.0, 188.0);
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (d) {
                          setState(() => _dragging = true);
                          _updateFromLocalPosition(
                            d.localPosition,
                            Size(dialSize, dialSize),
                          );
                        },
                        onPanUpdate: (d) => _updateFromLocalPosition(
                          d.localPosition,
                          Size(dialSize, dialSize),
                        ),
                        onPanEnd: (_) => setState(() => _dragging = false),
                        onPanCancel: () => setState(() => _dragging = false),
                        onTapDown: (d) => _updateFromLocalPosition(
                          d.localPosition,
                          Size(dialSize, dialSize),
                        ),
                        child: SizedBox(
                          width: dialSize,
                          height: dialSize,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: _fraction),
                            duration: _dragging
                                ? const Duration(milliseconds: 60)
                                : const Duration(milliseconds: 360),
                            curve: Curves.easeOutCubic,
                            builder: (context, animFraction, _) {
                              return AnimatedBuilder(
                                animation: _pulseController,
                                builder: (context, child) {
                                  return CustomPaint(
                                    painter: _RadialDialPainter(
                                      fraction: animFraction,
                                      accent: accent,
                                      trackColor: theme.borderSubtle,
                                      surfaceColor: theme.cardBackground,
                                      pulse: _pulseController.value,
                                      isDragging: _dragging,
                                      isDark: theme.isDark,
                                    ),
                                    child: child,
                                  );
                                },
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(26),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AnimatedSwitcher(
                                          duration:
                                              const Duration(milliseconds: 220),
                                          transitionBuilder: (child, anim) =>
                                              FadeTransition(
                                            opacity: anim,
                                            child: ScaleTransition(
                                              scale: Tween<double>(
                                                begin: 0.90,
                                                end: 1.0,
                                              ).animate(anim),
                                              child: child,
                                            ),
                                          ),
                                          child: isOpen
                                              ? Column(
                                                  key: const ValueKey('open'),
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.all_inclusive_rounded,
                                                      size: 28,
                                                      color: accent,
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      'Open-ended',
                                                      maxLines: 1,
                                                      style: AppTheme
                                                          .headingStyle(
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color:
                                                            theme.inkForeground,
                                                      ),
                                                    ),
                                                  ],
                                                )
                                              : Column(
                                                  key: const ValueKey('timed'),
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    RollingDigitText(
                                                      text:
                                                          _formatDuration(mins),
                                                      style: TextStyle(
                                                        fontSize: 22,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        letterSpacing: -0.6,
                                                        color:
                                                            theme.inkForeground,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      'target focus',
                                                      maxLines: 1,
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: theme.mutedText,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _StepperOrb(
                icon: Icons.add_rounded,
                semanticLabel: 'Add 15 minutes',
                enabled: (mins ?? 0) < GoalTargetDial.maxMinutes,
                accent: accent,
                onTap: () => _stepBy(15),
              ),
            ],
          ),

          // Ruler ticks bar
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: _PrecisionTickSlider(
              targetMinutes: mins,
              accent: accent,
              onChanged: widget.onChanged,
            ),
          ),

          const SizedBox(height: 12),

          // Quick-snap capsule strip
          Row(
            children: [
              for (final preset in GoalTargetDial.presets)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2.5),
                    child: _QuickSnapPill(
                      label: _presetLabel(preset),
                      selected: mins == preset,
                      accent: accent,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        widget.onChanged(preset);
                      },
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Live Projection Readout Strip
          Row(
            children: [
              Expanded(
                child: _ProjectionTile(
                  icon: Icons.timelapse_rounded,
                  label: 'BLOCKS',
                  value: isOpen ? 'Flexible' : '~$blocks × 25m',
                  accent: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ProjectionTile(
                  icon: Icons.schedule_rounded,
                  label: 'EST. FINISH',
                  value: isOpen ? 'Anytime' : _formatFinish(context, mins),
                  accent: accent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepperOrb extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final bool enabled;
  final Color accent;
  final VoidCallback onTap;

  const _StepperOrb({
    required this.icon,
    required this.semanticLabel,
    required this.enabled,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: ApplePressable(
        onTap: enabled ? onTap : null,
        pressedScale: 0.90,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: enabled
                ? accent.withValues(alpha: 0.11)
                : theme.borderSubtle.withValues(alpha: 0.35),
            border: Border.all(
              color: enabled
                  ? accent.withValues(alpha: 0.35)
                  : theme.borderSubtle.withValues(alpha: 0.5),
            ),
          ),
          child: Icon(
            icon,
            size: 20,
            color: enabled ? accent : theme.mutedText.withValues(alpha: 0.45),
          ),
        ),
      ),
    );
  }
}

class _PrecisionTickSlider extends StatelessWidget {
  final int? targetMinutes;
  final Color accent;
  final ValueChanged<int?> onChanged;

  const _PrecisionTickSlider({
    required this.targetMinutes,
    required this.accent,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final val = (targetMinutes ?? 0).toDouble();

    return Column(
      children: [
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 4,
            activeTrackColor: accent,
            inactiveTrackColor: theme.borderSubtle.withValues(alpha: 0.65),
            thumbColor: accent,
            overlayColor: accent.withValues(alpha: 0.16),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            activeTickMarkColor: Colors.transparent,
            inactiveTickMarkColor: Colors.transparent,
          ),
          child: Slider(
            value: val.clamp(0, GoalTargetDial.maxMinutes.toDouble()),
            min: 0,
            max: GoalTargetDial.maxMinutes.toDouble(),
            divisions: GoalTargetDial.maxMinutes ~/ GoalTargetDial.stepMinutes,
            onChanged: (next) {
              final snapped = (next / GoalTargetDial.stepMinutes).round() *
                  GoalTargetDial.stepMinutes;
              final int? mapped = snapped <= 0 ? null : snapped;
              if (mapped != targetMinutes) {
                HapticFeedback.selectionClick();
                onChanged(mapped);
              }
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final lbl in const ['0', '2h', '4h', '6h', '8h'])
                Text(
                  lbl,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: theme.mutedText.withValues(alpha: 0.8),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickSnapPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _QuickSnapPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    return ApplePressable(
      onTap: onTap,
      pressedScale: 0.94,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? accent
              : theme.scaffoldBackground.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? accent : theme.borderSubtle,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : theme.inkForeground,
          ),
        ),
      ),
    );
  }
}

class _ProjectionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  const _ProjectionTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: theme.scaffoldBackground.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.borderSubtle.withValues(alpha: 0.75)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: accent),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: theme.mutedText,
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Text(
                    value,
                    key: ValueKey(value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: theme.inkForeground,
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

class _RadialDialPainter extends CustomPainter {
  final double fraction;
  final Color accent;
  final Color trackColor;
  final Color surfaceColor;
  final double pulse;
  final bool isDragging;
  final bool isDark;

  const _RadialDialPainter({
    required this.fraction,
    required this.accent,
    required this.trackColor,
    required this.surfaceColor,
    required this.pulse,
    required this.isDragging,
    required this.isDark,
  });

  static const double _startAngle = 135 * math.pi / 180;
  static const double _sweepTotal = 270 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = (math.min(size.width, size.height) / 2) - 10;
    final arcRect = Rect.fromCircle(center: center, radius: outerRadius);

    // Subtle ambient center dish
    final dishPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withValues(alpha: isDragging ? 0.16 : 0.08 + pulse * 0.04),
          surfaceColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: outerRadius - 6));
    canvas.drawCircle(center, outerRadius - 6, dishPaint);

    // Precision instrument ticks (32 detents = 8h × 15m)
    const tickCount = 32;
    for (var i = 0; i <= tickCount; i++) {
      final t = i / tickCount;
      final angle = _startAngle + t * _sweepTotal;
      final isMajor = i % 4 == 0;
      final active = t <= fraction + 0.001 && fraction > 0;
      final r1 = outerRadius - (isMajor ? 18 : 14);
      final r2 = outerRadius - 10;
      final p1 = Offset(
        center.dx + math.cos(angle) * r1,
        center.dy + math.sin(angle) * r1,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * r2,
        center.dy + math.sin(angle) * r2,
      );
      final tickPaint = Paint()
        ..color = active
            ? accent.withValues(alpha: isMajor ? 0.92 : 0.45)
            : trackColor.withValues(alpha: isMajor ? 0.95 : 0.5)
        ..strokeWidth = isMajor ? 2.0 : 1.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(p1, p2, tickPaint);
    }

    // Track arc
    final trackPaint = Paint()
      ..color = trackColor.withValues(alpha: isDark ? 0.45 : 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, _startAngle, _sweepTotal, false, trackPaint);

    // Active sweep arc with gradient glow
    final sweep = _sweepTotal * fraction;
    if (sweep > 0.001) {
      final glowPaint = Paint()
        ..color = accent.withValues(alpha: isDragging ? 0.34 : 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 15
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawArc(arcRect, _startAngle, sweep, false, glowPaint);

      final activePaint = Paint()
        ..shader = SweepGradient(
          startAngle: _startAngle,
          endAngle: _startAngle + _sweepTotal,
          colors: [
            accent.withValues(alpha: 0.72),
            accent,
            Color.lerp(accent, Colors.white, 0.22)!,
          ],
          transform: const GradientRotation(_startAngle),
        ).createShader(arcRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round;
      // Avoid SweepGradient seam artifacts by painting clean accent stroke when small
      if (fraction < 0.06) {
        activePaint.shader = null;
        activePaint.color = accent;
      }
      canvas.drawArc(arcRect, _startAngle, sweep, false, activePaint);
    }

    // Orbiting detent knob
    final knobAngle = _startAngle + sweep;
    final knobCenter = Offset(
      center.dx + math.cos(knobAngle) * outerRadius,
      center.dy + math.sin(knobAngle) * outerRadius,
    );
    final haloPaint = Paint()
      ..color = accent.withValues(alpha: isDragging ? 0.30 : 0.16 + pulse * 0.06);
    canvas.drawCircle(knobCenter, isDragging ? 17 : 13.5, haloPaint);

    final knobOuter = Paint()..color = isDark ? const Color(0xFF0F172A) : Colors.white;
    canvas.drawCircle(knobCenter, isDragging ? 10 : 8.5, knobOuter);

    final knobBorder = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    canvas.drawCircle(knobCenter, isDragging ? 10 : 8.5, knobBorder);

    final knobDot = Paint()..color = accent;
    canvas.drawCircle(knobCenter, isDragging ? 3.5 : 2.8, knobDot);
  }

  @override
  bool shouldRepaint(covariant _RadialDialPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.accent != accent ||
        oldDelegate.pulse != pulse ||
        oldDelegate.isDragging != isDragging ||
        oldDelegate.isDark != isDark ||
        oldDelegate.trackColor != trackColor;
  }
}
