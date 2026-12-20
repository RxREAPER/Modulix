import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/app_state.dart';
import '../../models/task_project.dart';
import '../../theme/app_theme.dart';
import '../animations/filmic_metal_mesh_background.dart';
import '../tasks/project_overview_card.dart';

/// Shared color resolution keeping analytics aligned with Home/Project cards.
Color parseProjectHexColor(String colorHex, {Color? fallback}) {
  final clean = colorHex.replaceAll('#', '').trim();
  final parsed = clean.length == 6 ? int.tryParse('FF$clean', radix: 16) : null;
  return parsed == null ? (fallback ?? AppTheme.accentPrimary) : Color(parsed);
}

/// Resolves stable project accent colors using the shared Home/Projects palette.
Map<String, Color> analyticsProjectAccents(List<TaskProject> projects) =>
    ProjectOverviewCard.accentsFor(projects);

/// Shared theme-harmonious atmospheric scaffold using the unified background mesh.
class AnalyticsScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget>? actions;

  const AnalyticsScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paperBackground,
      body: FilmicMetalMeshBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: AppTheme.inkForeground,
                      ),
                      tooltip: 'Back',
                      onPressed: () {
                        final router = GoRouter.maybeOf(context);
                        if (router != null && router.canPop()) {
                          router.pop();
                        } else if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        } else if (router != null) {
                          router.go('/analytics');
                        }
                      },
                    ),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.pageTitle(),
                      ),
                    ),
                    if (actions != null) ...actions!,
                  ],
                ),
              ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

/// Theme-harmonious tinted-glass surface matching CKPT-264 Home cards.
class AnalyticsSurface extends StatelessWidget {
  final Widget child;
  final Color? accent;
  final bool featured;
  final EdgeInsetsGeometry padding;
  final double radius;

  const AnalyticsSurface({
    super.key,
    required this.child,
    this.accent,
    this.featured = false,
    this.padding = const EdgeInsets.all(18),
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final tint = accent ?? AppTheme.accentPrimary;
    final base = AppTheme.cardBackground;
    final topColor = featured
        ? Color.lerp(base, tint, isDark ? 0.22 : 0.10)!
        : Color.lerp(base, tint, isDark ? 0.09 : 0.035)!;
    final bottomColor = featured
        ? (isDark
            ? Color.lerp(base, Colors.black, 0.15)!
            : Color.lerp(base, tint, 0.03)!)
        : (isDark ? Color.lerp(base, Colors.black, 0.09)! : base);

    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topColor, bottomColor],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: featured
              ? tint.withValues(alpha: isDark ? 0.30 : 0.20)
              : AppTheme.inkForeground
                  .withValues(alpha: isDark ? 0.10 : 0.07),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: (featured ? tint : Colors.black)
                .withValues(alpha: isDark ? 0.20 : 0.06),
            blurRadius: featured ? 24 : 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(color: Colors.transparent, child: child),
    );
  }
}

/// Sliding range rail (`7D | 14D | 30D` or custom labels).
class AnalyticsRangeRail<T> extends StatelessWidget {
  final List<({T value, String label})> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final Color? accent;

  const AnalyticsRangeRail({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final tint = accent ?? AppTheme.accentPrimary;
    final idx = options.indexWhere((o) => o.value == selected);
    final activeIdx = idx < 0 ? 0 : idx;
    final alignX = options.length <= 1
        ? 0.0
        : -1.0 + (2.0 * activeIdx / (options.length - 1));

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.inkForeground.withValues(alpha: isDark ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(11),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useIntrinsic = !constraints.hasBoundedWidth;
          final items = Row(
            mainAxisSize: useIntrinsic ? MainAxisSize.min : MainAxisSize.max,
            children: [
              for (final opt in options)
                useIntrinsic
                    ? _buildOption(opt, tint)
                    : Expanded(child: _buildOption(opt, tint)),
            ],
          );
          if (useIntrinsic) return items;
          final slotWidth = constraints.maxWidth / options.length;
          return Stack(
            children: [
              Positioned.fill(
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment(alignX, 0),
                  child: Container(
                    width: slotWidth,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: isDark ? 0.28 : 0.16),
                      borderRadius: BorderRadius.circular(8.5),
                    ),
                  ),
                ),
              ),
              items,
            ],
          );
        },
      ),
    );
  }

  Widget _buildOption(({T value, String label}) opt, Color tint) {
    final active = opt.value == selected;
    return InkWell(
      borderRadius: BorderRadius.circular(8.5),
      onTap: () {
        if (active) return;
        HapticFeedback.selectionClick();
        onChanged(opt.value);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            opt.label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              color: active ? tint : AppTheme.mutedText,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

/// Quiet optional MBBS target exam countdown chip (hidden when unset).
class AnalyticsExamChip extends StatelessWidget {
  final TargetExam? targetExam;
  final String? targetExamDate;
  final Color? accent;

  const AnalyticsExamChip({
    super.key,
    required this.targetExam,
    this.targetExamDate,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    if (targetExam == null) return const SizedBox.shrink();
    final tint = accent ?? AppTheme.accentPrimary;
    final parsed = targetExamDate == null || targetExamDate!.trim().isEmpty
        ? null
        : DateTime.tryParse(targetExamDate!.trim());
    String label = targetExam!.label;
    if (parsed != null) {
      final today = DateTime.now();
      final diff = DateTime(parsed.year, parsed.month, parsed.day)
          .difference(DateTime(today.year, today.month, today.day))
          .inDays;
      if (diff > 0) {
        label = '${targetExam!.label} · ${diff}d';
      } else if (diff == 0) {
        label = '${targetExam!.label} · Today';
      }
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: AppTheme.current.isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: tint.withValues(alpha: AppTheme.current.isDark ? 0.28 : 0.18),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.flag_outlined, size: 12, color: tint),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: tint,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Single-line computed takeaway strip inspired by Oura / Whoop.
class AnalyticsInsightStrip extends StatelessWidget {
  final String text;
  final Color? accent;
  final IconData icon;

  const AnalyticsInsightStrip({
    super.key,
    required this.text,
    this.accent,
    this.icon = Icons.auto_awesome_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final tint = accent ?? AppTheme.accentPrimary;
    final isDark = AppTheme.current.isDark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: tint.withValues(alpha: isDark ? 0.22 : 0.14),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: tint),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.3,
                color: AppTheme.inkForeground.withValues(alpha: 0.90),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact KPI tile with tabular numerals and optional delta pill.
class AnalyticsKpiTile extends StatelessWidget {
  final String value;
  final String label;
  final String? badge;
  final Color? badgeColor;

  const AnalyticsKpiTile({
    super.key,
    required this.value,
    required this.label,
    this.badge,
    this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.inkForeground.withValues(alpha: isDark ? 0.05 : 0.035),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.inkForeground.withValues(alpha: isDark ? 0.07 : 0.05),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                value,
                style: AppTypography.metricValue(fontSize: 18).copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (badge != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: (badgeColor ?? AppTheme.accentPrimary)
                        .withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badge!,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: badgeColor ?? AppTheme.accentPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.mutedText,
            ),
          ),
        ],
      ),
    );
  }
}

/// Finite-animated custom radial gauge with sweeping micro-ticks, ambient halo,
/// multi-stop gradient arc, leading jewel tip bead, and optional secondary arc.
class AnalyticsRadialRing extends StatelessWidget {
  final double progress;
  final double secondaryProgress;
  final double size;
  final double strokeWidth;
  final Color? color;
  final Color? secondaryColor;
  final List<({double fraction, Color color})>? segments;
  final bool showTicks;
  final Widget center;

  const AnalyticsRadialRing({
    super.key,
    required this.progress,
    this.secondaryProgress = 0,
    this.size = 112,
    this.strokeWidth = 9.5,
    this.color,
    this.secondaryColor,
    this.segments,
    this.showTicks = true,
    required this.center,
  });

  @override
  Widget build(BuildContext context) {
    final tint = color ?? AppTheme.accentPrimary;
    final secondaryTint = secondaryColor ?? tint.withValues(alpha: 0.42);
    final isDark = AppTheme.current.isDark;
    final trackColor =
        AppTheme.inkForeground.withValues(alpha: isDark ? 0.11 : 0.08);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, anim, child) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RadialRingPainter(
              progress: progress.clamp(0.0, 1.0) * anim,
              secondaryProgress: secondaryProgress.clamp(0.0, 1.0) * anim,
              strokeWidth: strokeWidth,
              color: tint,
              secondaryColor: secondaryTint,
              trackColor: trackColor,
              segments: segments,
              animFactor: anim,
              showTicks: showTicks,
              isDark: isDark,
            ),
            child: Center(child: child),
          ),
        );
      },
      child: center,
    );
  }
}

class _RadialRingPainter extends CustomPainter {
  final double progress;
  final double secondaryProgress;
  final double strokeWidth;
  final Color color;
  final Color secondaryColor;
  final Color trackColor;
  final List<({double fraction, Color color})>? segments;
  final double animFactor;
  final bool showTicks;
  final bool isDark;

  _RadialRingPainter({
    required this.progress,
    required this.secondaryProgress,
    required this.strokeWidth,
    required this.color,
    required this.secondaryColor,
    required this.trackColor,
    required this.segments,
    required this.animFactor,
    required this.showTicks,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2 - 4;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const startAngle = -math.pi / 2;

    // Soft ambient radial inner bloom
    final bloom = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: (isDark ? 0.16 : 0.08) * animFactor),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius + 12));
    canvas.drawCircle(center, radius + 12, bloom);

    if (showTicks) {
      final tickPaint = Paint()
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round;
      final outer = radius + strokeWidth / 2 + 4.5;
      for (var i = 0; i < 40; i++) {
        final t = i / 40.0;
        final revealed = animFactor >= t ? 1.0 : 0.18;
        final angle = startAngle + (2 * math.pi * t);
        final major = i % 10 == 0;
        final inner = outer - (major ? 5.2 : 3.0);
        final lit = progress > 0 && t <= progress;
        tickPaint.color = lit
            ? color.withValues(alpha: (major ? 0.85 : 0.45) * revealed)
            : trackColor.withValues(alpha: (major ? 0.65 : 0.30) * revealed);
        canvas.drawLine(
          Offset(center.dx + math.cos(angle) * inner,
              center.dy + math.sin(angle) * inner),
          Offset(center.dx + math.cos(angle) * outer,
              center.dy + math.sin(angle) * outer),
          tickPaint,
        );
      }
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );

    if (segments != null && segments!.isNotEmpty) {
      var cursor = startAngle;
      final gap = segments!.length > 1 ? 0.06 : 0.0;
      for (final seg in segments!) {
        if (seg.fraction <= 0) continue;
        final sweep = 2 * math.pi * seg.fraction * animFactor;
        final drawSweep = sweep - gap;
        if (drawSweep <= 0.015) {
          cursor += sweep;
          continue;
        }
        canvas.drawArc(
          rect,
          cursor + gap / 2,
          drawSweep,
          false,
          Paint()
            ..color = seg.color.withValues(alpha: 0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth + 5
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        canvas.drawArc(
          rect,
          cursor + gap / 2,
          drawSweep,
          false,
          Paint()
            ..color = seg.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth
            ..strokeCap = StrokeCap.round,
        );
        cursor += sweep;
      }
      return;
    }

    if (secondaryProgress > 0.002) {
      canvas.drawArc(
        rect,
        startAngle,
        2 * math.pi * secondaryProgress,
        false,
        Paint()
          ..color = secondaryColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
    }

    if (progress > 0.002) {
      final sweep = 2 * math.pi * progress;
      final bright = Color.lerp(color, Colors.white, isDark ? 0.34 : 0.16)!;
      final deep = Color.lerp(color, Colors.black, isDark ? 0.12 : 0.06)!;

      // Multi-layer glow
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..color = color.withValues(alpha: isDark ? 0.38 : 0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 7
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );

      final grad = SweepGradient(
        startAngle: 0,
        endAngle: math.max(0.1, sweep),
        colors: [deep, color, bright],
        transform: const GradientRotation(startAngle),
      );
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..shader = grad.createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );

      // Leading luminous jewel tip bead
      final tipAngle = startAngle + sweep;
      final tip = Offset(
        center.dx + math.cos(tipAngle) * radius,
        center.dy + math.sin(tipAngle) * radius,
      );
      canvas.drawCircle(
        tip,
        strokeWidth * 0.72,
        Paint()
          ..color = bright.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawCircle(
        tip,
        strokeWidth * 0.30,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadialRingPainter old) =>
      old.progress != progress ||
      old.secondaryProgress != secondaryProgress ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.animFactor != animFactor ||
      old.segments != segments;
}

/// Heavy, ultra-smooth interactive scrubbable bar chart supporting 7D, 14D,
/// and 30D with staggered spring-wave entrance, ambient floor reflections,
/// vertical spotlight beam, specular top caps, and animated dashed threshold line.
/// Pure bars only (no trend toggle).
class KineticActivityChart extends StatefulWidget {
  final List<int> values;
  final DateTime today;
  final String Function(int value) valueFormatter;
  final String Function(int index, int value)? detailFormatter;
  final double? thresholdValue;
  final String? thresholdLabel;
  final Color? accent;
  final String keyPrefix;
  final List<int>? restDayWeekdays;
  final Object? animationSeed;

  const KineticActivityChart({
    super.key,
    required this.values,
    required this.today,
    required this.valueFormatter,
    this.detailFormatter,
    this.thresholdValue,
    this.thresholdLabel,
    this.accent,
    this.keyPrefix = 'activity-day',
    this.restDayWeekdays,
    this.animationSeed,
  });

  @override
  State<KineticActivityChart> createState() => _KineticActivityChartState();
}

class _KineticActivityChartState extends State<KineticActivityChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entry;
  int? _selected;

  @override
  void initState() {
    super.initState();
    _entry = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 820),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant KineticActivityChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.values.length != widget.values.length ||
        oldWidget.animationSeed != widget.animationSeed) {
      _selected = null;
      _entry
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  void _selectIndex(int i) {
    final clamped = i.clamp(0, widget.values.length - 1);
    if (_selected != clamped) {
      HapticFeedback.selectionClick();
      setState(() => _selected = clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.values.length;
    if (count == 0) return const SizedBox.shrink();
    final tint = widget.accent ?? AppTheme.accentPrimary;
    final activeIndex =
        _selected != null && _selected! < count ? _selected! : count - 1;
    final date = widget.today.subtract(Duration(days: count - 1 - activeIndex));
    final selectedVal = widget.values[activeIndex];
    final targetLine = widget.thresholdValue;
    final rawMax =
        widget.values.fold<double>(0, (a, b) => b > a ? b.toDouble() : a);
    final peak = math.max(1.0, math.max(rawMax, (targetLine ?? 0) * 1.12));
    final isDark = AppTheme.current.isDark;
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final chartHeight = 160.0 + 18.0 * (textScale - 1.0);
    final plotHeight = chartHeight - 28.0;
    final labelStep = count <= 7
        ? 1
        : count <= 14
            ? 2
            : 5;

    final detailText = widget.detailFormatter != null
        ? widget.detailFormatter!(activeIndex, selectedVal)
        : widget.valueFormatter(selectedVal);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              DateFormat('EEE, d MMM').format(date),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.mutedText,
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
              decoration: BoxDecoration(
                color: tint.withValues(alpha: isDark ? 0.24 : 0.12),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: tint.withValues(alpha: isDark ? 0.34 : 0.20),
                ),
              ),
              child: Text(
                detailText,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: tint,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (widget.thresholdLabel != null &&
                targetLine != null &&
                targetLine > 0)
              Text(
                widget.thresholdLabel!,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.mutedText,
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final plotWidth = constraints.maxWidth;
            final slotW = plotWidth / count;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) =>
                  _selectIndex((d.localPosition.dx / slotW).floor()),
              onHorizontalDragUpdate: (d) =>
                  _selectIndex((d.localPosition.dx / slotW).floor()),
              child: SizedBox(
                height: chartHeight,
                child: AnimatedBuilder(
                  animation: _entry,
                  builder: (context, _) {
                    final master = _entry.value;
                    final lineProgress =
                        Curves.easeOutCubic.transform(master.clamp(0.0, 1.0));
                    return Stack(
                      children: [
                        // Grid rails, spotlight beam, floor reflection & threshold line
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: plotHeight,
                          child: CustomPaint(
                            painter: _KineticBarsBackdropPainter(
                              values: widget.values,
                              peak: peak,
                              selectedIndex: activeIndex,
                              accent: tint,
                              thresholdValue: targetLine,
                              lineProgress: lineProgress,
                              isDark: isDark,
                            ),
                          ),
                        ),
                        // Interactive staggered bars + X labels
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (var i = 0; i < count; i++)
                              Expanded(
                                child: _buildBarCell(
                                  i: i,
                                  count: count,
                                  value: widget.values[i],
                                  peak: peak,
                                  plotHeight: plotHeight,
                                  selected: i == activeIndex,
                                  accent: tint,
                                  labelStep: labelStep,
                                  isDark: isDark,
                                  master: master,
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBarCell({
    required int i,
    required int count,
    required int value,
    required double peak,
    required double plotHeight,
    required bool selected,
    required Color accent,
    required int labelStep,
    required bool isDark,
    required double master,
  }) {
    final day = widget.today.subtract(Duration(days: count - 1 - i));
    final isRest = value == 0 &&
        widget.restDayWeekdays != null &&
        widget.restDayWeekdays!.contains(day.weekday);
    final isLast = i == count - 1;
    final showLabel = isLast || i % labelStep == 0;

    // Staggered spring rise wave across columns (clamped to keep layout safe)
    final startFrac = (i / math.max(1, count)) * 0.34;
    final endFrac = math.min(1.0, startFrac + 0.66);
    final localT = ((master - startFrac) / (endFrac - startFrac)).clamp(0.0, 1.0);
    final rise = Curves.easeOutBack.transform(localT).clamp(0.0, 1.07);
    final opacity = Curves.easeOut.transform(localT).clamp(0.0, 1.0);

    final targetH = value == 0
        ? 4.0
        : (12.0 + (plotHeight - 28.0) * (value / peak))
            .clamp(12.0, plotHeight - 16.0);
    final animH = value == 0 ? 4.0 : (targetH * rise).clamp(4.0, plotHeight - 10);
    final hPad = count <= 7
        ? 6.0
        : count <= 14
            ? 3.0
            : 1.4;
    final radius = count <= 7
        ? 8.0
        : count <= 14
            ? 5.5
            : 3.2;
    final label = !showLabel
        ? ''
        : isLast
            ? 'Now'
            : count <= 7
                ? DateFormat('EE').format(day).substring(0, 2)
                : DateFormat('d').format(day);

    final bright = Color.lerp(accent, Colors.white, isDark ? 0.34 : 0.14)!;
    final deep = Color.lerp(accent, Colors.black, isDark ? 0.18 : 0.04)!;

    return Semantics(
      button: true,
      selected: selected,
      label:
          '${DateFormat('EEE d MMM').format(day)}: ${widget.valueFormatter(value)}',
      child: InkWell(
        key: ValueKey('${widget.keyPrefix}-$i'),
        borderRadius: BorderRadius.circular(10),
        onTap: () => _selectIndex(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (selected && value > 0)
              Opacity(
                opacity: opacity,
                child: Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(
                    color: bright,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.72),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
            Opacity(
              opacity: value == 0 ? 1.0 : opacity,
              child: Container(
                height: animH,
                margin: EdgeInsets.symmetric(horizontal: hPad),
                decoration: BoxDecoration(
                  gradient: value == 0
                      ? null
                      : LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.45, 1.0],
                          colors: selected
                              ? [bright, accent, deep.withValues(alpha: 0.88)]
                              : [
                                  accent.withValues(
                                      alpha: isDark ? 0.64 : 0.50),
                                  accent.withValues(
                                      alpha: isDark ? 0.36 : 0.28),
                                  accent.withValues(
                                      alpha: isDark ? 0.16 : 0.12),
                                ],
                        ),
                  color: value == 0
                      ? (isRest
                          ? Colors.transparent
                          : AppTheme.inkForeground
                              .withValues(alpha: isDark ? 0.14 : 0.10))
                      : null,
                  border: value == 0 && isRest
                      ? Border.all(
                          color: AppTheme.mutedText.withValues(alpha: 0.35),
                          width: 0.9,
                        )
                      : (selected && value > 0
                          ? Border(
                              top: BorderSide(
                                color: Colors.white.withValues(
                                    alpha: isDark ? 0.78 : 0.62),
                                width: 1.5,
                              ),
                            )
                          : null),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(radius),
                    bottom: Radius.circular(math.max(2.0, radius * 0.45)),
                  ),
                  boxShadow: selected && value > 0
                      ? [
                          BoxShadow(
                            color: accent.withValues(
                                alpha: isDark ? 0.48 : 0.28),
                            blurRadius: 14,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 18,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AppTheme.inkForeground : AppTheme.mutedText,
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

class _KineticBarsBackdropPainter extends CustomPainter {
  final List<int> values;
  final double peak;
  final int selectedIndex;
  final Color accent;
  final double? thresholdValue;
  final double lineProgress;
  final bool isDark;

  _KineticBarsBackdropPainter({
    required this.values,
    required this.peak,
    required this.selectedIndex,
    required this.accent,
    required this.thresholdValue,
    required this.lineProgress,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppTheme.inkForeground.withValues(alpha: isDark ? 0.06 : 0.05)
      ..strokeWidth = 0.8;

    for (final frac in const [0.25, 0.50, 0.75]) {
      final y = size.height * (1 - frac);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Baseline
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      Paint()
        ..color = AppTheme.inkForeground.withValues(alpha: isDark ? 0.14 : 0.10)
        ..strokeWidth = 1.0,
    );

    // Selected column vertical spotlight beam
    if (values.isNotEmpty) {
      final slotW = size.width / values.length;
      final beamRect = Rect.fromLTWH(
        selectedIndex * slotW,
        0,
        slotW,
        size.height,
      );
      canvas.drawRect(
        beamRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              accent.withValues(alpha: isDark ? 0.02 : 0.01),
              accent.withValues(alpha: isDark ? 0.16 : 0.09),
            ],
          ).createShader(beamRect),
      );
    }

    // Subtle floor bloom beneath active bars
    if (values.isNotEmpty) {
      final slotW = size.width / values.length;
      for (var i = 0; i < values.length; i++) {
        if (values[i] <= 0) continue;
        final cx = (i + 0.5) * slotW;
        final strength = (values[i] / peak).clamp(0.15, 1.0);
        canvas.drawCircle(
          Offset(cx, size.height),
          math.min(slotW * 0.85, 18.0),
          Paint()
            ..color = accent.withValues(
              alpha: (isDark ? 0.18 : 0.10) * strength * lineProgress,
            )
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
        );
      }
    }

    // Animated left-to-right dashed threshold line
    if (thresholdValue != null && thresholdValue! > 0) {
      final y = (1 - (thresholdValue! / peak)).clamp(0.06, 0.94) * size.height;
      final targetX = size.width * lineProgress;
      final dashPaint = Paint()
        ..color = accent.withValues(alpha: isDark ? 0.65 : 0.55)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      var x = 0.0;
      while (x < targetX) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 6, targetX), y),
          dashPaint,
        );
        x += 10.5;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _KineticBarsBackdropPainter old) =>
      old.values != values ||
      old.selectedIndex != selectedIndex ||
      old.accent != accent ||
      old.thresholdValue != thresholdValue ||
      old.lineProgress != lineProgress;
}

/// Heavy animated 24-hour study-day rhythm visualizer with smooth cubic area
/// wave backdrop, staggered gradient bars, drag-scrub beam, and zero persona tags.
class HourlyRhythmCurve extends StatefulWidget {
  final List<int> hourlySeconds;
  final int dayStartHour;
  final String Function(int seconds) formatDuration;
  final Color? accent;

  const HourlyRhythmCurve({
    super.key,
    required this.hourlySeconds,
    required this.dayStartHour,
    required this.formatDuration,
    this.accent,
  });

  @override
  State<HourlyRhythmCurve> createState() => _HourlyRhythmCurveState();
}

class _HourlyRhythmCurveState extends State<HourlyRhythmCurve>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entry;
  int? _selectedSlot;

  @override
  void initState() {
    super.initState();
    _entry = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..forward();
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  String _hourLabel(int hour) {
    final norm = hour % 24;
    if (norm == 0) return '12a';
    if (norm < 12) return '${norm}a';
    if (norm == 12) return '12p';
    return '${norm - 12}p';
  }

  void _selectSlot(int slot) {
    final clamped = slot.clamp(0, 23);
    if (_selectedSlot != clamped) {
      HapticFeedback.selectionClick();
      setState(() => _selectedSlot = clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tint = widget.accent ?? AppTheme.accentPrimary;
    final isDark = AppTheme.current.isDark;
    final ordered = List<int>.generate(
      24,
      (i) => widget.hourlySeconds[(widget.dayStartHour + i) % 24],
    );
    final peak = ordered.fold<int>(1, (a, b) => b > a ? b : a);
    final maxSlot = ordered.indexOf(peak);
    final activeSlot = _selectedSlot ?? (peak > 1 ? maxSlot : 0);
    final activeHour = (widget.dayStartHour + activeSlot) % 24;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Study rhythm',
              style: AppTypography.sectionHeading(fontSize: 16),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: tint.withValues(alpha: isDark ? 0.22 : 0.11),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                '${_hourLabel(activeHour)}–${_hourLabel(activeHour + 1)} · ${widget.formatDuration(ordered[activeSlot])}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: tint,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final slotW = constraints.maxWidth / 24.0;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) =>
                  _selectSlot((d.localPosition.dx / slotW).floor()),
              onHorizontalDragUpdate: (d) =>
                  _selectSlot((d.localPosition.dx / slotW).floor()),
              onTapDown: (d) =>
                  _selectSlot((d.localPosition.dx / slotW).floor()),
              child: SizedBox(
                height: 112,
                child: AnimatedBuilder(
                  animation: _entry,
                  builder: (context, _) {
                    final anim = _entry.value;
                    return Column(
                      children: [
                        Expanded(
                          child: CustomPaint(
                            size: Size(constraints.maxWidth, 90),
                            painter: _RhythmWaveBarsPainter(
                              values: ordered,
                              peak: peak.toDouble(),
                              activeSlot: activeSlot,
                              accent: tint,
                              anim: anim,
                              isDark: isDark,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            for (var i = 0; i < 24; i++)
                              Expanded(
                                child: SizedBox(
                                  height: 14,
                                  child: i % 6 == 0
                                      ? FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            _hourLabel(
                                                (widget.dayStartHour + i) % 24),
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: i == activeSlot
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              color: i == activeSlot
                                                  ? AppTheme.inkForeground
                                                  : AppTheme.mutedText,
                                            ),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _RhythmWaveBarsPainter extends CustomPainter {
  final List<int> values;
  final double peak;
  final int activeSlot;
  final Color accent;
  final double anim;
  final bool isDark;

  _RhythmWaveBarsPainter({
    required this.values,
    required this.peak,
    required this.activeSlot,
    required this.accent,
    required this.anim,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final slotW = size.width / 24.0;
    final usableH = size.height - 14.0;
    final bright = Color.lerp(accent, Colors.white, isDark ? 0.36 : 0.16)!;
    final easedMaster = Curves.easeOutCubic.transform(anim.clamp(0.0, 1.0));

    // Smooth ambient cubic-bezier wave backdrop
    final pts = <Offset>[];
    for (var i = 0; i < 24; i++) {
      final norm = peak <= 1 ? 0.0 : (values[i] / peak).clamp(0.0, 1.0);
      pts.add(Offset(
        (i + 0.5) * slotW,
        size.height - (norm * usableH * easedMaster),
      ));
    }
    final wavePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final mid = (pts[i - 1].dx + pts[i].dx) / 2;
      wavePath.cubicTo(
          mid, pts[i - 1].dy, mid, pts[i].dy, pts[i].dx, pts[i].dy);
    }
    final fillPath = Path.from(wavePath)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: isDark ? 0.24 : 0.14),
            accent.withValues(alpha: 0.01),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      wavePath,
      Paint()
        ..color = accent.withValues(alpha: isDark ? 0.42 : 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    // Baseline
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      Paint()
        ..color = AppTheme.inkForeground.withValues(alpha: isDark ? 0.12 : 0.09)
        ..strokeWidth = 0.9,
    );

    // Glowing vertical beam for active hour
    final beamX = (activeSlot + 0.5) * slotW;
    canvas.drawLine(
      Offset(beamX, 0),
      Offset(beamX, size.height),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            accent.withValues(alpha: isDark ? 0.36 : 0.22),
          ],
        ).createShader(Rect.fromLTWH(beamX - 1, 0, 2, size.height))
        ..strokeWidth = 1.8,
    );

    // Staggered sculpted bars
    for (var i = 0; i < 24; i++) {
      final start = (i / 24.0) * 0.32;
      final local = ((anim - start) / 0.68).clamp(0.0, 1.0);
      final rise = Curves.easeOutBack.transform(local).clamp(0.0, 1.06);
      final v = values[i];
      final barW = math.max(3.5, slotW * 0.56);
      final left = (i + 0.5) * slotW - barW / 2;
      if (v <= 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, size.height - 3.0, barW, 3.0),
            const Radius.circular(2),
          ),
          Paint()
            ..color = AppTheme.inkForeground
                .withValues(alpha: isDark ? 0.12 : 0.08),
        );
        continue;
      }
      final h = ((v / peak) * usableH * rise).clamp(6.0, size.height - 8.0);
      final rect = Rect.fromLTWH(left, size.height - h, barW, h);
      final active = i == activeSlot;
      if (active) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.inflate(2), const Radius.circular(4)),
          Paint()
            ..color = accent.withValues(alpha: isDark ? 0.42 : 0.24)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
        );
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3.5)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: active
                ? [bright, accent]
                : [
                    accent.withValues(alpha: isDark ? 0.68 : 0.54),
                    accent.withValues(alpha: isDark ? 0.24 : 0.18),
                  ],
          ).createShader(rect),
      );
      if (active) {
        final topCenter = Offset((i + 0.5) * slotW, rect.top - 5);
        canvas.drawCircle(
          topCenter,
          5.5,
          Paint()
            ..color = accent.withValues(alpha: 0.40)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        canvas.drawCircle(topCenter, 2.8, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RhythmWaveBarsPainter old) =>
      old.values != values ||
      old.activeSlot != activeSlot ||
      old.anim != anim ||
      old.accent != accent;
}

/// Animated thin proportional stacked bar showing where project focus went.
class FocusSplitBar extends StatelessWidget {
  final List<({String id, String label, int seconds, Color color})> slices;
  final String Function(int seconds) formatDuration;
  final ValueChanged<String>? onTapSlice;
  final bool showLabels;

  const FocusSplitBar({
    super.key,
    required this.slices,
    required this.formatDuration,
    this.onTapSlice,
    this.showLabels = true,
  });

  @override
  Widget build(BuildContext context) {
    final visible = slices.where((s) => s.seconds > 0).toList()
      ..sort((a, b) => b.seconds.compareTo(a.seconds));
    final total = visible.fold<int>(0, (sum, s) => sum + s.seconds);
    if (total <= 0) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (context, anim, _) => ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: anim,
                child: SizedBox(
                  height: 8.5,
                  child: Row(
                    children: [
                      for (var i = 0; i < visible.length; i++) ...[
                        if (i > 0) const SizedBox(width: 2.5),
                        Expanded(
                          flex: math.max(1, (visible[i].seconds * 100 ~/ total)),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Color.lerp(
                                      visible[i].color, Colors.white, 0.16)!,
                                  visible[i].color,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (showLabels) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              for (final slice in visible.take(3))
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: slice.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '${slice.label} · ${formatDuration(slice.seconds)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.mutedText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Animated 7-day completion sparkline with gradient area fill & glowing tip.
class MiniSparkline extends StatelessWidget {
  final List<int> values;
  final Color color;
  final double width;
  final double height;

  const MiniSparkline({
    super.key,
    required this.values,
    required this.color,
    this.width = 62,
    this.height = 26,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 680),
      curve: Curves.easeOutCubic,
      builder: (context, anim, _) => SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _SparklinePainter(values: values, color: color, anim: anim),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<int> values;
  final Color color;
  final double anim;
  _SparklinePainter({
    required this.values,
    required this.color,
    required this.anim,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxVal = values.fold<int>(1, (a, b) => b > a ? b : a);
    final stepX = values.length <= 1 ? 0.0 : size.width / (values.length - 1);
    final pts = [
      for (var i = 0; i < values.length; i++)
        Offset(
          values.length <= 1 ? size.width / 2 : i * stepX,
          size.height - 4 - ((size.height - 8) * (values[i] / maxVal)),
        ),
    ];
    final fullPath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final mid = (pts[i - 1].dx + pts[i].dx) / 2;
      fullPath.cubicTo(
          mid, pts[i - 1].dy, mid, pts[i].dy, pts[i].dx, pts[i].dy);
    }
    final metrics = fullPath.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final partial = metric.extractPath(0, metric.length * anim);
    final tip = metric.getTangentForOffset(metric.length * anim)?.position ??
        pts.last;

    final fillPath = Path.from(partial)
      ..lineTo(tip.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.28),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      partial,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      tip,
      4.5,
      Paint()
        ..color = color.withValues(alpha: 0.36)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(tip, 2.3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.values != values || old.color != color || old.anim != anim;
}

/// Segmented horizontal completion deck replacing circular gauges on Projects.
/// Each project fills its own glowing gradient segment from left to right.
class PortfolioHorizonBar extends StatelessWidget {
  final int totalTasks;
  final int completedTasks;
  final int activeProjects;
  final List<({double fraction, Color color})> segments;
  final Color? accent;

  const PortfolioHorizonBar({
    super.key,
    required this.totalTasks,
    required this.completedTasks,
    required this.activeProjects,
    required this.segments,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final tint = accent ?? AppTheme.accentPrimary;
    final isDark = AppTheme.current.isDark;
    final pct =
        totalTasks == 0 ? 0 : ((completedTasks / totalTasks) * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Text(
              totalTasks == 0 ? '—' : '$pct%',
              style: AppTypography.metricValue(fontSize: 38).copyWith(
                height: 1.0,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                '$completedTasks of $totalTasks done · $activeProjects active',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.mutedText,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 880),
          curve: Curves.easeOutCubic,
          builder: (context, anim, _) => SizedBox(
            height: 22,
            child: CustomPaint(
              size: const Size(double.infinity, 22),
              painter: _PortfolioHorizonPainter(
                segments: segments,
                anim: anim,
                fallbackColor: tint,
                isDark: isDark,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PortfolioHorizonPainter extends CustomPainter {
  final List<({double fraction, Color color})> segments;
  final double anim;
  final Color fallbackColor;
  final bool isDark;

  _PortfolioHorizonPainter({
    required this.segments,
    required this.anim,
    required this.fallbackColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const barH = 14.0;
    final top = (size.height - barH) / 2;
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, top, size.width, barH),
      const Radius.circular(7),
    );
    canvas.drawRRect(
      trackRect,
      Paint()
        ..color = AppTheme.inkForeground.withValues(alpha: isDark ? 0.11 : 0.08),
    );

    // Subtle quarter notches along the track
    final notchPaint = Paint()
      ..color = AppTheme.inkForeground.withValues(alpha: isDark ? 0.14 : 0.10)
      ..strokeWidth = 1.0;
    for (final f in const [0.25, 0.50, 0.75]) {
      final nx = size.width * f;
      canvas.drawLine(Offset(nx, top + 2), Offset(nx, top + barH - 2), notchPaint);
    }

    if (segments.isEmpty) return;
    canvas.save();
    canvas.clipRRect(trackRect);
    var x = 0.0;
    const gap = 3.0;
    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      if (seg.fraction <= 0) continue;
      final segW = math.max(0.0, size.width * seg.fraction * anim);
      final drawW = i < segments.length - 1 ? math.max(0.0, segW - gap) : segW;
      if (drawW > 0.5) {
        final rect = Rect.fromLTWH(x, top, drawW, barH);
        final bright = Color.lerp(seg.color, Colors.white, isDark ? 0.28 : 0.14)!;
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [bright, seg.color],
            ).createShader(rect),
        );
        canvas.drawLine(
          Offset(x, top + 1.0),
          Offset(x + drawW, top + 1.0),
          Paint()
            ..color = Colors.white.withValues(alpha: isDark ? 0.45 : 0.35)
            ..strokeWidth = 1.2,
        );
      }
      x += segW;
    }
    canvas.restore();

    // Soft ambient glow beneath the filled span
    final filledW = (x.clamp(0.0, size.width));
    if (filledW > 2) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, top + 2, filledW, barH - 2),
          const Radius.circular(6),
        ),
        Paint()
          ..color = fallbackColor.withValues(alpha: isDark ? 0.26 : 0.14)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PortfolioHorizonPainter old) =>
      old.segments != segments ||
      old.anim != anim ||
      old.fallbackColor != fallbackColor;
}

/// Animated kinetic capsule matrix replacing circular gauges on Task review.
/// Each scheduled task gets its own luminous pill node (compacts cleanly when >14).
class TaskChecklistPulse extends StatelessWidget {
  final int scheduledTotal;
  final int scheduledDone;
  final int bonusDone;
  final Color? accent;

  const TaskChecklistPulse({
    super.key,
    required this.scheduledTotal,
    required this.scheduledDone,
    required this.bonusDone,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final tint = accent ?? AppTheme.accentPrimary;
    final isDark = AppTheme.current.isDark;
    const bonusColor = Color(0xFF059669);
    final totalDisplay = scheduledTotal == 0
        ? (bonusDone > 0 ? '+$bonusDone' : '0')
        : '$scheduledDone/$scheduledTotal';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Text(
              totalDisplay,
              style: AppTypography.metricValue(fontSize: 38).copyWith(
                height: 1.0,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                scheduledTotal == 0
                    ? 'No tasks scheduled today'
                    : '$scheduledDone of $scheduledTotal done',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.mutedText,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 820),
          curve: Curves.easeOutCubic,
          builder: (context, anim, _) {
            final useCompactBar = scheduledTotal > 14;
            if (useCompactBar || (scheduledTotal == 0 && bonusDone == 0)) {
              final ratio = scheduledTotal == 0
                  ? 0.0
                  : (scheduledDone / scheduledTotal).clamp(0.0, 1.0);
              return SizedBox(
                height: 18,
                child: CustomPaint(
                  size: const Size(double.infinity, 18),
                  painter: _MilestoneRibbonPainter(
                    progress: ratio * anim,
                    accent: tint,
                    isDark: isDark,
                    showBeacon: ratio > 0,
                  ),
                ),
              );
            }

            final visibleBonus = bonusDone.clamp(0, 6);
            final nodeCount = scheduledTotal + visibleBonus;
            return Row(
              children: [
                for (var i = 0; i < nodeCount; i++) ...[
                  if (i > 0) const SizedBox(width: 5),
                  Expanded(
                    child: _buildCapsule(
                      i: i,
                      nodeCount: nodeCount,
                      anim: anim,
                      isBonus: i >= scheduledTotal,
                      isDone: i < scheduledDone,
                      accent: i >= scheduledTotal ? bonusColor : tint,
                      isDark: isDark,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildCapsule({
    required int i,
    required int nodeCount,
    required double anim,
    required bool isBonus,
    required bool isDone,
    required Color accent,
    required bool isDark,
  }) {
    final start = (i / math.max(1, nodeCount)) * 0.42;
    final local = ((anim - start) / 0.58).clamp(0.0, 1.0);
    final pop = Curves.easeOutBack.transform(local).clamp(0.0, 1.12);
    final lit = isDone || isBonus;
    final bright = Color.lerp(accent, Colors.white, isDark ? 0.30 : 0.14)!;

    return Transform.scale(
      scaleY: lit ? (0.45 + 0.55 * pop).clamp(0.45, 1.10) : 1.0,
      child: Container(
        height: lit ? 22 : 16,
        decoration: BoxDecoration(
          gradient: lit
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [bright, accent],
                )
              : null,
          color: lit
              ? null
              : AppTheme.inkForeground.withValues(alpha: isDark ? 0.10 : 0.06),
          borderRadius: BorderRadius.circular(8),
          border: lit
              ? Border(
                  top: BorderSide(
                    color: Colors.white.withValues(alpha: isDark ? 0.60 : 0.48),
                    width: 1.2,
                  ),
                )
              : Border.all(
                  color: AppTheme.inkForeground
                      .withValues(alpha: isDark ? 0.14 : 0.10),
                  width: 1.0,
                ),
          boxShadow: lit
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: isDark ? 0.38 : 0.22),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
      ),
    );
  }
}

/// Sculpted full-width liquid milestone ribbon replacing circles on Project Insights.
class ProjectProgressRibbon extends StatelessWidget {
  final double progress;
  final int total;
  final Color accent;

  const ProjectProgressRibbon({
    super.key,
    required this.progress,
    required this.total,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final pct = total == 0 ? 0 : (progress * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                total == 0 ? '—' : '$pct%',
                style: AppTypography.metricValue(fontSize: 38).copyWith(
                  height: 1.0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (total > 0)
              Text(
                'complete',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.mutedText,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 860),
          curve: Curves.easeOutCubic,
          builder: (context, anim, _) => SizedBox(
            height: 24,
            child: CustomPaint(
              size: const Size(double.infinity, 24),
              painter: _MilestoneRibbonPainter(
                progress: (total == 0 ? 0.0 : progress.clamp(0.0, 1.0)) * anim,
                accent: accent,
                isDark: isDark,
                showBeacon: total > 0 && progress > 0,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MilestoneRibbonPainter extends CustomPainter {
  final double progress;
  final Color accent;
  final bool isDark;
  final bool showBeacon;

  _MilestoneRibbonPainter({
    required this.progress,
    required this.accent,
    required this.isDark,
    required this.showBeacon,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const barH = 14.0;
    final top = (size.height - barH) / 2;
    final track = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, top, size.width, barH),
      const Radius.circular(7),
    );
    canvas.drawRRect(
      track,
      Paint()
        ..color = AppTheme.inkForeground.withValues(alpha: isDark ? 0.11 : 0.08),
    );

    // 25 / 50 / 75% milestone ticks
    final tickPaint = Paint()
      ..color = AppTheme.inkForeground.withValues(alpha: isDark ? 0.18 : 0.12)
      ..strokeWidth = 1.0;
    for (final f in const [0.25, 0.50, 0.75]) {
      final nx = size.width * f;
      canvas.drawLine(Offset(nx, top - 2), Offset(nx, top + barH + 2), tickPaint);
    }

    final fillW = (size.width * progress.clamp(0.0, 1.0));
    if (fillW > 2) {
      final bright = Color.lerp(accent, Colors.white, isDark ? 0.36 : 0.16)!;
      final deep = Color.lerp(accent, Colors.black, isDark ? 0.12 : 0.04)!;
      final fillRRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, top, fillW, barH),
        const Radius.circular(7),
      );
      canvas.drawRRect(
        fillRRect,
        Paint()
          ..color = accent.withValues(alpha: isDark ? 0.34 : 0.20)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawRRect(
        fillRRect,
        Paint()
          ..shader = LinearGradient(
            colors: [deep, accent, bright],
          ).createShader(Rect.fromLTWH(0, top, fillW, barH)),
      );
      canvas.drawLine(
        Offset(6, top + 1.5),
        Offset(math.max(6, fillW - 6), top + 1.5),
        Paint()
          ..color = Colors.white.withValues(alpha: isDark ? 0.52 : 0.42)
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round,
      );

      if (showBeacon) {
        final tip = Offset(fillW.clamp(7, size.width - 7), top + barH / 2);
        canvas.drawCircle(
          tip,
          8.5,
          Paint()
            ..color = bright.withValues(alpha: 0.45)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        canvas.drawCircle(tip, 4.0, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MilestoneRibbonPainter old) =>
      old.progress != progress || old.accent != accent;
}
