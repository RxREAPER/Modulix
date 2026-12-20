import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/subjects_metadata.dart';
import '../../models/focus_analytics.dart';
import '../../models/personalization_profile.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/personalization_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../animations/apple_pressable.dart';
import '../animations/rolling_digit_text.dart';

/// Refined, theme-harmonious minimal animated Focus card for the top of Home.
/// Renders during Focus orientation, an active timer, or within 24h of the
/// very latest session. Zero "solo study", zero "Open" button, zero "Peak".
class HomeFocusStageModule extends ConsumerStatefulWidget {
  final bool compact;

  const HomeFocusStageModule({super.key, this.compact = false});

  @override
  ConsumerState<HomeFocusStageModule> createState() =>
      _HomeFocusStageModuleState();
}

class _HomeFocusStageModuleState extends ConsumerState<HomeFocusStageModule>
    with SingleTickerProviderStateMixin {
  static const Duration _recentWindow = Duration(hours: 24);
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _fmtDuration(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    if (h > 0 && m > 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
    if (h > 0) return '${h}h';
    if (m > 0) return '${m}m';
    return '0m';
  }

  String _fmtLive(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    final s = secs % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final isDark = theme.isDark;
    final layout = ref.watch(experienceLayoutProvider);
    final timer = ref.watch(focusTimerProvider);
    final logs = ref.watch(timeLogsProvider);
    final dayStartHour =
        ref.watch(appStateProvider.select((v) => v.valueOrNull?.dayStartHour)) ??
            5;

    final analytics = FocusAnalytics.fromLogs(logs, dayStartHour);
    final latest = analytics.logs.firstOrNull;
    final isLive = timer.sessionActive;
    final hasRecent = latest != null &&
        DateTime.now().difference(latest.timestamp) <= _recentWindow;
    final isFocusMode = layout.style == StudyStyle.focusGoal;

    if (!isLive && !hasRecent && !isFocusMode) {
      return const SizedBox.shrink();
    }

    final subjectId =
        isLive ? timer.subjectId : (hasRecent ? latest.subjectId : '');
    final accent = (subjectId.isNotEmpty && subjectId != 'general')
        ? subjectMeta(subjectId).accent
        : const Color(0xFFF97316);
    final secondary = Color.lerp(accent, const Color(0xFFF43F5E), 0.35)!;

    final String eyebrow;
    final Color eyebrowDot;
    final String readout;
    final String? subtitle;
    if (isLive) {
      eyebrow = timer.isRunning ? 'ACTIVE' : 'PAUSED';
      eyebrowDot =
          timer.isRunning ? const Color(0xFF10B981) : const Color(0xFFF59E0B);
      readout = _fmtLive(timer.focusSecondsElapsed);
      final cleanTopic = timer.topicTitle.trim();
      subtitle = (cleanTopic.isNotEmpty &&
              cleanTopic.toLowerCase() != 'focus' &&
              cleanTopic.toLowerCase() != 'general focus')
          ? cleanTopic
          : null;
    } else if (hasRecent) {
      eyebrow = 'LAST SESSION';
      eyebrowDot = accent;
      readout = _fmtDuration(latest.durationSecs);
      final cleanTopic = latest.topicTitle.trim();
      subtitle = (cleanTopic.isNotEmpty &&
              cleanTopic.toLowerCase() != 'focus' &&
              cleanTopic.toLowerCase() != 'general focus')
          ? cleanTopic
          : (latest.subjectId != 'general'
              ? subjectMeta(latest.subjectId).displayName
              : null);
    } else {
      eyebrow = 'TODAY';
      eyebrowDot = accent;
      readout = _fmtDuration(analytics.todaySeconds);
      subtitle = null;
    }

    final baseCard = theme.cardBackground;
    final surfaceTop = Color.lerp(baseCard, accent, isDark ? 0.22 : 0.09)!;
    final surfaceBottom = isDark
        ? Color.lerp(baseCard, Colors.black, 0.20)!
        : Color.lerp(baseCard, secondary, 0.04)!;
    final ink = theme.inkForeground;
    final muted = theme.mutedText;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ApplePressable(
        onTap: () => context.go('/timer'),
        pressedScale: 0.975,
        child: Container(
          constraints: const BoxConstraints(minHeight: 112),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [surfaceTop, surfaceBottom],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: accent.withValues(
                alpha: isLive ? 0.50 : (isDark ? 0.28 : 0.22),
              ),
              width: isLive ? 1.4 : 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(
                  alpha: isLive ? 0.22 : (isDark ? 0.16 : 0.09),
                ),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;
                final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);

                return Stack(
                  children: [
                    // Soft breathing ambient glow
                    Positioned(
                      left: -34,
                      top: -40,
                      child: Container(
                        width: 180 + pulse * 18,
                        height: 180 + pulse * 18,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              accent.withValues(
                                alpha: (isDark ? 0.24 : 0.14) + pulse * 0.06,
                              ),
                              secondary.withValues(
                                alpha: isDark ? 0.08 : 0.04,
                              ),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Subtle animated harmonic wave along the bottom edge
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 36,
                      child: CustomPaint(
                        painter: _FocusWavePainter(
                          t: t,
                          accent: accent,
                          secondary: secondary,
                          amplitude: isLive && timer.isRunning ? 8.0 : 4.2,
                          isDark: isDark,
                        ),
                      ),
                    ),

                    // Minimal refined content row
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 18,
                      ),
                      child: Row(
                        children: [
                          // Kinetic Orbital Radar Core
                          SizedBox(
                            width: 58,
                            height: 58,
                            child: CustomPaint(
                              painter: _FocusRadarPainter(
                                t: t,
                                accent: accent,
                                secondary: secondary,
                                active: isLive && timer.isRunning,
                              ),
                              child: Center(
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [accent, secondary],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: accent.withValues(alpha: 0.40),
                                        blurRadius: 8 + pulse * 4,
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    isLive && timer.isRunning
                                        ? Icons.graphic_eq_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: eyebrowDot,
                                        boxShadow: [
                                          BoxShadow(
                                            color: eyebrowDot
                                                .withValues(alpha: 0.50),
                                            blurRadius: 5,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      eyebrow,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.25,
                                        color: muted,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: RollingDigitText(
                                    text: readout,
                                    style: AppTheme.headingStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w700,
                                      color: ink,
                                      letterSpacing: -0.5,
                                      height: 1.0,
                                    ),
                                  ),
                                ),
                                if (subtitle != null) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: muted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Subtle circular arrow orb (no text button)
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color:
                                  accent.withValues(alpha: isDark ? 0.22 : 0.12),
                              border: Border.all(
                                color: accent
                                    .withValues(alpha: isDark ? 0.36 : 0.24),
                              ),
                            ),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: isDark ? Colors.white : accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _FocusRadarPainter extends CustomPainter {
  final double t;
  final Color accent;
  final Color secondary;
  final bool active;

  const _FocusRadarPainter({
    required this.t,
    required this.accent,
    required this.secondary,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r1 = size.width / 2 - 2;
    final r2 = r1 - 8;

    canvas.drawCircle(
      c,
      r1,
      Paint()
        ..color = accent.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(
      c,
      r2,
      Paint()
        ..color = secondary.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final start = t * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r1),
      start,
      active ? math.pi * 0.9 : math.pi * 0.55,
      false,
      Paint()
        ..shader = SweepGradient(
          colors: [secondary.withValues(alpha: 0.0), accent],
          transform: GradientRotation(start),
        ).createShader(Rect.fromCircle(center: c, radius: r1))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _FocusRadarPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.active != active;
}

class _FocusWavePainter extends CustomPainter {
  final double t;
  final Color accent;
  final Color secondary;
  final double amplitude;
  final bool isDark;

  const _FocusWavePainter({
    required this.t,
    required this.accent,
    required this.secondary,
    required this.amplitude,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final phase = t * 2 * math.pi;
    final path = Path();
    final midY = size.height * 0.62;
    path.moveTo(0, size.height);
    for (double x = 0; x <= size.width; x += 6) {
      final norm = x / size.width;
      final y = midY +
          math.sin(norm * math.pi * 4 + phase) * amplitude * 0.6 +
          math.cos(norm * math.pi * 2 - phase) * amplitude * 0.4;
      path.lineTo(x, y);
    }
    path.lineTo(size.width, size.height);
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            accent.withValues(alpha: isDark ? 0.20 : 0.12),
            secondary.withValues(alpha: isDark ? 0.14 : 0.08),
            accent.withValues(alpha: 0.03),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
  }

  @override
  bool shouldRepaint(covariant _FocusWavePainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.amplitude != amplitude ||
      oldDelegate.isDark != isDark;
}
