import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/subjects_metadata.dart';
import '../../models/focus_analytics.dart';
import '../../models/task_item.dart';
import '../../models/time_log.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/analytics/analytics_kit.dart';
import '../../widgets/curriculum/subject_sketch_icon.dart';
import 'analytics_navigation.dart';

/// Minimalistic, searchable, study-day-grouped focus history.
class FocusSessionHistoryPage extends ConsumerStatefulWidget {
  final String? initialProjectId;
  final String? initialTaskId;

  const FocusSessionHistoryPage({
    super.key,
    this.initialProjectId,
    this.initialTaskId,
  });

  @override
  ConsumerState<FocusSessionHistoryPage> createState() =>
      _FocusSessionHistoryPageState();
}

class _FocusSessionHistoryPageState
    extends ConsumerState<FocusSessionHistoryPage> {
  String _query = '';
  late String? _projectId = _clean(widget.initialProjectId);
  late String? _taskId = _clean(widget.initialTaskId);

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  @override
  void didUpdateWidget(covariant FocusSessionHistoryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialProjectId != widget.initialProjectId ||
        oldWidget.initialTaskId != widget.initialTaskId) {
      _projectId = _clean(widget.initialProjectId);
      _taskId = _clean(widget.initialTaskId);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appThemeDataProvider);
    final hub = ref.watch(tasksHubProvider).valueOrNull;
    final dayStart = ref.watch(appStateProvider).valueOrNull?.dayStartHour ?? 5;
    final logs =
        FocusAnalytics.fromLogs(ref.watch(timeLogsProvider), dayStart).logs;
    final tasksById = <String, TaskItem>{
      if (hub != null)
        for (final t in hub.tasks) t.id: t,
    };
    final accents = analyticsProjectAccents(hub?.projects ?? const []);
    final accent = AppTheme.accentPrimary;
    final isDark = AppTheme.current.isDark;

    final scoped = _projectId != null
        ? logs
            .where((log) =>
                FocusAnalytics.resolvedProjectId(log, tasksById: tasksById) ==
                _projectId)
            .toList()
        : _taskId != null
            ? logs
                .where((log) =>
                    FocusAnalytics.resolvedTaskId(log, tasksById: tasksById) ==
                    _taskId)
                .toList()
            : logs;

    final trimmedQuery = _query.trim().toLowerCase();
    final matches = scoped.where((log) {
      if (trimmedQuery.isEmpty) return true;
      final pid = FocusAnalytics.resolvedProjectId(log, tasksById: tasksById);
      final tid = FocusAnalytics.resolvedTaskId(log, tasksById: tasksById);
      final projectName =
          pid == null ? '' : (hub?.projectById(pid)?.displayName ?? '');
      final taskTitle = tid == null ? '' : (tasksById[tid]?.title ?? '');
      final subject = subjectMeta(log.subjectId).displayName;
      return '${log.topicTitle} ${log.chapterName} $projectName $taskTitle $subject'
          .toLowerCase()
          .contains(trimmedQuery);
    }).toList();

    final filteredSeconds =
        matches.fold<int>(0, (sum, log) => sum + log.durationSecs);

    final entries = <Object>[];
    DateTime? previousDay;
    for (final log in matches) {
      final day = MetricsService.studyDayStart(dayStart, log.timestamp);
      if (day != previousDay) {
        entries.add(day);
        previousDay = day;
      }
      entries.add(log);
    }

    String? filterLabel;
    if (_projectId != null) {
      final name = hub?.projectById(_projectId!)?.displayName ??
          'Unavailable project';
      filterLabel = 'Project: $name';
    } else if (_taskId != null) {
      final title = tasksById[_taskId!]?.title ?? 'Unavailable task';
      filterLabel = 'Task: $title';
    }

    return AnalyticsScaffold(
      title: 'Session history',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
            child: TextField(
              key: const ValueKey('history-search'),
              onChanged: (value) => setState(() => _query = value),
              style: TasksTheme.bodyMedium,
              decoration: InputDecoration(
                hintText: 'Search sessions',
                hintStyle: TextStyle(color: AppTheme.mutedText),
                prefixIcon: Icon(Icons.search_rounded,
                    size: 20, color: AppTheme.mutedText),
                filled: true,
                fillColor: AppTheme.inkForeground
                    .withValues(alpha: isDark ? 0.08 : 0.045),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (filterLabel != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.filter_alt_outlined, size: 15, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        filterLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.inkForeground,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('clear-history-filter'),
                      onPressed: () => setState(() {
                        _projectId = null;
                        _taskId = null;
                      }),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 30),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
            child: Text(
              filterLabel != null || trimmedQuery.isNotEmpty
                  ? '${matches.length} ${matches.length == 1 ? 'session' : 'sessions'} · ${FocusAnalytics.formatDuration(filteredSeconds)} · grouped by study day'
                  : '${matches.length} ${matches.length == 1 ? 'session' : 'sessions'} · grouped by study day',
              style: TasksTheme.bodySmall,
            ),
          ),
          Expanded(
            child: matches.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            filterLabel != null
                                ? 'No matching sessions.'
                                : 'No sessions found.',
                            style: TasksTheme.bodyMedium,
                          ),
                          if (filterLabel != null) ...[
                            const SizedBox(height: 10),
                            TextButton(
                              onPressed: () => setState(() {
                                _projectId = null;
                                _taskId = null;
                              }),
                              child: const Text('Show all'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(
                      18,
                      2,
                      18,
                      MediaQuery.paddingOf(context).bottom + 28,
                    ),
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      if (entry is DateTime) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 16, bottom: 8),
                          child: Text(
                            DateFormat('EEE, d MMM yyyy').format(entry),
                            style: TasksTheme.sectionLabel,
                          ),
                        );
                      }
                      final log = entry as TimeLog;
                      final pid = FocusAnalytics.resolvedProjectId(log,
                          tasksById: tasksById);
                      final tid = FocusAnalytics.resolvedTaskId(log,
                          tasksById: tasksById);
                      final project =
                          pid == null ? null : hub?.projectById(pid);
                      final task = tid == null ? null : tasksById[tid];
                      final subject = subjectMeta(log.subjectId).displayName;
                      final rowAccent = project != null
                          ? (accents[project.id] ??
                              parseProjectHexColor(project.colorHex))
                          : accent;
                      final hasSubject = subject != 'Subject';
                      final subjectId = project?.subjectId ??
                          (log.subjectId.isNotEmpty &&
                                  log.subjectId != 'general'
                              ? log.subjectId
                              : null);
                      final meta = <String>[
                        DateFormat('h:mm a').format(log.timestamp),
                        if (hasSubject) subject,
                        if (log.chapterName.trim().isNotEmpty)
                          log.chapterName.trim(),
                        if (project != null)
                          '${project.displayName}${project.isArchived ? ' · Archived' : ''}',
                      ];
                      final canOpen = task != null || project != null;
                      final textScale = MediaQuery.textScalerOf(context)
                          .scale(1)
                          .clamp(1.0, 2.0);
                      final stackDuration = textScale > 1.3;
                      final durationChip = Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: rowAccent.withValues(
                              alpha: isDark ? 0.20 : 0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          FocusAnalytics.formatDuration(log.durationSecs),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: rowAccent,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      );

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: !canOpen
                              ? null
                              : () {
                                  if (task != null) {
                                    AnalyticsNavigation.openTaskDetails(
                                        context, task.id);
                                  } else if (project != null) {
                                    AnalyticsNavigation.openProjectInsights(
                                        context, project.id);
                                  }
                                },
                          child: AnalyticsSurface(
                            accent: rowAccent,
                            radius: 18,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: rowAccent.withValues(
                                        alpha: isDark ? 0.20 : 0.11),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Center(
                                    child: subjectId != null &&
                                            subjectId.isNotEmpty
                                        ? SubjectSketchIcon(
                                            subjectId: subjectId,
                                            size: 20,
                                            color: rowAccent,
                                          )
                                        : Icon(Icons.schedule_rounded,
                                            color: rowAccent, size: 17),
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        log.topicTitle.isEmpty
                                            ? 'Focus session'
                                            : log.topicTitle,
                                        style: TasksTheme.bodyMedium.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Wrap(
                                        spacing: 5,
                                        runSpacing: 2,
                                        children: [
                                          for (var m = 0;
                                              m < meta.length;
                                              m++) ...[
                                            if (m > 0)
                                              Text('·',
                                                  style: TasksTheme.bodySmall),
                                            Text(
                                              meta[m],
                                              style: TasksTheme.bodySmall,
                                            ),
                                          ],
                                        ],
                                      ),
                                      if (stackDuration) ...[
                                        const SizedBox(height: 6),
                                        durationChip,
                                      ],
                                    ],
                                  ),
                                ),
                                if (!stackDuration) ...[
                                  const SizedBox(width: 8),
                                  durationChip,
                                ],
                                if (canOpen) ...[
                                  const SizedBox(width: 2),
                                  Icon(Icons.chevron_right_rounded,
                                      size: 18, color: AppTheme.mutedText),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
