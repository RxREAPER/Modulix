import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/tour/app_tour_controller.dart';
import '../theme/app_theme.dart';

class StudyDeskClock extends StatefulWidget {
  final String? doctorName;

  const StudyDeskClock({
    super.key,
    this.doctorName,
  });

  @override
  State<StudyDeskClock> createState() => _StudyDeskClockState();
}

class _StudyDeskClockState extends State<StudyDeskClock>
    with WidgetsBindingObserver {
  late DateTime _time;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _time = DateTime.now();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _time = DateTime.now();
        });
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // Eliminate background CPU wakeups and conserve battery
      _stopTimer();
    } else if (state == AppLifecycleState.resumed) {
      if (mounted) {
        setState(() {
          _time = DateTime.now();
        });
      }
      _startTimer();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTimer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = DateFormat('h:mm').format(_time);
    final period = DateFormat('a').format(_time);
    final date = DateFormat('EEEE, d MMMM').format(_time);
    final accent = AppTheme.accentPrimary;
    return Semantics(
      key: TourTargetRegistry.keyFor(TourTargetId.studyDeskClockTarget),
      label: '$time $period, $date',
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
          TweenAnimationBuilder<double>(
            tween: Tween(end: _time.millisecondsSinceEpoch / 1000),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 800),
            curve: Curves.easeInOut,
            builder: (_, seconds, __) => CustomPaint(
                size: const Size.square(72),
                painter:
                    _OrbitDial(seconds, _time, accent, AppTheme.inkForeground)),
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
        point(seconds / 60, 33),
        4,
        pen
          ..style = PaintingStyle.fill
          ..color = accent);
  }

  @override
  bool shouldRepaint(_OrbitDial old) =>
      seconds != old.seconds ||
      time != old.time ||
      accent != old.accent ||
      ink != old.ink;
}
