import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/progress_activity.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/services/metrics_service.dart';

void main() {
  test('streak and matrix use all recorded activities and study-day boundaries',
      () {
    final now = DateTime(2026, 12, 5, 8);
    final log = TimeLog(
        id: 'focus',
        subjectId: 'general',
        topicType: 'standalone',
        topicTitle: '',
        chapterName: '',
        durationSecs: 47,
        timestamp: DateTime(2026, 12, 5, 4, 59));
    final task = TaskItem(
        id: 'task',
        title: 'Task',
        isCompleted: true,
        completedAt: DateTime(2026, 12, 5, 5),
        createdAt: now,
        updatedAt: now);
    final future =
        task.copyWith(id: 'future', completedAt: DateTime(2026, 12, 5, 9));
    final activity = ProgressActivity.fromRecords(
        videoHistory: {'2026-12-02': 1},
        qbanks: {'2026-12-03': 1},
        notes: {},
        logs: [log],
        tasks: [task, future],
        dayStartHour: 5,
        now: now);
    expect(activity.focusSeconds, {'2026-12-04': 47});
    expect(activity.completedTasks, {'2026-12-05': 1});
    expect(
        MetricsService.computeStreak(activity.streakDays,
                dayStartHour: 5, now: now)
            .current,
        4);
  });
  test('future history does not inflate best streak', () {
    final result = MetricsService.computeStreak(
        {'2026-12-05': 1, '2026-12-06': 1, '2026-12-07': 1},
        now: DateTime(2026, 12, 5, 8));
    expect(result.current, 1);
    expect(result.best, 1);
  });
}
