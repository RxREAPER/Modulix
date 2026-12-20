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
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/analytics/analytics_kit.dart';
import '../../widgets/curriculum/subject_sketch_icon.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/timer/task_timer_launcher.dart';
import 'analytics_navigation.dart';

/// Minimalistic Project Insights page reachable from Progress, Projects review,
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

    return AnalyticsScaffold(
      title: 'Project insights',
      actions: [
        if (GoRouter.maybeOf(context) != null)
          IconButton(
            tooltip: 'Open project',
            icon: Icon(Icons.open_in_new_rounded,
                size: 20, color: AppTheme.inkForeground),
            onPressed: () => AnalyticsNavigation.openProjectWorkspace(
              context,
              widget.projectId,
            ),
          ),
      ],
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
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
              children: [
                AnalyticsSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Project unavailable',
                          style: AppTypography.sectionHeading()),
                      if (focusSeconds != null && focusSeconds > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          '${FocusAnalytics.formatDuration(focusSeconds)} recorded',
                          style: TasksTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          }

          final accents = analyticsProjectAccents(state.projects);
          final accent = accents[review.project.id] ??
              parseProjectHexColor(review.project.colorHex);
          final daily7 = review.dailyCompletions(7);
          final recentEvents = ProjectAnalytics.recentActivityForProject(
            widget.projectId,
            state,
            focus,
            limit: 4,
          );
          final pct = review.total == 0
              ? 0
              : (review.progress * 100).round();
          final isDark = AppTheme.current.isDark;

          return ListView(
            padding: EdgeInsets.fromLTRB(
              18,
              8,
              18,
              MediaQuery.paddingOf(context).bottom + 36,
            ),
            children: [
              // ── Minimal Hero Surface ──────────────────────────────────
              AnalyticsSurface(
                featured: true,
                accent: accent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: accent.withValues(
                                alpha: isDark ? 0.22 : 0.12),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: accent.withValues(
                                  alpha: isDark ? 0.34 : 0.20),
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
                                runSpacing: 2,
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
                                  if (review.project.subjectName
                                          ?.trim()
                                          .isNotEmpty ==
                                      true)
                                    Text(
                                      review.project.subjectName!.trim(),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.mutedText,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                review.project.displayName,
                                style:
                                    AppTypography.sectionHeading(fontSize: 19),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale = MediaQuery.textScalerOf(context)
                            .scale(1)
                            .clamp(1.0, 2.0);
                        final ringSize = 104.0 + 30.0 * (textScale - 1.0);
                        final ring = AnalyticsRadialRing(
                          size: ringSize,
                          strokeWidth: 9.0,
                          progress: review.progress,
                          color: accent,
                          center: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              review.total == 0 ? '—' : '$pct%',
                              style: AppTypography.metricValue(fontSize: 22)
                                  .copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                        );

                        final badges = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _PillBadge(
                                  label: review.statusLabel,
                                  color: review.attentionLevel == 0
                                      ? TasksTheme.priorityP1
                                      : accent,
                                ),
                                if (review.project.isArchived)
                                  _PillBadge(
                                    label: 'Archived',
                                    color: AppTheme.mutedText,
                                  ),
                              ],
                            ),
                            if (review.project.deadline != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                DateFormat('d MMM yyyy')
                                    .format(review.project.deadline!),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.mutedText,
                                ),
                              ),
                            ],
                          ],
                        );

                        if (constraints.maxWidth < 300 || textScale > 1.35) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ring,
                              const SizedBox(height: 14),
                              badges,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            ring,
                            const SizedBox(width: 18),
                            Expanded(child: badges),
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
                            value: '${review.completed}/${review.total}',
                            label: 'Done',
                          ),
                          AnalyticsKpiTile(
                            value: '${review.remaining}',
                            label: 'Left',
                          ),
                          AnalyticsKpiTile(
                            value: focusSeconds == null
                                ? '—'
                                : FocusAnalytics.formatDuration(focusSeconds),
                            label: focusSessions != null && focusSessions > 0
                                ? '$focusSessions ${focusSessions == 1 ? 'session' : 'sessions'}'
                                : 'Focus',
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

              if (review.total > 0) ...[
                const SizedBox(height: 16),
                AnalyticsSurface(
                  accent: accent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '7-day activity',
                        style: AppTypography.sectionHeading(fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      KineticActivityChart(
                        values: daily7,
                        today: MetricsService.studyDayStart(dayStart),
                        accent: accent,
                        keyPrefix: 'project-day',
                        valueFormatter: (v) => '$v done',
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // ── Next Step / Complete Action ───────────────────────────
              AnalyticsSurface(
                accent: accent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (review.nextTask != null) ...[
                      _TaskRowCompact(
                        task: review.nextTask!,
                        icon: review.nextTask!
                                .isOverdue(review.dayStartHour, review.now)
                            ? Icons.flag_outlined
                            : Icons.radio_button_unchecked_rounded,
                        color: review.nextTask!
                                .isOverdue(review.dayStartHour, review.now)
                            ? TasksTheme.priorityP1
                            : accent,
                      ),
                      const SizedBox(height: 12),
                    ] else if (review.isComplete &&
                        review.lastCompleted != null) ...[
                      Text(
                        'Finished ${DateFormat('d MMM').format(review.lastCompleted!)}',
                        style: TasksTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                    ],
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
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
                  ],
                ),
              ),

              if (recentEvents.isNotEmpty) ...[
                const SizedBox(height: 16),
                AnalyticsSurface(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  accent: accent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recent',
                        style: AppTypography.sectionHeading(fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < recentEvents.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color:
                                AppTheme.inkForeground.withValues(alpha: 0.06),
                          ),
                        _ActivityRowCompact(
                          event: recentEvents[i],
                          accent: accent,
                        ),
                      ],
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
}

class _PillBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _PillBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppTheme.current.isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _TaskRowCompact extends StatelessWidget {
  final TaskItem task;
  final IconData icon;
  final Color color;
  const _TaskRowCompact({
    required this.task,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => AnalyticsNavigation.openTaskDetails(context, task.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                task.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.cardTitle(fontSize: 15),
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                size: 18, color: AppTheme.mutedText),
          ],
        ),
      ),
    );
  }
}

class _ActivityRowCompact extends StatelessWidget {
  final ProjectActivityItem event;
  final Color accent;
  const _ActivityRowCompact({required this.event, required this.accent});

  @override
  Widget build(BuildContext context) {
    final isFocus = event.kind == ProjectActivityKind.focusSession;
    final log = event.log;
    final task = event.task;
    final title = isFocus
        ? (log!.topicTitle.isEmpty ? 'Focus session' : log.topicTitle)
        : task!.title;
    final stamp = DateFormat('d MMM, h:mm a').format(event.timestamp);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(
            isFocus ? Icons.timer_outlined : Icons.check_rounded,
            size: 17,
            color: isFocus ? accent : AppTheme.mutedText,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TasksTheme.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(stamp, style: TasksTheme.bodySmall),
              ],
            ),
          ),
          if (isFocus)
            Text(
              FocusAnalytics.formatDuration(log!.durationSecs),
              style: TextStyle(
                fontSize: 11.5,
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
