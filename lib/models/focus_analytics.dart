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

  List<int> dailySessionCounts(int days) => List.generate(days, (i) {
        final start = todayStart.subtract(Duration(days: days - 1 - i));
        final end = start.add(const Duration(days: 1));
        return logs
            .where((log) =>
                !log.timestamp.isBefore(start) && log.timestamp.isBefore(end))
            .length;
      });

  int secondsInDays(int days) {
    final start = todayStart.subtract(Duration(days: days - 1));
    return logs
        .where((log) => !log.timestamp.isBefore(start))
        .fold(0, (sum, log) => sum + log.durationSecs);
  }

  /// Total recorded focus seconds in a shifted window of [days], ending
  /// [offsetDays] study days before today (e.g. `days: 7, offsetDays: 7` for
  /// the prior week).
  int secondsInWindow({required int days, int offsetDays = 0}) {
    final end = todayStart.add(Duration(days: 1 - offsetDays));
    final start = end.subtract(Duration(days: days));
    return logs
        .where((log) =>
            !log.timestamp.isBefore(start) && log.timestamp.isBefore(end))
        .fold(0, (sum, log) => sum + log.durationSecs);
  }

  int sessionsInDays(int days) {
    final start = todayStart.subtract(Duration(days: days - 1));
    return logs.where((log) => !log.timestamp.isBefore(start)).length;
  }

  int activeDaysIn(int days) =>
      dailySeconds(days).where((seconds) => seconds > 0).length;

  int avgSessionSeconds(int days) {
    final start = todayStart.subtract(Duration(days: days - 1));
    final windowLogs = logs.where((log) => !log.timestamp.isBefore(start));
    var count = 0;
    var total = 0;
    for (final log in windowLogs) {
      count++;
      total += log.durationSecs;
    }
    return count == 0 ? 0 : (total / count).round();
  }

  int targetHitDays(int days, int targetMins) {
    if (targetMins <= 0) return 0;
    final threshold = targetMins * 60;
    return dailySeconds(days).where((s) => s >= threshold).length;
  }

  /// Aggregates recorded focus seconds by clock hour (0..23) over the last
  /// [days] study days.
  List<int> hourlySeconds(int days) {
    final start = todayStart.subtract(Duration(days: days - 1));
    final buckets = List<int>.filled(24, 0);
    for (final log in logs) {
      if (log.timestamp.isBefore(start)) continue;
      buckets[log.timestamp.hour.clamp(0, 23)] += log.durationSecs;
    }
    return buckets;
  }

  /// Maps `yyyy-MM-dd` study-day keys to total recorded seconds for heatmaps.
  Map<String, int> dailySecondsMap({int dayStartHour = 5}) {
    final map = <String, int>{};
    for (final log in logs) {
      final key = MetricsService.todayKey(dayStartHour, log.timestamp);
      map[key] = (map[key] ?? 0) + log.durationSecs;
    }
    return map;
  }

  /// Computes current and best study-day streak. Rest days outside
  /// [preferredStudyDays] (ISO 1=Mon..7=Sun) act as grace days and never break
  /// a streak, while studying on a rest day still counts.
  ({int current, int best}) studyDayStreak({
    Set<int> preferredStudyDays = const {1, 2, 3, 4, 5, 6, 7},
    int? targetMins,
    int dayStartHour = 5,
  }) {
    final effectivePreferred = preferredStudyDays.isEmpty
        ? const {1, 2, 3, 4, 5, 6, 7}
        : preferredStudyDays;
    final threshold =
        targetMins != null && targetMins > 0 ? targetMins * 60 : 1;
    final byDay = dailySecondsMap(dayStartHour: dayStartHour);
    final qualified = <DateTime>{};
    for (final entry in byDay.entries) {
      if (entry.value < threshold) continue;
      final parsed = DateTime.tryParse(entry.key);
      if (parsed != null) {
        qualified.add(DateTime(parsed.year, parsed.month, parsed.day));
      }
    }
    if (qualified.isEmpty) return (current: 0, best: 0);

    final today = MetricsService.studyDayDate(dayStartHour, now);
    final sorted = qualified.toList()..sort();
    final earliest = sorted.first;

    // Walk backward from today (allow today to be incomplete without breaking
    // an ongoing streak from yesterday).
    var current = 0;
    var cursor = today;
    if (!qualified.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (!cursor.isBefore(earliest)) {
      if (qualified.contains(cursor)) {
        current++;
      } else if (effectivePreferred.contains(cursor.weekday)) {
        break;
      }
      cursor = cursor.subtract(const Duration(days: 1));
    }

    var best = 0;
    var running = 0;
    var walk = earliest;
    while (!walk.isAfter(today)) {
      if (qualified.contains(walk)) {
        running++;
        if (running > best) best = running;
      } else if (effectivePreferred.contains(walk.weekday)) {
        running = 0;
      }
      walk = walk.add(const Duration(days: 1));
    }

    return (current: current, best: best);
  }

  /// Concise 1-line decision-centric takeaway computed strictly from real logs.
  String insightLine({
    required int days,
    int? dailyTargetMins,
    Set<int> preferredStudyDays = const {1, 2, 3, 4, 5, 6, 7},
    int dayStartHour = 5,
  }) {
    if (logs.isEmpty) {
      return dailyTargetMins != null
          ? 'Start a session to track your ${formatDuration(dailyTargetMins * 60)} daily target.'
          : 'Record your first session to unlock focus trends.';
    }
    final currentSecs = secondsInWindow(days: days, offsetDays: 0);
    final priorSecs = secondsInWindow(days: days, offsetDays: days);
    final parts = <String>[];
    if (priorSecs > 0) {
      final deltaPct = (((currentSecs - priorSecs) / priorSecs) * 100).round();
      if (deltaPct != 0) {
        parts.add(
            '${deltaPct > 0 ? '+' : ''}$deltaPct% vs prior ${days}d');
      } else {
        parts.add('Steady with prior ${days}d');
      }
    } else if (currentSecs > 0) {
      parts.add('${formatDuration(currentSecs)} logged in ${days}d');
    }

    if (dailyTargetMins != null && dailyTargetMins > 0) {
      final hits = targetHitDays(days, dailyTargetMins);
      parts.add('$hits/$days days hit target');
    } else {
      final streak = studyDayStreak(
        preferredStudyDays: preferredStudyDays,
        dayStartHour: dayStartHour,
      );
      if (streak.current > 0) {
        parts.add('${streak.current}-day streak');
      } else {
        final active = activeDaysIn(days);
        parts.add('$active/$days active days');
      }
    }
    return parts.isEmpty ? 'Build momentum one session at a time.' : parts.join(' · ');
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
