import '../providers/tasks_hub_provider.dart';
import '../services/metrics_service.dart';
import 'focus_analytics.dart';
import 'task_item.dart';
import 'task_project.dart';
import 'time_log.dart';

enum ProjectActivityKind { focusSession, taskCompleted }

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
