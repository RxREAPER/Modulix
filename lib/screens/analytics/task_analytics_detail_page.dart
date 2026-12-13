import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/focus_analytics.dart';
import '../../models/task_item.dart';
import '../../models/task_project.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/curriculum/subject_sketch_icon.dart';
import '../../widgets/timer/task_timer_launcher.dart';
import 'analytics_navigation.dart';

/// Task-level analytics and session history page reachable from Progress,
/// Tasks review, Project insights, and linked Focus sessions.
class TaskAnalyticsDetailPage extends ConsumerWidget {
  final String taskId;

  const TaskAnalyticsDetailPage({super.key, required this.taskId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final hubAsync = ref.watch(tasksHubProvider);
    final timeLogs = ref.watch(timeLogsProvider);
    final focusReady = ref.watch(focusLogsReadyProvider);
    final dayStart = ref.watch(appStateProvider).valueOrNull?.dayStartHour ?? 5;

    return Scaffold(
      backgroundColor: TasksTheme.background,
      appBar: AppBar(
        backgroundColor: TasksTheme.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Task details', style: AppTypography.pageTitle()),
      ),
      body: hubAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(tasksHubProvider),
            child: const Text('Couldn’t load task details. Try again'),
          ),
        ),
        data: (state) {
          final task =
              state.tasks.where((t) => t.id == taskId).firstOrNull;
          final tasksById = {for (final t in state.tasks) t.id: t};
          final focus = FocusAnalytics.fromLogs(timeLogs, dayStart);
          final linkedLogs =
              focus.logsForTask(taskId, tasksById: tasksById);
          final focusSeconds =
              linkedLogs.fold<int>(0, (sum, log) => sum + log.durationSecs);

          if (task == null) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              children: [
                _DetailSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Task unavailable',
                          style: AppTypography.sectionHeading()),
                      const SizedBox(height: 8),
                      Text(
                        'This task may have been deleted or removed.',
                        style: TasksTheme.bodySmall,
                      ),
                      if (linkedLogs.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          '${FocusAnalytics.formatDuration(focusSeconds)} recorded across ${linkedLogs.length} ${linkedLogs.length == 1 ? 'session' : 'sessions'}.',
                          style: TasksTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => AnalyticsNavigation.openFocusHistory(
                              context,
                              taskId: taskId),
                          icon: const Icon(Icons.history_rounded),
                          label: const Text('View linked sessions'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          }

          final project = task.projectId == null
              ? null
              : state.projectById(task.projectId!);
          final status = _statusLabel(task, state.dayStartHour);
          final isOverdue = task.isOverdue(state.dayStartHour);
          final recentLogs = linkedLogs.take(5).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            children: [
              _DetailSurface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StatusBadge(
                      label: status,
                      color: isOverdue
                          ? TasksTheme.priorityP1
                          : TasksTheme.accent,
                    ),
                    const SizedBox(height: 12),
                    Text(task.title,
                        style: AppTypography.sectionHeading(fontSize: 22)),
                    const SizedBox(height: 14),
                    _ProjectAssociationRow(task: task, project: project),
                    if (task.dueDate != null || task.isCompleted) ...[
                      const SizedBox(height: 16),
                      Divider(color: TasksTheme.divider),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 24,
                        runSpacing: 12,
                        children: [
                          if (task.dueDate != null)
                            _InfoField(
                              label: 'Scheduled date',
                              value: DateFormat('EEE, d MMM yyyy')
                                  .format(task.dueDate!),
                            ),
                          if (task.isCompleted)
                            _InfoField(
                              label: 'Completed',
                              value: task.completedAt != null
                                  ? DateFormat('EEE, d MMM yyyy, h:mm a')
                                      .format(task.completedAt!)
                                  : 'Date not recorded',
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _DetailSurface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Recorded focus',
                              style: AppTypography.sectionHeading()),
                        ),
                        Icon(Icons.timer_outlined, color: TasksTheme.accent),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (focusReady.hasError)
                      Text('Focus sessions are temporarily unavailable.',
                          style: TasksTheme.bodySmall)
                    else ...[
                      InkWell(
                        onTap: linkedLogs.isEmpty
                            ? null
                            : () => AnalyticsNavigation.openFocusHistory(
                                  context,
                                  taskId: task.id,
                                ),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: TasksTheme.accent.withValues(alpha: .08),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Wrap(
                                  spacing: 28,
                                  runSpacing: 12,
                                  children: [
                                    _MetricItem(
                                      value: focusReady.isLoading &&
                                              timeLogs.isEmpty
                                          ? '—'
                                          : FocusAnalytics.formatDuration(
                                              focusSeconds),
                                      label: 'Focus time',
                                    ),
                                    _MetricItem(
                                      value: focusReady.isLoading &&
                                              timeLogs.isEmpty
                                          ? '—'
                                          : '${linkedLogs.length}',
                                      label: linkedLogs.length == 1
                                          ? 'Session'
                                          : 'Sessions',
                                    ),
                                  ],
                                ),
                              ),
                              if (linkedLogs.isNotEmpty)
                                Icon(Icons.chevron_right_rounded,
                                    color: TasksTheme.accent),
                            ],
                          ),
                        ),
                      ),
                      if (recentLogs.isEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          task.moduleId != null && task.projectId != null
                              ? 'No sessions directly linked to this task ID yet. Older video sessions are tracked at the project level.'
                              : 'No focus sessions recorded for this task yet.',
                          style: TasksTheme.bodySmall,
                        ),
                      ] else ...[
                        const SizedBox(height: 16),
                        Text('Recent linked sessions',
                            style: TasksTheme.sectionLabel),
                        const SizedBox(height: 8),
                        for (final log in recentLogs)
                          InkWell(
                            onTap: () => AnalyticsNavigation.openFocusHistory(
                              context,
                              taskId: task.id,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  Icon(Icons.timer_outlined,
                                      size: 18, color: TasksTheme.accent),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      DateFormat('EEE, d MMM · h:mm a')
                                          .format(log.timestamp),
                                      style: TasksTheme.bodySmall.copyWith(
                                          color: TasksTheme.textPrimary),
                                    ),
                                  ),
                                  Text(
                                    FocusAnalytics.formatDuration(
                                        log.durationSecs),
                                    style: TasksTheme.bodySmall.copyWith(
                                      color: TasksTheme.accent,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (linkedLogs.length > recentLogs.length) ...[
                          const SizedBox(height: 4),
                          TextButton.icon(
                            onPressed: () =>
                                AnalyticsNavigation.openFocusHistory(context,
                                    taskId: task.id),
                            icon: const Icon(Icons.history_rounded, size: 18),
                            label: Text(
                                'View all ${linkedLogs.length} sessions'),
                          ),
                        ],
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (!task.isCompleted)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accentPrimary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(TasksTheme.radiusButton),
                    ),
                  ),
                  onPressed: () =>
                      TaskTimerLauncher.prepare(context, ref, task),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Start focus on this task'),
                ),
              if (project != null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => AnalyticsNavigation.openProjectInsights(
                      context, project.id),
                  icon: const Icon(Icons.insights_rounded, size: 18),
                  label: Text('Open ${project.displayName} insights'),
                ),
                if (!project.isArchived && GoRouter.maybeOf(context) != null) ...[
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => AnalyticsNavigation.openProjectWorkspace(
                        context, project.id),
                    child: const Text('Open project workspace'),
                  ),
                ],
              ] else if (GoRouter.maybeOf(context) != null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => context.push(
                      task.isCompleted ? '/tasks/completed' : '/tasks'),
                  icon: const Icon(Icons.checklist_rounded, size: 18),
                  label: Text(
                      task.isCompleted ? 'Open Completed log' : 'Open Tasks'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  String _statusLabel(TaskItem task, int dayStartHour) {
    if (task.isCompleted) return 'Completed';
    if (task.isOverdue(dayStartHour)) return 'Overdue';
    if (task.isDueToday(dayStartHour)) return 'Due today';
    if (task.isDueTomorrow(dayStartHour)) return 'Due tomorrow';
    if (task.dueDate != null) return 'Scheduled';
    return 'Unscheduled';
  }
}

class _ProjectAssociationRow extends StatelessWidget {
  final TaskItem task;
  final TaskProject? project;
  const _ProjectAssociationRow({required this.task, required this.project});

  @override
  Widget build(BuildContext context) {
    if (task.projectId == null) {
      return Text('Standalone task', style: TasksTheme.bodySmall);
    }
    if (project == null) {
      return Text('Project unavailable', style: TasksTheme.bodySmall);
    }
    final hex = project!.colorHex.replaceAll('#', '');
    final parsed = hex.length == 6 ? int.tryParse('FF$hex', radix: 16) : null;
    final color = parsed == null ? TasksTheme.accent : Color(parsed);
    return InkWell(
      onTap: () => AnalyticsNavigation.openProjectInsights(context, project!.id),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            if (project!.subjectId?.isNotEmpty == true)
              SubjectSketchIcon(
                subjectId: project!.subjectId!,
                size: 20,
                color: color,
              )
            else
              Icon(Icons.folder_outlined, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${project!.displayName}${project!.isArchived ? ' · Archived' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TasksTheme.bodySmall.copyWith(
                  color: TasksTheme.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: color),
          ],
        ),
      ),
    );
  }
}

class _DetailSurface extends StatelessWidget {
  final Widget child;
  const _DetailSurface({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: TasksTheme.surface,
          borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
          border: Border.all(color: TasksTheme.border),
          boxShadow: TasksTheme.cardShadow,
        ),
        child: Material(color: Colors.transparent, child: child),
      );
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: AppTypography.cardSubtitle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}

class _InfoField extends StatelessWidget {
  final String label;
  final String value;
  const _InfoField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: TasksTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            value,
            style: TasksTheme.bodyMedium.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      );
}

class _MetricItem extends StatelessWidget {
  final String value;
  final String label;
  const _MetricItem({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: AppTypography.metricValue(fontSize: 22)),
          const SizedBox(height: 2),
          Text(label, style: TasksTheme.bodySmall),
        ],
      );
}
