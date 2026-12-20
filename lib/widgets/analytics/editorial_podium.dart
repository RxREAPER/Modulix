import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/user_rank.dart';
import '../../theme/app_theme.dart';
import '../profile/profile_customization.dart';
import '../year_tag.dart';

/// Theme-harmonious living spotlight arena podium for Ranks 1–3.
/// Adapts smoothly across all light & dark Theme Studio palettes while keeping
/// staggered plinth rise, orbiting metal arcs, and rising ambient motes.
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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.stop();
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
    final entries = [widget.second, widget.first, widget.third]
        .whereType<LeaderboardEntry>()
        .toList();
    if (entries.isEmpty) return const SizedBox.shrink();

    final isDark = AppTheme.current.isDark;
    final accent = AppTheme.accentPrimary;
    final base = AppTheme.cardBackground;
    final topColor = Color.lerp(base, accent, isDark ? 0.24 : 0.11)!;
    final bottomColor = isDark
        ? Color.lerp(base, Colors.black, 0.28)!
        : Color.lerp(base, accent, 0.04)!;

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
            color: accent.withValues(alpha: isDark ? 0.20 : 0.10),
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
              padding: const EdgeInsets.fromLTRB(8, 26, 8, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final entry in entries)
                    Expanded(
                      child: _Medalist(
                        entry: entry,
                        isDark: isDark,
                        onTap: widget.onEntryTap,
                      ),
                    ),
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

class _Medalist extends StatelessWidget {
  final LeaderboardEntry entry;
  final bool isDark;
  final ValueChanged<LeaderboardEntry>? onTap;

  const _Medalist({
    required this.entry,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final rank = entry.rank.clamp(1, 3);
    final metal = (isDark ? _metalsDark : _metalsLight)[rank - 1];
    final glowMetal = _metalsDark[rank - 1];
    final height = [86.0, 58.0, 42.0][rank - 1];
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final ink = AppTheme.inkForeground;

    return TweenAnimationBuilder<double>(
      key: ValueKey('${entry.id}-$rank'),
      tween: Tween(begin: 0, end: 1),
      duration: disableAnim
          ? Duration.zero
          : Duration(milliseconds: 780 + (3 - rank) * 180),
      curve: Curves.easeOutCubic,
      builder: (_, rise, child) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Opacity(opacity: rise.clamp(0.0, 1.0), child: child),
          SizedBox(
            height: height * rise,
            width: double.infinity,
            child: CustomPaint(
              painter: _Plinth(metal, isDark),
              child: Center(
                child: FittedBox(
                  child: Text(
                    '$rank',
                    style: TextStyle(
                      fontSize: rank == 1 ? 38 : 26,
                      fontWeight: FontWeight.w900,
                      color: metal,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      child: Semantics(
        button: onTap != null,
        label: 'Rank $rank, ${entry.displayName}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap == null ? null : () => onTap!(entry),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Column(
              children: [
                if (rank == 1)
                  Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: glowMetal.withValues(alpha: isDark ? 0.16 : 0.18),
                    ),
                    child: Icon(
                      Icons.workspace_premium_rounded,
                      color: metal,
                      size: 20,
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: metal.withValues(alpha: isDark ? 0.90 : 0.72),
                      width: rank == 1 ? 2.2 : 1.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: glowMetal.withValues(alpha: isDark ? 0.30 : 0.22),
                        blurRadius: rank == 1 ? 18 : 12,
                      ),
                    ],
                  ),
                  child: ProfileAvatar(
                    size: rank == 1 ? 56 : 42,
                    colorId: entry.avatarColorId,
                    iconId: entry.avatarIconId,
                    doctorName: entry.displayName,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  entry.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: rank == 1 ? 13 : 12,
                    color: ink,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
                if (entry.mbbsYear != null) ...[
                  const SizedBox(height: 4),
                  YearTag(
                    year: entry.mbbsYear,
                    fontSize: 9.5,
                    onDark: isDark,
                  ),
                ],
                const SizedBox(height: 3),
                Text(
                  entry.formattedDuration,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: metal,
                    fontSize: rank == 1 ? 13 : 12,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 9),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Plinth extends CustomPainter {
  final Color metal;
  final bool isDark;
  const _Plinth(this.metal, this.isDark);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final lip = math.min(8.0, h / 3);
    final baseBg = AppTheme.cardBackground;
    final face = Path()
      ..moveTo(1, lip)
      ..lineTo(w - 1, lip)
      ..lineTo(w - 8, h)
      ..lineTo(8, h)
      ..close();

    canvas.drawPath(
      face,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(
              metal.withValues(alpha: isDark ? 0.34 : 0.20),
              baseBg,
            ),
            Color.alphaBlend(
              metal.withValues(alpha: isDark ? 0.08 : 0.04),
              isDark ? Color.lerp(baseBg, Colors.black, 0.16)! : baseBg,
            ),
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      Path()
        ..moveTo(1, lip)
        ..lineTo(10, 0)
        ..lineTo(w - 10, 0)
        ..lineTo(w - 1, lip)
        ..close(),
      Paint()..color = metal.withValues(alpha: isDark ? 0.78 : 0.56),
    );
  }

  @override
  bool shouldRepaint(_Plinth old) =>
      old.metal != metal || old.isDark != isDark;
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
    final center = Offset(s.width * 0.5, s.height * 0.44);

    // Breathing nebula wash
    c.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = RadialGradient(
          radius: 0.72 + pulse * 0.08,
          colors: [
            accent.withValues(alpha: isDark ? 0.24 : 0.12),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: center, radius: s.width * 0.68),
        ),
    );

    // Orbital light rings + traveling jewel trails
    final metals = isDark ? _metalsDark : _metalsLight;
    for (var i = 0; i < 3; i++) {
      final orbit = Rect.fromCenter(
        center: center,
        width: s.width * (0.52 + i * 0.20),
        height: s.height * (0.50 + i * 0.13),
      );
      c.drawOval(
        orbit,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.85
          ..color = (isDark ? Colors.white : AppTheme.inkForeground)
              .withValues(alpha: isDark ? 0.08 : 0.06),
      );
      final angle = phase + i * 2.1;
      final light = center +
          Offset(
            math.cos(angle) * orbit.width / 2,
            math.sin(angle) * orbit.height / 2,
          );
      c.drawArc(
        orbit,
        angle - 0.65,
        0.65,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = metals[i].withValues(alpha: isDark ? 0.46 : 0.34),
      );
      c.drawCircle(
        light,
        4.2,
        Paint()
          ..color = metals[i].withValues(alpha: isDark ? 0.28 : 0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      c.drawCircle(light, 2.2, Paint()..color = metals[i]);
    }

    // Subtle rising ambient motes
    const seeds = [
      (0.16, 0.72, 1.8),
      (0.32, 0.46, 1.5),
      (0.68, 0.54, 1.9),
      (0.84, 0.68, 1.6),
    ];
    for (var i = 0; i < seeds.length; i++) {
      final (bx, by, r) = seeds[i];
      final drift = (motion.value + i * 0.27) % 1.0;
      final x = s.width * (bx + math.sin(drift * math.pi * 2 + i) * 0.02);
      final y = s.height * (by - drift * 0.26);
      final alpha = math.sin(drift * math.pi) * (isDark ? 0.36 : 0.22);
      c.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = metals[i % 3].withValues(alpha: alpha.clamp(0.0, 1.0)),
      );
    }
  }

  @override
  bool shouldRepaint(_ArenaLights old) =>
      old.motion != motion || old.accent != accent || old.isDark != isDark;
}
