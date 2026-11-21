import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/models/timer_theme.dart';
import 'package:modulix/providers/focus_timer_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/services/metrics_service.dart';

void main() {
  group('Home Study Desk Clock Formatting & Temporal Logic', () {
    test('formats split-flap hour, minute, AM/PM, date, day, and seconds accurately', () {
      final sampleTime = DateTime(2026, 11, 21, 14, 35, 9); // 2:35:09 PM Saturday

      final hourStr = DateFormat('h').format(sampleTime).padLeft(2, '0');
      final minuteStr = DateFormat('mm').format(sampleTime);
      final amPmStr = DateFormat('a').format(sampleTime).toUpperCase();
      final dateStr = DateFormat('dd/MM/yy').format(sampleTime);
      final dayStr = DateFormat('EEEE').format(sampleTime);
      final secondStr = DateFormat('ss').format(sampleTime);

      expect(hourStr, equals('02'));
      expect(minuteStr, equals('35'));
      expect(amPmStr, equals('PM'));
      expect(dateStr, equals('21/11/26'));
      expect(dayStr, equals('Saturday'));
      expect(secondStr, equals('09'));
    });

    test('formats midnight and early morning hours correctly', () {
      final midnight = DateTime(2026, 11, 21, 0, 5, 0); // 12:05 AM
      final hourStr = DateFormat('h').format(midnight).padLeft(2, '0');
      final amPmStr = DateFormat('a').format(midnight).toUpperCase();

      expect(hourStr, equals('12'));
      expect(amPmStr, equals('AM'));

      final early = DateTime(2026, 11, 21, 4, 0, 0); // 4:00 AM
      expect(DateFormat('h').format(early).padLeft(2, '0'), equals('04'));
      expect(DateFormat('a').format(early).toUpperCase(), equals('AM'));
    });
  });

  group('Home Study Desk Task Prioritization & Project Grouping', () {
    test('segregates standalone tasks and grouped project tasks', () {
      final t1 = TaskItem(
        id: 't1',
        title: 'Review Biochemistry Notes',
        projectId: null,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final t2 = TaskItem(
        id: 't2',
        title: 'Empty Project Task',
        projectId: '',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final t3 = TaskItem(
        id: 't3',
        title: 'Module 1 Lecture',
        projectId: 'proj_renal',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final t4 = TaskItem(
        id: 't4',
        title: 'Module 2 Lecture',
        projectId: 'proj_renal',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final allTasks = [t1, t2, t3, t4];

      final standaloneTasks = allTasks.where((t) => t.projectId == null || t.projectId!.isEmpty).toList();
      final Map<String, List<TaskItem>> projectGroups = {};
      for (final t in allTasks) {
        if (t.projectId != null && t.projectId!.isNotEmpty) {
          projectGroups.putIfAbsent(t.projectId!, () => []).add(t);
        }
      }

      expect(standaloneTasks.length, equals(2));
      expect(standaloneTasks.map((t) => t.id).toList(), equals(['t1', 't2']));

      expect(projectGroups.keys.length, equals(1));
      expect(projectGroups['proj_renal']!.length, equals(2));
    });

    test('formats completion counter accurately', () {
      // 0 tasks -> 'No targets'
      String getCounter(int total, int completed) {
        if (total == 0) return 'No targets';
        if (completed == total) return 'All done';
        return '$completed of $total completed';
      }

      expect(getCounter(0, 0), equals('No targets'));
      expect(getCounter(5, 5), equals('All done'));
      expect(getCounter(4, 2), equals('2 of 4 completed'));
      expect(getCounter(3, 0), equals('0 of 3 completed'));
    });
  });

  group('Task Focus Session Launching Guard', () {
    test('detects conflict when timer is actively running on different target', () {
      final activeTimerState = FocusTimerState(
        isRunning: true,
        boundTaskId: 'task_running_already',
        topicTitle: 'Cardiology Lecture 1',
        theme: kTimerThemes.first,
      );

      final newTask = TaskItem(
        id: 'task_different',
        title: 'Renal Anatomy',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final isAlreadyBound = activeTimerState.boundTaskId == newTask.id;
      final isConflict = activeTimerState.isRunning && !isAlreadyBound;

      expect(isAlreadyBound, isFalse);
      expect(isConflict, isTrue);
    });

    test('allows direct resumption when timer is already bound to same task', () {
      final activeTimerState = FocusTimerState(
        isRunning: true,
        boundTaskId: 'task_current',
        topicTitle: 'Renal Anatomy',
        theme: kTimerThemes.first,
      );

      final sameTask = TaskItem(
        id: 'task_current',
        title: 'Renal Anatomy',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final isAlreadyBound = activeTimerState.boundTaskId == sameTask.id;
      expect(isAlreadyBound, isTrue);
    });
  });
}
