import '../services/metrics_service.dart';
import 'task_item.dart';
import 'time_log.dart';

typedef FocusBucketStats = ({int seconds, int sessions});

/// Recorded focus sessions. Unfinished timer time is intentionally separate.
class FocusAnalytics {
  final List<TimeLog> logs;
  final DateTime todayStart;
  final DateTime now;
  const FocusAnalytics._(this.logs, this.todayStart, this.now);

  factory FocusAnalytics.fromLogs(List<TimeLog> source, int dayStartHour,
      {DateTime? now}) {
    final current = now ?? DateTime.now();
    final byId = <String, TimeLog>{};
    for (var i = 0; i < source.length; i++) {
      final log = source[i];
      if (log.durationSecs > 0 && !log.timestamp.isAfter(current)) {
        byId[log.id.isEmpty ? '\u0000missing-$i' : log.id] = log;
      }
    }
    final logs = byId.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return FocusAnalytics._(
        logs, MetricsService.studyDayStart(dayStartHour, current), current);
  }

  /// Resolves the stable task ID linked to [log], if one can be established
  /// without guessing from titles or unlinked curriculum sessions.
  static String? resolvedTaskId(TimeLog log,
      {Map<String, TaskItem> tasksById = const {}}) {
    final explicit = log.taskId?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final topic = log.topicId?.trim();
    if (topic == null || topic.isEmpty) return null;
    if (tasksById.containsKey(topic) || log.topicType.toLowerCase() == 'task') {
      return topic;
    }
    return null;
  }

  /// Resolves the project ID for [log]. Explicit [TimeLog.projectId] always wins
  /// (preserving history if a task is deleted or changed); otherwise falls back
  /// to the linked task's project when [tasksById] is provided.
  static String? resolvedProjectId(TimeLog log,
      {Map<String, TaskItem> tasksById = const {}}) {
    final explicit = log.projectId?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final taskId = resolvedTaskId(log, tasksById: tasksById);
    if (taskId == null) return null;
    final taskProject = tasksById[taskId]?.projectId?.trim();
    if (taskProject == null || taskProject.isEmpty) return null;
    return taskProject;
  }

  int get totalSeconds => logs.fold(0, (n, log) => n + log.durationSecs);
  List<TimeLog> get todayLogs =>
      logs.where((log) => !log.timestamp.isBefore(todayStart)).toList();
  int get todaySeconds => todayLogs.fold(0, (n, log) => n + log.durationSecs);

  List<int> dailySeconds(int days) => List.generate(days, (i) {
        final start = todayStart.subtract(Duration(days: days - 1 - i));
        final end = start.add(const Duration(days: 1));
        return logs
            .where((log) =>
                !log.timestamp.isBefore(start) && log.timestamp.isBefore(end))
            .fold(0, (sum, log) => sum + log.durationSecs);
      });

  int secondsInDays(int days) {
    final start = todayStart.subtract(Duration(days: days - 1));
    return logs
        .where((log) => !log.timestamp.isBefore(start))
        .fold(0, (sum, log) => sum + log.durationSecs);
  }

  int sessionsInDays(int days) {
    final start = todayStart.subtract(Duration(days: days - 1));
    return logs.where((log) => !log.timestamp.isBefore(start)).length;
  }

  List<TimeLog> logsForProject(String id,
      {Map<String, TaskItem> tasksById = const {}}) {
    if (id.isEmpty) return const [];
    return logs
        .where(
            (log) => resolvedProjectId(log, tasksById: tasksById) == id)
        .toList();
  }

  int secondsForProject(String id,
      {Map<String, TaskItem> tasksById = const {}}) =>
      logsForProject(id, tasksById: tasksById)
          .fold(0, (sum, log) => sum + log.durationSecs);

  int sessionCountForProject(String id,
      {Map<String, TaskItem> tasksById = const {}}) =>
      logsForProject(id, tasksById: tasksById).length;

  Map<String, FocusBucketStats> projectStats(
      {Map<String, TaskItem> tasksById = const {}}) {
    final result = <String, FocusBucketStats>{};
    for (final log in logs) {
      final projectId = resolvedProjectId(log, tasksById: tasksById);
      if (projectId == null) continue;
      final prev = result[projectId] ?? (seconds: 0, sessions: 0);
      result[projectId] = (
        seconds: prev.seconds + log.durationSecs,
        sessions: prev.sessions + 1,
      );
    }
    return result;
  }

  List<TimeLog> logsForTask(String taskId,
      {Map<String, TaskItem> tasksById = const {}}) {
    if (taskId.isEmpty) return const [];
    return logs
        .where((log) => resolvedTaskId(log, tasksById: tasksById) == taskId)
        .toList();
  }

  int secondsForTask(String taskId,
      {Map<String, TaskItem> tasksById = const {}}) =>
      logsForTask(taskId, tasksById: tasksById)
          .fold(0, (sum, log) => sum + log.durationSecs);

  int sessionCountForTask(String taskId,
      {Map<String, TaskItem> tasksById = const {}}) =>
      logsForTask(taskId, tasksById: tasksById).length;

  static String formatDuration(int seconds) {
    if (seconds <= 0) return '0m';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainder = seconds % 60;
    return [
      if (hours > 0) '${hours}h',
      if (minutes > 0) '${minutes}m',
      if (remainder > 0) '${remainder}s'
    ].join(' ');
  }
}
