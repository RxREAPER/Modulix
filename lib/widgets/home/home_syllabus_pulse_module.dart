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

/// Solid, innovative, heavily animated Subjects Atlas card linking to /curriculum.
/// Features rotating orbital rings, floating layered SubjectSketchIcon cards,
/// and a subtle glass sheen sweep.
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
    final appState = ref.watch(appStateProvider).valueOrNull;
    final subjectCount =
        ref.watch(activeSyllabusProvider).valueOrNull?.length ?? 19;

    final subtitle = (appState?.isSelfStudyEdition ?? false)
        ? 'Self-Study · $subjectCount subjects'
        : appState?.activeEdition == 'marrow_6_5'
            ? 'Edition 6.5 · $subjectCount subjects'
            : 'Edition 8 · $subjectCount subjects';

    final primary = theme.isDark
        ? const Color(0xFF1E1B4B)
        : const Color(0xFF172554);
    final deep = theme.isDark
        ? const Color(0xFF0B1120)
        : const Color(0xFF0F172A);
    const glowAccent = Color(0xFF818CF8);
    const secondaryAccent = Color(0xFF38BDF8);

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
              colors: [primary, deep],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: glowAccent.withValues(alpha: 0.34),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF312E81).withValues(alpha: 0.30),
                blurRadius: 24,
                offset: const Offset(0, 12),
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
                    // Ambient glowing orb behind subject deck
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
                              glowAccent.withValues(alpha: 0.32),
                              secondaryAccent.withValues(alpha: 0.12),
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
                          accent: glowAccent,
                          secondary: secondaryAccent,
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
                          ),
                          _FloatingAtlasTile(
                            subjectId: 'pathology',
                            accent: const Color(0xFFEF4444),
                            x: 30,
                            baseY: 6,
                            phase: 0.25,
                            t: t,
                            rotation: -0.05,
                          ),
                          _FloatingAtlasTile(
                            subjectId: 'medicine',
                            accent: const Color(0xFF38BDF8),
                            x: 62,
                            baseY: 12,
                            phase: 0.5,
                            t: t,
                            rotation: 0.07,
                          ),
                          _FloatingAtlasTile(
                            subjectId: 'anatomy',
                            accent: const Color(0xFF818CF8),
                            x: 88,
                            baseY: 22,
                            phase: 0.75,
                            t: t,
                            rotation: 0.16,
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
                                Colors.white.withValues(alpha: 0.07),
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
                              color: Colors.white,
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
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.14),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.24),
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 17,
                              color: Colors.white,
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

  const _FloatingAtlasTile({
    required this.subjectId,
    required this.accent,
    required this.x,
    required this.baseY,
    required this.phase,
    required this.t,
    required this.rotation,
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
              colors: [
                Color.lerp(const Color(0xFF1E293B), accent, 0.36)!,
                const Color(0xFF0F172A),
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: accent.withValues(alpha: 0.55),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.36),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
              BoxShadow(
                color: accent.withValues(alpha: 0.22),
                blurRadius: 10,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: SubjectSketchIcon(
            subjectId: subjectId,
            size: 24,
            color: Colors.white.withValues(alpha: 0.94),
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

  const _AtlasOrbitPainter({
    required this.t,
    required this.accent,
    required this.secondary,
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
        ..color = accent.withValues(alpha: 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    canvas.drawCircle(
      center,
      r2,
      Paint()
        ..color = secondary.withValues(alpha: 0.14)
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
        ..color = accent.withValues(alpha: 0.62)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(center.dx + math.cos(angle2) * r2, center.dy + math.sin(angle2) * r2),
      3.0,
      Paint()..color = secondary.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(covariant _AtlasOrbitPainter oldDelegate) =>
      oldDelegate.t != t;
}
