import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/project_analytics.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';

class ProjectsAnalyticsPage extends ConsumerWidget {
  const ProjectsAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final projects = ref.watch(tasksHubProvider);
    final totals = ref.watch(projectFocusTotalsProvider);
    return Scaffold(
      backgroundColor: AppTheme.paperBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.paperBackground,
        title: Text('Project review', style: TasksTheme.headlineLarge),
      ),
      body: projects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
            child: Text('Could not load project analytics',
                style: TasksTheme.bodyMedium)),
        data: (state) {
          final review = ProjectAnalytics.fromState(state);
          final today = MetricsService.studyDayStart(state.dayStartHour);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
            children: [
              Text('Your progress', style: TasksTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                  '${review.projects.length} active ${review.projects.length == 1 ? 'project' : 'projects'} · ${review.archivedCount} archived',
                  style: TasksTheme.bodySmall),
              const SizedBox(height: 20),
              Text(
                totals.when(
                    data: (values) =>
                        '${(values.values.fold<int>(0, (sum, value) => sum + value) / 3600).toStringAsFixed(1)} hours of project focus',
                    loading: () => 'Loading focus time…',
                    error: (_, __) => 'Focus time unavailable'),
                style: TasksTheme.bodyMedium,
              ),
              Text('Recorded from linked project tasks',
                  style: TasksTheme.bodySmall),
              const SizedBox(height: 16),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: _stat('${review.completed}/${review.total}',
                        'Tasks complete')),
                Expanded(
                    child: _stat(
                        '${review.completedLastSevenDays}', 'Done in 7 days')),
                Expanded(child: _stat('${review.overdue}', 'Overdue')),
              ]),
              const SizedBox(height: 28),
              Text('Last 7 study days', style: TasksTheme.headlineMedium),
              const SizedBox(height: 6),
              Text('Completed project tasks, including archived',
                  style: TasksTheme.bodySmall),
              const SizedBox(height: 14),
              _ActivityChart(counts: review.completedByDay, today: today),
              if (review.completedWithoutDate > 0) ...[
                const SizedBox(height: 10),
                Text(
                    '${review.completedWithoutDate} completed without a recorded date; excluded from the chart.',
                    style: TasksTheme.bodySmall),
              ],
              const SizedBox(height: 28),
              Text('Active project breakdown',
                  style: TasksTheme.headlineMedium),
              const SizedBox(height: 8),
              if (review.projects.isEmpty)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text('No active projects to review yet.',
                        style: TasksTheme.bodySmall))
              else
                for (final project in review.projects)
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ProjectReviewRow(review: project),
                        Text(
                          totals.when(
                              data: (values) =>
                                  '${((values[project.project.id] ?? 0) / 60).round()} min recorded focus',
                              loading: () => 'Loading focus time…',
                              error: (_, __) => 'Focus time unavailable'),
                          style: TasksTheme.bodySmall,
                        ),
                        const SizedBox(height: 16),
                      ]),
            ],
          );
        },
      ),
    );
  }

  Widget _stat(String value, String label) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.inkForeground)),
          const SizedBox(height: 3),
          Text(label, style: TasksTheme.bodySmall, maxLines: 2),
        ],
      );
}

class _ActivityChart extends StatelessWidget {
  final List<int> counts;
  final DateTime today;
  const _ActivityChart({required this.counts, required this.today});

  @override
  Widget build(BuildContext context) {
    final maxCount =
        counts.fold<int>(1, (max, count) => count > max ? count : max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(counts.length, (i) {
        final date = today.subtract(Duration(days: counts.length - 1 - i));
        return Expanded(
          child: Semantics(
            label:
                '${DateFormat('EEE d MMM').format(date)}: ${counts[i]} completed',
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${counts[i]}', style: TasksTheme.bodySmall),
              const SizedBox(height: 5),
              Container(
                height: 8 + 42 * counts[i] / maxCount,
                width: 16,
                decoration: BoxDecoration(
                  color: counts[i] == 0
                      ? AppTheme.accentPrimary.withValues(alpha: 0.12)
                      : AppTheme.accentPrimary,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              const SizedBox(height: 6),
              Text(DateFormat('E').format(date).substring(0, 1),
                  style: TasksTheme.bodySmall),
            ]),
          ),
        );
      }),
    );
  }
}

class _ProjectReviewRow extends StatelessWidget {
  final ProjectReview review;
  const _ProjectReviewRow({required this.review});

  @override
  Widget build(BuildContext context) {
    final project = review.project;
    final deadline = project.deadline;
    final today = MetricsService.studyDayDate(review.dayStartHour, review.now);
    final dueDay = deadline == null
        ? null
        : DateTime(deadline.year, deadline.month, deadline.day);
    final deadlineText = dueDay == null
        ? null
        : '${dueDay.isBefore(today) && review.remaining > 0 ? 'Past deadline' : 'Due'} ${DateFormat('d MMM yyyy').format(dueDay)}';
    final details = <String>[
      review.total == 0
          ? 'No tasks yet'
          : '${review.completed} of ${review.total} complete · ${review.remaining} remaining',
      if (review.overdue > 0) '${review.overdue} overdue',
      if (deadlineText != null) deadlineText,
      if (review.lastCompleted != null)
        'Last completed ${DateFormat('d MMM').format(review.lastCompleted!)}',
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Divider(color: TasksTheme.divider),
        const SizedBox(height: 12),
        if (project.subjectName?.trim().isNotEmpty == true) ...[
          Text(project.subjectName!.trim(), style: TasksTheme.bodySmall),
          const SizedBox(height: 4),
        ],
        Text(project.displayName, style: AppTheme.headingStyle(fontSize: 20)),
        const SizedBox(height: 6),
        Text(details.join(' · '), style: TasksTheme.bodySmall),
        if (review.total > 0) ...[
          const SizedBox(height: 10),
          ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: review.progress,
                minHeight: 4,
                backgroundColor: AppTheme.accentPrimary.withValues(alpha: 0.12),
                color: AppTheme.accentPrimary,
              )),
        ],
      ]),
    );
  }
}
