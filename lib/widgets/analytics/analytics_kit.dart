import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/app_state.dart';
import '../../models/personalization_profile.dart';
import '../../models/task_project.dart';
import '../../theme/app_theme.dart';
import '../animations/filmic_metal_mesh_background.dart';
import '../tasks/project_overview_card.dart';

/// Modes in the unified Progress deep-dive switcher.
enum AnalyticsMode {
  focus('Focus', '/analytics/focus-analytics', Icons.timer_outlined),
  projects('Projects', '/analytics/plan-insights', Icons.folder_outlined),
  tasks('Tasks', '/analytics/tasks-analytics', Icons.check_circle_outline);

  final String label;
  final String route;
  final IconData icon;
  const AnalyticsMode(this.label, this.route, this.icon);
}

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
        : Color.lerp(base, tint, isDark ? 0.08 : 0.03)!;
    final bottomColor = featured
        ? (isDark
            ? Color.lerp(base, Colors.black, 0.14)!
            : Color.lerp(base, tint, 0.03)!)
        : (isDark
            ? Color.lerp(base, Colors.black, 0.08)!
            : base);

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
              ? tint.withValues(alpha: isDark ? 0.28 : 0.18)
              : AppTheme.inkForeground
                  .withValues(alpha: isDark ? 0.10 : 0.07),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: (featured ? tint : Colors.black)
                .withValues(alpha: isDark ? 0.18 : 0.05),
            blurRadius: featured ? 22 : 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(color: Colors.transparent, child: child),
    );
  }
}

/// Top sliding segmented switcher unifying Focus, Projects, and Tasks reviews.
class AnalyticsModeSwitcher extends StatelessWidget {
  final AnalyticsMode active;
  final ValueChanged<AnalyticsMode>? onSelect;

  const AnalyticsModeSwitcher({
    super.key,
    required this.active,
    this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final accent = AppTheme.accentPrimary;
    const modes = AnalyticsMode.values;
    final activeIndex = modes.indexOf(active).clamp(0, modes.length - 1);
    final alignX = -1.0 + (2.0 * activeIndex / (modes.length - 1));

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Color.lerp(
          AppTheme.cardBackground,
          AppTheme.inkForeground,
          isDark ? 0.08 : 0.04,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.inkForeground.withValues(alpha: isDark ? 0.10 : 0.07),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotWidth = constraints.maxWidth / modes.length;
          return Stack(
            children: [
              Positioned.fill(
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment(alignX, 0),
                  child: Container(
                    width: slotWidth,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: Color.lerp(
                        AppTheme.cardBackground,
                        accent,
                        isDark ? 0.24 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: accent.withValues(alpha: isDark ? 0.36 : 0.22),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final mode in modes)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: mode == active,
                        label: mode.label,
                        child: InkWell(
                          key: ValueKey('analytics-tab-${mode.name}'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            if (mode == active) return;
                            HapticFeedback.selectionClick();
                            if (onSelect != null) {
                              onSelect!(mode);
                            } else {
                              final router = GoRouter.maybeOf(context);
                              if (router != null) {
                                router.pushReplacement(mode.route);
                              }
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 9, horizontal: 6),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    mode.icon,
                                    size: 15,
                                    color: mode == active
                                        ? accent
                                        : AppTheme.mutedText,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    mode.label,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: mode == active
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: mode == active
                                          ? AppTheme.inkForeground
                                          : AppTheme.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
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
                  duration: const Duration(milliseconds: 220),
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

/// Finite-animated custom radial gauge with optional watch ticks, live/bonus
/// secondary arc, and theme-harmonious luminous cap.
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
    this.strokeWidth = 9,
    this.color,
    this.secondaryColor,
    this.segments,
    this.showTicks = true,
    required this.center,
  });

  @override
  Widget build(BuildContext context) {
    final tint = color ?? AppTheme.accentPrimary;
    final secondaryTint = secondaryColor ?? tint.withValues(alpha: 0.45);
    final trackColor =
        AppTheme.inkForeground.withValues(alpha: AppTheme.current.isDark ? 0.10 : 0.08);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 520),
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
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const startAngle = -math.pi / 2;

    if (showTicks) {
      final tickPaint = Paint()
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;
      final outer = radius + strokeWidth / 2 + 1.5;
      final inner = outer - 3.5;
      for (var i = 0; i < 36; i++) {
        final angle = startAngle + (2 * math.pi * i / 36);
        final major = i % 9 == 0;
        tickPaint.color = trackColor.withValues(alpha: major ? 0.55 : 0.25);
        canvas.drawLine(
          Offset(center.dx + math.cos(angle) * (major ? inner - 1.5 : inner),
              center.dy + math.sin(angle) * (major ? inner - 1.5 : inner)),
          Offset(center.dx + math.cos(angle) * outer,
              center.dy + math.sin(angle) * outer),
          tickPaint,
        );
      }
    }

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    if (segments != null && segments!.isNotEmpty) {
      var cursor = startAngle;
      final totalFraction =
          segments!.fold<double>(0, (sum, s) => sum + s.fraction);
      final gap = segments!.length > 1 ? 0.05 : 0.0;
      for (final seg in segments!) {
        if (seg.fraction <= 0) continue;
        final rawSweep = (2 * math.pi * seg.fraction * animFactor) - gap;
        if (rawSweep <= 0.01) continue;
        final paint = Paint()
          ..color = seg.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(rect, cursor + gap / 2, rawSweep, false, paint);
        cursor += 2 * math.pi * seg.fraction * animFactor;
      }
      if (totalFraction < 0.99 && segments!.isEmpty) return;
      return;
    }

    if (secondaryProgress > 0.002) {
      final secPaint = Paint()
        ..color = secondaryColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
          rect, startAngle, 2 * math.pi * secondaryProgress, false, secPaint);
    }

    if (progress > 0.002) {
      final glowPaint = Paint()
        ..color = color.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 4
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      final sweep = 2 * math.pi * progress;
      canvas.drawArc(rect, startAngle, sweep, false, glowPaint);

      final arcPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, sweep, false, arcPaint);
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

/// Interactive scrubbable bar / cumulative velocity chart supporting 7D, 14D,
/// and 30D with an optional dashed threshold line (Daily Goal or Average).
class KineticActivityChart extends StatefulWidget {
  final List<int> values;
  final DateTime today;
  final String Function(int value) valueFormatter;
  final String Function(int index, int value)? detailFormatter;
  final double? thresholdValue;
  final String? thresholdLabel;
  final bool cumulative;
  final Color? accent;
  final String keyPrefix;
  final List<int>? restDayWeekdays; // ISO weekdays treated as grace days

  const KineticActivityChart({
    super.key,
    required this.values,
    required this.today,
    required this.valueFormatter,
    this.detailFormatter,
    this.thresholdValue,
    this.thresholdLabel,
    this.cumulative = false,
    this.accent,
    this.keyPrefix = 'activity-day',
    this.restDayWeekdays,
  });

  @override
  State<KineticActivityChart> createState() => _KineticActivityChartState();
}

class _KineticActivityChartState extends State<KineticActivityChart> {
  int? _selected;

  List<int> get _series {
    if (!widget.cumulative) return widget.values;
    var sum = 0;
    return [for (final v in widget.values) sum += v];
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
    final series = _series;
    final activeIndex =
        _selected != null && _selected! < count ? _selected! : count - 1;
    final date = widget.today.subtract(Duration(days: count - 1 - activeIndex));
    final selectedVal = series[activeIndex];
    final targetLine = widget.cumulative && widget.thresholdValue != null
        ? widget.thresholdValue! * count
        : widget.thresholdValue;
    final rawMax = series.fold<double>(0, (a, b) => b > a ? b.toDouble() : a);
    final peak = math.max(
      1.0,
      math.max(rawMax, (targetLine ?? 0) * 1.08),
    );
    final isDark = AppTheme.current.isDark;
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final chartHeight = 132.0 + 18.0 * (textScale - 1.0);
    final labelStep = count <= 7
        ? 1
        : count <= 14
            ? 2
            : 5;

    final detailText = widget.detailFormatter != null
        ? widget.detailFormatter!(activeIndex, widget.values[activeIndex])
        : widget.valueFormatter(selectedVal);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 4,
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
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: tint.withValues(alpha: isDark ? 0.20 : 0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                detailText,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: tint,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (widget.thresholdLabel != null && targetLine != null && targetLine > 0)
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
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final plotWidth = constraints.maxWidth;
            final slotW = plotWidth / count;
            final thresholdY = targetLine != null && targetLine > 0 && !widget.cumulative
                ? ((1 - (targetLine / peak)).clamp(0.05, 0.95) *
                    (chartHeight - 28))
                : null;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (details) {
                final i = (details.localPosition.dx / slotW).floor();
                _selectIndex(i);
              },
              child: SizedBox(
                height: chartHeight,
                child: widget.cumulative
                    ? _CumulativeAreaCanvas(
                        series: series,
                        peak: peak,
                        selected: activeIndex,
                        accent: tint,
                        targetEndValue: targetLine,
                        today: widget.today,
                        labelStep: labelStep,
                        onSelect: _selectIndex,
                        keyPrefix: widget.keyPrefix,
                      )
                    : Stack(
                        children: [
                          if (thresholdY != null)
                            Positioned(
                              top: thresholdY,
                              left: 0,
                              right: 0,
                              child: CustomPaint(
                                size: Size(plotWidth, 1),
                                painter: _DashedLinePainter(
                                  color: tint.withValues(
                                      alpha: isDark ? 0.55 : 0.45),
                                ),
                              ),
                            ),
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
                                    plotHeight: chartHeight - 28,
                                    selected: i == activeIndex,
                                    accent: tint,
                                    labelStep: labelStep,
                                    isDark: isDark,
                                  ),
                                ),
                            ],
                          ),
                        ],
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
  }) {
    final day = widget.today.subtract(Duration(days: count - 1 - i));
    final isRest = value == 0 &&
        widget.restDayWeekdays != null &&
        widget.restDayWeekdays!.contains(day.weekday);
    final isLast = i == count - 1;
    final showLabel = isLast || i % labelStep == 0;
    final barHeight = value == 0
        ? 4.0
        : (8.0 + (plotHeight - 16.0) * (value / peak)).clamp(8.0, plotHeight - 4);
    final hPad = count <= 7
        ? 6.0
        : count <= 14
            ? 3.0
            : 1.4;
    final radius = count <= 7
        ? 7.0
        : count <= 14
            ? 5.0
            : 3.0;
    final label = !showLabel
        ? ''
        : isLast
            ? 'Now'
            : count <= 7
                ? DateFormat('EE').format(day).substring(0, 2)
                : DateFormat('d').format(day);

    return Semantics(
      button: true,
      selected: selected,
      label: '${DateFormat('EEE d MMM').format(day)}: ${widget.valueFormatter(value)}',
      child: InkWell(
        key: ValueKey('${widget.keyPrefix}-$i'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => _selectIndex(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (selected && value > 0)
              Container(
                width: 4.5,
                height: 4.5,
                margin: const EdgeInsets.only(bottom: 3),
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              height: barHeight,
              margin: EdgeInsets.symmetric(horizontal: hPad),
              decoration: BoxDecoration(
                gradient: value == 0
                    ? null
                    : LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: selected
                            ? [
                                Color.lerp(accent, Colors.white,
                                    isDark ? 0.25 : 0.08)!,
                                accent.withValues(alpha: 0.78),
                              ]
                            : [
                                accent.withValues(alpha: isDark ? 0.56 : 0.45),
                                accent.withValues(alpha: isDark ? 0.26 : 0.20),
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
                    : null,
                borderRadius: BorderRadius.circular(radius),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 16,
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

class _CumulativeAreaCanvas extends StatelessWidget {
  final List<int> series;
  final double peak;
  final int selected;
  final Color accent;
  final double? targetEndValue;
  final DateTime today;
  final int labelStep;
  final ValueChanged<int> onSelect;
  final String keyPrefix;

  const _CumulativeAreaCanvas({
    required this.series,
    required this.peak,
    required this.selected,
    required this.accent,
    required this.targetEndValue,
    required this.today,
    required this.labelStep,
    required this.onSelect,
    required this.keyPrefix,
  });

  @override
  Widget build(BuildContext context) {
    final count = series.length;
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _AreaCurvePainter(
                    series: series,
                    peak: peak,
                    selected: selected,
                    accent: accent,
                    targetEndValue: targetEndValue,
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < count; i++)
                    Expanded(
                      child: GestureDetector(
                        key: ValueKey('$keyPrefix-$i'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(i),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < count; i++)
              Expanded(
                child: SizedBox(
                  height: 16,
                  child: (i == count - 1 || i % labelStep == 0)
                      ? FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            i == count - 1
                                ? 'Now'
                                : DateFormat('d').format(
                                    today.subtract(Duration(days: count - 1 - i)),
                                  ),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: i == selected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: i == selected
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
  }
}

class _AreaCurvePainter extends CustomPainter {
  final List<int> series;
  final double peak;
  final int selected;
  final Color accent;
  final double? targetEndValue;

  _AreaCurvePainter({
    required this.series,
    required this.peak,
    required this.selected,
    required this.accent,
    required this.targetEndValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;
    const topPad = 8.0;
    final usableH = math.max(10.0, size.height - topPad - 4);
    final stepX = series.length <= 1 ? 0.0 : size.width / (series.length - 1);

    Offset pointAt(int i, double val) => Offset(
          series.length <= 1 ? size.width / 2 : i * stepX,
          topPad + usableH * (1 - (val / peak).clamp(0.0, 1.0)),
        );

    if (targetEndValue != null && targetEndValue! > 0) {
      final p0 = pointAt(0, 0);
      final p1 = pointAt(series.length - 1, targetEndValue!);
      final dashPaint = Paint()
        ..color = accent.withValues(alpha: 0.42)
        ..strokeWidth = 1.3;
      const dashLen = 5.0;
      const gapLen = 4.0;
      final totalLen = (p1 - p0).distance;
      if (totalLen > 1) {
        final dir = (p1 - p0) / totalLen;
        var d = 0.0;
        while (d < totalLen) {
          final endD = math.min(d + dashLen, totalLen);
          canvas.drawLine(p0 + dir * d, p0 + dir * endD, dashPaint);
          d += dashLen + gapLen;
        }
      }
    }

    final pts = [
      for (var i = 0; i < series.length; i++) pointAt(i, series[i].toDouble())
    ];
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final prev = pts[i - 1];
      final curr = pts[i];
      final midX = (prev.dx + curr.dx) / 2;
      line.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final fill = Path.from(line)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.30),
            accent.withValues(alpha: 0.02),
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      line,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final selPt = pts[selected.clamp(0, pts.length - 1)];
    canvas.drawCircle(
      selPt,
      7,
      Paint()..color = accent.withValues(alpha: 0.24),
    );
    canvas.drawCircle(selPt, 4, Paint()..color = accent);
    canvas.drawCircle(selPt, 2, Paint()..color = AppTheme.cardBackground);
  }

  @override
  bool shouldRepaint(covariant _AreaCurvePainter old) =>
      old.series != series ||
      old.selected != selected ||
      old.accent != accent ||
      old.targetEndValue != targetEndValue;
}

class _DashedLinePainter extends CustomPainter {
  final Color color;
  _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(
          Offset(x, 0), Offset(math.min(x + 5, size.width), 0), paint);
      x += 9;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter old) => old.color != color;
}

/// 24-hour time-of-day rhythm curve anchored to the user's `dayStartHour`.
class HourlyRhythmCurve extends StatefulWidget {
  final List<int> hourlySeconds;
  final int dayStartHour;
  final Chronotype chronotype;
  final String Function(int seconds) formatDuration;
  final Color? accent;

  const HourlyRhythmCurve({
    super.key,
    required this.hourlySeconds,
    required this.dayStartHour,
    required this.chronotype,
    required this.formatDuration,
    this.accent,
  });

  @override
  State<HourlyRhythmCurve> createState() => _HourlyRhythmCurveState();
}

class _HourlyRhythmCurveState extends State<HourlyRhythmCurve> {
  int? _selectedSlot;

  String _hourLabel(int hour) {
    final norm = hour % 24;
    if (norm == 0) return '12a';
    if (norm < 12) return '${norm}a';
    if (norm == 12) return '12p';
    return '${norm - 12}p';
  }

  @override
  Widget build(BuildContext context) {
    final tint = widget.accent ?? AppTheme.accentPrimary;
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
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Study-day rhythm',
              style: AppTypography.sectionHeading(fontSize: 16),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: tint.withValues(alpha: AppTheme.current.isDark ? 0.18 : 0.10),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                widget.chronotype.label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: tint,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${_hourLabel(activeHour)} – ${_hourLabel(activeHour + 1)} · ${widget.formatDuration(ordered[activeSlot])}',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.mutedText,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 82,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 24; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedSlot = i);
                    },
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          height: ordered[i] == 0
                              ? 3
                              : (8 + 54 * ordered[i] / peak).clamp(8.0, 62.0),
                          margin: const EdgeInsets.symmetric(horizontal: 1.2),
                          decoration: BoxDecoration(
                            color: ordered[i] == 0
                                ? AppTheme.inkForeground.withValues(
                                    alpha: AppTheme.current.isDark ? 0.12 : 0.08)
                                : tint.withValues(
                                    alpha: i == activeSlot ? 1.0 : 0.44),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(height: 5),
                        SizedBox(
                          height: 12,
                          child: i % 6 == 0
                              ? FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    _hourLabel((widget.dayStartHour + i) % 24),
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.mutedText,
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Thin proportional stacked bar showing where project focus went.
class FocusSplitBar extends StatelessWidget {
  final List<({String id, String label, int seconds, Color color})> slices;
  final String Function(int seconds) formatDuration;
  final ValueChanged<String> onTapSlice;

  const FocusSplitBar({
    super.key,
    required this.slices,
    required this.formatDuration,
    required this.onTapSlice,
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
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 8,
            child: Row(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(
                    flex: math.max(1, (visible[i].seconds * 100 ~/ total)),
                    child: Container(color: visible[i].color),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final slice in visible.take(4))
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => onTapSlice(slice.id),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Row(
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
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Compact 7-day completion sparkline for active project review cards.
class MiniSparkline extends StatelessWidget {
  final List<int> values;
  final Color color;
  final double width;
  final double height;

  const MiniSparkline({
    super.key,
    required this.values,
    required this.color,
    this.width = 56,
    this.height = 22,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _SparklinePainter(values: values, color: color),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<int> values;
  final Color color;
  _SparklinePainter({required this.values, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxVal = values.fold<int>(1, (a, b) => b > a ? b : a);
    final stepX = values.length <= 1 ? 0.0 : size.width / (values.length - 1);
    final pts = [
      for (var i = 0; i < values.length; i++)
        Offset(
          values.length <= 1 ? size.width / 2 : i * stepX,
          size.height - 3 - ((size.height - 6) * (values[i] / maxVal)),
        ),
    ];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final mid = (pts[i - 1].dx + pts[i].dx) / 2;
      path.cubicTo(mid, pts[i - 1].dy, mid, pts[i].dy, pts[i].dx, pts[i].dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(pts.last, 2.3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.values != values || old.color != color;
}
