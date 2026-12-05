import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/focus_analytics.dart';
import 'package:modulix/models/time_log.dart';

void main() {
  test('recorded sessions share accurate project and study-day totals', () {
    final now = DateTime(2026, 12, 5, 8);
    TimeLog log(String id, DateTime time, int seconds, {String? project}) =>
        TimeLog(
          id: id,
          subjectId: 'general',
          projectId: project,
          topicType: 'task',
          topicTitle: id,
          chapterName: '',
          durationSecs: seconds,
          timestamp: time,
        );
    final review = FocusAnalytics.fromLogs([
      log('before', DateTime(2026, 12, 5, 4, 59), 61, project: 'p'),
      log('boundary', DateTime(2026, 12, 5, 5), 82, project: 'p'),
      log('standalone', DateTime(2026, 12, 5, 7), 5),
      log('future', DateTime(2026, 12, 5, 9), 500, project: 'p'),
      log('zero', DateTime(2026, 12, 5, 7), 0),
      log('boundary', DateTime(2026, 12, 5, 5), 82, project: 'p'),
    ], 5, now: now);
    expect(review.totalSeconds, 148);
    expect(review.todaySeconds, 87);
    expect(review.todayLogs.length, 2);
    expect(review.secondsForProject('p'), 143);
    expect(review.dailySeconds(7).sublist(5), [61, 87]);
    expect(FocusAnalytics.formatDuration(82), '1m 22s');
    expect(FocusAnalytics.formatDuration(5), '5s');
  });
}
