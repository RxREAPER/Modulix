import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/focus_analytics.dart';
import '../../models/task_analytics.dart';
import '../../models/task_item.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/personalization_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/analytics/analytics_kit.dart';
import '../../widgets/analytics/neet_consistency_matrix.dart';
import '../../widgets/curriculum/subject_sketch_icon.dart';
import 'analytics_navigation.dart';

enum _TaskFilter { all, today, done, overdue }

/// A review of the same tasks displayed in the Tasks Hub.
class DailyTasksAnalyticsPage extends ConsumerStatefulWidget {
  const DailyTasksAnalyticsPage({super.key});

  @override
  ConsumerState<DailyTasksAnalyticsPage> createState() =>
      _DailyTasksAnalyticsPageState();
}

class _DailyTasksAnalyticsPageState
    extends ConsumerState<DailyTasksAnalyticsPage> {
  int _days = 7;
  _TaskFilter _filter = _TaskFilter.all;

  @override
  Widget build(BuildContext context) {
    ref.watch(appThemeDataProvider);
    final tasks = ref.watch(tasksHubProvider);
    final timeLogs = ref.watch(timeLogsProvider);
    final appState = ref.watch(appStateProvider).valueOrNull;
    final dayStart = appState?.dayStartHour ?? 5;
    final profile = ref.watch(personalizationProvider).valueOrNull;
    final preferredDays =
        (profile?.preferredStudyDays ?? const [1, 2, 3, 4, 5, 6, 7]).toSet();
    final accent = AppTheme.accentPrimary;

    return AnalyticsScaffold(
      title: 'Task review',
      actions: [
        IconButton(
          key: const ValueKey('open-tasks-hub'),
          tooltip: 'Open Tasks',
          icon: Icon(Icons.checklist_rounded, color: AppTheme.inkForeground),
          onPressed: () => context.push('/tasks'),
        ),
      ],
      body: tasks.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(tasksHubProvider),
            child: const Text('Couldn’t load tasks. Try again'),
          ),
        ),
        data: (state) {
          final review = TaskAnalytics.fromState(state);
          final scheduledDone =
              review.scheduledToday.where((t) => t.isCompleted).length;
          final scheduledTotal = review.scheduledToday.length;
          final bonusDone = (review.completedToday.length - scheduledDone)
              .clamp(0, 999);
          final tasksById = {for (final t in state.tasks) t.id: t};
          final accents = analyticsProjectAccents(state.projects);
          final focus = FocusAnalytics.fromLogs(timeLogs, dayStart);
          final scheduledFocusSecs = review.scheduledToday.fold<int>(
            0,
            (sum, t) => sum + focus.secondsForTask(t.id, tasksById: tasksById),
          );
          final chartValues =
              TaskAnalytics.completedByDayWindow(state, _days);
          final avgPerDay = chartValues.isEmpty
              ? 0.0
              : chartValues.fold<int>(0, (a, b) => a + b) / chartValues.length;
          final last7 = review.completedLastSevenDays;
          final prior7 = review.priorSevenDayCompleted;
          final deltaPct = prior7 > 0
              ? (((last7 - prior7) / prior7) * 100).round()
              : null;
          final onTime = review.onTimeRate30d;

          final insightText = review.overdue.isNotEmpty
              ? '${review.overdue.length} overdue · clear oldest first to restore pace'
              : deltaPct != null && deltaPct != 0
                  ? '${deltaPct > 0 ? '+' : ''}$deltaPct% completions vs prior 7d'
                  : scheduledTotal > 0 && scheduledDone == scheduledTotal
                      ? 'Today’s planned tasks are complete'
                      : '$last7 completed in the last 7 study days';

          final showToday =
              _filter == _TaskFilter.all || _filter == _TaskFilter.today;
          final showDone =
              (_filter == _TaskFilter.all || _filter == _TaskFilter.done) &&
                  review.completedToday.isNotEmpty;
          final showOverdue =
              (_filter == _TaskFilter.all || _filter == _TaskFilter.overdue) &&
                  review.overdue.isNotEmpty;

          return ListView(
            key: const PageStorageKey('task-review-overview'),
            padding: EdgeInsets.fromLTRB(
              18,
              8,
              18,
              MediaQuery.paddingOf(context).bottom + 36,
            ),
            children: [
              const AnalyticsModeSwitcher(active: AnalyticsMode.tasks),
              const SizedBox(height: 16),

              // ── Today Overview Hero ───────────────────────────────────
              AnalyticsSurface(
                featured: true,
                accent: accent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale = MediaQuery.textScalerOf(context)
                            .scale(1)
                            .clamp(1.0, 2.0);
                        final ringSize = 110.0 + 36.0 * (textScale - 1.0);
                        final progress = scheduledTotal == 0
                            ? 0.0
                            : scheduledDone / scheduledTotal;
                        final bonusArc = scheduledTotal == 0
                            ? (bonusDone > 0 ? 1.0 : 0.0)
                            : ((scheduledDone + bonusDone) / scheduledTotal)
                                .clamp(0.0, 1.0);

                        final ring = AnalyticsRadialRing(
                          size: ringSize,
                          strokeWidth: 9.5,
                          progress: progress,
                          secondaryProgress: bonusDone > 0 ? bonusArc : 0,
                          color: accent,
                          secondaryColor: accent.withValues(alpha: 0.34),
                          center: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  scheduledTotal == 0
                                      ? (bonusDone > 0 ? '+$bonusDone' : '—')
                                      : '${(progress * 100).round()}%',
                                  style: AppTypography.metricValue(
                                    fontSize: 22,
                                  ).copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                Text(
                                  scheduledTotal == 0 ? 'no plan' : 'planned',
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
                              scheduledTotal == 0
                                  ? 'No tasks scheduled today'
                                  : '$scheduledDone of $scheduledTotal done',
                              style: AppTypography.sectionHeading(fontSize: 18),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _CountChip(
                                  label:
                                      '${scheduledTotal - scheduledDone} left',
                                  icon: Icons.schedule_rounded,
                                  color: accent,
                                ),
                                if (bonusDone > 0)
                                  _CountChip(
                                    label: '+$bonusDone bonus',
                                    icon: Icons.add_task_rounded,
                                    color: const Color(0xFF059669),
                                  ),
                                if (review.overdue.isNotEmpty)
                                  _CountChip(
                                    label: '${review.overdue.length} overdue',
                                    icon: Icons.flag_outlined,
                                    color: TasksTheme.priorityP1,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            AnalyticsInsightStrip(
                              text: insightText,
                              accent: review.overdue.isNotEmpty
                                  ? TasksTheme.priorityP1
                                  : accent,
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
                            value: '${review.completedToday.length}',
                            label: 'Done today',
                          ),
                          AnalyticsKpiTile(
                            value: scheduledFocusSecs > 0
                                ? FocusAnalytics.formatDuration(
                                    scheduledFocusSecs)
                                : '0m',
                            label: 'Task focus',
                          ),
                          AnalyticsKpiTile(
                            value: onTime == null
                                ? '—'
                                : '${(onTime * 100).round()}%',
                            label: 'On-time 30d',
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
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ── Completion Activity Chart ─────────────────────────────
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
                          'Recent activity',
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
                        if (review.completedWithoutDate > 0)
                          Tooltip(
                            message:
                                '${review.completedWithoutDate} completed tasks have no date recorded',
                            child: Icon(
                              Icons.info_outline_rounded,
                              size: 16,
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
                      thresholdValue: avgPerDay > 0 ? avgPerDay : null,
                      thresholdLabel: avgPerDay > 0
                          ? 'avg ${avgPerDay.toStringAsFixed(1)}/d'
                          : null,
                      restDayWeekdays: [
                        for (var d = 1; d <= 7; d++)
                          if (!preferredDays.contains(d)) d,
                      ],
                      valueFormatter: (v) => '$v completed',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // ── Filter Rail ───────────────────────────────────────────
              AnalyticsRangeRail<_TaskFilter>(
                options: [
                  (value: _TaskFilter.all, label: 'All'),
                  (
                    value: _TaskFilter.today,
                    label: 'Today ${review.scheduledToday.length}'
                  ),
                  (
                    value: _TaskFilter.done,
                    label: 'Done ${review.completedToday.length}'
                  ),
                  if (review.overdue.isNotEmpty)
                    (
                      value: _TaskFilter.overdue,
                      label: 'Late ${review.overdue.length}'
                    ),
                ],
                selected: _filter == _TaskFilter.overdue &&
                        review.overdue.isEmpty
                    ? _TaskFilter.all
                    : _filter,
                onChanged: (f) => setState(() => _filter = f),
                accent: accent,
              ),

              if (showToday) ...[
                const SizedBox(height: 18),
                Text(
                  'Scheduled today',
                  style: AppTypography.sectionHeading(fontSize: 18),
                ),
                const SizedBox(height: 10),
                if (review.scheduledToday.isEmpty)
                  AnalyticsSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nothing scheduled for this study day.',
                          style: TasksTheme.bodyMedium,
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () => context.push('/tasks'),
                          child: const Text('Open Tasks'),
                        ),
                      ],
                    ),
                  )
                else
                  _TaskListCard(
                    tasks: review.scheduledToday,
                    state: state,
                    accents: accents,
                    focus: focus,
                    tasksById: tasksById,
                    review: review,
                  ),
              ],

              if (showDone) ...[
                const SizedBox(height: 20),
                Text(
                  'Completed today',
                  style: AppTypography.sectionHeading(fontSize: 18),
                ),
                const SizedBox(height: 10),
                _TaskListCard(
                  tasks: review.completedToday,
                  state: state,
                  accents: accents,
                  focus: focus,
                  tasksById: tasksById,
                  review: review,
                ),
              ],

              if (showOverdue) ...[
                const SizedBox(height: 20),
                Text(
                  'Overdue',
                  style: AppTypography.sectionHeading(fontSize: 18),
                ),
                const SizedBox(height: 10),
                _TaskListCard(
                  tasks: review.overdue,
                  state: state,
                  accents: accents,
                  focus: focus,
                  tasksById: tasksById,
                  review: review,
                  showOverdueDays: true,
                ),
              ],

              const SizedBox(height: 20),

              // ── Task Consistency Matrix ───────────────────────────────
              NeetConsistencyMatrix(
                title: 'Task consistency',
                dailyTasks: review.dailyCompletedMap,
                initialMetric: ConsistencyMetric.tasks,
                dayStartHour: dayStart,
                accentColor: accent,
                weeksCount: 14,
                preferredStudyDays: preferredDays,
                isSelfStudyEdition: true,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TaskListCard extends StatelessWidget {
  final List<TaskItem> tasks;
  final TasksHubState state;
  final Map<String, Color> accents;
  final FocusAnalytics focus;
  final Map<String, TaskItem> tasksById;
  final TaskAnalytics review;
  final bool showOverdueDays;

  const _TaskListCard({
    required this.tasks,
    required this.state,
    required this.accents,
    required this.focus,
    required this.tasksById,
    required this.review,
    this.showOverdueDays = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnalyticsSurface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < tasks.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: AppTheme.inkForeground.withValues(alpha: 0.06),
              ),
            _TaskRow(
              task: tasks[i],
              state: state,
              accent: tasks[i].projectId == null
                  ? AppTheme.accentPrimary
                  : (accents[tasks[i].projectId!] ?? AppTheme.accentPrimary),
              focusSeconds:
                  focus.secondsForTask(tasks[i].id, tasksById: tasksById),
              overdueDays:
                  showOverdueDays ? review.overdueDaysFor(tasks[i]) : 0,
            ),
          ],
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  const _CountChip({
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppTheme.current.isDark ? 0.20 : 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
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

class _TaskRow extends StatelessWidget {
  final TaskItem task;
  final TasksHubState state;
  final Color accent;
  final int focusSeconds;
  final int overdueDays;

  const _TaskRow({
    required this.task,
    required this.state,
    required this.accent,
    this.focusSeconds = 0,
    this.overdueDays = 0,
  });

  @override
  Widget build(BuildContext context) {
    final project =
        task.projectId == null ? null : state.projectById(task.projectId!);
    final rowColor = project == null ? TasksTheme.textSecondary : accent;
    final association = task.projectId == null
        ? 'Standalone task'
        : project == null
            ? 'Project unavailable'
            : '${project.displayName}${project.isArchived ? ' · Archived' : ''}';
    final isDark = AppTheme.current.isDark;
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final stackBadges = textScale > 1.3;
    final badges = <Widget>[
      if (overdueDays > 0)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: TasksTheme.priorityP1
                .withValues(alpha: isDark ? 0.22 : 0.12),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            '${overdueDays}d late',
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: TasksTheme.priorityP1,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      if (focusSeconds > 0)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: rowColor.withValues(alpha: isDark ? 0.18 : 0.10),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            FocusAnalytics.formatDuration(focusSeconds),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: rowColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
    ];

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => AnalyticsNavigation.openTaskDetails(context, task.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: rowColor.withValues(alpha: isDark ? 0.20 : 0.11),
                borderRadius: BorderRadius.circular(11),
              ),
              child: !task.isCompleted && project?.subjectId?.isNotEmpty == true
                  ? Center(
                      child: SubjectSketchIcon(
                        subjectId: project!.subjectId!,
                        size: 21,
                        color: rowColor,
                      ),
                    )
                  : Icon(
                      task.isCompleted
                          ? Icons.check_rounded
                          : project == null
                              ? Icons.person_outline_rounded
                              : Icons.folder_outlined,
                      size: 19,
                      color: rowColor,
                    ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: TasksTheme.bodyMedium.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    association,
                    style: TasksTheme.bodySmall,
                  ),
                  if (stackBadges && badges.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 4, children: badges),
                  ],
                ],
              ),
            ),
            if (!stackBadges && badges.isNotEmpty) ...[
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < badges.length; i++) ...[
                    if (i > 0) const SizedBox(height: 4),
                    badges[i],
                  ],
                ],
              ),
            ],
            const SizedBox(width: 2),
            Icon(Icons.chevron_right_rounded,
                size: 18, color: AppTheme.mutedText),
          ],
        ),
      ),
    );
  }
}
