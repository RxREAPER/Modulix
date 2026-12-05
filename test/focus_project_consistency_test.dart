import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:modulix/models/focus_analytics.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/services/database_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  test(
      'project SQL totals match focus review and exclude future and invalid sessions',
      () async {
    final db = DatabaseService.instance;
    await db.clearAllTimeLogs();
    final now = DateTime.now();
    TimeLog log(String id, int seconds, DateTime time, {String? project}) =>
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
    await db.insertTimeLogsBatch([
      log('linked1', 82, now, project: 'p'),
      log('linked2', 61, now.subtract(const Duration(days: 1)), project: 'p'),
      log('standalone', 5, now),
      log('future', 300, now.add(const Duration(days: 1)), project: 'p'),
      log('invalid', -5, now, project: 'p'),
    ]);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final totals = await container.read(projectFocusTotalsProvider.future);
    final review =
        FocusAnalytics.fromLogs(await db.getAllTimeLogs(), 5, now: now);
    expect(totals['p'], 143);
    expect(review.secondsForProject('p'), totals['p']);
    expect(review.totalSeconds, 148);
  });
}
