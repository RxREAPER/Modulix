import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/services/notification_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tz.initializeTimeZones();
  });

  test('reminder skips an active study day but retains future days', () {
    final zone = tz.getLocation('Asia/Kolkata');
    final now = tz.TZDateTime(zone, 2026, 12, 5, 10);
    List<tz.TZDateTime> dates(bool studied) =>
        NotificationService.streakReminderDates(
            now: now,
            time: const TimeOfDay(hour: 20, minute: 30),
            dayStartHour: 5,
            studiedToday: studied);
    expect(dates(false).first.day, 5);
    expect(dates(true).first.day, 6);
    expect(dates(true), hasLength(NotificationService.streakReminderHorizon));
    expect(dates(true).last.day, 12);
  });

  test('before-boundary study and an early reminder use the same study day',
      () {
    final zone = tz.getLocation('Asia/Kolkata');
    final now = tz.TZDateTime(zone, 2026, 12, 5, 2);
    final dates = NotificationService.streakReminderDates(
        now: now,
        time: const TimeOfDay(hour: 3, minute: 0),
        dayStartHour: 5,
        studiedToday: true);
    expect(dates.first, tz.TZDateTime(zone, 2026, 12, 6, 3));
  });

  test('future alerts preserve local wall time over daylight saving', () {
    final zone = tz.getLocation('America/New_York');
    final dates = NotificationService.streakReminderDates(
        now: tz.TZDateTime(zone, 2026, 3, 7, 21),
        time: const TimeOfDay(hour: 20, minute: 30),
        dayStartHour: 5,
        studiedToday: true);
    expect(dates.first, tz.TZDateTime(zone, 2026, 3, 8, 20, 30));
    expect(dates.every((date) => date.hour == 20 && date.minute == 30), isTrue);
  });

  test('reminder activity uses real saved tasks, focus and curriculum',
      () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath);
    await db.execute(
        'CREATE TABLE task_items (id TEXT, is_completed INTEGER, completed_at TEXT)');
    await db.execute(
        'CREATE TABLE time_logs (id TEXT, duration_secs INTEGER, timestamp INTEGER)');
    DatabaseService.instance.setTestDatabase(db);
    addTearDown(() async {
      DatabaseService.instance.setTestDatabase(null);
      await db.close();
    });
    final now = DateTime.now();
    final today = MetricsService.todayKey(5, now);
    await db.insert('task_items',
        {'id': 't', 'is_completed': 1, 'completed_at': now.toIso8601String()});
    await db.insert('time_logs', {
      'id': 'f',
      'duration_secs': 47,
      'timestamp': now.millisecondsSinceEpoch
    });
    final state = AppState(dayStartHour: 5, activeEdition: 'e', editions: {
      'e': EditionState(completedQBanks: {
        'q': now.toIso8601String(),
        'future': now.add(const Duration(days: 2)).toIso8601String()
      }, completedNotes: {
        'n': now.toIso8601String(),
        'undated': true
      })
    });
    final activity =
        await NotificationService.instance.loadProgressActivity(state);
    expect(activity.completedTasks[today], 1);
    expect(activity.focusSeconds[today], 47);
    expect(activity.streakDays[today], 1);
    expect(activity.streakDays, hasLength(1));
  });
}
