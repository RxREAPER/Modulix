import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/user_rank.dart';
import '../../theme/app_theme.dart';
import '../profile/profile_customization.dart';
import '../year_tag.dart';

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
  late final motion =
      AnimationController(vsync: this, duration: const Duration(seconds: 9));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      motion.stop();
    } else if (!motion.isAnimating) {
      motion.repeat();
    }
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = [widget.second, widget.first, widget.third]
        .whereType<LeaderboardEntry>()
        .toList();
    if (entries.isEmpty) return const SizedBox.shrink();
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: ColoredBox(
                color: const Color(0xff101729),
                child: Stack(children: [
                  Positioned.fill(
                      child: RepaintBoundary(
                          child: CustomPaint(
                              painter: _ArenaLights(
                                  motion, AppTheme.accentPrimary)))),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(8, 30, 8, 12),
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final entry in entries)
                              Expanded(
                                  child: _Medalist(entry, widget.onEntryTap)),
                          ])),
                ]))));
  }
}

const _metals = [Color(0xfff5cb77), Color(0xffcadcf2), Color(0xffe6a384)];

class _Medalist extends StatelessWidget {
  final LeaderboardEntry entry;
  final ValueChanged<LeaderboardEntry>? onTap;
  const _Medalist(this.entry, this.onTap);
  @override
  Widget build(BuildContext context) {
    final rank = entry.rank.clamp(1, 3);
    final metal = _metals[rank - 1];
    final height = [88.0, 58.0, 40.0][rank - 1];
    return TweenAnimationBuilder<double>(
        key: ValueKey(entry.id),
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : Duration(milliseconds: 800 + (3 - rank) * 190),
        curve: Curves.easeOutCubic,
        builder: (_, rise, child) =>
            Column(mainAxisSize: MainAxisSize.min, children: [
              Opacity(opacity: rise, child: child),
              SizedBox(
                  height: height * rise,
                  width: double.infinity,
                  child: CustomPaint(
                      painter: _Plinth(metal),
                      child: Center(
                          child: FittedBox(
                              child: Text('$rank',
                                  style: TextStyle(
                                      fontSize: rank == 1 ? 40 : 28,
                                      fontWeight: FontWeight.w900,
                                      color: metal)))))),
            ]),
        child: Semantics(
            label: 'Rank $rank',
            child: GestureDetector(
                onTap: onTap == null ? null : () => onTap!(entry),
                child: Column(children: [
                  if (rank == 1)
                    Icon(Icons.workspace_premium_rounded,
                        color: metal, size: 22),
                  Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: metal, width: 2),
                          boxShadow: [
                            BoxShadow(
                                color: metal.withValues(alpha: .25),
                                blurRadius: 16)
                          ]),
                      child: ProfileAvatar(
                          size: rank == 1 ? 58 : 44,
                          colorId: entry.avatarColorId,
                          iconId: entry.avatarIconId,
                          doctorName: entry.displayName)),
                  const SizedBox(height: 8),
                  Text(entry.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700)),
                  if (entry.mbbsYear != null) ...[
                    const SizedBox(height: 4),
                    YearTag(year: entry.mbbsYear, fontSize: 9.5, onDark: true),
                  ],
                  const SizedBox(height: 2),
                  Text(entry.formattedDuration,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: metal, fontSize: 13)),
                  const SizedBox(height: 9),
                ]))));
  }
}

class _Plinth extends CustomPainter {
  final Color metal;
  const _Plinth(this.metal);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final lip = math.min(8.0, h / 3);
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
                    metal.withValues(alpha: .38), const Color(0xff172039)),
                const Color(0xff161c2c)
              ]).createShader(Offset.zero & size));
    canvas.drawPath(
        Path()
          ..moveTo(1, lip)
          ..lineTo(10, 0)
          ..lineTo(w - 10, 0)
          ..lineTo(w - 1, lip)
          ..close(),
        Paint()..color = metal.withValues(alpha: .85));
  }

  @override
  bool shouldRepaint(_Plinth old) => old.metal != metal;
}

class _ArenaLights extends CustomPainter {
  final Animation<double> motion;
  final Color accent;
  _ArenaLights(this.motion, this.accent) : super(repaint: motion);
  @override
  void paint(Canvas c, Size s) {
    final phase = motion.value * math.pi * 2;
    final center = Offset(s.width * .5, s.height * .48);
    final wash = Rect.fromCircle(center: center, radius: s.width * .65);
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = RadialGradient(
                  colors: [accent.withValues(alpha: .28), Colors.transparent])
              .createShader(wash));
    for (var i = 0; i < 3; i++) {
      final orbit = Rect.fromCenter(
          center: center,
          width: s.width * (.55 + i * .2),
          height: s.height * (.55 + i * .12));
      c.drawOval(
          orbit,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8
            ..color = Colors.white.withValues(alpha: .09));
      final angle = phase + i * 2.1;
      final light = center +
          Offset(math.cos(angle) * orbit.width / 2,
              math.sin(angle) * orbit.height / 2);
      c.drawArc(
          orbit,
          angle - .6,
          .6,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = _metals[i].withValues(alpha: .45));
      c.drawCircle(light, 2.3, Paint()..color = _metals[i]);
    }
  }

  @override
  bool shouldRepaint(_ArenaLights old) =>
      old.motion != motion || old.accent != accent;
}
