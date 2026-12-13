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
import 'analytics_navigation.dart';

/// Searchable, study-day-grouped focus history with optional project or task filter.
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

    final projectScopedLogs = _projectId != null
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
    final matches = projectScopedLogs.where((log) {
      if (trimmedQuery.isEmpty) return true;
      final resolvedProjectId =
          FocusAnalytics.resolvedProjectId(log, tasksById: tasksById);
      final resolvedTaskId =
          FocusAnalytics.resolvedTaskId(log, tasksById: tasksById);
      final projectName = resolvedProjectId == null
          ? ''
          : (hub?.projectById(resolvedProjectId)?.displayName ?? '');
      final taskTitle =
          resolvedTaskId == null ? '' : (tasksById[resolvedTaskId]?.title ?? '');
      final subject = subjectMeta(log.subjectId).displayName;
      return '${log.topicTitle} ${log.chapterName} ${_activityLabel(log.topicType)} $projectName $taskTitle $subject'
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
      final project = hub?.projectById(_projectId!);
      final name = project?.displayName ?? 'Unavailable project';
      filterLabel = 'Project: $name';
    } else if (_taskId != null) {
      final task = tasksById[_taskId!];
      final title = task?.title ?? 'Unavailable task';
      filterLabel = 'Task: $title';
    }

    return Scaffold(
      backgroundColor: TasksTheme.background,
      appBar: AppBar(
        backgroundColor: TasksTheme.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Session history', style: AppTypography.pageTitle()),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: TextField(
              key: const ValueKey('history-search'),
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Search sessions or projects',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: TasksTheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (filterLabel != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: TasksTheme.accentLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: TasksTheme.accent.withValues(alpha: .35)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.filter_alt_outlined,
                        size: 16, color: TasksTheme.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        filterLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TasksTheme.bodySmall.copyWith(
                          color: TasksTheme.textPrimary,
                          fontWeight: FontWeight.w600,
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
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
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
                                ? 'No focus sessions match this filter.'
                                : 'No sessions match your search.',
                            textAlign: TextAlign.center,
                            style: TasksTheme.bodyMedium,
                          ),
                          if (filterLabel != null) ...[
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: () => setState(() {
                                _projectId = null;
                                _taskId = null;
                              }),
                              child: const Text('Show all sessions'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      if (entry is DateTime) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 20, bottom: 8),
                          child: Text(
                            DateFormat('EEEE, d MMM yyyy').format(entry),
                            style: TasksTheme.sectionLabel,
                          ),
                        );
                      }
                      final log = entry as TimeLog;
                      final resolvedProjectId =
                          FocusAnalytics.resolvedProjectId(log,
                              tasksById: tasksById);
                      final resolvedTaskId = FocusAnalytics.resolvedTaskId(log,
                          tasksById: tasksById);
                      final project = resolvedProjectId == null
                          ? null
                          : hub?.projectById(resolvedProjectId);
                      final task = resolvedTaskId == null
                          ? null
                          : tasksById[resolvedTaskId];
                      final subject = subjectMeta(log.subjectId).displayName;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: TasksTheme.surface,
                            borderRadius:
                                BorderRadius.circular(TasksTheme.radiusCard),
                            border: Border.all(color: TasksTheme.border),
                            boxShadow: TasksTheme.cardShadow,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: TasksTheme.accentLight,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(Icons.timer_outlined,
                                        color: TasksTheme.accent, size: 20),
                                  ),
                                  const SizedBox(width: 12),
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
                                              fontWeight: FontWeight.w700),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Recorded ${DateFormat('d MMM yyyy, h:mm a').format(log.timestamp)}',
                                          style: TasksTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 24,
                                runSpacing: 12,
                                children: [
                                  _SessionMetric(
                                    value: FocusAnalytics.formatDuration(
                                        log.durationSecs),
                                    label: 'Focus time',
                                  ),
                                  _SessionDetail(
                                    label: 'Activity',
                                    value: _activityLabel(log.topicType),
                                  ),
                                  if (subject != 'Subject')
                                    _SessionDetail(
                                        label: 'Subject', value: subject),
                                  if (log.chapterName.trim().isNotEmpty)
                                    _SessionDetail(
                                        label: 'Chapter',
                                        value: log.chapterName),
                                  if (resolvedProjectId != null)
                                    _SessionDetail(
                                      label: 'Project',
                                      value: project != null
                                          ? '${project.displayName}${project.isArchived ? ' · Archived' : ''}'
                                          : 'Project unavailable',
                                    ),
                                  if (resolvedTaskId != null)
                                    _SessionDetail(
                                      label: 'Task',
                                      value:
                                          task?.title ?? 'Task unavailable',
                                    ),
                                ],
                              ),
                              if (task != null || project != null) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    if (task != null)
                                      TextButton.icon(
                                        onPressed: () => AnalyticsNavigation
                                            .openTaskDetails(context, task.id),
                                        icon: const Icon(
                                            Icons.task_alt_rounded,
                                            size: 18),
                                        label: const Text('Task details'),
                                      ),
                                    if (project != null)
                                      TextButton.icon(
                                        onPressed: () => AnalyticsNavigation
                                            .openProjectInsights(
                                                context, project.id),
                                        icon: const Icon(Icons.folder_outlined,
                                            size: 18),
                                        label: const Text('Project insights'),
                                      ),
                                  ],
                                ),
                              ],
                            ],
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

String _activityLabel(String type) => switch (type.toLowerCase()) {
      'video' => 'Video',
      'qbank' => 'QBank',
      'notes' => 'Notes',
      'task' => 'Task',
      'standalone' || 'general' || '' => 'General focus',
      _ => 'Focus',
    };

class _SessionMetric extends StatelessWidget {
  final String value;
  final String label;
  const _SessionMetric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: AppTypography.metricValue(fontSize: 20)),
          Text(label, style: TasksTheme.bodySmall),
        ],
      );
}

class _SessionDetail extends StatelessWidget {
  final String label;
  final String value;
  const _SessionDetail({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: TasksTheme.bodyMedium),
          Text(label, style: TasksTheme.bodySmall),
        ],
      );
}
