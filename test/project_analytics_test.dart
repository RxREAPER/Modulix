import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/project_analytics.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';

void main() {
  test(
      'review prioritizes overdue work and never treats empty projects as done',
      () {
    final now = DateTime(2026, 11, 30, 8);
    TaskProject project(String id, {DateTime? due}) =>
        TaskProject(id: id, name: id, deadline: due, createdAt: now);
    TaskItem task(String id, String projectId,
            {bool done = false, DateTime? due}) =>
        TaskItem(
            id: id,
            title: id,
            projectId: projectId,
            isCompleted: done,
            dueDate: due,
            createdAt: now,
            updatedAt: now);
    final state = TasksHubState(projects: [
      project('finished', due: now.subtract(const Duration(days: 2))),
      project('empty'),
      project('urgent'),
      project('soon', due: now),
    ], tasks: [
      task('done', 'finished', done: true),
      task('overdue', 'urgent', due: now.subtract(const Duration(days: 1))),
      task('next', 'soon'),
    ]);
    final result = ProjectAnalytics.fromState(state, now: now);
    expect(result.needsSetup, 1);
    expect(result.finishedProjects, 1);
    expect(result.remaining, 2);
    expect(result.prioritizedProjects.map((p) => p.project.id),
        ['urgent', 'soon', 'empty', 'finished']);
    expect(result.projects.first.statusLabel, 'Complete');
    expect(result.projects[1].isComplete, isFalse);
  });

  test('next task favors overdue work and pacing uses the study-day boundary',
      () {
    final now = DateTime(2026, 11, 30, 4);
    final review = ProjectReview(
      project: TaskProject(
          id: 'p', name: 'P', createdAt: now, deadline: DateTime(2026, 11, 30)),
      tasks: [
        TaskItem(
            id: 'future',
            title: 'Future',
            projectId: 'p',
            priority: TaskItemPriority.p1urgent,
            dueDate: DateTime(2026, 12, 3),
            createdAt: now,
            updatedAt: now),
        TaskItem(
            id: 'late',
            title: 'Overdue',
            projectId: 'p',
            dueDate: DateTime(2026, 11, 28),
            createdAt: now,
            updatedAt: now),
        TaskItem(
            id: 'later',
            title: 'Later',
            projectId: 'p',
            createdAt: now,
            updatedAt: now),
      ],
      dayStartHour: 5,
      now: now,
    );
    expect(review.daysUntilDeadline, 1);
    expect(review.nextTask?.id, 'late');
    expect(review.suggestedTasksPerDay, 2);
    expect(review.statusLabel, '1 overdue');
  });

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
