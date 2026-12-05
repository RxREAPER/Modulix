import '../providers/tasks_hub_provider.dart';
import '../services/metrics_service.dart';
import 'task_item.dart';

/// Task review derived only from Tasks Hub records and actual completion dates.
class TaskAnalytics {
  final List<TaskItem> scheduledToday;
  final List<TaskItem> completedToday;
  final List<TaskItem> overdue;
  final List<int> completedByDay;
  final int completedWithoutDate;

  const TaskAnalytics(
      {required this.scheduledToday,
      required this.completedToday,
      required this.overdue,
      required this.completedByDay,
      required this.completedWithoutDate});

  factory TaskAnalytics.fromState(TasksHubState state, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final start = MetricsService.studyDayStart(state.dayStartHour, current);
    final end = start.add(const Duration(days: 1));
    final archived = state.archivedProjects.map((p) => p.id).toSet();
    bool active(TaskItem t) =>
        t.projectId == null || !archived.contains(t.projectId);
    final scheduled = state.tasks
        .where((t) => active(t) && t.isDueToday(state.dayStartHour, current))
        .toList();
    final completed = state.tasks
        .where((t) =>
            t.isCompleted &&
            t.completedAt != null &&
            !t.completedAt!.isBefore(start) &&
            t.completedAt!.isBefore(end) &&
            !t.completedAt!.isAfter(current))
        .toList();
    final overdue = state.tasks
        .where((t) => active(t) && t.isOverdue(state.dayStartHour, current))
        .toList();
    final days = List<int>.filled(7, 0);
    for (final task in state.tasks) {
      final completedAt = task.completedAt;
      if (!task.isCompleted ||
          completedAt == null ||
          completedAt.isAfter(current)) {
        continue;
      }
      for (var i = 0; i < 7; i++) {
        final day = start.subtract(Duration(days: 6 - i));
        if (!completedAt.isBefore(day) &&
            completedAt.isBefore(day.add(const Duration(days: 1)))) {
          days[i]++;
          break;
        }
      }
    }
    return TaskAnalytics(
        scheduledToday: scheduled,
        completedToday: completed,
        overdue: overdue,
        completedByDay: days,
        completedWithoutDate: state.tasks
            .where((t) => t.isCompleted && t.completedAt == null)
            .length);
  }
}
