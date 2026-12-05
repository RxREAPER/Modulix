import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _App extends AppStateNotifier {
  final AppState initial;
  _App(this.initial);
  @override
  Future<AppState> build() async => initial;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const notifications =
      MethodChannel('dexterous.com/flutter/local_notifications');
  const timezone = MethodChannel('flutter_timezone');
  final calls = <MethodCall>[];
  Completer<void>? refreshed;

  setUpAll(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(notifications, (call) async {
      calls.add(call);
      if (call.method == 'zonedSchedule' &&
          (call.arguments as Map)['id'] ==
              NotificationService.idStreakReminderFirst +
                  NotificationService.streakReminderHorizon -
                  1 &&
          refreshed != null &&
          !refreshed!.isCompleted) {
        refreshed!.complete();
      }
      return call.method == 'initialize' ? true : null;
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(timezone, (call) async => 'Asia/Kolkata');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
  });
  tearDownAll(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(notifications, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(timezone, null);
  });

  test(
      'recorded study suppresses the current alert but preserves future alerts',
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
    final state = AppState(
        dailyReminderEnabled: false,
        dayStartHour: 5,
        streakReminderTime: '23:59',
        activeEdition: 'e',
        editions: {
          'e': EditionState(completedQBanks: {'q': now.toIso8601String()})
        });
    calls.clear();
    await NotificationService.instance.syncAllReminders(state);
    final scheduled =
        calls.where((call) => call.method == 'zonedSchedule').toList();
    expect(scheduled, hasLength(NotificationService.streakReminderHorizon));
    for (final call in scheduled) {
      final args = Map<String, dynamic>.from(call.arguments as Map);
      expect(args.containsKey('matchDateTimeComponents'), isFalse);
      expect(
          args['id'],
          inInclusiveRange(
              NotificationService.idStreakReminderFirst,
              NotificationService.idStreakReminderFirst +
                  NotificationService.streakReminderHorizon -
                  1));
    }
    final first = Map<String, dynamic>.from(scheduled.first.arguments as Map);
    final firstDate = DateTime.parse(first['scheduledDateTime'] as String);
    expect(firstDate.isAfter(now), isTrue);

    calls.clear();
    await NotificationService.instance
        .syncAllReminders(state.copyWith(streakReminderEnabled: false));
    final cancelled = calls
        .where((call) => call.method == 'cancel')
        .map((call) => (call.arguments as Map)['id'])
        .toSet();
    expect(cancelled, contains(NotificationService.idStreakReminder));
    for (var i = 0; i < NotificationService.streakReminderHorizon; i++) {
      expect(
          cancelled, contains(NotificationService.idStreakReminderFirst + i));
    }
  });

  test('task completion and saved focus refresh scheduled reminders', () async {
    DatabaseService.instance.setTestDatabase(null);
    final db = await DatabaseService.instance.database;
    const state = AppState(
        dailyReminderEnabled: false, streakReminderTime: '23:59');
    final container = ProviderContainer(overrides: [
      appStateProvider.overrideWith(() => _App(state)),
    ]);
    addTearDown(() async {
      container.dispose();
      DatabaseService.instance.setTestDatabase(null);
      await db.close();
    });
    await container.read(appStateProvider.future);
    await container.read(tasksHubProvider.future);
    await NotificationService.instance.syncAllReminders(state);
    final now = DateTime.now();
    final task = TaskItem(
        id: 'reminder-task', title: 'Study', createdAt: now, updatedAt: now);
    await container.read(tasksHubProvider.notifier).addTask(task);
    calls.clear();
    refreshed = Completer<void>();
    await container.read(tasksHubProvider.notifier).markTaskComplete(task.id);
    await refreshed!.future.timeout(const Duration(seconds: 10));
    refreshed = null;
    var firstSchedule =
        calls.firstWhere((call) => call.method == 'zonedSchedule');
    var firstDate = DateTime.parse(
        (firstSchedule.arguments as Map)['scheduledDateTime'] as String);
    expect(MetricsService.todayKey(5, firstDate),
        isNot(MetricsService.todayKey(5, now)));

    await container.read(tasksHubProvider.notifier).deleteTask(task.id);
    await NotificationService.instance.syncAllReminders(state);
    final logs = container.read(timeLogsProvider.notifier);
    await logs.loadFuture;
    calls.clear();
    refreshed = Completer<void>();
    await logs.logTime(TimeLog(
        id: 'reminder-focus',
        subjectId: 'general',
        topicType: 'standalone',
        topicTitle: '',
        chapterName: '',
        durationSecs: 47,
        timestamp: DateTime.now()));
    await refreshed!.future.timeout(const Duration(seconds: 10));
    refreshed = null;
    firstSchedule = calls.firstWhere((call) => call.method == 'zonedSchedule');
    firstDate = DateTime.parse(
        (firstSchedule.arguments as Map)['scheduledDateTime'] as String);
    expect(MetricsService.todayKey(5, firstDate),
        isNot(MetricsService.todayKey(5, now)));
  });
}
