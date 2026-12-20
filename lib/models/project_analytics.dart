import '../providers/tasks_hub_provider.dart';
import '../services/metrics_service.dart';
import 'focus_analytics.dart';
import 'task_item.dart';
import 'task_project.dart';
import 'time_log.dart';

enum ProjectActivityKind { focusSession, taskCompleted }

enum ProjectPaceStatus {
  complete,
  overdue,
  behind,
  tight,
  onTrack,
  steady,
  notStarted,
}

class ProjectActivityItem {
  final ProjectActivityKind kind;
  final DateTime timestamp;
  final TimeLog? log;
  final TaskItem? task;

  ProjectActivityItem.focus(TimeLog session)
      : kind = ProjectActivityKind.focusSession,
        timestamp = session.timestamp,
        log = session,
        task = null;

  ProjectActivityItem.completed(TaskItem completedTask)
      : kind = ProjectActivityKind.taskCompleted,
        timestamp = completedTask.completedAt!,
        log = null,
        task = completedTask;
}

/// Active project metrics and completion history across active and archived
/// projects. History uses completion timestamps, not due or last-edit dates.
class ProjectAnalytics {
  final List<ProjectReview> projects;
  final List<int> completedByDay;
  final int archivedCount;
  final int completedWithoutDate;

  const ProjectAnalytics(
      {required this.projects,
      required this.completedByDay,
      required this.archivedCount,
      required this.completedWithoutDate});

  int get total => projects.fold(0, (sum, p) => sum + p.total);
  int get completed => projects.fold(0, (sum, p) => sum + p.completed);
  int get overdue => projects.fold(0, (sum, p) => sum + p.overdue);
  int get remaining => total - completed;
  int get needsSetup => projects.where((p) => p.total == 0).length;
  int get finishedProjects => projects.where((p) => p.isComplete).length;

  List<ProjectReview> get prioritizedProjects => [...projects]..sort((a, b) {
      final urgency = a.attentionLevel.compareTo(b.attentionLevel);
      if (urgency != 0) return urgency;
      final deadline = (a.daysUntilDeadline ?? 99999)
          .compareTo(b.daysUntilDeadline ?? 99999);
      if (deadline != 0) return deadline;
      final order = a.project.sortOrder.compareTo(b.project.sortOrder);
      if (order != 0) return order;
      final created = a.project.createdAt.compareTo(b.project.createdAt);
      return created != 0 ? created : a.project.id.compareTo(b.project.id);
    });

  List<ProjectReview> get previewProjects => prioritizedProjects;

  int get completedLastSevenDays =>
      completedByDay.fold(0, (sum, count) => sum + count);

  int get overdueProjectCount =>
      projects.where((p) => p.isDeadlineOverdue).length;

  int get dueSoonCount => projects
      .where((p) =>
          !p.isComplete &&
          p.daysUntilDeadline != null &&
          p.daysUntilDeadline! >= 0 &&
          p.daysUntilDeadline! <= 7)
      .length;

  /// Project task completion counts across the last [days] study days,
  /// including archived projects for historical accuracy.
  static List<int> completedByDayWindow(
    TasksHubState state,
    int days, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final today = MetricsService.studyDayStart(state.dayStartHour, current);
    final ids = state.projects.map((p) => p.id).toSet();
    final counts = List<int>.filled(days, 0);
    for (final task in state.tasks) {
      final completedAt = task.completedAt;
      if (!ids.contains(task.projectId) ||
          !task.isCompleted ||
          completedAt == null ||
          completedAt.isAfter(current)) {
        continue;
      }
      for (var i = 0; i < days; i++) {
        final day = today.subtract(Duration(days: days - 1 - i));
        if (!completedAt.isBefore(day) &&
            completedAt.isBefore(day.add(const Duration(days: 1)))) {
          counts[i]++;
          break;
        }
      }
    }
    return counts;
  }

  /// Recorded focus seconds tied to any project (active or archived) per study
  /// day over the last [days] days.
  static List<int> projectFocusByDay(
    TasksHubState state,
    FocusAnalytics focus,
    int days,
  ) {
    final ids = state.projects.map((p) => p.id).toSet();
    final tasksById = <String, TaskItem>{
      for (final t in state.tasks) t.id: t,
    };
    final counts = List<int>.filled(days, 0);
    for (final log in focus.logs) {
      final pid = FocusAnalytics.resolvedProjectId(log, tasksById: tasksById);
      if (pid == null || !ids.contains(pid)) continue;
      for (var i = 0; i < days; i++) {
        final day = focus.todayStart.subtract(Duration(days: days - 1 - i));
        if (!log.timestamp.isBefore(day) &&
            log.timestamp.isBefore(day.add(const Duration(days: 1)))) {
          counts[i] += log.durationSecs;
          break;
        }
      }
    }
    return counts;
  }

  static ProjectReview? reviewForProject(
    String projectId,
    TasksHubState state, {
    DateTime? now,
  }) {
    final project = state.projectById(projectId);
    if (project == null) return null;
    final current = now ?? DateTime.now();
    final tasks = state.tasks.where((t) => t.projectId == projectId).toList();
    return ProjectReview(
      project: project,
      tasks: tasks,
      dayStartHour: state.dayStartHour,
      now: current,
    );
  }

  static List<ProjectActivityItem> recentActivityForProject(
    String projectId,
    TasksHubState state,
    FocusAnalytics focus, {
    DateTime? now,
    int limit = 8,
  }) {
    final current = now ?? DateTime.now();
    final tasksById = {for (final t in state.tasks) t.id: t};
    final events = <ProjectActivityItem>[
      for (final log in focus.logsForProject(projectId, tasksById: tasksById))
        ProjectActivityItem.focus(log),
      for (final task in state.tasks)
        if (task.projectId == projectId &&
            task.isCompleted &&
            task.completedAt != null &&
            !task.completedAt!.isAfter(current))
          ProjectActivityItem.completed(task),
    ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return events.take(limit).toList();
  }

  factory ProjectAnalytics.fromState(TasksHubState state, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = MetricsService.studyDayStart(state.dayStartHour, current);
    final dayStarts =
        List.generate(7, (i) => today.subtract(Duration(days: 6 - i)));
    final ids = state.projects.map((p) => p.id).toSet();
    final counts = List<int>.filled(7, 0);
    final tasksByProject = <String, List<TaskItem>>{};
    for (final task in state.tasks) {
      if (task.projectId != null) {
        (tasksByProject[task.projectId!] ??= []).add(task);
      }
      if (!ids.contains(task.projectId) ||
          !task.isCompleted ||
          task.completedAt == null ||
          task.completedAt!.isAfter(current)) {
        continue;
      }
      for (var i = 0; i < dayStarts.length; i++) {
        if (!task.completedAt!.isBefore(dayStarts[i]) &&
            task.completedAt!
                .isBefore(dayStarts[i].add(const Duration(days: 1)))) {
          counts[i]++;
          break;
        }
      }
    }
    return ProjectAnalytics(
      projects: [
        for (final project in state.activeProjects)
          ProjectReview(
              project: project,
              tasks: tasksByProject[project.id] ?? const [],
              dayStartHour: state.dayStartHour,
              now: current)
      ],
      completedByDay: counts,
      archivedCount: state.archivedProjects.length,
      completedWithoutDate: state.tasks
          .where((task) =>
              ids.contains(task.projectId) &&
              task.isCompleted &&
              task.completedAt == null)
          .length,
    );
  }
}

class ProjectReview {
  final TaskProject project;
  final List<TaskItem> tasks;
  final int dayStartHour;
  final DateTime now;
  const ProjectReview(
      {required this.project,
      required this.tasks,
      required this.dayStartHour,
      required this.now});

  int get total => tasks.length;
  int get completed => tasks.where((t) => t.isCompleted).length;
  int get remaining => total - completed;
  int get overdue => tasks.where((t) => t.isOverdue(dayStartHour, now)).length;
  double get progress => total == 0 ? 0 : completed / total;
  bool get isComplete => total > 0 && remaining == 0;
  int? get daysUntilDeadline {
    final deadline = project.deadline;
    if (deadline == null) return null;
    final today = MetricsService.studyDayDate(dayStartHour, now);
    return DateTime(deadline.year, deadline.month, deadline.day)
        .difference(today)
        .inDays;
  }

  bool get isDeadlineOverdue =>
      !isComplete && daysUntilDeadline != null && daysUntilDeadline! < 0;

  int get attentionLevel {
    if (isComplete) return 4;
    if (overdue > 0 || (daysUntilDeadline != null && daysUntilDeadline! < 0)) {
      return 0;
    }
    if (daysUntilDeadline != null && daysUntilDeadline! >= 0) return 1;
    if (total == 0) return 3;
    return 2;
  }

  String get deadlineLabel {
    if (isComplete) return 'Complete';
    final days = daysUntilDeadline;
    if (days == null) return 'No deadline';
    if (days < 0) {
      final count = -days;
      return count == 1 ? '1 day overdue' : '$count days overdue';
    }
    if (days == 0) return 'Due today';
    if (days == 1) return 'Due tomorrow';
    return 'Due in $days days';
  }

  String get previewStateLabel {
    if (isComplete) return 'Complete';
    if (daysUntilDeadline != null && daysUntilDeadline! < 0) {
      return deadlineLabel;
    }
    if (overdue > 0) {
      return overdue == 1 ? '1 task overdue' : '$overdue tasks overdue';
    }
    return deadlineLabel;
  }

  String get statusLabel {
    if (isComplete) return 'Complete';
    if (overdue > 0) return '$overdue overdue';
    if (daysUntilDeadline != null && daysUntilDeadline! < 0) {
      return deadlineLabel;
    }
    if (total == 0) return 'Not started';
    if (daysUntilDeadline == 0) return 'Due today';
    if (daysUntilDeadline == 1) return 'Due tomorrow';
    if (daysUntilDeadline != null) {
      return 'Due in $daysUntilDeadline days';
    }
    return 'In progress';
  }

  TaskItem? get nextTask {
    final pending = tasks.where((t) => !t.isCompleted).toList()
      ..sort((a, b) {
        final overdueOrder = (a.isOverdue(dayStartHour, now) ? 0 : 1)
            .compareTo(b.isOverdue(dayStartHour, now) ? 0 : 1);
        if (overdueOrder != 0) return overdueOrder;
        final priority = a.priority.level.compareTo(b.priority.level);
        if (priority != 0) return priority;
        final due = (a.dueDate ?? DateTime(9999))
            .compareTo(b.dueDate ?? DateTime(9999));
        return due != 0 ? due : a.createdAt.compareTo(b.createdAt);
      });
    return pending.isEmpty ? null : pending.first;
  }

  int? get suggestedTasksPerDay =>
      remaining > 0 && daysUntilDeadline != null && daysUntilDeadline! >= 0
          ? (remaining / (daysUntilDeadline! + 1)).ceil()
          : null;

  String get modeLabel => project.isSelfStudy ? 'Self-Study' : 'Module';

  /// Daily completion counts for this single project over the last [days]
  /// study days (used for compact sparklines on review cards).
  List<int> dailyCompletions(int days) {
    final today = MetricsService.studyDayStart(dayStartHour, now);
    final counts = List<int>.filled(days, 0);
    for (final task in tasks) {
      final completedAt = task.completedAt;
      if (!task.isCompleted ||
          completedAt == null ||
          completedAt.isAfter(now)) {
        continue;
      }
      for (var i = 0; i < days; i++) {
        final day = today.subtract(Duration(days: days - 1 - i));
        if (!completedAt.isBefore(day) &&
            completedAt.isBefore(day.add(const Duration(days: 1)))) {
          counts[i]++;
          break;
        }
      }
    }
    return counts;
  }

  /// Linear-style pace indicator computed from real deadline and recent 7-day
  /// completion velocity (no fabricated estimates).
  ProjectPaceStatus get paceStatus {
    if (isComplete) return ProjectPaceStatus.complete;
    if (total == 0) return ProjectPaceStatus.notStarted;
    final days = daysUntilDeadline;
    if (days != null && days < 0) return ProjectPaceStatus.overdue;
    if (days == null) {
      return overdue > 0 ? ProjectPaceStatus.behind : ProjectPaceStatus.steady;
    }
    final recentDone = dailyCompletions(7).fold<int>(0, (a, b) => a + b);
    final dailyRate = recentDone / 7.0;
    final neededRate = remaining / (days + 1);
    if (overdue > 0 || (days <= 2 && neededRate > 2.5)) {
      return ProjectPaceStatus.behind;
    }
    if (dailyRate >= neededRate && neededRate > 0) {
      return ProjectPaceStatus.onTrack;
    }
    if (neededRate <= 3.0 && days >= 2) {
      return ProjectPaceStatus.tight;
    }
    return ProjectPaceStatus.behind;
  }

  /// Compares actual completion ratio vs linear elapsed time ratio between
  /// `createdAt` and `deadline`. Returns `null` when there is no valid span.
  ({double actual, double ideal})? get burndownComparison {
    final deadline = project.deadline;
    if (deadline == null || total == 0) return null;
    final start = DateTime(
        project.createdAt.year, project.createdAt.month, project.createdAt.day);
    final end = DateTime(deadline.year, deadline.month, deadline.day);
    final totalSpan = end.difference(start).inDays;
    if (totalSpan <= 0) return null;
    final today = MetricsService.studyDayDate(dayStartHour, now);
    final elapsed = today.difference(start).inDays.clamp(0, totalSpan);
    return (actual: progress, ideal: elapsed / totalSpan);
  }

  DateTime? get lastCompleted {
    final dates = tasks
        .where((t) =>
            t.isCompleted &&
            t.completedAt != null &&
            !t.completedAt!.isAfter(now))
        .map((t) => t.completedAt!)
        .toList()
      ..sort();
    return dates.isEmpty ? null : dates.last;
  }
}
