import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/daily_desk_task.dart';
import 'package:modulix/providers/daily_tasks_provider.dart';
import 'package:modulix/services/legacy_history_cleanup.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('removes old and invalid dates, preserves later history', () {
    expect(
        LegacyHistoryCleanup.keepAfterCutoff(
            {'2026-12-05': 2, '2026-12-06': 3, 'bad': 4}),
        {'2026-12-06': 3});
  });

  test(
      'cleans both legacy preference keys without changing tasks or completions',
      () async {
    const task = DailyDeskTask(id: 'preserved', title: 'Keep');
    SharedPreferences.setMockInitialValues({
      'modulix_daily_tasks_v1': jsonEncode([task.toMap()]),
      'modulix_completed_tasks_v1': jsonEncode(['preserved']),
      'modulix_tasks_last_date_v1': MetricsService.todayKey(5),
      'modulix_tasks_history_v1':
          jsonEncode({'2026-11-30': 3, '2026-12-06': 1}),
      'flowmd_tasks_history_v1': jsonEncode({'2026-11-30': 3}),
    });
    final notifier = DailyTasksNotifier();
    await notifier.reload();
    expect(notifier.state.tasks.single.id, 'preserved');
    expect(notifier.state.completedIds, {'preserved'});
    expect(notifier.state.dateHistory, {'2026-12-06': 1});
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('modulix_tasks_history_v1')!),
        {'2026-12-06': 1});
    expect(jsonDecode(prefs.getString('flowmd_tasks_history_v1')!),
        {'2026-12-06': 1});
    notifier.dispose();
  });
}
