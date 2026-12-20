import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/focus_analytics.dart';
import '../../models/project_analytics.dart';
import '../../models/task_item.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/analytics/analytics_kit.dart';
import '../../widgets/curriculum/subject_sketch_icon.dart';
import 'analytics_navigation.dart';

String projectFocusLabel(int seconds) => FocusAnalytics.formatDuration(seconds);

class ProjectsAnalyticsPage extends ConsumerStatefulWidget {
  const ProjectsAnalyticsPage({super.key});

  @override
  ConsumerState<ProjectsAnalyticsPage> createState() =>
      _ProjectsAnalyticsPageState();
}

class _ProjectsAnalyticsPageState extends ConsumerState<ProjectsAnalyticsPage> {
  int _days = 7;
  bool _focusMode = false;
  bool _completedExpanded = false;

  @override
  Widget build(BuildContext context) {
    ref.watch(appThemeDataProvider);
    final projects = ref.watch(tasksHubProvider);
    final focus = ref.watch(projectFocusTotalsProvider);
    final sqlStats = ref.watch(projectFocusStatsProvider);
    final timeLogs = ref.watch(timeLogsProvider);
    final appState = ref.watch(appStateProvider).valueOrNull;
    final dayStart = appState?.dayStartHour ?? 5;
    final accent = AppTheme.accentPrimary;

    return AnalyticsScaffold(
      title: 'Project review',
      body: projects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(tasksHubProvider),
            child: const Text('Couldn’t load projects. Try again'),
          ),
        ),
        data: (state) {
          final review = ProjectAnalytics.fromState(state);
          final pending =
              review.prioritizedProjects.where((p) => !p.isComplete).toList();
          final complete =
              review.prioritizedProjects.where((p) => p.isComplete).toList();
          final accents = analyticsProjectAccents(state.projects);
          final tasksById = <String, TaskItem>{
            for (final t in state.tasks) t.id: t,
          };
          final focusAnalytics = FocusAnalytics.fromLogs(timeLogs, dayStart);
          final logStats = timeLogs.isEmpty
              ? const <String, FocusBucketStats>{}
              : focusAnalytics.projectStats(tasksById: tasksById);
          final sqlStatsMap = sqlStats.asData?.value;
          final sqlTotalsMap = focus.asData?.value;

          FocusBucketStats? statsFor(String projectId) {
            if (logStats.containsKey(projectId)) return logStats[projectId];
            if (sqlStatsMap != null && sqlStatsMap.containsKey(projectId)) {
              return sqlStatsMap[projectId];
            }
            if (sqlTotalsMap != null) {
              final secs = sqlTotalsMap[projectId] ?? 0;
              return (seconds: secs, sessions: secs > 0 ? -1 : 0);
            }
            return null;
          }

          int? activeFocus;
          if (sqlTotalsMap != null ||
              sqlStatsMap != null ||
              timeLogs.isNotEmpty) {
            activeFocus = review.projects.fold<int>(
                0, (sum, p) => sum + (statsFor(p.project.id)?.seconds ?? 0));
          }

          final chartValues = _focusMode
              ? ProjectAnalytics.projectFocusByDay(
                  state, focusAnalytics, _days)
              : ProjectAnalytics.completedByDayWindow(state, _days);
          final avgChartVal = chartValues.isEmpty
              ? 0.0
              : chartValues.fold<int>(0, (a, b) => a + b) / chartValues.length;
          final splitSlices = [
            for (final item in review.projects)
              (
                id: item.project.id,
                label: item.project.displayName,
                seconds: statsFor(item.project.id)?.seconds ?? 0,
                color: accents[item.project.id] ??
                    parseProjectHexColor(item.project.colorHex),
              ),
          ];

          final totalTasks = review.total;
          final ringSegments = totalTasks == 0
              ? const <({double fraction, Color color})>[]
              : [
                  for (final item in review.projects)
                    if (item.completed > 0)
                      (
                        fraction: item.completed / totalTasks,
                        color: accents[item.project.id] ??
                            parseProjectHexColor(item.project.colorHex),
                      ),
                ];

          final insightText = review.overdueProjectCount > 0
              ? '${review.overdueProjectCount} overdue ${review.overdueProjectCount == 1 ? 'project' : 'projects'} · ${review.overdue} overdue tasks'
              : review.dueSoonCount > 0
                  ? '${review.dueSoonCount} ${review.dueSoonCount == 1 ? 'deadline' : 'deadlines'} in 7d · ${review.completedLastSevenDays} done recently'
                  : review.projects.isEmpty
                      ? 'Create a project to track deadlines and focus.'
                      : '${review.completed} of ${review.total} tasks complete across ${review.projects.length} active';

          final showCollapsedComplete =
              pending.isNotEmpty && complete.isNotEmpty && !_completedExpanded;

          return ListView(
            key: const PageStorageKey('project-review-overview'),
            padding: EdgeInsets.fromLTRB(
              18,
              8,
              18,
              MediaQuery.paddingOf(context).bottom + 36,
            ),
            children: [
              const AnalyticsModeSwitcher(active: AnalyticsMode.projects),
              const SizedBox(height: 16),

              // ── Portfolio Hero ────────────────────────────────────────
              AnalyticsSurface(
                featured: true,
                accent: accent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (appState?.targetExam != null) ...[
                      AnalyticsExamChip(
                        targetExam: appState?.targetExam,
                        targetExamDate: appState?.targetExamDate,
                        accent: accent,
                      ),
                      const SizedBox(height: 14),
                    ],
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale = MediaQuery.textScalerOf(context)
                            .scale(1)
                            .clamp(1.0, 2.0);
                        final ringSize = 108.0 + 32.0 * (textScale - 1.0);
                        final pct = totalTasks == 0
                            ? 0
                            : ((review.completed / totalTasks) * 100).round();
                        final ring = AnalyticsRadialRing(
                          size: ringSize,
                          strokeWidth: 9.5,
                          progress: totalTasks == 0
                              ? 0
                              : review.completed / totalTasks,
                          segments: ringSegments,
                          color: accent,
                          center: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  totalTasks == 0 ? '—' : '$pct%',
                                  style: AppTypography.metricValue(
                                    fontSize: 22,
                                  ).copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                Text(
                                  '${review.projects.length} active',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                        final details = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${review.completed} of $totalTasks done',
                              style: AppTypography.sectionHeading(fontSize: 18),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${review.remaining} remaining across active projects',
                              style: TasksTheme.bodySmall,
                            ),
                            const SizedBox(height: 12),
                            AnalyticsInsightStrip(
                              text: insightText,
                              accent: review.overdueProjectCount > 0
                                  ? TasksTheme.priorityP1
                                  : accent,
                              icon: review.overdueProjectCount > 0
                                  ? Icons.warning_amber_rounded
                                  : Icons.insights_rounded,
                            ),
                          ],
                        );
                        if (constraints.maxWidth < 310 || textScale > 1.3) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ring,
                              const SizedBox(height: 16),
                              details,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            ring,
                            const SizedBox(width: 18),
                            Expanded(child: details),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final colW = (constraints.maxWidth - 16) / 3;
                        final compact = constraints.maxWidth < 300;
                        final tiles = [
                          AnalyticsKpiTile(
                            value: '${review.completedLastSevenDays}',
                            label: '7d done',
                          ),
                          AnalyticsKpiTile(
                            value: activeFocus == null
                                ? '—'
                                : activeFocus == 0
                                    ? '0m'
                                    : projectFocusLabel(activeFocus),
                            label: 'Focus',
                            badge: focus.hasError && timeLogs.isEmpty ? '!' : null,
                            badgeColor: TasksTheme.priorityP1,
                          ),
                          AnalyticsKpiTile(
                            value: '${review.overdue}',
                            label: 'Overdue',
                            badge: review.overdue > 0 ? 'due' : null,
                            badgeColor: TasksTheme.priorityP1,
                          ),
                        ];
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final t in tiles)
                              SizedBox(
                                width: compact
                                    ? (constraints.maxWidth - 8) / 2
                                    : colW,
                                child: t,
                              ),
                          ],
                        );
                      },
                    ),
                    if (activeFocus != null && activeFocus > 0) ...[
                      const SizedBox(height: 16),
                      FocusSplitBar(
                        slices: splitSlices,
                        formatDuration: projectFocusLabel,
                        onTapSlice: (id) =>
                            AnalyticsNavigation.openProjectInsights(
                                context, id),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ── Project Activity Chart ────────────────────────────────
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
                          'Project activity',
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
                            (value: false, label: 'Tasks'),
                            (value: true, label: 'Focus'),
                          ],
                          selected: _focusMode,
                          onChanged: (f) => setState(() => _focusMode = f),
                          accent: accent,
                        ),
                        if (review.archivedCount > 0)
                          Text(
                            'incl. archived',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.mutedText,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    KineticActivityChart(
                      values: chartValues,
                      today: MetricsService.studyDayStart(state.dayStartHour),
                      accent: accent,
                      keyPrefix: 'activity-day',
                      thresholdValue: avgChartVal > 0 ? avgChartVal : null,
                      thresholdLabel: avgChartVal > 0
                          ? _focusMode
                              ? 'avg ${projectFocusLabel(avgChartVal.round())}'
                              : 'avg ${avgChartVal.toStringAsFixed(1)}/d'
                          : null,
                      valueFormatter: _focusMode
                          ? projectFocusLabel
                          : (v) => '$v completed',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              if (review.projects.isEmpty)
                AnalyticsSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your next chapter starts here',
                        style: AppTypography.sectionHeading(),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Create a project to track tasks, deadlines and focus time.',
                        style: TasksTheme.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: () => context.push('/projects'),
                        child: const Text('Choose a project'),
                      ),
                    ],
                  ),
                )
              else ...[
                if (pending.isNotEmpty) ...[
                  _SectionHeader(title: 'Where to focus', count: pending.length),
                  const SizedBox(height: 10),
                  for (final item in pending) ...[
                    _ProjectReviewCard(
                      review: item,
                      accent: accents[item.project.id] ??
                          parseProjectHexColor(item.project.colorHex),
                      focusStats: statsFor(item.project.id),
                      onTap: () => AnalyticsNavigation.openProjectInsights(
                        context,
                        item.project.id,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
                if (complete.isNotEmpty) ...[
                  if (pending.isNotEmpty) const SizedBox(height: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: pending.isEmpty
                        ? null
                        : () => setState(
                            () => _completedExpanded = !_completedExpanded),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Completed',
                              style: AppTypography.sectionHeading(fontSize: 18),
                            ),
                          ),
                          Text(
                            '${complete.length}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.mutedText,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          if (pending.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Icon(
                              _completedExpanded
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              color: AppTheme.mutedText,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (!showCollapsedComplete) ...[
                    const SizedBox(height: 8),
                    for (final item in complete) ...[
                      _ProjectReviewCard(
                        review: item,
                        accent: accents[item.project.id] ??
                            parseProjectHexColor(item.project.colorHex),
                        focusStats: statsFor(item.project.id),
                        onTap: () => AnalyticsNavigation.openProjectInsights(
                          context,
                          item.project.id,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int count;
  const _SectionHeader({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: AppTypography.sectionHeading(fontSize: 18)),
        ),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppTheme.mutedText,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _ProjectReviewCard extends StatelessWidget {
  final ProjectReview review;
  final Color accent;
  final FocusBucketStats? focusStats;
  final VoidCallback onTap;

  const _ProjectReviewCard({
    required this.review,
    required this.accent,
    required this.focusStats,
    required this.onTap,
  });

  String? _focusSummary() {
    if (focusStats == null) return null;
    final secs = focusStats!.seconds;
    final sessions = focusStats!.sessions;
    if (secs <= 0 && sessions <= 0) return null;
    final duration = projectFocusLabel(secs);
    if (sessions < 0) return '$duration focus';
    return '$duration · $sessions';
  }

  ({String label, Color color}) _paceBadge() {
    final pace = review.paceStatus;
    return switch (pace) {
      ProjectPaceStatus.complete => (label: 'Done', color: accent),
      ProjectPaceStatus.overdue => (
          label: review.deadlineLabel,
          color: TasksTheme.priorityP1
        ),
      ProjectPaceStatus.behind => (
          label: 'Behind',
          color: TasksTheme.priorityP1
        ),
      ProjectPaceStatus.tight => (
          label: 'Tight pace',
          color: const Color(0xFFD97706)
        ),
      ProjectPaceStatus.onTrack => (
          label: 'On track',
          color: const Color(0xFF059669)
        ),
      ProjectPaceStatus.notStarted => (
          label: 'Needs tasks',
          color: AppTheme.mutedText
        ),
      ProjectPaceStatus.steady => (label: review.statusLabel, color: accent),
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final focusText = _focusSummary();
    final badge = _paceBadge();
    final spark = review.dailyCompletions(7);
    final pacePerDay = review.suggestedTasksPerDay;
    final burndown = review.burndownComparison;
    final nextTask = review.nextTask;

    return Semantics(
      button: true,
      label: 'Review ${review.project.displayName}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: AnalyticsSurface(
          accent: accent,
          featured: true,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: accent.withValues(alpha: isDark ? 0.34 : 0.20),
                      ),
                    ),
                    child: Center(
                      child: review.project.subjectId?.isNotEmpty == true
                          ? SubjectSketchIcon(
                              subjectId: review.project.subjectId!,
                              size: 26,
                              color: accent,
                            )
                          : Icon(Icons.menu_book_rounded,
                              color: accent, size: 22),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 3,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              review.modeLabel.toUpperCase(),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                                color: accent,
                              ),
                            ),
                            if (review.project.subjectName?.trim().isNotEmpty ==
                                true) ...[
                              Text(
                                '·',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.mutedText,
                                ),
                              ),
                              Text(
                                review.project.subjectName!.trim(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.mutedText,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          review.project.displayName,
                          style: AppTypography.sectionHeading(fontSize: 17),
                        ),
                      ],
                    ),
                  ),
                  if (review.total > 0) ...[
                    const SizedBox(width: 8),
                    MiniSparkline(values: spark, color: accent),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: badge.color
                          .withValues(alpha: isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badge.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: badge.color,
                      ),
                    ),
                  ),
                  if (pacePerDay != null && !review.isComplete)
                    Text(
                      '~$pacePerDay/day',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.mutedText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  if (focusText != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.inkForeground
                            .withValues(alpha: isDark ? 0.08 : 0.05),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.schedule_rounded,
                              size: 12, color: AppTheme.mutedText),
                          const SizedBox(width: 4),
                          Text(
                            focusText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.inkForeground
                                  .withValues(alpha: 0.85),
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              if (review.total > 0) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: review.progress,
                          minHeight: 5.5,
                          color: accent,
                          backgroundColor: accent.withValues(alpha: 0.14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${(review.progress * 100).round()}%',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  children: [
                    Text(
                      '${review.completed} of ${review.total} done${review.isComplete ? '' : ' · ${review.remaining} left'}',
                      style: TasksTheme.bodySmall,
                    ),
                    if (burndown != null && !review.isComplete)
                      Text(
                        burndown.actual + 0.05 >= burndown.ideal
                            ? 'Ahead of schedule'
                            : 'Behind ideal curve',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: burndown.actual + 0.05 >= burndown.ideal
                              ? const Color(0xFF059669)
                              : TasksTheme.priorityP1,
                        ),
                      ),
                  ],
                ),
              ],
              if (nextTask != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.subdirectory_arrow_right_rounded,
                        size: 15, color: accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        nextTask.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.inkForeground.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        size: 18, color: accent),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Icon(Icons.chevron_right_rounded,
                      size: 18, color: accent),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
