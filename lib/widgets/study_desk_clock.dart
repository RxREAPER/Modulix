import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/tour/app_tour_controller.dart';
import '../theme/app_theme.dart';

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
    final visible =
        TickerMode.valuesOf(context).enabled && (ModalRoute.isCurrentOf(context) ?? true);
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
    // Keep the display aligned to wall-clock second boundaries after resume.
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
    final date = DateFormat('EEEE, d MMMM').format(_time);
    final accent = AppTheme.accentPrimary;
    return Semantics(
      key: TourTargetRegistry.keyFor(TourTargetId.studyDeskClockTarget),
      label: period.isEmpty ? '$time, $date' : '$time $period, $date',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: accent.withValues(alpha: .18)),
          gradient: LinearGradient(colors: [
            AppTheme.cardBackground.withValues(alpha: .76),
            accent.withValues(alpha: .09),
          ]),
        ),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(date,
                    style: TextStyle(
                        color: AppTheme.mutedText,
                        fontWeight: FontWeight.w600)),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                              text: time,
                              style: const TextStyle(
                                  fontSize: 52,
                                  letterSpacing: -2,
                                  fontWeight: FontWeight.w500)),
                          if (period.isNotEmpty)
                            TextSpan(
                                text: '  $period',
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w600)),
                        ]),
                        style: TextStyle(
                            color: AppTheme.inkForeground,
                            fontFeatures: const [
                              ui.FontFeature.tabularFigures()
                            ]))),
              ])),
          const SizedBox(width: 12),
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _orbit,
              builder: (context, child) {
                final turn = Curves.easeInOut.transform(_orbit.value);
                final seconds = ui.lerpDouble(_from, _to, turn)!;
                return CustomPaint(
                  size: const Size.square(72),
                  painter: _OrbitDial(
                      seconds, _time, accent, AppTheme.inkForeground),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class _OrbitDial extends CustomPainter {
  final double seconds;
  final DateTime time;
  final Color accent, ink;
  const _OrbitDial(this.seconds, this.time, this.accent, this.ink);
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    Offset point(double turns, double radius) {
      final angle = (turns - .25) * 2 * math.pi;
      return center + Offset(math.cos(angle), math.sin(angle)) * radius;
    }

    final pen = Paint()..strokeCap = StrokeCap.round;
    canvas.drawCircle(
        center,
        33,
        pen
          ..style = PaintingStyle.stroke
          ..color = accent.withValues(alpha: .32));
    for (var i = 0; i < 12; i++) {
      canvas.drawLine(
          point(i / 12, 25),
          point(i / 12, 28),
          pen
            ..strokeWidth = 1.5
            ..color = ink.withValues(alpha: .5));
    }
    canvas.drawLine(
        center,
        point((time.hour + time.minute / 60) / 12, 13),
        pen
          ..color = ink
          ..strokeWidth = 3);
    canvas.drawLine(center, point(time.minute / 60, 21), pen..strokeWidth = 2);
    canvas.drawCircle(
        point((seconds % 60) / 60, 33),
        4,
        pen
          ..style = PaintingStyle.fill
          ..color = accent);
  }

  @override
  bool shouldRepaint(_OrbitDial old) =>
      seconds != old.seconds ||
      time.hour != old.time.hour ||
      time.minute != old.time.minute ||
      accent != old.accent ||
      ink != old.ink;
}
