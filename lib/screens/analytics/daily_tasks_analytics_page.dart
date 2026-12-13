import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/focus_analytics.dart';
import '../../models/task_analytics.dart';
import '../../models/task_item.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../services/metrics_service.dart';
import '../../widgets/analytics/review_activity_chart.dart';
import '../../widgets/curriculum/subject_sketch_icon.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import 'analytics_navigation.dart';

/// A review of the same tasks displayed in the Tasks Hub.
class DailyTasksAnalyticsPage extends ConsumerWidget {
  const DailyTasksAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final tasks = ref.watch(tasksHubProvider);
    final timeLogs = ref.watch(timeLogsProvider);
    final dayStart = ref.watch(appStateProvider).valueOrNull?.dayStartHour ?? 5;
    return Scaffold(
      backgroundColor: TasksTheme.background,
      appBar: AppBar(
        backgroundColor: TasksTheme.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Task review', style: AppTypography.pageTitle()),
        actions: [
          TextButton(
              onPressed: () => context.push('/tasks'),
              child: const Text('Tasks'))
        ],
      ),
      body: tasks.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
            child: TextButton(
          onPressed: () => ref.invalidate(tasksHubProvider),
          child: const Text('Couldn’t load tasks. Try again'),
        )),
        data: (state) {
          final review = TaskAnalytics.fromState(state);
          final scheduledDone =
              review.scheduledToday.where((t) => t.isCompleted).length;
          final tasksById = {for (final t in state.tasks) t.id: t};
          final focus = FocusAnalytics.fromLogs(timeLogs, dayStart);
          return ListView(
            key: const PageStorageKey('task-review-overview'),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            children: [
              _TodayOverview(
                total: review.scheduledToday.length,
                done: scheduledDone,
                overdue: review.overdue.length,
                completedToday: review.completedToday.length,
              ),
              const SizedBox(height: 16),
              _Surface(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Row(children: [
                      Expanded(
                          child: Text('Recent activity',
                              style: AppTypography.sectionHeading())),
                      Icon(Icons.bar_chart_rounded, color: TasksTheme.accent),
                    ]),
                    const SizedBox(height: 6),
                    Text(
                        '${review.completedByDay.fold<int>(0, (a, b) => a + b)} completed in the last 7 study days',
                        style: TasksTheme.bodySmall),
                    const SizedBox(height: 18),
                    ReviewActivityChart(
                        counts: review.completedByDay,
                        today:
                            MetricsService.studyDayStart(state.dayStartHour)),
                    if (state.archivedProjects.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text('Activity includes archived projects.',
                          style: TasksTheme.bodySmall),
                    ],
                    if (review.completedWithoutDate > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                          '${review.completedWithoutDate} completed tasks have no completion date and are excluded from activity.',
                          style: TasksTheme.bodySmall),
                    ],
                  ])),
              const SizedBox(height: 24),
              Text('Scheduled today', style: AppTypography.sectionHeading()),
              const SizedBox(height: 12),
              if (review.scheduledToday.isEmpty)
                _Surface(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Nothing scheduled for this study day.',
                          style: TasksTheme.bodyMedium),
                      const SizedBox(height: 10),
                      TextButton(
                          onPressed: () => context.push('/tasks'),
                          child: const Text('Open Tasks')),
                    ]))
              else
                _Surface(
                    child: Column(children: [
                  for (final task in review.scheduledToday)
                    _TaskRow(
                      task: task,
                      state: state,
                      focusSeconds:
                          focus.secondsForTask(task.id, tasksById: tasksById),
                      focusSessions: focus.sessionCountForTask(task.id,
                          tasksById: tasksById),
                    )
                ])),
              if (review.completedToday.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Completed today', style: AppTypography.sectionHeading()),
                const SizedBox(height: 12),
                _Surface(
                    child: Column(children: [
                  for (final task in review.completedToday)
                    _TaskRow(
                      task: task,
                      state: state,
                      focusSeconds:
                          focus.secondsForTask(task.id, tasksById: tasksById),
                      focusSessions: focus.sessionCountForTask(task.id,
                          tasksById: tasksById),
                    )
                ])),
              ],
              if (review.overdue.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Overdue', style: AppTypography.sectionHeading()),
                const SizedBox(height: 12),
                _Surface(
                    child: Column(children: [
                  for (final task in review.overdue)
                    _TaskRow(
                      task: task,
                      state: state,
                      focusSeconds:
                          focus.secondsForTask(task.id, tasksById: tasksById),
                      focusSessions: focus.sessionCountForTask(task.id,
                          tasksById: tasksById),
                    )
                ])),
              ],
              const SizedBox(height: 20),
              OutlinedButton.icon(
                  onPressed: () => context.push('/analytics/focus-analytics'),
                  icon: const Icon(Icons.timer_outlined),
                  label: const Text('Focus review')),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                  onPressed: () => context.push('/analytics/plan-insights'),
                  icon: const Icon(Icons.folder_outlined),
                  label: const Text('Open project review')),
            ],
          );
        },
      ),
    );
  }
}

class _Surface extends StatelessWidget {
  final Widget child;
  const _Surface({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: TasksTheme.surface,
            borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
            border: Border.all(color: TasksTheme.border),
            boxShadow: TasksTheme.cardShadow),
        child: Material(color: Colors.transparent, child: child),
      );
}

class _TodayOverview extends StatelessWidget {
  final int total;
  final int done;
  final int overdue;
  final int completedToday;
  const _TodayOverview(
      {required this.total,
      required this.done,
      required this.overdue,
      required this.completedToday});

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : done / total;
    return _Surface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('TODAY’S OVERVIEW',
              style:
                  TasksTheme.sectionLabel.copyWith(color: TasksTheme.accent)),
          const SizedBox(height: 5),
          Text('A little progress, every day',
              style: AppTypography.sectionHeading()),
        ])),
        Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: TasksTheme.accentLight,
                borderRadius: BorderRadius.circular(14)),
            child:
                Icon(Icons.today_rounded, color: TasksTheme.accent, size: 20)),
      ]),
      const SizedBox(height: 22),
      LayoutBuilder(builder: (context, constraints) {
        final textScale =
            MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
        final ringSize = 112.0 + 48.0 * (textScale - 1);
        final ring = SizedBox(
            width: ringSize,
            height: ringSize,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                  child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 9,
                      strokeCap: StrokeCap.round,
                      backgroundColor: TasksTheme.accentLight,
                      color: TasksTheme.accent)),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text(total == 0 ? '—' : '${(progress * 100).round()}%',
                    style: AppTypography.metricValue(fontSize: 26)),
                Text(total == 0 ? 'No plan' : 'complete',
                    style: TasksTheme.bodySmall.copyWith(fontSize: 11)),
              ]),
            ]));
        final details =
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$done of $total scheduled tasks complete',
              style:
                  TasksTheme.bodyMedium.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 8, children: [
            _CountPill(
                label: '${total - done} remaining',
                icon: Icons.schedule_rounded,
                color: TasksTheme.accent),
            _CountPill(
                label: '$overdue overdue',
                icon: Icons.flag_outlined,
                color: overdue > 0
                    ? TasksTheme.priorityP1
                    : TasksTheme.textSecondary),
          ]),
        ]);
        return constraints.maxWidth < 310 || textScale > 1.3
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [ring, const SizedBox(height: 16), details])
            : Row(children: [
                ring,
                const SizedBox(width: 20),
                Expanded(child: details)
              ]);
      }),
      const SizedBox(height: 18),
      Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
              color: TasksTheme.accent.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(13)),
          child: Text(
              '$completedToday completed today · includes work scheduled on other days',
              style: TasksTheme.bodySmall)),
    ]));
  }
}

class _CountPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  const _CountPill(
      {required this.label, required this.icon, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
            color: color.withValues(alpha: .09),
            borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
              child: Text(label,
                  style: TasksTheme.bodySmall
                      .copyWith(color: color, fontWeight: FontWeight.w700)))
        ]),
      );
}

class _TaskRow extends StatelessWidget {
  final TaskItem task;
  final TasksHubState state;
  final int focusSeconds;
  final int focusSessions;
  const _TaskRow({
    required this.task,
    required this.state,
    this.focusSeconds = 0,
    this.focusSessions = 0,
  });
  @override
  Widget build(BuildContext context) {
    final project =
        task.projectId == null ? null : state.projectById(task.projectId!);
    final hex = project?.colorHex.replaceAll('#', '') ?? '';
    final parsed = hex.length == 6 ? int.tryParse('FF$hex', radix: 16) : null;
    final projectColor = parsed == null ? TasksTheme.accent : Color(parsed);
    final association = task.projectId == null
        ? 'Standalone task'
        : project == null
            ? 'Project unavailable'
            : '${project.displayName}${project.isArchived ? ' · Archived' : ''}';
    final focusSuffix = focusSessions > 0
        ? ' · ${FocusAnalytics.formatDuration(focusSeconds)} ($focusSessions ${focusSessions == 1 ? 'session' : 'sessions'})'
        : '';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
            color: (project == null ? TasksTheme.textSecondary : projectColor)
                .withValues(alpha: .10),
            borderRadius: BorderRadius.circular(12)),
        child: !task.isCompleted && project?.subjectId?.isNotEmpty == true
            ? Center(
                child: SubjectSketchIcon(
                    subjectId: project!.subjectId!,
                    size: 22,
                    color: projectColor))
            : Icon(
                task.isCompleted
                    ? Icons.check_rounded
                    : project == null
                        ? Icons.person_outline_rounded
                        : Icons.folder_outlined,
                size: 20,
                color:
                    project == null ? TasksTheme.textSecondary : projectColor),
      ),
      title: Text(task.title, style: TasksTheme.bodyMedium),
      subtitle: Text('$association$focusSuffix', style: TasksTheme.bodySmall),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => AnalyticsNavigation.openTaskDetails(context, task.id),
    );
  }
}
