import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/task_analytics.dart';
import '../../models/task_item.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';

/// A review of the same tasks displayed in the Tasks Hub.
class DailyTasksAnalyticsPage extends ConsumerWidget {
  const DailyTasksAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final tasks = ref.watch(tasksHubProvider);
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
          return ListView(
            key: const PageStorageKey('task-review-overview'),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            children: [
              _Surface(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('At a glance', style: AppTypography.sectionHeading()),
                    const SizedBox(height: 18),
                    Wrap(spacing: 26, runSpacing: 16, children: [
                      _Metric(
                          '${review.scheduledToday.length}', 'Scheduled today'),
                      _Metric('${review.scheduledToday.length - scheduledDone}',
                          'Still to do'),
                      _Metric('${review.overdue.length}', 'Overdue'),
                      _Metric(
                          '${review.completedToday.length}', 'Completed today'),
                    ]),
                    const SizedBox(height: 18),
                    Text(
                        '$scheduledDone of ${review.scheduledToday.length} scheduled tasks complete',
                        style: TasksTheme.bodySmall),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: review.scheduledToday.isEmpty
                          ? 0
                          : scheduledDone / review.scheduledToday.length,
                      borderRadius: BorderRadius.circular(8),
                      backgroundColor: TasksTheme.divider,
                      color: TasksTheme.accent,
                    ),
                  ])),
              const SizedBox(height: 16),
              _Surface(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Recent activity',
                        style: AppTypography.sectionHeading()),
                    const SizedBox(height: 8),
                    Text(
                        '${review.completedByDay.fold<int>(0, (a, b) => a + b)} completed in the last 7 study days',
                        style: TasksTheme.bodySmall),
                    const SizedBox(height: 16),
                    Row(children: [
                      for (var i = 0; i < review.completedByDay.length; i++)
                        Expanded(
                            child: Column(children: [
                          Text('${review.completedByDay[i]}',
                              style: AppTypography.cardMeta()),
                          const SizedBox(height: 6),
                          Container(
                              height: 5,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                  color: review.completedByDay[i] == 0
                                      ? TasksTheme.divider
                                      : TasksTheme.accent,
                                  borderRadius: BorderRadius.circular(4))),
                          const SizedBox(height: 6),
                          Text(i == 6 ? 'Today' : '${6 - i}d',
                              style: TasksTheme.bodySmall),
                        ]))
                    ]),
                    if (state.archivedProjects.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('Activity includes archived projects.',
                          style: TasksTheme.bodySmall)
                    ],
                    if (review.completedWithoutDate > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                          '${review.completedWithoutDate} completed tasks have no completion date and are excluded from activity.',
                          style: TasksTheme.bodySmall)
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
                    _TaskRow(task: task, state: state)
                ])),
              if (review.completedToday.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Completed today', style: AppTypography.sectionHeading()),
                const SizedBox(height: 12),
                _Surface(
                    child: Column(children: [
                  for (final task in review.completedToday)
                    _TaskRow(task: task, state: state)
                ])),
              ],
              if (review.overdue.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Overdue', style: AppTypography.sectionHeading()),
                const SizedBox(height: 12),
                _Surface(
                    child: Column(children: [
                  for (final task in review.overdue)
                    _TaskRow(task: task, state: state)
                ])),
              ],
              const SizedBox(height: 20),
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

class _Metric extends StatelessWidget {
  final String value;
  final String label;
  const _Metric(this.value, this.label);
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: AppTypography.sectionHeading()),
        const SizedBox(height: 3),
        Text(label, style: TasksTheme.bodySmall),
      ]);
}

class _TaskRow extends StatelessWidget {
  final TaskItem task;
  final TasksHubState state;
  const _TaskRow({required this.task, required this.state});
  @override
  Widget build(BuildContext context) {
    final project =
        task.projectId == null ? null : state.projectById(task.projectId!);
    final association = task.projectId == null
        ? 'Standalone task'
        : project == null
            ? 'Project unavailable'
            : '${project.displayName}${project.isArchived ? ' · Archived' : ''}';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
          task.isCompleted
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          color:
              task.isCompleted ? TasksTheme.accent : TasksTheme.textSecondary),
      title: Text(task.title, style: TasksTheme.bodyMedium),
      subtitle: Text(association, style: TasksTheme.bodySmall),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => context.push(project != null && !project.isArchived
          ? '/tasks/project/${Uri.encodeComponent(project.id)}'
          : task.isCompleted
              ? '/tasks/completed'
              : '/tasks/today'),
    );
  }
}
