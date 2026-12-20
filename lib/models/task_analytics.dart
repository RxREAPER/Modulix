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
  final TaskItem? latestCompleted;
  final TaskItem? nextScheduled;
  final int dayStartHour;
  final DateTime? now;
  final Map<String, int> dailyCompletedMap;
  final int priorSevenDayCompleted;
  final int onTimeCompleted30d;
  final int datedDueCompleted30d;

  const TaskAnalytics({
    required this.scheduledToday,
    required this.completedToday,
    required this.overdue,
    required this.completedByDay,
    required this.completedWithoutDate,
    this.latestCompleted,
    this.nextScheduled,
    this.dayStartHour = 5,
    this.now,
    this.dailyCompletedMap = const {},
    this.priorSevenDayCompleted = 0,
    this.onTimeCompleted30d = 0,
    this.datedDueCompleted30d = 0,
  });

  bool get isNextScheduledOverdue =>
      nextScheduled != null && nextScheduled!.isOverdue(dayStartHour, now);

  int get completedLastSevenDays =>
      completedByDay.fold(0, (sum, count) => sum + count);

  double? get onTimeRate30d => datedDueCompleted30d == 0
      ? null
      : (onTimeCompleted30d / datedDueCompleted30d).clamp(0.0, 1.0);

  int overdueDaysFor(TaskItem task) {
    final due = task.dueDate;
    if (due == null) return 0;
    final today = MetricsService.studyDayDate(dayStartHour, now);
    final diff = today
        .difference(DateTime(due.year, due.month, due.day))
        .inDays;
    return diff > 0 ? diff : 0;
  }

  static List<int> completedByDayWindow(
    TasksHubState state,
    int days, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final start = MetricsService.studyDayStart(state.dayStartHour, current);
    final buckets = List<int>.filled(days, 0);
    for (final task in state.tasks) {
      final completedAt = task.completedAt;
      if (!task.isCompleted ||
          completedAt == null ||
          completedAt.isAfter(current)) {
        continue;
      }
      for (var i = 0; i < days; i++) {
        final day = start.subtract(Duration(days: days - 1 - i));
        if (!completedAt.isBefore(day) &&
            completedAt.isBefore(day.add(const Duration(days: 1)))) {
          buckets[i]++;
          break;
        }
      }
    }
    return buckets;
  }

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
    final dailyMap = <String, int>{};
    final priorStart = start.subtract(const Duration(days: 13));
    final priorEnd = start.subtract(const Duration(days: 6));
    final thirtyStart = start.subtract(const Duration(days: 29));
    var priorSeven = 0;
    var onTime30 = 0;
    var datedDue30 = 0;
    final datedCompletions = <TaskItem>[];
    for (final task in state.tasks) {
      final completedAt = task.completedAt;
      if (!task.isCompleted ||
          completedAt == null ||
          completedAt.isAfter(current)) {
        continue;
      }
      datedCompletions.add(task);
      final key = MetricsService.todayKey(state.dayStartHour, completedAt);
      dailyMap[key] = (dailyMap[key] ?? 0) + 1;
      for (var i = 0; i < 7; i++) {
        final day = start.subtract(Duration(days: 6 - i));
        if (!completedAt.isBefore(day) &&
            completedAt.isBefore(day.add(const Duration(days: 1)))) {
          days[i]++;
          break;
        }
      }
      if (!completedAt.isBefore(priorStart) && completedAt.isBefore(priorEnd)) {
        priorSeven++;
      }
      if (!completedAt.isBefore(thirtyStart) && task.dueDate != null) {
        datedDue30++;
        final dueStudy = DateTime(
          task.dueDate!.year,
          task.dueDate!.month,
          task.dueDate!.day,
        );
        final doneStudy =
            MetricsService.studyDayDate(state.dayStartHour, completedAt);
        if (!doneStudy.isAfter(dueStudy)) onTime30++;
      }
    }
    datedCompletions.sort((a, b) {
      final byCompleted = b.completedAt!.compareTo(a.completedAt!);
      if (byCompleted != 0) return byCompleted;
      final byUpdated = b.updatedAt.compareTo(a.updatedAt);
      return byUpdated != 0 ? byUpdated : a.id.compareTo(b.id);
    });

    final upcomingCandidates = state.tasks
        .where((t) => active(t) && !t.isCompleted && t.dueDate != null)
        .toList()
      ..sort((a, b) {
        int bucket(TaskItem t) {
          if (t.isOverdue(state.dayStartHour, current)) return 0;
          if (t.isDueToday(state.dayStartHour, current)) return 1;
          return 2;
        }

        final byBucket = bucket(a).compareTo(bucket(b));
        if (byBucket != 0) return byBucket;
        final aDate = DateTime(a.dueDate!.year, a.dueDate!.month, a.dueDate!.day);
        final bDate = DateTime(b.dueDate!.year, b.dueDate!.month, b.dueDate!.day);
        final byDate = aDate.compareTo(bDate);
        if (byDate != 0) return byDate;
        final byPriority = a.priority.level.compareTo(b.priority.level);
        if (byPriority != 0) return byPriority;
        final aMinutes =
            (a.dueHour ?? 24) * 60 + (a.dueMinute ?? 0);
        final bMinutes =
            (b.dueHour ?? 24) * 60 + (b.dueMinute ?? 0);
        final byTime = aMinutes.compareTo(bMinutes);
        if (byTime != 0) return byTime;
        return a.createdAt.compareTo(b.createdAt);
      });

    return TaskAnalytics(
      scheduledToday: scheduled,
      completedToday: completed,
      overdue: overdue,
      completedByDay: days,
      completedWithoutDate: state.tasks
          .where((t) => t.isCompleted && t.completedAt == null)
          .length,
      latestCompleted:
          datedCompletions.isEmpty ? null : datedCompletions.first,
      nextScheduled:
          upcomingCandidates.isEmpty ? null : upcomingCandidates.first,
      dayStartHour: state.dayStartHour,
      now: current,
      dailyCompletedMap: dailyMap,
      priorSevenDayCompleted: priorSeven,
      onTimeCompleted30d: onTime30,
      datedDueCompleted30d: datedDue30,
    );
  }
}
