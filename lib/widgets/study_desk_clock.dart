import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/tour/app_tour_controller.dart';
import '../theme/app_theme.dart';

/// Flagship obsidian-kinetic Study Desk timepiece matching the Focus, Subjects,
/// and Project card design system. Uses a wall-clock aligned per-second sweep
/// (never an infinite repeating controller) so battery and tests stay clean.
class StudyDeskClock extends StatefulWidget {
  final String? doctorName;
  final DateTime Function()? now;

  const StudyDeskClock({
    super.key,
    this.doctorName,
    this.now,
  });

  @override
  State<StudyDeskClock> createState() => _StudyDeskClockState();
}

class _StudyDeskClockState extends State<StudyDeskClock>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final _orbit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
    value: 1,
  );
  late DateTime _time;
  late double _from;
  late double _to;
  Timer? _timer;
  bool _visible = false;
  bool _foreground = true;
  bool _reduceMotion = false;

  DateTime _now() => widget.now?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _foreground = binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
    _time = _now();
    _from = _to = _time.second.toDouble();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final visible = TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    if (_visible != visible) {
      _visible = visible;
      _syncClock();
    } else if (_reduceMotion) {
      _orbit.value = 1;
    }
  }

  void _syncClock() {
    _timer?.cancel();
    _timer = null;
    _orbit.value = 1;
    if (!_foreground || !_visible) return;
    _time = _now();
    _from = _to = _time.second.toDouble();
    _scheduleTick();
  }

  void _scheduleTick() {
    _timer = Timer(Duration(milliseconds: 1000 - _now().millisecond), _tick);
  }

  void _tick() {
    final now = _now();
    final consecutive = now.millisecondsSinceEpoch ~/ 1000 ==
        _time.millisecondsSinceEpoch ~/ 1000 + 1;
    final animate =
        consecutive && !_reduceMotion && now.second == (_time.second + 1) % 60;
    setState(() {
      _from = animate ? _time.second.toDouble() : now.second.toDouble();
      _to = animate ? _from + 1 : _from;
      _time = now;
    });
    if (animate) {
      _orbit.forward(from: 0);
    } else {
      _orbit.value = 1;
    }
    _scheduleTick();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground == foreground) return;
    setState(() {
      _foreground = foreground;
      _syncClock();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _orbit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final use24Hour = MediaQuery.alwaysUse24HourFormatOf(context);
    final time = use24Hour
        ? MaterialLocalizations.of(context).formatTimeOfDay(
            TimeOfDay.fromDateTime(_time),
            alwaysUse24HourFormat: true,
          )
        : DateFormat('h:mm').format(_time);
    final period = use24Hour ? '' : DateFormat('a').format(_time);
    final secondsText = _time.second.toString().padLeft(2, '0');
    final date = DateFormat('EEEE, d MMMM').format(_time);
    final dayLabel = DateFormat('EEEE').format(_time).toUpperCase();
    final shortDate = DateFormat('d MMM').format(_time).toUpperCase();
    final accent = AppTheme.accentPrimary;
    final glow = Color.lerp(accent, Colors.white, 0.28)!;
    final deepStart = Color.lerp(const Color(0xFF0F172A), accent, 0.24)!;
    const deepEnd = Color(0xFF090D16);

    return Semantics(
      key: TourTargetRegistry.keyFor(TourTargetId.studyDeskClockTarget),
      label: period.isEmpty ? '$time, $date' : '$time $period, $date',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [deepStart, deepEnd],
          ),
          border: Border.all(
            color: accent.withValues(alpha: 0.36),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.22),
              blurRadius: 26,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(29),
          child: Stack(
            children: [
              // Atmospheric corner nebula glow
              Positioned(
                right: -34,
                top: -42,
                child: IgnorePointer(
                  child: Container(
                    width: 185,
                    height: 185,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          accent.withValues(alpha: 0.30),
                          glow.withValues(alpha: 0.08),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Subtle top horizon sheen
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 44,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.07),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 18, 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Left editorial time readout
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: glow,
                                  boxShadow: [
                                    BoxShadow(
                                      color: glow.withValues(alpha: 0.65),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  '$dayLabel · $shortDate',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.35,
                                    color: Colors.white.withValues(alpha: 0.64),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              time,
                              style: const TextStyle(
                                fontSize: 54,
                                letterSpacing: -2.2,
                                height: 0.96,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                fontFeatures: [ui.FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 7,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (period.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.24),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: glow.withValues(alpha: 0.36),
                                    ),
                                  ),
                                  child: Text(
                                    period,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.14),
                                  ),
                                ),
                                child: Text(
                                  ':$secondsText',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                    color: glow,
                                    fontFeatures: const [
                                      ui.FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Right precision watch bezel dial
                    RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _orbit,
                        builder: (context, child) {
                          final turn = Curves.easeOutCubic.transform(_orbit.value);
                          final seconds = ui.lerpDouble(_from, _to, turn)!;
                          return CustomPaint(
                            size: const Size.square(102),
                            painter: _ChronoDialPainter(
                              seconds: seconds,
                              time: _time,
                              accent: accent,
                              glow: glow,
                            ),
                          );
                        },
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
  }
}

class _ChronoDialPainter extends CustomPainter {
  final double seconds;
  final DateTime time;
  final Color accent;
  final Color glow;

  const _ChronoDialPainter({
    required this.seconds,
    required this.time,
    required this.accent,
    required this.glow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outerR = (size.width / 2) - 4;
    final faceR = outerR - 9;

    Offset point(double turns, double radius) {
      final angle = (turns - 0.25) * 2 * math.pi;
      return center + Offset(math.cos(angle), math.sin(angle)) * radius;
    }

    // Recessed watch face disc
    canvas.drawCircle(
      center,
      faceR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: 0.16),
            const Color(0xFF0A0F1A),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: faceR)),
    );

    // Outer bezel track
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.10)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2,
    );

    // Luminous swept second trail
    final secTurns = (seconds % 60) / 60;
    if (secTurns > 0.002) {
      final rect = Rect.fromCircle(center: center, radius: outerR);
      final sweep = secTurns * 2 * math.pi;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..color = accent.withValues(alpha: 0.30)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.0
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..shader = SweepGradient(
            startAngle: 0,
            endAngle: 2 * math.pi,
            colors: [accent.withValues(alpha: 0.35), glow],
            transform: const GradientRotation(-math.pi / 2),
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round,
      );
    }

    // 60 precision dial indices (12 crisp hour markers)
    for (var i = 0; i < 60; i++) {
      final isHour = i % 5 == 0;
      final isCardinal = i % 15 == 0;
      final rIn = faceR - (isCardinal ? 8.5 : (isHour ? 6.0 : 3.2));
      final rOut = faceR - 1.5;
      final p1 = point(i / 60, rIn);
      final p2 = point(i / 60, rOut);
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = Colors.white.withValues(
            alpha: isCardinal ? 0.86 : (isHour ? 0.48 : 0.16),
          )
          ..strokeWidth = isCardinal ? 2.0 : (isHour ? 1.4 : 0.9)
          ..strokeCap = StrokeCap.round,
      );
    }

    // Hour hand
    canvas.drawLine(
      center,
      point((time.hour % 12 + time.minute / 60) / 12, faceR * 0.48),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );

    // Minute hand
    canvas.drawLine(
      center,
      point((time.minute + secTurns) / 60, faceR * 0.72),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.88)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    // Center jewel pinion
    canvas.drawCircle(center, 4.4, Paint()..color = glow);
    canvas.drawCircle(center, 2.0, Paint()..color = const Color(0xFF090D16));

    // Orbiting luminous second bead
    final bead = point(secTurns, outerR);
    canvas.drawCircle(bead, 7.5, Paint()..color = glow.withValues(alpha: 0.28));
    canvas.drawCircle(bead, 4.0, Paint()..color = Colors.white);
    canvas.drawCircle(bead, 2.5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _ChronoDialPainter old) =>
      seconds != old.seconds ||
      time.hour != old.time.hour ||
      time.minute != old.time.minute ||
      accent != old.accent ||
      glow != old.glow;
}
