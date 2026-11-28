import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/project_analytics.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';

void main() {
  test(
      'review uses completion times, study-day boundaries and archived history',
      () {
    final now = DateTime(2026, 11, 28, 8);
    final active = TaskProject(id: 'active', name: 'A', createdAt: now);
    final archived = TaskProject(
        id: 'archived', name: 'B', isArchived: true, createdAt: now);
    TaskItem task(String id, String project,
            {bool done = false, DateTime? completedAt, DateTime? due}) =>
        TaskItem(
          id: id,
          title: id,
          projectId: project,
          isCompleted: done,
          completedAt: completedAt,
          dueDate: due,
          createdAt: now,
          updatedAt: now,
        );
    final state = TasksHubState(
        projects: [active, archived],
        dayStartHour: 5,
        tasks: [
          task('before-boundary', 'active',
              done: true, completedAt: DateTime(2026, 11, 28, 4, 30)),
          task('today', 'active',
              done: true, completedAt: DateTime(2026, 11, 28, 7)),
          task('no-completion-time', 'active', done: true),
          task('overdue', 'active', due: DateTime(2026, 11, 27)),
          task('archive', 'archived',
              done: true, completedAt: DateTime(2026, 11, 28, 7)),
        ]);
    final review = ProjectAnalytics.fromState(state, now: now);
    expect(review.projects.length, 1);
    expect(review.archivedCount, 1);
    expect(review.completed, 3);
    expect(review.total, 4);
    expect(review.overdue, 1);
    expect(review.completedByDay, [0, 0, 0, 0, 0, 1, 2]);
    expect(review.completedLastSevenDays, 3);
    expect(review.completedWithoutDate, 1);
    expect(review.projects.single.lastCompleted, DateTime(2026, 11, 28, 7));
  });
}
