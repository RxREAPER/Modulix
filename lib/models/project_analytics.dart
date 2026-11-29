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
