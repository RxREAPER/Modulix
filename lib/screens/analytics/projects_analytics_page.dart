import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/project_analytics.dart';
import '../../models/focus_analytics.dart';
import '../../models/task_item.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/curriculum/subject_sketch_icon.dart';
import '../../widgets/analytics/review_activity_chart.dart';
import 'analytics_navigation.dart';

String projectFocusLabel(int seconds) => FocusAnalytics.formatDuration(seconds);

class ProjectsAnalyticsPage extends ConsumerWidget {
  const ProjectsAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final projects = ref.watch(tasksHubProvider);
    final focus = ref.watch(projectFocusTotalsProvider);
    final sqlStats = ref.watch(projectFocusStatsProvider);
    final timeLogs = ref.watch(timeLogsProvider);
    final dayStart = ref.watch(appStateProvider).valueOrNull?.dayStartHour ?? 5;

    return Scaffold(
      backgroundColor: TasksTheme.background,
      appBar: AppBar(
        backgroundColor: TasksTheme.background,
        surfaceTintColor: Colors.transparent,
        actions: [
          TextButton(
              onPressed: () => context.push('/analytics/tasks-analytics'),
              child: const Text('Task review'))
        ],
        title: Text('Project review',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.pageTitle()),
      ),
      body: projects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
            child: TextButton(
          onPressed: () => ref.invalidate(tasksHubProvider),
          child: const Text('Couldn’t load projects. Try again'),
        )),
        data: (state) {
          final review = ProjectAnalytics.fromState(state);
          final pending =
              review.prioritizedProjects.where((p) => !p.isComplete).toList();
          final complete =
              review.prioritizedProjects.where((p) => p.isComplete).toList();
          final tasksById = <String, TaskItem>{
            for (final t in state.tasks) t.id: t,
          };
          final logStats = timeLogs.isEmpty
              ? const <String, FocusBucketStats>{}
              : FocusAnalytics.fromLogs(timeLogs, dayStart)
                  .projectStats(tasksById: tasksById);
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
          if (sqlTotalsMap != null || sqlStatsMap != null || timeLogs.isNotEmpty) {
            activeFocus = review.projects.fold<int>(
                0, (sum, p) => sum + (statsFor(p.project.id)?.seconds ?? 0));
          }

          return ListView(
            key: const PageStorageKey('project-review-overview'),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            children: [
              _PortfolioOverview(
                  review: review,
                  activeFocus: activeFocus,
                  focusHasError: focus.hasError && timeLogs.isEmpty),
              const SizedBox(height: 16),
              _ReviewSurface(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Row(children: [
                      Expanded(
                          child: Text('Project activity',
                              style: AppTypography.sectionHeading())),
                      Icon(Icons.bar_chart_rounded, color: TasksTheme.accent)
                    ]),
                    const SizedBox(height: 6),
                    Text(
                        '${review.completedLastSevenDays} project ${review.completedLastSevenDays == 1 ? 'task' : 'tasks'} completed · last 7 study days',
                        style: TasksTheme.bodySmall),
                    const SizedBox(height: 18),
                    ReviewActivityChart(
                        counts: review.completedByDay,
                        today:
                            MetricsService.studyDayStart(state.dayStartHour)),
                    if (review.archivedCount > 0) ...[
                      const SizedBox(height: 14),
                      Text('Activity includes archived projects.',
                          style: TasksTheme.bodySmall)
                    ],
                  ])),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                  onPressed: () => context.push('/analytics/focus-analytics'),
                  icon: const Icon(Icons.timer_outlined),
                  label: const Text('Focus review')),
              const SizedBox(height: 26),
              if (review.projects.isEmpty)
                _ReviewSurface(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Your next chapter starts here',
                          style: AppTypography.sectionHeading()),
                      const SizedBox(height: 8),
                      Text(
                          'Create a project to review its tasks, deadlines and focus time.',
                          style: TasksTheme.bodySmall),
                      const SizedBox(height: 16),
                      FilledButton(
                          onPressed: () => context.push('/projects'),
                          child: const Text('Choose a project')),
                    ]))
              else ...[
                if (pending.isNotEmpty) ...[
                  _SectionTitle(title: 'Where to focus', count: pending.length),
                  const SizedBox(height: 12),
                  for (final item in pending) ...[
                    _ProjectReviewCard(
                        review: item,
                        focusStats: statsFor(item.project.id),
                        onTap: () => AnalyticsNavigation.openProjectInsights(
                            context, item.project.id)),
                    const SizedBox(height: 12),
                  ],
                ],
                if (complete.isNotEmpty) ...[
                  if (pending.isNotEmpty) const SizedBox(height: 12),
                  _SectionTitle(title: 'Completed', count: complete.length),
                  const SizedBox(height: 12),
                  for (final item in complete) ...[
                    _ProjectReviewCard(
                        review: item,
                        focusStats: statsFor(item.project.id),
                        onTap: () => AnalyticsNavigation.openProjectInsights(
                            context, item.project.id)),
                    const SizedBox(height: 12),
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

class _ReviewSurface extends StatelessWidget {
  final Widget child;
  const _ReviewSurface({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: TasksTheme.surface,
            borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
            border: Border.all(color: TasksTheme.border),
            boxShadow: TasksTheme.cardShadow),
        child: child,
      );
}

class _PortfolioOverview extends StatelessWidget {
  final ProjectAnalytics review;
  final int? activeFocus;
  final bool focusHasError;
  const _PortfolioOverview(
      {required this.review,
      required this.activeFocus,
      required this.focusHasError});

  @override
  Widget build(BuildContext context) => _ReviewSurface(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('YOUR PORTFOLIO',
                    style: TasksTheme.sectionLabel
                        .copyWith(color: TasksTheme.accent)),
                const SizedBox(height: 5),
                Text('Projects at a glance',
                    style: AppTypography.sectionHeading()),
              ])),
          Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: TasksTheme.accentLight,
                  borderRadius: BorderRadius.circular(14)),
              child: Icon(Icons.dashboard_customize_outlined,
                  size: 20, color: TasksTheme.accent)),
        ]),
        const SizedBox(height: 22),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${review.projects.length}',
              style: AppTypography.metricValue(fontSize: 38)),
          const SizedBox(width: 10),
          Expanded(
              child: Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                      'active ${review.projects.length == 1 ? 'project' : 'projects'}',
                      style: TasksTheme.bodySmall))),
          Text(
              review.total == 0
                  ? '—'
                  : '${(100 * review.completed / review.total).round()}%',
              style: AppTypography.metricValue(fontSize: 24)),
        ]),
        const SizedBox(height: 8),
        Text('Task completion', style: TasksTheme.bodySmall),
        const SizedBox(height: 8),
        ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
                value: review.total == 0 ? 0 : review.completed / review.total,
                minHeight: 9,
                color: TasksTheme.accent,
                backgroundColor: TasksTheme.accentLight)),
        const SizedBox(height: 9),
        Text(
            '${review.completed} tasks completed · ${review.remaining} remaining',
            style: TasksTheme.bodySmall),
        if (review.needsSetup > 0) ...[
          const SizedBox(height: 6),
          Text(
              '${review.needsSetup} ${review.needsSetup == 1 ? 'project needs' : 'projects need'} a first task',
              style: TasksTheme.bodySmall),
        ],
        const SizedBox(height: 18),
        Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: TasksTheme.accent.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(14)),
            child: Wrap(spacing: 24, runSpacing: 12, children: [
              _PortfolioMetric(
                  value: '${review.completedLastSevenDays}',
                  label: review.archivedCount > 0
                      ? '7d · includes archived'
                      : 'Done in 7 days'),
              _PortfolioMetric(
                  value: activeFocus == null
                      ? '—'
                      : activeFocus == 0
                          ? '0m'
                          : projectFocusLabel(activeFocus!),
                  label: review.archivedCount > 0
                      ? 'Active project focus'
                      : 'Recorded focus'),
              _PortfolioMetric(value: '${review.overdue}', label: 'Overdue'),
            ])),
        if (focusHasError) ...[
          const SizedBox(height: 8),
          Text('Focus time is temporarily unavailable.',
              style: TasksTheme.bodySmall)
        ],
      ]));
}

class _PortfolioMetric extends StatelessWidget {
  final String value;
  final String label;
  const _PortfolioMetric({required this.value, required this.label});
  @override
  Widget build(BuildContext context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value, style: AppTypography.metricValue(fontSize: 20)),
            const SizedBox(height: 3),
            Text(label, style: TasksTheme.bodySmall.copyWith(fontSize: 11)),
          ]);
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final int count;
  const _SectionTitle({required this.title, required this.count});
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(title, style: AppTypography.sectionHeading())),
        Text('$count', style: AppTypography.cardSubtitle()),
      ]);
}

class _ProjectIdentity extends StatelessWidget {
  final ProjectReview review;
  const _ProjectIdentity({required this.review});
  @override
  Widget build(BuildContext context) {
    final hex = review.project.colorHex.replaceAll('#', '');
    final parsed = hex.length == 6 ? int.tryParse('FF$hex', radix: 16) : null;
    final color = parsed == null ? TasksTheme.accent : Color(parsed);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
              color: color.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(14)),
          child: Center(
              child: review.project.subjectId?.isNotEmpty == true
                  ? SubjectSketchIcon(
                      subjectId: review.project.subjectId!,
                      size: 30,
                      color: color)
                  : Icon(Icons.menu_book_rounded, color: color, size: 24))),
      const SizedBox(width: 14),
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (review.project.subjectName?.trim().isNotEmpty == true) ...[
          Text(review.project.subjectName!.trim(),
              style: AppTypography.cardSubtitle(fontSize: 11)),
          const SizedBox(height: 3),
        ],
        Text(review.project.displayName,
            style: AppTypography.sectionHeading(fontSize: 20)),
      ])),
    ]);
  }
}

class _StatusLine extends StatelessWidget {
  final ProjectReview review;
  const _StatusLine({required this.review});
  @override
  Widget build(BuildContext context) {
    final color = review.attentionLevel == 0
        ? TasksTheme.priorityP1
        : AppTheme.accentPrimary;
    return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
              color: color.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(9)),
          child: Text(review.statusLabel,
              style: AppTypography.cardSubtitle(
                  color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        ));
  }
}

class _ProjectReviewCard extends StatelessWidget {
  final ProjectReview review;
  final FocusBucketStats? focusStats;
  final VoidCallback onTap;
  const _ProjectReviewCard({
    required this.review,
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
    return '$duration · $sessions ${sessions == 1 ? 'session' : 'sessions'}';
  }

  @override
  Widget build(BuildContext context) {
    final focusText = _focusSummary();
    return Semantics(
      button: true,
      label: 'Review ${review.project.displayName}',
      child: Material(
        color: TasksTheme.surface,
        borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
          child: _ReviewSurface(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                _ProjectIdentity(review: review),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _StatusLine(review: review),
                    if (focusText != null)
                      Text(focusText,
                          style: AppTypography.cardSubtitle(fontSize: 12)),
                  ],
                ),
                if (review.total > 0) ...[
                  const SizedBox(height: 9),
                  Text(
                      '${review.completed} of ${review.total} done${review.isComplete ? '' : ' · ${review.remaining} left'}',
                      style: TasksTheme.bodySmall),
                  const SizedBox(height: 10),
                  ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                          value: review.progress,
                          minHeight: 4,
                          color: AppTheme.accentPrimary,
                          backgroundColor: AppTheme.accentPrimary
                              .withValues(alpha: .12))),
                ] else ...[
                  const SizedBox(height: 7),
                  Text('Give this project its first task.',
                      style: TasksTheme.bodySmall),
                ],
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: Text(
                          review.total == 0
                              ? 'Plan your next step'
                              : review.isComplete
                                  ? 'Review what you finished'
                                  : 'Review next task',
                          style: AppTypography.cardSubtitle(
                              color: AppTheme.accentPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600))),
                  Icon(Icons.chevron_right_rounded,
                      color: AppTheme.accentPrimary, size: 20),
                ]),
              ])),
        ),
      ),
    );
  }
}
