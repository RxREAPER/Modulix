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

/// Overall designated Daily Study Goal card.
/// No title — counts ALL focus time recorded today across every project,
/// task, solo session, and syllabus module.
class HomeStudyGoalModule extends ConsumerWidget {
  const HomeStudyGoalModule({super.key});

  String _formatSecs(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

    if (targetMins == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ApplePressable(
          onTap: () => StudyGoalSheet.show(context),
          pressedScale: 0.98,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: theme.cardBackground,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: theme.borderSubtle),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.12),
                  ),
                  child: Icon(
                    Icons.track_changes_rounded,
                    color: accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Daily Study Goal',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: theme.inkForeground,
                        ),
                      ),
                      Text(
                        todaySecs > 0
                            ? '${_formatSecs(todaySecs)} logged today · Tap to set a target'
                            : 'Designate your daily study time across all work',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: theme.mutedText),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.add_rounded, color: accent, size: 22),
              ],
            ),
          ),
        ),
      );
    }

    final targetSecs = targetMins * 60;
    final ratio = (todaySecs / targetSecs).clamp(0.0, 1.0);
    final pct = (ratio * 100).round();
    final remainingSecs = (targetSecs - todaySecs).clamp(0, targetSecs);
    final reached = todaySecs >= targetSecs;
    final statusColor = reached ? const Color(0xFF10B981) : accent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ApplePressable(
        onTap: () => StudyGoalSheet.show(context),
        pressedScale: 0.985,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.cardBackground,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: reached
                  ? statusColor.withValues(alpha: 0.42)
                  : theme.borderSubtle,
            ),
          ),
          child: Row(
            children: [
              // Animated Radial Ring
              SizedBox(
                width: 60,
                height: 60,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: ratio),
                  duration: const Duration(milliseconds: 520),
                  curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                  builder: (context, animRatio, _) => CustomPaint(
                    painter: _DailyGoalRingPainter(
                      fraction: animRatio,
                      color: statusColor,
                      trackColor: theme.borderSubtle,
                    ),
                    child: Center(
                      child: reached
                          ? Icon(
                              Icons.check_rounded,
                              size: 24,
                              color: statusColor,
                            )
                          : RollingDigitText(
                              text: '$pct%',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: theme.inkForeground,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DAILY STUDY GOAL',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: reached ? statusColor : theme.mutedText,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: RollingDigitText(
                            text: _formatSecs(todaySecs),
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: theme.inkForeground,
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
                    ),
                    const SizedBox(height: 2),
                    Text(
                      reached
                          ? 'Daily target reached across all focus'
                          : '${_formatSecs(remainingSecs)} left · Counts every project & session',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.tune_rounded,
                size: 18,
                color: theme.mutedText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyGoalRingPainter extends CustomPainter {
  final double fraction;
  final Color color;
  final Color trackColor;

  const _DailyGoalRingPainter({
    required this.fraction,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 4;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5,
    );

    if (fraction > 0.001) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * fraction,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.8
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DailyGoalRingPainter oldDelegate) {
    return oldDelegate.fraction != fraction || oldDelegate.color != color;
  }
}
