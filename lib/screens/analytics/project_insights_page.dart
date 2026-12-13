import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../models/focus_analytics.dart';
import '../../models/project_analytics.dart';
import '../../models/task_item.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/curriculum/subject_sketch_icon.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/timer/task_timer_launcher.dart';
import 'analytics_navigation.dart';

/// Dedicated Project Insights page reachable from Progress, Projects review,
/// Task details, and linked Focus sessions.
class ProjectInsightsPage extends ConsumerStatefulWidget {
  final String projectId;

  const ProjectInsightsPage({super.key, required this.projectId});

  @override
  ConsumerState<ProjectInsightsPage> createState() =>
      _ProjectInsightsPageState();
}

class _ProjectInsightsPageState extends ConsumerState<ProjectInsightsPage> {
  bool _archivePending = false;

  Future<void> _toggleArchive(ProjectReview review) async {
    if (_archivePending) return;
    setState(() => _archivePending = true);
    try {
      await ref
          .read(tasksHubProvider.notifier)
          .toggleArchiveProject(review.project.id);
      if (mounted) Navigator.of(context).maybePop();
    } catch (_) {
      if (mounted) {
        ModulixToast.showError(
          context,
          message: 'Couldn’t update project. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _archivePending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appThemeDataProvider);
    final hubAsync = ref.watch(tasksHubProvider);
    final sqlFocusStats = ref.watch(projectFocusStatsProvider);
    final sqlFocusTotals = ref.watch(projectFocusTotalsProvider);
    final timeLogs = ref.watch(timeLogsProvider);
    final focusReady = ref.watch(focusLogsReadyProvider);
    final dayStart = ref.watch(appStateProvider).valueOrNull?.dayStartHour ?? 5;

    return Scaffold(
      backgroundColor: TasksTheme.background,
      appBar: AppBar(
        backgroundColor: TasksTheme.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Project insights', style: AppTypography.pageTitle()),
        actions: [
          if (GoRouter.maybeOf(context) != null)
            TextButton(
              onPressed: () => AnalyticsNavigation.openProjectWorkspace(
                  context, widget.projectId),
              child: const Text('Workspace'),
            ),
        ],
      ),
      body: hubAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(tasksHubProvider),
            child: const Text('Couldn’t load project insights. Try again'),
          ),
        ),
        data: (state) {
          final review =
              ProjectAnalytics.reviewForProject(widget.projectId, state);
          final tasksById = {for (final t in state.tasks) t.id: t};
          final focus = FocusAnalytics.fromLogs(timeLogs, dayStart);
          final projectLogs =
              focus.logsForProject(widget.projectId, tasksById: tasksById);
          final logsSeconds =
              projectLogs.fold<int>(0, (sum, log) => sum + log.durationSecs);

          final sqlStatsEntry = sqlFocusStats.asData?.value[widget.projectId];
          final sqlTotalEntry = sqlFocusTotals.asData?.value[widget.projectId];
          final int? focusSeconds = projectLogs.isNotEmpty
              ? logsSeconds
              : (sqlStatsEntry?.seconds ??
                  sqlTotalEntry ??
                  (focusReady.hasValue && !focusReady.hasError ? 0 : null));
          final int? focusSessions = projectLogs.isNotEmpty
              ? projectLogs.length
              : (sqlStatsEntry?.sessions ??
                  (sqlTotalEntry == 0 ||
                          (sqlTotalEntry == null &&
                              focusReady.hasValue &&
                              !focusReady.hasError)
                      ? 0
                      : null));

          if (review == null) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              children: [
                _Surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Project unavailable',
                          style: AppTypography.sectionHeading()),
                      const SizedBox(height: 8),
                      Text(
                        'This project is no longer active in your workspace.',
                        style: TasksTheme.bodySmall,
                      ),
                      if (focusSeconds != null && focusSeconds > 0) ...[
                        const SizedBox(height: 16),
                        Text(
                          '${FocusAnalytics.formatDuration(focusSeconds)} recorded in focus history.',
                          style: TasksTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => AnalyticsNavigation.openFocusHistory(
                              context,
                              projectId: widget.projectId),
                          icon: const Icon(Icons.history_rounded),
                          label: const Text('View project focus history'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          }

          final recentEvents = ProjectAnalytics.recentActivityForProject(
            widget.projectId,
            state,
            focus,
            limit: 6,
          );
          final undatedCompletedCount = review.tasks
              .where((t) => t.isCompleted && t.completedAt == null)
              .length;
          final pendingTasks =
              review.tasks.where((t) => !t.isCompleted).toList();
          final paceExplanation = _paceExplanation(review);

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            children: [
              _Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ProjectIdentity(review: review),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _StatusBadge(
                          label: review.statusLabel,
                          color: review.attentionLevel == 0
                              ? TasksTheme.priorityP1
                              : TasksTheme.accent,
                        ),
                        if (review.project.isArchived)
                          _StatusBadge(
                            label: 'Archived',
                            color: TasksTheme.textSecondary,
                          ),
                      ],
                    ),
                    if (review.project.deadline != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Deadline · ${DateFormat('d MMM yyyy').format(review.project.deadline!)} · ${review.deadlineLabel}',
                        style: TasksTheme.bodySmall,
                      ),
                    ] else if (!review.isComplete) ...[
                      const SizedBox(height: 10),
                      Text('No deadline set', style: TasksTheme.bodySmall),
                    ],
                    if (paceExplanation != null) ...[
                      const SizedBox(height: 6),
                      Text(paceExplanation, style: TasksTheme.bodySmall),
                    ],
                    const SizedBox(height: 18),
                    if (review.total > 0) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: review.progress,
                          minHeight: 7,
                          color: TasksTheme.accent,
                          backgroundColor: TasksTheme.accentLight,
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: TasksTheme.accent.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Wrap(
                        spacing: 24,
                        runSpacing: 12,
                        children: [
                          _Metric(
                            value: '${review.completed}/${review.total}',
                            label: 'Tasks done',
                          ),
                          _Metric(
                            value: '${review.remaining}',
                            label: 'Remaining',
                          ),
                          InkWell(
                            onTap: (focusSeconds ?? 0) > 0
                                ? () => AnalyticsNavigation.openFocusHistory(
                                      context,
                                      projectId: review.project.id,
                                    )
                                : null,
                            borderRadius: BorderRadius.circular(10),
                            child: _Metric(
                              value: focusSeconds == null
                                  ? '—'
                                  : FocusAnalytics.formatDuration(focusSeconds),
                              label: focusSessions == null
                                  ? 'Recorded focus'
                                  : 'Focus · $focusSessions ${focusSessions == 1 ? 'session' : 'sessions'}',
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (focusSeconds == 0 && review.total > 0) ...[
                      const SizedBox(height: 12),
                      Text(
                        'No linked focus sessions yet. Task completion and study time are tracked separately.',
                        style: TasksTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.isComplete
                          ? 'What you finished'
                          : 'Your next step',
                      style: AppTypography.sectionHeading(),
                    ),
                    const SizedBox(height: 10),
                    if (review.total == 0)
                      Text(
                        'Add the first task so this project has a clear starting point.',
                        style: TasksTheme.bodySmall,
                      )
                    else if (review.isComplete) ...[
                      Text(
                        '${review.total == 1 ? 'Your task is' : 'All ${review.total} tasks are'} complete.',
                        style: AppTypography.cardTitle(fontSize: 16),
                      ),
                      if (review.lastCompleted != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Last completed ${DateFormat('d MMM').format(review.lastCompleted!)}',
                          style: TasksTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 10),
                      for (final task in review.tasks.take(5))
                        _TaskLinkRow(
                          task: task,
                          leadingIcon: Icons.check_rounded,
                          leadingColor: TasksTheme.accent,
                        ),
                      if (review.total > 5)
                        Text('+ ${review.total - 5} more in this project',
                            style: TasksTheme.bodySmall),
                    ] else if (review.nextTask != null) ...[
                      _TaskLinkRow(
                        task: review.nextTask!,
                        leadingIcon: review.nextTask!
                                .isOverdue(review.dayStartHour, review.now)
                            ? Icons.flag_outlined
                            : Icons.radio_button_unchecked_rounded,
                        leadingColor: review.nextTask!
                                .isOverdue(review.dayStartHour, review.now)
                            ? TasksTheme.priorityP1
                            : TasksTheme.accent,
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.accentPrimary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(TasksTheme.radiusButton),
                        ),
                      ),
                      onPressed: () {
                        if (review.isComplete) {
                          _toggleArchive(review);
                          return;
                        }
                        if (review.nextTask != null) {
                          TaskTimerLauncher.launch(
                              context, ref, review.nextTask!);
                          return;
                        }
                        AnalyticsNavigation.openProjectWorkspace(
                            context, review.project.id);
                      },
                      child: Text(
                        review.nextTask != null
                            ? 'Focus on next task'
                            : review.isComplete
                                ? (review.project.isArchived
                                    ? 'Restore project'
                                    : 'Archive completed project')
                                : 'Open project',
                      ),
                    ),
                    if (GoRouter.maybeOf(context) != null &&
                        (review.isComplete ||
                            review.nextTask != null ||
                            (review.total == 0 &&
                                review.project.isSelfStudy))) ...[
                      const SizedBox(height: 6),
                      Center(
                        child: TextButton(
                          onPressed: () =>
                              AnalyticsNavigation.openProjectWorkspace(
                                  context, review.project.id),
                          child: const Text('Open project'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Recent activity',
                              style: AppTypography.sectionHeading()),
                        ),
                        if ((focusSeconds ?? 0) > 0)
                          TextButton(
                            onPressed: () =>
                                AnalyticsNavigation.openFocusHistory(context,
                                    projectId: review.project.id),
                            child: const Text('Focus history'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (recentEvents.isEmpty)
                      Text(
                        'No dated completions or focus sessions recorded for this project yet.',
                        style: TasksTheme.bodySmall,
                      )
                    else
                      for (final event in recentEvents)
                        _ActivityRow(event: event),
                    if (undatedCompletedCount > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        '$undatedCompletedCount completed ${undatedCompletedCount == 1 ? 'task has' : 'tasks have'} no completion date and ${undatedCompletedCount == 1 ? 'is' : 'are'} omitted from dated activity.',
                        style: TasksTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              if (pendingTasks.length > 1) ...[
                const SizedBox(height: 16),
                _Surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Open tasks (${pendingTasks.length})',
                          style: AppTypography.sectionHeading()),
                      const SizedBox(height: 8),
                      for (final task in pendingTasks.take(6))
                        _TaskLinkRow(
                          task: task,
                          leadingIcon:
                              task.isOverdue(review.dayStartHour, review.now)
                                  ? Icons.flag_outlined
                                  : Icons.radio_button_unchecked_rounded,
                          leadingColor:
                              task.isOverdue(review.dayStartHour, review.now)
                                  ? TasksTheme.priorityP1
                                  : TasksTheme.textSecondary,
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  String? _paceExplanation(ProjectReview review) {
    if (review.isComplete || review.remaining == 0) return null;
    final days = review.daysUntilDeadline;
    if (days == null) return null;
    if (days < 0) {
      return 'Deadline passed · ${review.remaining} ${review.remaining == 1 ? 'task' : 'tasks'} still open';
    }
    final pace = review.suggestedTasksPerDay;
    if (pace == null) return null;
    if (days == 0) {
      return 'Aim to finish ${review.remaining} ${review.remaining == 1 ? 'task' : 'tasks'} today to meet your deadline.';
    }
    final totalDays = days + 1;
    return 'Aim for $pace ${pace == 1 ? 'task' : 'tasks'} a day across the remaining $totalDays days.';
  }
}

class _ActivityRow extends StatelessWidget {
  final ProjectActivityItem event;
  const _ActivityRow({required this.event});

  @override
  Widget build(BuildContext context) {
    final isFocus = event.kind == ProjectActivityKind.focusSession;
    final log = event.log;
    final task = event.task;
    final title = isFocus
        ? (log!.topicTitle.isEmpty ? 'Focus session' : log.topicTitle)
        : task!.title;
    final subtitle = isFocus
        ? 'Focus · ${FocusAnalytics.formatDuration(log!.durationSecs)} · ${DateFormat('d MMM, h:mm a').format(event.timestamp)}'
        : 'Completed · ${DateFormat('d MMM, h:mm a').format(event.timestamp)}';
    final taskId = isFocus ? log!.taskId ?? (log.topicType == 'task' ? log.topicId : null) : task!.id;

    return InkWell(
      onTap: taskId != null && taskId.isNotEmpty
          ? () => AnalyticsNavigation.openTaskDetails(context, taskId)
          : (isFocus && log?.projectId != null
              ? () => AnalyticsNavigation.openFocusHistory(context,
                  projectId: log!.projectId)
              : null),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              isFocus ? Icons.timer_outlined : Icons.check_circle_outline_rounded,
              size: 18,
              color: isFocus ? TasksTheme.accent : TasksTheme.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TasksTheme.bodyMedium),
                  Text(subtitle, style: TasksTheme.bodySmall),
                ],
              ),
            ),
            if (taskId != null && taskId.isNotEmpty)
              Icon(Icons.chevron_right_rounded,
                  size: 18, color: TasksTheme.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _TaskLinkRow extends StatelessWidget {
  final TaskItem task;
  final IconData leadingIcon;
  final Color leadingColor;
  const _TaskLinkRow({
    required this.task,
    required this.leadingIcon,
    required this.leadingColor,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => AnalyticsNavigation.openTaskDetails(context, task.id),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(leadingIcon, size: 18, color: leadingColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                task.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.cardTitle(fontSize: 15),
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded,
                size: 18, color: TasksTheme.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _Surface extends StatelessWidget {
  final Widget child;
  const _Surface({required this.child});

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

class _ProjectIdentity extends StatelessWidget {
  final ProjectReview review;
  const _ProjectIdentity({required this.review});

  @override
  Widget build(BuildContext context) {
    final hex = review.project.colorHex.replaceAll('#', '');
    final parsed = hex.length == 6 ? int.tryParse('FF$hex', radix: 16) : null;
    final color = parsed == null ? TasksTheme.accent : Color(parsed);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(
            child: review.project.subjectId?.isNotEmpty == true
                ? SubjectSketchIcon(
                    subjectId: review.project.subjectId!,
                    size: 30,
                    color: color,
                  )
                : Icon(Icons.menu_book_rounded, color: color, size: 24),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (review.project.subjectName?.trim().isNotEmpty == true) ...[
                Text(
                  review.project.subjectName!.trim(),
                  style: AppTypography.cardSubtitle(fontSize: 11),
                ),
                const SizedBox(height: 3),
              ],
              Text(
                review.project.displayName,
                style: AppTypography.sectionHeading(fontSize: 20),
              ),
            ],
          ),
        ),
      ],
    );
  }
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

class _Metric extends StatelessWidget {
  final String value;
  final String label;
  const _Metric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: AppTypography.metricValue(fontSize: 20)),
          const SizedBox(height: 3),
          Text(label, style: TasksTheme.bodySmall.copyWith(fontSize: 11)),
        ],
      );
}
