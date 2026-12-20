import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/syllabus_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../animations/apple_pressable.dart';
import '../curriculum/subject_sketch_icon.dart';

/// Refined, theme-harmonious animated Subjects Atlas card linking to /curriculum.
/// Features rotating orbital rings, floating fanned SubjectSketchIcon tiles,
/// and a subtle glass sheen sweep without harsh black contrast on light themes.
class HomeSyllabusPulseModule extends ConsumerStatefulWidget {
  const HomeSyllabusPulseModule({super.key});

  @override
  ConsumerState<HomeSyllabusPulseModule> createState() =>
      _HomeSyllabusPulseModuleState();
}

class _HomeSyllabusPulseModuleState
    extends ConsumerState<HomeSyllabusPulseModule>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final isDark = theme.isDark;
    final appState = ref.watch(appStateProvider).valueOrNull;
    final subjectCount =
        ref.watch(activeSyllabusProvider).valueOrNull?.length ?? 19;

    final subtitle = (appState?.isSelfStudyEdition ?? false)
        ? 'Self-Study · $subjectCount subjects'
        : appState?.activeEdition == 'marrow_6_5'
            ? 'Edition 6.5 · $subjectCount subjects'
            : 'Edition 8 · $subjectCount subjects';

    const primaryAccent = Color(0xFF6366F1);
    const secondaryAccent = Color(0xFF0EA5E9);
    final baseCard = theme.cardBackground;
    final surfaceTop =
        Color.lerp(baseCard, primaryAccent, isDark ? 0.22 : 0.10)!;
    final surfaceBottom = isDark
        ? Color.lerp(baseCard, Colors.black, 0.20)!
        : Color.lerp(baseCard, secondaryAccent, 0.05)!;
    final ink = theme.inkForeground;
    final muted = theme.mutedText;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ApplePressable(
        onTap: () => context.go('/curriculum'),
        pressedScale: 0.975,
        child: Container(
          constraints: const BoxConstraints(minHeight: 136),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [surfaceTop, surfaceBottom],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: primaryAccent.withValues(alpha: isDark ? 0.30 : 0.22),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: primaryAccent.withValues(alpha: isDark ? 0.18 : 0.09),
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
                final sweepX = -1.6 + t * 3.2;

                return Stack(
                  children: [
                    // Soft ambient glowing orb behind subject deck
                    Positioned(
                      right: -28,
                      top: -36,
                      child: Container(
                        width: 180,
                        height: 180,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              primaryAccent
                                  .withValues(alpha: isDark ? 0.24 : 0.15),
                              secondaryAccent
                                  .withValues(alpha: isDark ? 0.10 : 0.06),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Rotating orbital atlas rings
                    Positioned(
                      right: 12,
                      top: 6,
                      width: 146,
                      height: 124,
                      child: CustomPaint(
                        painter: _AtlasOrbitPainter(
                          t: t,
                          accent: primaryAccent,
                          secondary: secondaryAccent,
                          isDark: isDark,
                        ),
                      ),
                    ),

                    // Floating fanned mini SubjectSketchIcon cards
                    Positioned(
                      right: 18,
                      top: 26,
                      width: 136,
                      height: 86,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          _FloatingAtlasTile(
                            subjectId: 'pharmacology',
                            accent: const Color(0xFFF97316),
                            x: 0,
                            baseY: 16,
                            phase: 0.0,
                            t: t,
                            rotation: -0.14,
                            isDark: isDark,
                            baseCard: baseCard,
                          ),
                          _FloatingAtlasTile(
                            subjectId: 'pathology',
                            accent: const Color(0xFFEF4444),
                            x: 30,
                            baseY: 6,
                            phase: 0.25,
                            t: t,
                            rotation: -0.05,
                            isDark: isDark,
                            baseCard: baseCard,
                          ),
                          _FloatingAtlasTile(
                            subjectId: 'medicine',
                            accent: const Color(0xFF0EA5E9),
                            x: 62,
                            baseY: 12,
                            phase: 0.5,
                            t: t,
                            rotation: 0.07,
                            isDark: isDark,
                            baseCard: baseCard,
                          ),
                          _FloatingAtlasTile(
                            subjectId: 'anatomy',
                            accent: const Color(0xFF6366F1),
                            x: 88,
                            baseY: 22,
                            phase: 0.75,
                            t: t,
                            rotation: 0.16,
                            isDark: isDark,
                            baseCard: baseCard,
                          ),
                        ],
                      ),
                    ),

                    // Subtle diagonal glass sheen sweep
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment(sweepX - 0.5, -1.0),
                              end: Alignment(sweepX + 0.5, 1.0),
                              colors: [
                                Colors.transparent,
                                Colors.white
                                    .withValues(alpha: isDark ? 0.06 : 0.28),
                                Colors.transparent,
                              ],
                              stops: const [0.35, 0.5, 0.65],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Foreground editorial title & subtle chevron
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 20, 148, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Subjects',
                            style: AppTheme.headingStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: ink,
                              height: 1.05,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: muted,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: primaryAccent
                                  .withValues(alpha: isDark ? 0.22 : 0.12),
                              border: Border.all(
                                color: primaryAccent
                                    .withValues(alpha: isDark ? 0.36 : 0.24),
                              ),
                            ),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 17,
                              color: isDark ? Colors.white : primaryAccent,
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

class _FloatingAtlasTile extends StatelessWidget {
  final String subjectId;
  final Color accent;
  final double x;
  final double baseY;
  final double phase;
  final double t;
  final double rotation;
  final bool isDark;
  final Color baseCard;

  const _FloatingAtlasTile({
    required this.subjectId,
    required this.accent,
    required this.x,
    required this.baseY,
    required this.phase,
    required this.t,
    required this.rotation,
    required this.isDark,
    required this.baseCard,
  });

  @override
  Widget build(BuildContext context) {
    final dy = math.sin((t + phase) * 2 * math.pi) * 5.0;
    final rot = rotation + math.cos((t + phase) * 2 * math.pi) * 0.03;

    return Positioned(
      left: x,
      top: baseY + dy,
      child: Transform.rotate(
        angle: rot,
        child: Container(
          width: 46,
          height: 54,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      Color.lerp(baseCard, accent, 0.30)!,
                      Color.lerp(baseCard, Colors.black, 0.18)!,
                    ]
                  : [
                      Colors.white,
                      Color.lerp(Colors.white, accent, 0.12)!,
                    ],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: accent.withValues(alpha: isDark ? 0.48 : 0.34),
              width: 1.15,
            ),
            boxShadow: [
              BoxShadow(
                color: (isDark ? Colors.black : accent)
                    .withValues(alpha: isDark ? 0.30 : 0.14),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: SubjectSketchIcon(
            subjectId: subjectId,
            size: 24,
            color: isDark ? Colors.white.withValues(alpha: 0.92) : accent,
          ),
        ),
      ),
    );
  }
}

class _AtlasOrbitPainter extends CustomPainter {
  final double t;
  final Color accent;
  final Color secondary;
  final bool isDark;

  const _AtlasOrbitPainter({
    required this.t,
    required this.accent,
    required this.secondary,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.55, size.height * 0.52);
    final r1 = size.height * 0.44;
    final r2 = size.height * 0.62;

    canvas.drawCircle(
      center,
      r1,
      Paint()
        ..color = accent.withValues(alpha: isDark ? 0.22 : 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    canvas.drawCircle(
      center,
      r2,
      Paint()
        ..color = secondary.withValues(alpha: isDark ? 0.16 : 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    final angle1 = t * 2 * math.pi;
    final angle2 = -t * 2 * math.pi + 1.4;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r1),
      angle1,
      math.pi * 0.55,
      false,
      Paint()
        ..color = accent.withValues(alpha: isDark ? 0.60 : 0.52)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(center.dx + math.cos(angle2) * r2, center.dy + math.sin(angle2) * r2),
      3.0,
      Paint()..color = secondary.withValues(alpha: isDark ? 0.85 : 0.72),
    );
  }

  @override
  bool shouldRepaint(covariant _AtlasOrbitPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.isDark != isDark;
}
