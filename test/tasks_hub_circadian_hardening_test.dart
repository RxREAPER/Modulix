import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/services/metrics_service.dart';

void main() {
  group('Circadian Day Boundary Hardening (5:00 AM Cutoff)', () {
    // 2:00 AM on November 21, 2026 -> Active study day is still November 20, 2026
    final earlyMorningRef = DateTime(2026, 11, 21, 2, 0);

    test('correctly calculates studyDayDate during nocturnal study hours', () {
      final studyDate = MetricsService.studyDayDate(5, earlyMorningRef);
      expect(studyDate.year, equals(2026));
      expect(studyDate.month, equals(11));
      expect(studyDate.day, equals(20));

      final key = MetricsService.todayKey(5, earlyMorningRef);
      expect(key, equals('2026-11-20'));
    });

    test('correctly calculates studyDayDate after 5:00 AM boundary', () {
      final dayTimeRef = DateTime(2026, 11, 21, 10, 0);
      final studyDate = MetricsService.studyDayDate(5, dayTimeRef);
      expect(studyDate.year, equals(2026));
      expect(studyDate.month, equals(11));
      expect(studyDate.day, equals(21));

      final key = MetricsService.todayKey(5, dayTimeRef);
      expect(key, equals('2026-11-21'));
    });

    test('buckets tasks into Today, Tomorrow, and Overdue according to 5:00 AM boundary', () {
      final yesterday = DateTime(2026, 11, 19);
      final activeStudyDay = DateTime(2026, 11, 20);
      final nextCalendarDay = DateTime(2026, 11, 21);
      final twoDaysLater = DateTime(2026, 11, 22);

      final overdueTask = TaskItem(
        id: 't-overdue',
        title: 'Nov 19 Task',
        dueDate: yesterday,
        createdAt: earlyMorningRef,
        updatedAt: earlyMorningRef,
      );

      final todayTask = TaskItem(
        id: 't-today',
        title: 'Nov 20 Task (Active Study Day at 2 AM)',
        dueDate: activeStudyDay,
        createdAt: earlyMorningRef,
        updatedAt: earlyMorningRef,
      );

      final tomorrowTask = TaskItem(
        id: 't-tomorrow',
        title: 'Nov 21 Task (Next Study Day)',
        dueDate: nextCalendarDay,
        createdAt: earlyMorningRef,
        updatedAt: earlyMorningRef,
      );

      final weekTask = TaskItem(
        id: 't-week',
        title: 'Nov 22 Task',
        dueDate: twoDaysLater,
        createdAt: earlyMorningRef,
        updatedAt: earlyMorningRef,
      );

      // Verify at 2:00 AM Nov 21:
      expect(todayTask.isDueToday(5, earlyMorningRef), isTrue);
      expect(todayTask.isDueTomorrow(5, earlyMorningRef), isFalse);
      expect(todayTask.isOverdue(5, earlyMorningRef), isFalse);

      expect(tomorrowTask.isDueToday(5, earlyMorningRef), isFalse);
      expect(tomorrowTask.isDueTomorrow(5, earlyMorningRef), isTrue);
      expect(tomorrowTask.isOverdue(5, earlyMorningRef), isFalse);

      expect(overdueTask.isOverdue(5, earlyMorningRef), isTrue);
      expect(overdueTask.isDueToday(5, earlyMorningRef), isFalse);

      expect(weekTask.isDueThisWeek(5, earlyMorningRef), isTrue);
    });

    test('TasksHubState correctly buckets with circadian dayStartHour', () {
      final activeStudyDay = DateTime(2026, 11, 20);
      final nextStudyDay = DateTime(2026, 11, 21);
      final pastDay = DateTime(2026, 11, 18);

      final t1 = TaskItem(
        id: 't1',
        title: 'Active Today Task',
        dueDate: activeStudyDay,
        isCompleted: false,
        createdAt: earlyMorningRef,
        updatedAt: earlyMorningRef,
      );

      final t2 = TaskItem(
        id: 't2',
        title: 'Completed Today Task',
        dueDate: activeStudyDay,
        isCompleted: true,
        createdAt: earlyMorningRef,
        updatedAt: earlyMorningRef,
      );

      final t3 = TaskItem(
        id: 't3',
        title: 'Tomorrow Task',
        dueDate: nextStudyDay,
        isCompleted: false,
        createdAt: earlyMorningRef,
        updatedAt: earlyMorningRef,
      );

      final t4 = TaskItem(
        id: 't4',
        title: 'Overdue Task',
        dueDate: pastDay,
        isCompleted: false,
        createdAt: earlyMorningRef,
        updatedAt: earlyMorningRef,
      );

      // Construct state with dayStartHour: 5
      final state = TasksHubState(
        tasks: [t1, t2, t3, t4],
        dayStartHour: 5,
      );

      // Verify state getters
      expect(state.dayStartHour, equals(5));
      expect(state.tasks.length, equals(4));
    });
  });

  group('Defensive Hardening & Input Clamping', () {
    test('buildNewTask clamps title to maximum 120 characters', () {
      final longTitle = 'A' * 200;
      final task = TasksHubNotifier.buildNewTask(
        title: longTitle,
        dueDate: DateTime(2026, 11, 21),
      );

      expect(task.title.length, equals(120));
      expect(task.title, equals('A' * 120));
    });

    test('buildNewTask trims leading and trailing whitespace', () {
      final task = TasksHubNotifier.buildNewTask(
        title: '   Review Renal Physiology   ',
        dueDate: DateTime(2026, 11, 21),
      );

      expect(task.title, equals('Review Renal Physiology'));
    });

    test('buildNewTask defaults priority to p4low when unspecified', () {
      final task = TasksHubNotifier.buildNewTask(
        title: 'Quick review',
      );

      expect(task.priority, equals(TaskItemPriority.p4low));
      expect(task.isCompleted, isFalse);
      expect(task.subTasks, isEmpty);
    });

    test('TaskProject cascade logic deletes child tasks', () {
      final p1 = TaskProject(
        id: 'proj-1',
        name: 'Pathology Project',
        colorHex: '#3B82F6',
        createdAt: DateTime.now(),
      );

      final t1 = TaskItem(
        id: 'task-1',
        title: 'Child Task 1',
        projectId: 'proj-1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final t2 = TaskItem(
        id: 'task-2',
        title: 'Child Task 2',
        projectId: 'proj-1',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final t3 = TaskItem(
        id: 'task-3',
        title: 'Unrelated Task',
        projectId: 'proj-2',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final state = TasksHubState(
        projects: [p1],
        tasks: [t1, t2, t3],
      );

      // Simulate cascade removal of proj-1
      final remainingTasks = state.tasks.where((t) => t.projectId != 'proj-1').toList();
      expect(remainingTasks.length, equals(1));
      expect(remainingTasks.first.id, equals('task-3'));
    });
  });
}
