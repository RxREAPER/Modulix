import '../services/metrics_service.dart';
import 'task_item.dart';
import 'time_log.dart';

/// Aggregates recorded activity by configured study day without inventing dates.
class ProgressActivity {
  final Map<String, int> focusSeconds;
  final Map<String, int> completedTasks;
  final Map<String, int> streakDays;
  const ProgressActivity._(
      this.focusSeconds, this.completedTasks, this.streakDays);

  /// Groups dated curriculum completions by study day without inventing dates.
  static Map<String, int> datedCompletions(
      Map<String, dynamic> completed, int dayStartHour,
      {DateTime? now}) {
    final current = now ?? DateTime.now();
    final result = <String, int>{};
    for (final value in completed.values) {
      final raw = value is Map ? value['date'] : value;
      final date = raw is String ? DateTime.tryParse(raw) : null;
      if (date == null || date.isAfter(current)) continue;
      final key = MetricsService.todayKey(dayStartHour, date.toLocal());
      result[key] = (result[key] ?? 0) + 1;
    }
    return result;
  }

  factory ProgressActivity.fromRecords(
      {required Map<String, int> videoHistory,
      required Map<String, int> qbanks,
      required Map<String, int> notes,
      required List<TimeLog> logs,
      required List<TaskItem> tasks,
      required int dayStartHour,
      DateTime? now}) {
    final current = now ?? DateTime.now();
    final todayKey = MetricsService.todayKey(dayStartHour, current);
    final focus = <String, int>{};
    for (final log in logs) {
      if (log.durationSecs <= 0 || log.timestamp.isAfter(current)) continue;
      final key =
          MetricsService.todayKey(dayStartHour, log.timestamp.toLocal());
      focus[key] = (focus[key] ?? 0) + log.durationSecs;
    }
    final taskDays = <String, int>{};
    for (final task in tasks) {
      final date = task.completedAt;
      if (!task.isCompleted || date == null || date.isAfter(current)) continue;
      final key = MetricsService.todayKey(dayStartHour, date.toLocal());
      taskDays[key] = (taskDays[key] ?? 0) + 1;
    }
    final days = <String, int>{};
    for (final map in [videoHistory, qbanks, notes, focus, taskDays]) {
      for (final entry in map.entries) {
        if (entry.value > 0 && entry.key.compareTo(todayKey) <= 0) {
          days[entry.key] = 1;
        }
      }
    }
    return ProgressActivity._(focus, taskDays, days);
  }
}
