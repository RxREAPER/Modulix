import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/focus_analytics.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/personalization_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../animations/apple_pressable.dart';
import '../animations/rolling_digit_text.dart';
import '../timer/study_goal_sheet.dart';

/// Solid, animated Daily Study Goal instrument card.
/// No title — counts ALL focus time recorded today across every project,
/// task, session, and syllabus item. Tapping opens the pure radial dial popup.
class HomeStudyGoalModule extends ConsumerStatefulWidget {
  const HomeStudyGoalModule({super.key});

  @override
  ConsumerState<HomeStudyGoalModule> createState() =>
      _HomeStudyGoalModuleState();
}

class _HomeStudyGoalModuleState extends ConsumerState<HomeStudyGoalModule>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ambient;

  @override
  void initState() {
    super.initState();
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ambient.dispose();
    super.dispose();
  }

  String _formatSecs(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final targetMins = ref.watch(
      personalizationProvider.select((v) => v.valueOrNull?.dailyFocusTargetMins),
    );
    final logs = ref.watch(timeLogsProvider);
    final dayStartHour =
        ref.watch(appStateProvider.select((v) => v.valueOrNull?.dayStartHour)) ??
            5;
    final liveSecs = ref.watch(focusTimerProvider
        .select((s) => s.sessionActive ? s.focusSecondsElapsed : 0));
    final todaySecs =
        FocusAnalytics.fromLogs(logs, dayStartHour).todaySeconds + liveSecs;
    final accent = AppTheme.accentPrimary;

    final hasTarget = targetMins != null;
    final targetSecs = hasTarget ? targetMins * 60 : 1;
    final ratio = hasTarget ? (todaySecs / targetSecs).clamp(0.0, 1.0) : 0.0;
    final pct = (ratio * 100).round();
    final reached = hasTarget && todaySecs >= targetSecs;
    final statusColor = reached ? const Color(0xFF10B981) : accent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ApplePressable(
        onTap: () => StudyGoalSheet.show(context),
        pressedScale: 0.975,
        child: AnimatedBuilder(
          animation: _ambient,
          builder: (context, _) {
            final pulse = _ambient.value;

            return Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(
                      theme.cardBackground,
                      statusColor,
                      theme.isDark ? 0.14 : 0.06,
                    )!,
                    theme.cardBackground,
                  ],
                ),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: statusColor.withValues(
                    alpha: hasTarget ? 0.28 + pulse * 0.12 : 0.18,
                  ),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: statusColor.withValues(
                      alpha: hasTarget ? 0.12 + pulse * 0.05 : 0.05,
                    ),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Heavy Luminous Radial Gauge
                  SizedBox(
                    width: 68,
                    height: 68,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: ratio),
                      duration: const Duration(milliseconds: 520),
                      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                      builder: (context, animRatio, _) => CustomPaint(
                        painter: _HeavyGoalRingPainter(
                          fraction: animRatio,
                          color: statusColor,
                          trackColor: theme.borderSubtle,
                          pulse: pulse,
                          hasTarget: hasTarget,
                        ),
                        child: Center(
                          child: reached
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 26,
                                  color: statusColor,
                                )
                              : hasTarget
                                  ? RollingDigitText(
                                      text: '$pct%',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: theme.inkForeground,
                                      ),
                                    )
                                  : Icon(
                                      Icons.add_rounded,
                                      size: 24,
                                      color: statusColor,
                                    ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Daily Study Goal',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.headingStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: theme.inkForeground,
                          ),
                        ),
                        const SizedBox(height: 3),
                        if (hasTarget)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: RollingDigitText(
                                  text: _formatSecs(todaySecs),
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '/ ${_formatSecs(targetSecs)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: theme.mutedText,
                                ),
                              ),
                            ],
                          )
                        else
                          Text(
                            todaySecs > 0
                                ? '${_formatSecs(todaySecs)} today'
                                : 'Set in your daily study target!',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: theme.mutedText,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: statusColor.withValues(alpha: 0.12),
                    ),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 17,
                      color: statusColor,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HeavyGoalRingPainter extends CustomPainter {
  final double fraction;
  final Color color;
  final Color trackColor;
  final double pulse;
  final bool hasTarget;

  const _HeavyGoalRingPainter({
    required this.fraction,
    required this.color,
    required this.trackColor,
    required this.pulse,
    required this.hasTarget,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 6;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Outer micro tick ring
    const ticks = 24;
    for (var i = 0; i < ticks; i++) {
      final a = -math.pi / 2 + (i / ticks) * 2 * math.pi;
      final active = hasTarget && (i / ticks) <= fraction;
      canvas.drawLine(
        Offset(center.dx + math.cos(a) * (radius + 4),
            center.dy + math.sin(a) * (radius + 4)),
        Offset(center.dx + math.cos(a) * (radius + 6),
            center.dy + math.sin(a) * (radius + 6)),
        Paint()
          ..color = active
              ? color.withValues(alpha: 0.72)
              : trackColor.withValues(alpha: 0.45)
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round,
      );
    }

    // Track ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5,
    );

    if (fraction > 0.002) {
      final sweep = 2 * math.pi * fraction;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..color = color.withValues(alpha: 0.24 + pulse * 0.12)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.8
          ..strokeCap = StrokeCap.round,
      );

      final endAngle = -math.pi / 2 + sweep;
      final tip = Offset(
        center.dx + math.cos(endAngle) * radius,
        center.dy + math.sin(endAngle) * radius,
      );
      canvas.drawCircle(tip, 4.2, Paint()..color = Colors.white);
      canvas.drawCircle(tip, 2.8, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _HeavyGoalRingPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.color != color ||
        oldDelegate.pulse != pulse ||
        oldDelegate.hasTarget != hasTarget;
  }
}
