import '../providers/tasks_hub_provider.dart';
import '../services/metrics_service.dart';
import 'task_item.dart';
import 'task_project.dart';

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
      return deadline != 0
          ? deadline
          : a.project.createdAt.compareTo(b.project.createdAt);
    });
  int get completedLastSevenDays =>
      completedByDay.fold(0, (sum, count) => sum + count);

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

  int get attentionLevel {
    if (isComplete) return 4;
    if (overdue > 0 || (daysUntilDeadline != null && daysUntilDeadline! < 0)) {
      return 0;
    }
    if (total == 0) return 2;
    if (daysUntilDeadline != null && daysUntilDeadline! <= 7) return 1;
    return 3;
  }

  String get statusLabel {
    if (isComplete) return 'Complete';
    if (overdue > 0) return '$overdue overdue';
    if (daysUntilDeadline != null && daysUntilDeadline! < 0) {
      return 'Past deadline';
    }
    if (total == 0) return 'Not started';
    if (daysUntilDeadline == 0) return 'Due today';
    if (daysUntilDeadline == 1) return 'Due tomorrow';
    if (daysUntilDeadline != null && daysUntilDeadline! <= 7) {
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
