import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/focus_analytics.dart';
import '../../models/personalization_profile.dart';
import '../../models/task_item.dart';
import '../../models/task_project.dart';
import '../../models/time_log.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/personalization_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/analytics/analytics_kit.dart';
import '../../widgets/analytics/neet_consistency_matrix.dart';
import '../../widgets/curriculum/subject_sketch_icon.dart';
import '../../widgets/timer/study_goal_sheet.dart';
import 'analytics_navigation.dart';

class FocusTimerAnalyticsPage extends ConsumerStatefulWidget {
  const FocusTimerAnalyticsPage({super.key});

  @override
  ConsumerState<FocusTimerAnalyticsPage> createState() =>
      _FocusTimerAnalyticsPageState();
}

class _FocusTimerAnalyticsPageState
    extends ConsumerState<FocusTimerAnalyticsPage> {
  int _days = 7;
  bool _cumulative = false;
  static const int _recentLimit = 3;

  @override
  Widget build(BuildContext context) {
    ref.watch(appThemeDataProvider);
    final logs = ref.watch(timeLogsProvider);
    final ready = ref.watch(focusLogsReadyProvider);
    final appState = ref.watch(appStateProvider).valueOrNull;
    final dayStart = appState?.dayStartHour ?? 5;
    final profile = ref.watch(personalizationProvider).valueOrNull;
    final targetMins = profile?.dailyFocusTargetMins;
    final preferredDays =
        (profile?.preferredStudyDays ?? const [1, 2, 3, 4, 5, 6, 7]).toSet();
    final chronotype = profile?.chronotype ?? Chronotype.standard;

    final hub = ref.watch(tasksHubProvider).valueOrNull;
    final tasksById = <String, TaskItem>{
      if (hub != null)
        for (final t in hub.tasks) t.id: t,
    };
    final projectAccents = analyticsProjectAccents(hub?.projects ?? const []);
    final timer = ref.watch(focusTimerProvider);
    final review = FocusAnalytics.fromLogs(logs, dayStart);
    final activity = review.dailySeconds(_days);
    final sessionCounts = review.dailySessionCounts(_days);
    final periodSecs = activity.fold<int>(0, (sum, v) => sum + v);
    final priorSecs = review.secondsInWindow(days: _days, offsetDays: _days);
    final deltaPct = priorSecs > 0
        ? (((periodSecs - priorSecs) / priorSecs) * 100).round()
        : null;
    final avgPerDay = (periodSecs / _days).round();
    final activeDays = review.activeDaysIn(_days);
    final targetHits =
        targetMins != null ? review.targetHitDays(_days, targetMins) : 0;
    final streak = review.studyDayStreak(
      preferredStudyDays: preferredDays,
      targetMins: targetMins,
      dayStartHour: dayStart,
    );
    final shown = review.logs.take(_recentLimit).toList();
    final accent = AppTheme.accentPrimary;
    final liveSecs = timer.sessionActive ? timer.focusSecondsElapsed : 0;
    final targetSecs = (targetMins ?? 0) * 60;
    final ringProgress =
        targetSecs > 0 ? (review.todaySeconds / targetSecs).clamp(0.0, 1.0) : (review.todaySeconds > 0 ? 1.0 : 0.0);
    final ringSecondary = targetSecs > 0 && liveSecs > 0
        ? ((review.todaySeconds + liveSecs) / targetSecs).clamp(0.0, 1.0)
        : 0.0;

    return AnalyticsScaffold(
      title: 'Focus & Pomodoro Log',
      body: ready.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: TextButton(
              onPressed: () async {
                await ref.read(timeLogsProvider.notifier).reloadFromDatabase();
                ref.invalidate(focusLogsReadyProvider);
              },
              child: const Text('Couldn’t load focus sessions. Try again'),
            ),
          ),
        ),
        data: (_) => ListView(
          padding: EdgeInsets.fromLTRB(
            18,
            8,
            18,
            MediaQuery.paddingOf(context).bottom + 36,
          ),
          children: [
            const AnalyticsModeSwitcher(active: AnalyticsMode.focus),
            const SizedBox(height: 16),

            // ── Hero Daily Study Target + KPIs ──────────────────────────
            AnalyticsSurface(
              featured: true,
              accent: accent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (timer.sessionActive && liveSecs > 0)
                        _LivePill(
                            text:
                                'Live ${FocusAnalytics.formatDuration(liveSecs)}',
                            accent: accent),
                      AnalyticsExamChip(
                        targetExam: appState?.targetExam,
                        targetExamDate: appState?.targetExamDate,
                        accent: accent,
                      ),
                      if (streak.current > 0)
                        _MiniBadge(
                          icon: Icons.local_fire_department_rounded,
                          text: targetMins != null
                              ? '${streak.current}d target streak'
                              : '${streak.current}d streak',
                          color: accent,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final textScale = MediaQuery.textScalerOf(context)
                          .scale(1)
                          .clamp(1.0, 2.0);
                      final ringSize = 114.0 + 34.0 * (textScale - 1.0);
                      final ring = GestureDetector(
                        onTap: () => StudyGoalSheet.show(context),
                        child: AnalyticsRadialRing(
                          size: ringSize,
                          strokeWidth: 9.5,
                          progress: ringProgress,
                          secondaryProgress: ringSecondary,
                          color: accent,
                          secondaryColor: accent.withValues(alpha: 0.34),
                          center: Padding(
                            padding: const EdgeInsets.all(14),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    FocusAnalytics.formatDuration(
                                        review.todaySeconds),
                                    style: AppTypography.metricValue(
                                      fontSize: 22,
                                    ).copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    targetMins != null
                                        ? '${((review.todaySeconds / targetSecs) * 100).round()}%'
                                        : 'today',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: targetMins != null
                                          ? accent
                                          : AppTheme.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                      final summary = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            targetMins != null
                                ? 'of ${FocusAnalytics.formatDuration(targetSecs)} daily target'
                                : '${review.todayLogs.length} ${review.todayLogs.length == 1 ? 'session' : 'sessions'} today',
                            style: AppTypography.sectionHeading(fontSize: 17),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            targetMins != null
                                ? '${review.todayLogs.length} ${review.todayLogs.length == 1 ? 'session' : 'sessions'} · ${review.todaySeconds >= targetSecs ? 'Target hit' : '${FocusAnalytics.formatDuration(targetSecs - review.todaySeconds)} left'}'
                                : 'Tap the ring to set a daily target',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.mutedText,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          AnalyticsInsightStrip(
                            text: review.insightLine(
                              days: _days,
                              dailyTargetMins: targetMins,
                              preferredStudyDays: preferredDays,
                              dayStartHour: dayStart,
                            ),
                            accent: accent,
                          ),
                        ],
                      );
                      if (constraints.maxWidth < 310 || textScale > 1.3) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ring,
                            const SizedBox(height: 16),
                            summary,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          ring,
                          const SizedBox(width: 18),
                          Expanded(child: summary),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  _KpiGrid(
                    tiles: [
                      AnalyticsKpiTile(
                        value: FocusAnalytics.formatDuration(periodSecs),
                        label: '${_days}d focus',
                        badge: deltaPct != null && deltaPct != 0
                            ? '${deltaPct > 0 ? '+' : ''}$deltaPct%'
                            : null,
                        badgeColor: deltaPct != null && deltaPct < 0
                            ? TasksTheme.priorityP1
                            : accent,
                      ),
                      AnalyticsKpiTile(
                        value: FocusAnalytics.formatDuration(avgPerDay),
                        label: 'Daily avg',
                      ),
                      AnalyticsKpiTile(
                        value: targetMins != null
                            ? '$targetHits / $_days'
                            : '$activeDays / $_days',
                        label: targetMins != null
                            ? 'Target hit'
                            : 'Active days',
                      ),
                      AnalyticsKpiTile(
                        value: FocusAnalytics.formatDuration(
                            review.totalSeconds),
                        label: 'All-time',
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ── Interactive Trend / Bar Chart ───────────────────────────
            AnalyticsSurface(
              accent: accent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Focus activity',
                        style: AppTypography.sectionHeading(fontSize: 17),
                      ),
                      AnalyticsRangeRail<int>(
                        options: const [
                          (value: 7, label: '7D'),
                          (value: 14, label: '14D'),
                          (value: 30, label: '30D'),
                        ],
                        selected: _days,
                        onChanged: (d) => setState(() => _days = d),
                        accent: accent,
                      ),
                      AnalyticsRangeRail<bool>(
                        options: const [
                          (value: false, label: 'Bars'),
                          (value: true, label: 'Trend'),
                        ],
                        selected: _cumulative,
                        onChanged: (c) => setState(() => _cumulative = c),
                        accent: accent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  KineticActivityChart(
                    values: activity,
                    today: review.todayStart,
                    cumulative: _cumulative,
                    accent: accent,
                    keyPrefix: 'focus-day',
                    thresholdValue:
                        targetSecs > 0 ? targetSecs.toDouble() : null,
                    thresholdLabel: targetMins != null
                        ? _cumulative
                            ? 'Target pace'
                            : '${FocusAnalytics.formatDuration(targetSecs)} goal'
                        : null,
                    restDayWeekdays: [
                      for (var d = 1; d <= 7; d++)
                        if (!preferredDays.contains(d)) d,
                    ],
                    valueFormatter: FocusAnalytics.formatDuration,
                    detailFormatter: (i, val) {
                      if (_cumulative) {
                        var sum = 0;
                        for (var j = 0; j <= i; j++) {
                          sum += activity[j];
                        }
                        return '${FocusAnalytics.formatDuration(sum)} total';
                      }
                      final c = sessionCounts[i];
                      final suffix =
                          c > 0 ? ' · $c ${c == 1 ? 'session' : 'sessions'}' : '';
                      final pct = targetSecs > 0 && val > 0
                          ? ' · ${((val / targetSecs) * 100).round()}%'
                          : '';
                      return '${FocusAnalytics.formatDuration(val)}$suffix$pct';
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ── 24h Study-Day Rhythm ────────────────────────────────────
            AnalyticsSurface(
              accent: accent,
              child: HourlyRhythmCurve(
                hourlySeconds: review.hourlySeconds(_days),
                dayStartHour: dayStart,
                chronotype: chronotype,
                formatDuration: FocusAnalytics.formatDuration,
                accent: accent,
              ),
            ),

            const SizedBox(height: 16),

            // ── Consistency Heatmap (reuses NeetConsistencyMatrix) ──────
            NeetConsistencyMatrix(
              title: 'Focus consistency',
              dailyFocusSecs: review.dailySecondsMap(dayStartHour: dayStart),
              initialMetric: ConsistencyMetric.focusTime,
              dayStartHour: dayStart,
              accentColor: accent,
              weeksCount: 14,
              preferredStudyDays: preferredDays,
              dailyTargetMins: targetMins,
              isSelfStudyEdition: true,
            ),

            const SizedBox(height: 20),

            // ── Recent Sessions (max 3) ─────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Recent sessions',
                    style: AppTypography.sectionHeading(fontSize: 18),
                  ),
                ),
                if (review.logs.isNotEmpty)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: accent.withValues(
                          alpha: AppTheme.current.isDark ? 0.20 : 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${review.logs.length}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (shown.isEmpty)
              AnalyticsSurface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No recorded focus sessions yet.',
                      style: TasksTheme.bodyMedium,
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: () => context.push('/timer'),
                      child: const Text('Open focus timer'),
                    ),
                  ],
                ),
              )
            else
              AnalyticsSurface(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Column(
                  children: [
                    for (var i = 0; i < shown.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          color: AppTheme.inkForeground.withValues(alpha: 0.06),
                        ),
                      _buildSessionRow(
                        context,
                        shown[i],
                        tasksById: tasksById,
                        hub: hub,
                        projectAccents: projectAccents,
                      ),
                    ],
                  ],
                ),
              ),
            if (review.logs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    key: const ValueKey('open-session-history'),
                    onPressed: () =>
                        AnalyticsNavigation.openFocusHistory(context),
                    icon: const Icon(Icons.history_rounded, size: 18),
                    label: Text(
                      'Browse all ${review.logs.length} ${review.logs.length == 1 ? 'session' : 'sessions'}',
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionRow(
    BuildContext context,
    TimeLog log, {
    required Map<String, TaskItem> tasksById,
    required TasksHubState? hub,
    required Map<String, Color> projectAccents,
  }) {
    final resolvedProjectId =
        FocusAnalytics.resolvedProjectId(log, tasksById: tasksById);
    final resolvedTaskId =
        FocusAnalytics.resolvedTaskId(log, tasksById: tasksById);
    final project =
        resolvedProjectId == null ? null : hub?.projectById(resolvedProjectId);
    final task = resolvedTaskId == null ? null : tasksById[resolvedTaskId];
    final projectName = resolvedProjectId == null
        ? null
        : hub == null
            ? 'Project linked'
            : project?.displayName ?? 'Project unavailable';
    final rowColor = project != null
        ? (projectAccents[project.id] ?? parseProjectHexColor(project.colorHex))
        : AppTheme.accentPrimary;

    return _SessionRow(
      log: log,
      project: project,
      projectName: projectName,
      taskName: task?.title,
      accent: rowColor,
      resolvedTaskId: task?.id,
      resolvedProjectId: project?.id,
    );
  }
}

class _LivePill extends StatelessWidget {
  final String text;
  final Color accent;
  const _LivePill({required this.text, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: AppTheme.current.isDark ? 0.24 : 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: accent,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _MiniBadge({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppTheme.current.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiGrid extends StatelessWidget {
  final List<AnalyticsKpiTile> tiles;
  const _KpiGrid({required this.tiles});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final colWidth = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final tile in tiles) SizedBox(width: colWidth, child: tile),
          ],
        );
      },
    );
  }
}

class _SessionRow extends StatelessWidget {
  final TimeLog log;
  final TaskProject? project;
  final String? projectName;
  final String? taskName;
  final Color accent;
  final String? resolvedTaskId;
  final String? resolvedProjectId;

  const _SessionRow({
    required this.log,
    this.project,
    this.projectName,
    this.taskName,
    required this.accent,
    this.resolvedTaskId,
    this.resolvedProjectId,
  });

  @override
  Widget build(BuildContext context) {
    final canNavigate = resolvedTaskId != null || resolvedProjectId != null;
    final metaParts = <String>[
      DateFormat('d MMM, h:mm a').format(log.timestamp),
      if (projectName != null) projectName!,
      if (taskName != null && taskName != log.topicTitle) taskName!,
    ];
    final subjectId = project?.subjectId ??
        (log.subjectId.isNotEmpty && log.subjectId != 'general'
            ? log.subjectId
            : null);

    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final stackDuration = textScale > 1.3;
    final durationPill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color:
            accent.withValues(alpha: AppTheme.current.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        FocusAnalytics.formatDuration(log.durationSecs),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: accent,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    return InkWell(
      onTap: !canNavigate
          ? null
          : () {
              if (resolvedTaskId != null) {
                AnalyticsNavigation.openTaskDetails(context, resolvedTaskId!);
              } else if (resolvedProjectId != null) {
                AnalyticsNavigation.openProjectInsights(
                    context, resolvedProjectId!);
              }
            },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent.withValues(
                    alpha: AppTheme.current.isDark ? 0.20 : 0.11),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Center(
                child: subjectId != null && subjectId.isNotEmpty
                    ? SubjectSketchIcon(
                        subjectId: subjectId,
                        size: 22,
                        color: accent,
                      )
                    : Icon(Icons.schedule_rounded, color: accent, size: 18),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    log.topicTitle.isEmpty ? 'Focus session' : log.topicTitle,
                    style: TasksTheme.bodyMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    metaParts.join(' · '),
                    style: TasksTheme.bodySmall,
                  ),
                  if (stackDuration) ...[
                    const SizedBox(height: 6),
                    durationPill,
                  ],
                ],
              ),
            ),
            if (!stackDuration) ...[
              const SizedBox(width: 8),
              durationPill,
            ],
            if (canNavigate) ...[
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded,
                  size: 18, color: AppTheme.mutedText),
            ],
          ],
        ),
      ),
    );
  }
}
