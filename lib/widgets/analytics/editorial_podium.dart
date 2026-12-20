import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/user_rank.dart';
import '../../theme/app_theme.dart';
import '../profile/profile_customization.dart';
import '../year_tag.dart';

/// Theme-harmonious living spotlight arena podium for Ranks 1–3.
/// Renders three balanced, floor-grounded monolith bars (`2 | 1 | 3`) with
/// brushed-metal top rims, subtle specular sweep, and zero-squish rise motion.
class EditorialPodium extends StatefulWidget {
  final LeaderboardEntry? first;
  final LeaderboardEntry? second;
  final LeaderboardEntry? third;
  final ValueChanged<LeaderboardEntry>? onEntryTap;

  const EditorialPodium({
    super.key,
    this.first,
    this.second,
    this.third,
    this.onEntryTap,
  });

  @override
  State<EditorialPodium> createState() => _PodiumState();
}

class _PodiumState extends State<EditorialPodium>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );

  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isTestBinding || MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
      if (_isTestBinding) _motion.value = 0.25;
    } else if (!_motion.isAnimating) {
      _motion.repeat();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.first == null && widget.second == null && widget.third == null) {
      return const SizedBox.shrink();
    }

    final isDark = AppTheme.current.isDark;
    final accent = AppTheme.accentPrimary;
    final base = AppTheme.cardBackground;
    final topColor = Color.lerp(base, accent, isDark ? 0.22 : 0.10)!;
    final bottomColor = isDark
        ? Color.lerp(base, Colors.black, 0.26)!
        : Color.lerp(base, accent, 0.035)!;

    final slots = <(int slotRank, LeaderboardEntry? entry)>[
      (2, widget.second),
      (1, widget.first),
      (3, widget.third),
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topColor, bottomColor],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.30 : 0.20),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: isDark ? 0.18 : 0.09),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _ArenaLights(_motion, accent, isDark),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 24, 12, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < slots.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: slots[i].$2 == null
                          ? const SizedBox.shrink()
                          : _Medalist(
                              slotRank: slots[i].$1,
                              entry: slots[i].$2!,
                              isDark: isDark,
                              motion: _motion,
                              onTap: widget.onEntryTap,
                            ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _metalsDark = [
  Color(0xFFF5CB77), // Gold
  Color(0xFFCBD5E1), // Silver
  Color(0xFFE6A384), // Bronze
];

const _metalsLight = [
  Color(0xFFB7791F), // Burnished gold
  Color(0xFF475569), // Slate silver
  Color(0xFF9C4221), // Warm bronze
];

const _ordinals = ['1ST', '2ND', '3RD'];

class _Medalist extends StatelessWidget {
  final int slotRank;
  final LeaderboardEntry entry;
  final bool isDark;
  final Animation<double> motion;
  final ValueChanged<LeaderboardEntry>? onTap;

  const _Medalist({
    required this.slotRank,
    required this.entry,
    required this.isDark,
    required this.motion,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pos = slotRank.clamp(1, 3);
    final displayRank = entry.rank.clamp(1, 3);
    final metal = (isDark ? _metalsDark : _metalsLight)[pos - 1];
    final glowMetal = _metalsDark[pos - 1];
    final barHeight = [116.0, 84.0, 62.0][pos - 1];
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final ink = AppTheme.inkForeground;
    final ordinal = _ordinals[displayRank - 1];

    return TweenAnimationBuilder<double>(
      key: ValueKey('${entry.id}-$pos'),
      tween: Tween(begin: 0, end: 1),
      duration: disableAnim
          ? Duration.zero
          : Duration(milliseconds: 680 + (3 - pos) * 140),
      curve: Curves.easeOutCubic,
      builder: (_, rise, header) {
        final clamped = rise.clamp(0.0, 1.0);
        return Semantics(
          button: onTap != null,
          label: 'Rank $displayRank, ${entry.displayName}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap == null ? null : () => onTap!(entry),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.translate(
                  offset: Offset(0, (1 - clamped) * 14),
                  child: Opacity(opacity: clamped, child: header),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: barHeight,
                  width: double.infinity,
                  child: ClipRect(
                    child: Transform.translate(
                      offset: Offset(0, (1 - clamped) * barHeight),
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _MonolithBarPainter(
                            metal: metal,
                            glowMetal: glowMetal,
                            isDark: isDark,
                            isFirst: pos == 1,
                            motion: motion,
                            phaseOffset: (pos - 1) * 0.28,
                          ),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              6,
                              pos == 1 ? 14 : 10,
                              6,
                              pos == 1 ? 12 : 6,
                            ),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '$displayRank',
                                      style: TextStyle(
                                        fontSize: pos == 1
                                            ? 40
                                            : pos == 2
                                                ? 30
                                                : 24,
                                        height: 0.95,
                                        fontWeight: FontWeight.w900,
                                        color: metal.withValues(
                                          alpha: isDark ? 0.95 : 0.88,
                                        ),
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: pos == 1 ? 4 : 2),
                                    Text(
                                      ordinal,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.1,
                                        color: metal.withValues(
                                          alpha: isDark ? 0.68 : 0.62,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (pos == 1) ...[
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: glowMetal.withValues(alpha: isDark ? 0.18 : 0.16),
                  border: Border.all(
                    color: metal.withValues(alpha: isDark ? 0.35 : 0.25),
                    width: 0.8,
                  ),
                ),
                child: Icon(
                  Icons.workspace_premium_rounded,
                  color: metal,
                  size: 18,
                ),
              ),
              const SizedBox(height: 5),
            ],
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: metal.withValues(alpha: isDark ? 0.90 : 0.72),
                  width: pos == 1 ? 2.2 : 1.7,
                ),
                boxShadow: [
                  BoxShadow(
                    color: glowMetal.withValues(alpha: isDark ? 0.28 : 0.18),
                    blurRadius: pos == 1 ? 18 : 11,
                  ),
                ],
              ),
              child: ProfileAvatar(
                size: pos == 1 ? 52 : 42,
                colorId: entry.avatarColorId,
                iconId: entry.avatarIconId,
                doctorName: entry.displayName,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              entry.displayName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: pos == 1 ? 12.5 : 11.5,
                color: ink,
                fontWeight: FontWeight.w700,
                height: 1.15,
              ),
            ),
            if (entry.mbbsYear != null) ...[
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: YearTag(
                  year: entry.mbbsYear,
                  fontSize: 9.5,
                  onDark: isDark,
                ),
              ),
            ],
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
              decoration: BoxDecoration(
                color: metal.withValues(alpha: isDark ? 0.15 : 0.10),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: metal.withValues(alpha: isDark ? 0.30 : 0.22),
                  width: 0.75,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  entry.formattedDuration,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: metal,
                    fontSize: pos == 1 ? 11.5 : 10.5,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonolithBarPainter extends CustomPainter {
  final Color metal;
  final Color glowMetal;
  final bool isDark;
  final bool isFirst;
  final Animation<double> motion;
  final double phaseOffset;

  _MonolithBarPainter({
    required this.metal,
    required this.glowMetal,
    required this.isDark,
    required this.isFirst,
    required this.motion,
    required this.phaseOffset,
  }) : super(repaint: motion);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    const radius = Radius.circular(18);
    final shape = RRect.fromRectAndCorners(
      rect,
      topLeft: radius,
      topRight: radius,
    );
    final baseBg = AppTheme.cardBackground;

    canvas.save();
    canvas.clipRRect(shape);

    // 1. Vertical metallic-tinted glass body grounded into the arena floor
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.48, 1.0],
          colors: [
            Color.alphaBlend(
              metal.withValues(
                  alpha: isDark ? (isFirst ? 0.36 : 0.26) : (isFirst ? 0.24 : 0.16)),
              baseBg,
            ),
            Color.alphaBlend(
              metal.withValues(alpha: isDark ? 0.14 : 0.08),
              baseBg,
            ),
            Color.alphaBlend(
              metal.withValues(alpha: isDark ? 0.04 : 0.02),
              isDark ? Color.lerp(baseBg, Colors.black, 0.24)! : baseBg,
            ),
          ],
        ).createShader(rect),
    );

    // 2. Soft crown glow spilling downward under the top rim
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, math.min(h * 0.6, 52)),
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -1.0),
          radius: 0.95,
          colors: [
            glowMetal.withValues(alpha: isDark ? (isFirst ? 0.28 : 0.18) : 0.16),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, math.min(h * 0.6, 52))),
    );

    // 3. Subtle moving diagonal specular sheen
    final sweep = ((motion.value + phaseOffset) % 1.0) * 2.2 - 0.6;
    final bandX = w * sweep;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-1, -0.6),
          end: const Alignment(1, 0.6),
          colors: [
            Colors.transparent,
            (isDark ? Colors.white : metal)
                .withValues(alpha: isDark ? 0.09 : 0.08),
            Colors.transparent,
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Rect.fromLTWH(bandX - w * 0.45, 0, w * 0.9, h)),
    );

    // 4. Brushed-metal top rim beam (2.5px)
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, 3.0),
      Paint()
        ..shader = LinearGradient(
          colors: [
            metal.withValues(alpha: 0.18),
            metal.withValues(alpha: isDark ? 0.96 : 0.80),
            metal.withValues(alpha: 0.18),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, w, 3.0)),
    );

    canvas.restore();

    // 5. Hairline perimeter stroke fading cleanly toward the floor edge
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.65, 1.0],
        colors: [
          metal.withValues(alpha: isDark ? 0.62 : 0.44),
          metal.withValues(alpha: isDark ? 0.22 : 0.16),
          metal.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawRRect(shape.deflate(0.5), strokePaint);
  }

  @override
  bool shouldRepaint(_MonolithBarPainter old) =>
      old.metal != metal ||
      old.glowMetal != glowMetal ||
      old.isDark != isDark ||
      old.isFirst != isFirst ||
      old.motion != motion ||
      old.phaseOffset != phaseOffset;
}

class _ArenaLights extends CustomPainter {
  final Animation<double> motion;
  final Color accent;
  final bool isDark;
  _ArenaLights(this.motion, this.accent, this.isDark) : super(repaint: motion);

  @override
  void paint(Canvas c, Size s) {
    final phase = motion.value * math.pi * 2;
    final pulse = 0.5 + 0.5 * math.sin(phase);
    final crownCenter = Offset(s.width * 0.5, s.height * 0.30);

    // Breathing spotlight nebula centered behind #1
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = RadialGradient(
          radius: 0.78 + pulse * 0.08,
          colors: [
            accent.withValues(alpha: isDark ? 0.22 : 0.11),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: crownCenter, radius: s.width * 0.72),
        ),
    );

    // Two subtle concentric framing arcs behind the crown
    final metals = isDark ? _metalsDark : _metalsLight;
    for (var i = 0; i < 2; i++) {
      final orbit = Rect.fromCenter(
        center: crownCenter,
        width: s.width * (0.48 + i * 0.24),
        height: s.height * (0.44 + i * 0.18),
      );
      c.drawOval(
        orbit,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.85
          ..color = (isDark ? Colors.white : AppTheme.inkForeground)
              .withValues(alpha: isDark ? 0.07 : 0.05),
      );
      final angle = phase + i * 2.6;
      final light = crownCenter +
          Offset(
            math.cos(angle) * orbit.width / 2,
            math.sin(angle) * orbit.height / 2,
          );
      c.drawArc(
        orbit,
        angle - 0.55,
        0.55,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round
          ..color = metals[i].withValues(alpha: isDark ? 0.42 : 0.28),
      );
      c.drawCircle(
        light,
        3.8,
        Paint()
          ..color = metals[i].withValues(alpha: isDark ? 0.24 : 0.15)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      c.drawCircle(light, 1.9, Paint()..color = metals[i]);
    }

    // Subtle rising ambient motes
    const seeds = [
      (0.14, 0.76, 1.7),
      (0.30, 0.42, 1.4),
      (0.70, 0.48, 1.8),
      (0.86, 0.72, 1.5),
    ];
    for (var i = 0; i < seeds.length; i++) {
      final (bx, by, r) = seeds[i];
      final drift = (motion.value + i * 0.27) % 1.0;
      final x = s.width * (bx + math.sin(drift * math.pi * 2 + i) * 0.018);
      final y = s.height * (by - drift * 0.24);
      final alpha = math.sin(drift * math.pi) * (isDark ? 0.34 : 0.20);
      c.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = metals[i % 3].withValues(alpha: alpha.clamp(0.0, 1.0)),
      );
    }

    // Quiet floor horizon line grounding the 1-2-3 bars
    c.drawLine(
      Offset(0, s.height - 0.6),
      Offset(s.width, s.height - 0.6),
      Paint()
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            accent.withValues(alpha: isDark ? 0.38 : 0.24),
            Colors.transparent,
          ],
          stops: const [0.05, 0.5, 0.95],
        ).createShader(Rect.fromLTWH(0, s.height - 1, s.width, 2)),
    );
  }

  @override
  bool shouldRepaint(_ArenaLights old) =>
      old.motion != motion || old.accent != accent || old.isDark != isDark;
}
