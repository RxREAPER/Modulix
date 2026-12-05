import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/subjects_metadata.dart';
import '../../models/focus_analytics.dart';
import '../../models/time_log.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';

class FocusTimerAnalyticsPage extends ConsumerStatefulWidget {
  const FocusTimerAnalyticsPage({super.key});
  @override
  ConsumerState<FocusTimerAnalyticsPage> createState() =>
      _FocusTimerAnalyticsPageState();
}

class _FocusTimerAnalyticsPageState
    extends ConsumerState<FocusTimerAnalyticsPage> {
  int days = 7;
  int? selected;
  static const recentLimit = 3;
  @override
  Widget build(BuildContext context) {
    ref.watch(appThemeDataProvider);
    final logs = ref.watch(timeLogsProvider);
    final ready = ref.watch(focusLogsReadyProvider);
    final dayStart = ref.watch(appStateProvider).valueOrNull?.dayStartHour ?? 5;
    final state = ref.watch(tasksHubProvider).valueOrNull;
    final timer = ref.watch(focusTimerProvider);
    final review = FocusAnalytics.fromLogs(logs, dayStart);
    final activity = review.dailySeconds(days);
    final index = selected != null && selected! < days ? selected! : days - 1;
    final selectedDate =
        review.todayStart.subtract(Duration(days: days - 1 - index));
    final shown = review.logs.take(recentLimit).toList();
    final periodSeconds = activity.fold<int>(0, (sum, value) => sum + value);
    final activeDays = activity.where((value) => value > 0).length;
    return Scaffold(
      backgroundColor: TasksTheme.background,
      appBar: AppBar(
        backgroundColor: TasksTheme.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Focus & Pomodoro Log',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.pageTitle()),
      ),
      body: ready.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
            child: TextButton(
                onPressed: () async {
                  await ref
                      .read(timeLogsProvider.notifier)
                      .reloadFromDatabase();
                  ref.invalidate(focusLogsReadyProvider);
                },
                child: const Text('Couldn’t load focus sessions. Try again'))),
        data: (_) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            children: [
              _Surface(
                  featured: true,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text('FOCUS OVERVIEW',
                                    style: TasksTheme.sectionLabel
                                        .copyWith(color: TasksTheme.accent)),
                                const SizedBox(height: 6),
                                Text('Time well spent',
                                    style: AppTypography.sectionHeading()),
                              ])),
                          Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                  color: TasksTheme.accentLight,
                                  borderRadius: BorderRadius.circular(14)),
                              child: Icon(Icons.timer_outlined,
                                  color: TasksTheme.accent))
                        ]),
                        const SizedBox(height: 24),
                        Text(FocusAnalytics.formatDuration(review.todaySeconds),
                            style: AppTypography.metricValue(fontSize: 36)),
                        Text(
                            'Recorded today · ${review.todayLogs.length} ${review.todayLogs.length == 1 ? 'session' : 'sessions'}',
                            style: TasksTheme.bodySmall),
                        const SizedBox(height: 18),
                        Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                                color: TasksTheme.accent.withValues(alpha: .08),
                                borderRadius: BorderRadius.circular(14)),
                            child: Wrap(spacing: 28, runSpacing: 12, children: [
                              _Metric(
                                  value: FocusAnalytics.formatDuration(
                                      review.totalSeconds),
                                  label: 'All-time focus'),
                              _Metric(
                                  value: '${review.logs.length}',
                                  label: 'Recorded sessions'),
                            ])),
                        if (timer.sessionActive &&
                            timer.focusSecondsElapsed > 0) ...[
                          const SizedBox(height: 12),
                          Text(
                              '${FocusAnalytics.formatDuration(timer.focusSecondsElapsed)} in current session · saved when the session ends',
                              style: TasksTheme.bodySmall),
                        ],
                      ])),
              const SizedBox(height: 16),
              _Surface(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('YOUR RHYTHM',
                                style: TasksTheme.sectionLabel
                                    .copyWith(color: TasksTheme.accent)),
                            const SizedBox(height: 6),
                            Text('Focus activity',
                                style: AppTypography.sectionHeading()),
                          ])),
                      Icon(Icons.insights_rounded, color: TasksTheme.accent),
                    ]),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                          color: TasksTheme.accent.withValues(alpha: .08),
                          borderRadius: BorderRadius.circular(16)),
                      child: Wrap(spacing: 30, runSpacing: 12, children: [
                        _Metric(
                            value: FocusAnalytics.formatDuration(periodSeconds),
                            label: 'Focus in $days days'),
                        _Metric(
                            value: '$activeDays / $days', label: 'Active days'),
                      ]),
                    ),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      for (final n in [7, 30])
                        ChoiceChip(
                            label: Text('${n}D'),
                            selected: days == n,
                            onSelected: (_) => setState(() {
                                  days = n;
                                  selected = null;
                                })),
                    ]),
                    const SizedBox(height: 8),
                    Wrap(spacing: 12, children: [
                      Text(DateFormat('EEE, d MMM').format(selectedDate),
                          style: TasksTheme.bodySmall),
                      Text(FocusAnalytics.formatDuration(activity[index]),
                          style: TasksTheme.bodySmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: TasksTheme.textPrimary))
                    ]),
                    const SizedBox(height: 14),
                    _FocusChart(
                        values: activity,
                        today: review.todayStart,
                        selected: index,
                        onSelect: (i) => setState(() => selected = i)),
                    const SizedBox(height: 10),
                    Text(
                        days == 30
                            ? 'Scroll to see earlier study days.'
                            : 'Sessions are grouped by your study-day boundary.',
                        style: TasksTheme.bodySmall),
                  ])),
              const SizedBox(height: 24),
              Row(children: [
                Expanded(
                    child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('SESSION HISTORY',
                        style: TasksTheme.sectionLabel
                            .copyWith(color: TasksTheme.accent)),
                    const SizedBox(height: 6),
                    Text('Recent sessions',
                        style: AppTypography.sectionHeading()),
                    const SizedBox(height: 4),
                    Text('Your recorded focus, newest first',
                        style: TasksTheme.bodySmall),
                  ],
                )),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                      color: TasksTheme.accentLight,
                      borderRadius: BorderRadius.circular(12)),
                  child: Text('${review.logs.length}',
                      style: TasksTheme.bodyMedium.copyWith(
                          color: TasksTheme.accent,
                          fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                _Surface(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('No recorded focus sessions yet.',
                          style: TasksTheme.bodyMedium),
                      TextButton(
                          onPressed: () => context.push('/timer'),
                          child: const Text('Open focus timer')),
                    ]))
              else
                _Surface(
                    child: Column(children: [
                  for (final log in shown)
                    _SessionRow(
                        log: log,
                        projectName: log.projectId == null
                            ? null
                            : state == null
                                ? 'Project linked'
                                : state
                                        .projectById(log.projectId!)
                                        ?.displayName ??
                                    'Project unavailable',
                        projectAvailable: log.projectId != null &&
                            state?.projectById(log.projectId!) != null)
                ])),
              if (review.logs.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: OutlinedButton.icon(
                    key: const ValueKey('open-session-history'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => const _SessionHistoryPage()),
                    ),
                    icon: const Icon(Icons.history_rounded),
                    label: Text(
                        'Browse all ${review.logs.length} ${review.logs.length == 1 ? 'session' : 'sessions'}'),
                  ),
                ),
              const SizedBox(height: 20),
              Wrap(spacing: 10, runSpacing: 8, children: [
                OutlinedButton.icon(
                    onPressed: () => context.push('/analytics/tasks-analytics'),
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Task review')),
                OutlinedButton.icon(
                    onPressed: () => context.push('/analytics/plan-insights'),
                    icon: const Icon(Icons.folder_outlined),
                    label: const Text('Project review')),
              ]),
            ]),
      ),
    );
  }
}

class _Surface extends StatelessWidget {
  final Widget child;
  final bool featured;
  const _Surface({required this.child, this.featured = false});
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: featured ? null : TasksTheme.surface,
          gradient: featured
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    TasksTheme.accent.withValues(alpha: .15),
                    TasksTheme.surface
                  ],
                )
              : null,
          borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
          border: Border.all(color: TasksTheme.border),
          boxShadow: TasksTheme.cardShadow),
      child: Material(color: Colors.transparent, child: child));
}

class _Metric extends StatelessWidget {
  final String value, label;
  const _Metric({required this.value, required this.label});
  @override
  Widget build(BuildContext context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value, style: AppTypography.metricValue(fontSize: 22)),
            Text(label, style: TasksTheme.bodySmall)
          ]);
}

class _SessionRow extends StatelessWidget {
  final TimeLog log;
  final String? projectName;
  final bool projectAvailable;
  const _SessionRow(
      {required this.log, this.projectName, required this.projectAvailable});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: log.projectId == null || !projectAvailable
            ? null
            : () => context
                .push('/tasks/project/${Uri.encodeComponent(log.projectId!)}'),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: TasksTheme.accentLight,
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(Icons.timer_outlined,
                      color: TasksTheme.accent, size: 20)),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(
                        log.topicTitle.isEmpty
                            ? 'Focus session'
                            : log.topicTitle,
                        style: TasksTheme.bodyMedium),
                    const SizedBox(height: 3),
                    Text(
                        '${DateFormat('d MMM, h:mm a').format(log.timestamp)}${projectName == null ? '' : ' · $projectName'}',
                        style: TasksTheme.bodySmall),
                    const SizedBox(height: 4),
                    Text(FocusAnalytics.formatDuration(log.durationSecs),
                        style: TasksTheme.bodySmall.copyWith(
                            fontWeight: FontWeight.w700,
                            color: TasksTheme.accent)),
                  ])),
              if (projectAvailable)
                Icon(Icons.chevron_right_rounded,
                    color: TasksTheme.textSecondary),
            ])),
      );
}

/// A searchable, lazy timeline keeps the review short as history grows.
class _SessionHistoryPage extends ConsumerStatefulWidget {
  const _SessionHistoryPage();

  @override
  ConsumerState<_SessionHistoryPage> createState() =>
      _SessionHistoryPageState();
}

class _SessionHistoryPageState extends ConsumerState<_SessionHistoryPage> {
  String query = '';

  String? projectName(TimeLog log) => log.projectId == null
      ? null
      : ref.read(tasksHubProvider).valueOrNull == null
          ? 'Project linked'
          : ref
                  .read(tasksHubProvider)
                  .valueOrNull!
                  .projectById(log.projectId!)
                  ?.displayName ??
              'Project unavailable';

  @override
  Widget build(BuildContext context) {
    ref.watch(tasksHubProvider);
    final dayStart = ref.watch(appStateProvider).valueOrNull?.dayStartHour ?? 5;
    final logs =
        FocusAnalytics.fromLogs(ref.watch(timeLogsProvider), dayStart).logs;
    final matches = logs.where((log) {
      final name = projectName(log) ?? '';
      return '${log.topicTitle} ${log.chapterName} ${_activityLabel(log.topicType)} $name'
          .toLowerCase()
          .contains(query.trim().toLowerCase());
    }).toList();
    final entries = <Object>[];
    DateTime? previous;
    for (final log in matches) {
      final day = MetricsService.studyDayStart(dayStart, log.timestamp);
      if (day != previous) {
        entries.add(day);
        previous = day;
      }
      entries.add(log);
    }
    return Scaffold(
      backgroundColor: TasksTheme.background,
      appBar: AppBar(
        backgroundColor: TasksTheme.background,
        title: Text('Session history', style: AppTypography.pageTitle()),
      ),
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: TextField(
            key: const ValueKey('history-search'),
            onChanged: (value) => setState(() => query = value),
            decoration: InputDecoration(
              hintText: 'Search sessions or projects',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: TasksTheme.surface,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
          child: Text(
              '${matches.length} ${matches.length == 1 ? 'session' : 'sessions'} · grouped by study day',
              style: TasksTheme.bodySmall),
        ),
        Expanded(
            child: matches.isEmpty
                ? Center(
                    child: Text('No sessions match your search.',
                        style: TasksTheme.bodyMedium))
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
                              style: TasksTheme.sectionLabel),
                        );
                      }
                      final log = entry as TimeLog;
                      final name = projectName(log);
                      final subject = subjectMeta(log.subjectId).displayName;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _Surface(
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
                                        borderRadius:
                                            BorderRadius.circular(12)),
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
                                            style: TasksTheme.bodyMedium
                                                .copyWith(
                                                    fontWeight:
                                                        FontWeight.w700)),
                                        const SizedBox(height: 4),
                                        Text(
                                            'Recorded ${DateFormat('d MMM yyyy, h:mm a').format(log.timestamp)}',
                                            style: TasksTheme.bodySmall),
                                      ])),
                                ]),
                            const SizedBox(height: 16),
                            Wrap(spacing: 24, runSpacing: 12, children: [
                              _Metric(
                                  value: FocusAnalytics.formatDuration(
                                      log.durationSecs),
                                  label: 'Focus time'),
                              _HistoryDetail(
                                  label: 'Activity',
                                  value: _activityLabel(log.topicType)),
                              if (subject != 'Subject')
                                _HistoryDetail(
                                    label: 'Subject', value: subject),
                              if (log.chapterName.trim().isNotEmpty)
                                _HistoryDetail(
                                    label: 'Chapter', value: log.chapterName),
                              if (name != null)
                                _HistoryDetail(label: 'Project', value: name),
                            ]),
                            if (log.projectId != null &&
                                ref
                                        .read(tasksHubProvider)
                                        .valueOrNull
                                        ?.projectById(log.projectId!) !=
                                    null)
                              TextButton.icon(
                                  onPressed: () => context.push(
                                      '/tasks/project/${Uri.encodeComponent(log.projectId!)}'),
                                  icon: const Icon(Icons.folder_outlined),
                                  label: const Text('Open project')),
                          ],
                        )),
                      );
                    },
                  )),
      ]),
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

class _HistoryDetail extends StatelessWidget {
  final String label;
  final String value;
  const _HistoryDetail({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: TasksTheme.bodyMedium),
          Text(label, style: TasksTheme.bodySmall)
        ],
      );
}

class _FocusChart extends StatelessWidget {
  final List<int> values;
  final DateTime today;
  final int selected;
  final ValueChanged<int> onSelect;
  const _FocusChart(
      {required this.values,
      required this.today,
      required this.selected,
      required this.onSelect});
  @override
  Widget build(BuildContext context) {
    final peak = values.fold<int>(1, (a, b) => b > a ? b : a);
    final chart = SizedBox(
        height: 125,
        width: values.length > 7 ? values.length * 27.0 : null,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
                child: Semantics(
                    button: true,
                    selected: i == selected,
                    label:
                        '${DateFormat('EEE d MMM').format(today.subtract(Duration(days: values.length - 1 - i)))}: ${FocusAnalytics.formatDuration(values[i])}',
                    child: InkWell(
                        key: ValueKey('focus-day-$i'),
                        onTap: () => onSelect(i),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Container(
                                      height: values[i] == 0
                                          ? 4
                                          : 8 + 70 * values[i] / peak,
                                      decoration: BoxDecoration(
                                          color: values[i] == 0
                                              ? TasksTheme.border
                                              : TasksTheme.accent.withValues(
                                                  alpha:
                                                      i == selected ? 1 : .48),
                                          borderRadius:
                                              BorderRadius.circular(5))),
                                  const SizedBox(height: 7),
                                  FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                          i == values.length - 1
                                              ? 'Now'
                                              : values.length <= 7
                                                  ? DateFormat('EE')
                                                      .format(today.subtract(
                                                          Duration(
                                                              days: values
                                                                      .length -
                                                                  1 -
                                                                  i)))
                                                      .substring(0, 2)
                                                  : i % 5 == 0
                                                      ? DateFormat('d').format(
                                                          today.subtract(Duration(
                                                              days: values
                                                                      .length -
                                                                  1 -
                                                                  i)))
                                                      : '',
                                          style: TasksTheme.bodySmall
                                              .copyWith(fontSize: 10))),
                                ]))))),
        ]));
    return values.length > 7
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal, reverse: true, child: chart)
        : chart;
  }
}
