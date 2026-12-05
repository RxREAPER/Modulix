import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/project_analytics.dart';
import 'package:modulix/models/task_analytics.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';

void main() {
  test('empty review has no fabricated activity', () {
    final review = TaskAnalytics.fromState(const TasksHubState(),
        now: DateTime(2026, 12, 5, 8));
    expect(review.scheduledToday, isEmpty);
    expect(review.completedToday, isEmpty);
    expect(review.overdue, isEmpty);
    expect(review.completedByDay, everyElement(0));
  });

  test(
      'counts standalone, project and archived tasks by completion time and study day',
      () {
    final now = DateTime(2026, 12, 5, 8);
    TaskItem task(String id,
            {String? project,
            DateTime? due,
            bool done = false,
            DateTime? completed}) =>
        TaskItem(
          id: id,
          title: id,
          projectId: project,
          dueDate: due,
          isCompleted: done,
          completedAt: completed,
          createdAt: now,
          updatedAt: now,
        );
    final state = TasksHubState(dayStartHour: 5, projects: [
      TaskProject(id: 'active', name: 'Active', createdAt: now),
      TaskProject(
          id: 'archive', name: 'Archive', isArchived: true, createdAt: now),
    ], tasks: [
      task('standalone', due: DateTime(2026, 12, 5)),
      task('project',
          project: 'active',
          due: DateTime(2026, 12, 5),
          done: true,
          completed: DateTime(2026, 12, 5, 7)),
      task('yesterday',
          due: DateTime(2026, 12, 4),
          done: true,
          completed: DateTime(2026, 12, 5, 4, 59)),
      task('overdue', project: 'active', due: DateTime(2026, 12, 4)),
      task('archived-overdue', project: 'archive', due: DateTime(2026, 12, 4)),
      task('archived-done',
          project: 'archive', done: true, completed: DateTime(2026, 12, 5, 5)),
      task('undated', done: true),
      task('future', done: true, completed: DateTime(2026, 12, 5, 9)),
    ]);
    final review = TaskAnalytics.fromState(state, now: now);
    expect(review.scheduledToday.map((t) => t.id), ['standalone', 'project']);
    expect(review.overdue.map((t) => t.id), ['overdue']);
    expect(
        review.completedToday.map((t) => t.id), ['project', 'archived-done']);
    expect(review.completedByDay, [0, 0, 0, 0, 0, 1, 2]);
    expect(review.completedWithoutDate, 1);
    final projects = ProjectAnalytics.fromState(state, now: now);
    expect(projects.completedByDay.last, 2);
    expect(projects.overdue, 1);
    expect(projects.archivedCount, 1);
  });
}
