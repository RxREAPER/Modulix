import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/models/timer_theme.dart';
import 'package:modulix/providers/focus_timer_provider.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/providers/daily_tasks_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/services/ambient_audio_service.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/widgets/timer/session_review_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FlakyTasks extends TasksHubNotifier {
  _FlakyTasks(this.initial);
  final TasksHubState initial;
  bool fail = true;
  @override
  Future<TasksHubState> build() async => initial;
  @override
  Future<void> markTaskComplete(String taskId) async {
    if (fail) {
      fail = false;
      throw StateError('temporary task storage failure');
    }
    await super.markTaskComplete(taskId);
  }
}

class _BlockingTasks extends TasksHubNotifier {
  _BlockingTasks(this.initial);
  final TasksHubState initial;
  final entered = Completer<void>();
  final release = Completer<void>();
  @override
  Future<TasksHubState> build() async => initial;
  @override
  Future<void> markTaskComplete(String taskId) async {
    entered.complete();
    await release.future;
    await super.markTaskComplete(taskId);
  }
}

class _FlakyCurriculum extends AppStateNotifier {
  bool fail = true;
  int attempts = 0;
  @override
  Future<AppState> build() async => AppState.empty;
  @override
  Future<void> markVideoComplete(String videoId, {String? editionId}) async {
    attempts++;
    if (fail) {
      fail = false;
      throw StateError('temporary curriculum write failure');
    }
    await super.markVideoComplete(videoId, editionId: editionId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    AmbientAudioService.instance.bypassNativeAudio = true;
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  Future<ProviderContainer> restored({
    required bool autoBreak,
    required bool autoFocus,
    required int elapsed,
  }) async {
    final last = DateTime.now().subtract(Duration(seconds: elapsed));
    SharedPreferences.setMockInitialValues({
      'focus_timer_active_session_anchor_v1': jsonEncode({
        'sessionActive': true,
        'isRunning': true,
        'mode': 'pomodoro',
        'phase': 'focusing',
        'autoStartBreak': autoBreak,
        'autoStartFocus': autoFocus,
        'pomodoroPresetMins': 1,
        'pomodoroBreakMins': 1,
        'pomodoroLongBreakMins': 2,
        'pomodoroLongBreakInterval': 3,
        'pomodoroTotalCycles': 3,
        'pomodoroCurrentCycle': 1,
        'remainingSeconds': 60,
        'focusSecondsElapsed': 0,
        'lastTickWallTimeMs': last.millisecondsSinceEpoch,
        'savedAtMs': last.millisecondsSinceEpoch,
        'startTimeMs': last.millisecondsSinceEpoch,
        'hasTarget': true,
        'topicTitle': 'Review renal',
      }),
    });
    final container = ProviderContainer();
    await container.read(focusTimerProvider.notifier).restoreFuture;
    return container;
  }

  test('malformed numeric recovery fields use safe defaults', () async {
    SharedPreferences.setMockInitialValues({
      'focus_timer_active_session_anchor_v1': jsonEncode({
        'sessionActive': true,
        'isRunning': false,
        'mode': 'pomodoro',
        'savedAtMs': 0,
        'focusSecondsElapsed': 'invalid',
        'remainingSeconds': -9,
        'pomodoroTotalCycles': 0,
        'pomodoroPresetMins': '25',
        'breakRemainingSeconds': -1,
      }),
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    final state = c.read(focusTimerProvider);
    expect(state.sessionActive, isTrue);
    expect(state.focusSecondsElapsed, 0);
    expect(state.remainingSeconds, 0);
    expect(state.pomodoroTotalCycles, 1);
    expect(state.pomodoroPresetMins, 25);
    expect(state.breakRemainingSeconds, 0);
    timer.reset();
  });

  test('timer labels identify the next action in each phase', () {
    final base = FocusTimerState(
        theme: kTimerThemes.first,
        sessionActive: true,
        mode: TimerMode.pomodoro,
        pomodoroPresetMins: 1,
        pomodoroBreakMins: 1);
    expect(
        base
            .copyWith(isRunning: true, phase: TimerPhase.focusing)
            .primaryActionLabel,
        'PAUSE FOCUS');
    expect(base.copyWith(isAutoBreak: true).primaryActionLabel, 'RESUME FOCUS');
    expect(
        base
            .copyWith(
                phase: TimerPhase.onBreak,
                isScheduledBreak: true,
                breakRemainingSeconds: 60)
            .primaryActionLabel,
        'START BREAK');
    expect(
        base
            .copyWith(
                phase: TimerPhase.onBreak,
                isScheduledBreak: true,
                breakRemainingSeconds: 40)
            .primaryActionLabel,
        'RESUME BREAK');
    expect(
        base
            .copyWith(
                phase: TimerPhase.focusing,
                pomodoroCompletedCycles: 1,
                remainingSeconds: 60)
            .primaryActionLabel,
        'START FOCUS');
    expect(base.copyWith(awaitingReview: true).primaryActionLabel, 'REVIEW');
  });

  test('auto break off waits without counting the time after focus', () async {
    final c = await restored(autoBreak: false, autoFocus: true, elapsed: 130);
    addTearDown(c.dispose);
    final s = c.read(focusTimerProvider);
    expect(s.focusSecondsElapsed, 60);
    expect(s.breakSecondsElapsed, 0);
    expect(s.breakRemainingSeconds, 60);
    expect(s.isScheduledBreak, isTrue);
    expect(s.isRunning, isFalse);
    expect(s.pomodoroCompletedCycles, 1);
  });

  test('auto break on and auto focus off wait after the timed break', () async {
    final c = await restored(autoBreak: true, autoFocus: false, elapsed: 130);
    addTearDown(c.dispose);
    final s = c.read(focusTimerProvider);
    expect(s.focusSecondsElapsed, 60);
    expect(s.breakSecondsElapsed, 60);
    expect(s.phase, TimerPhase.focusing);
    expect(s.remainingSeconds, 60);
    expect(s.isRunning, isFalse);
  });

  test('both enabled reconcile focus and break time across multiple cycles',
      () async {
    final c = await restored(autoBreak: true, autoFocus: true, elapsed: 130);
    addTearDown(c.dispose);
    final s = c.read(focusTimerProvider);
    expect(s.focusSecondsElapsed, inInclusiveRange(70, 80));
    expect(s.breakSecondsElapsed, 60);
    expect(s.phase, TimerPhase.focusing);
    expect(s.remainingSeconds, inInclusiveRange(40, 50));
    expect(s.isRunning, isTrue);
    c.read(focusTimerProvider.notifier).reset();
  });

  test('final cycle stops for review and does not count extra elapsed time',
      () async {
    final c = await restored(autoBreak: true, autoFocus: true, elapsed: 450);
    addTearDown(c.dispose);
    final s = c.read(focusTimerProvider);
    expect(s.focusSecondsElapsed, 180);
    expect(s.breakSecondsElapsed, 240);
    expect(s.pomodoroCompletedCycles, 3);
    expect(s.awaitingReview, isTrue);
    expect(s.isRunning, isFalse);
    final log = await c.read(focusTimerProvider.notifier).finishSession();
    expect(log?.durationSecs, 180);
    expect(DateTime.now().difference(log!.timestamp).inSeconds,
        inInclusiveRange(145, 190));
    final matches = (await DatabaseService.instance.getAllTimeLogs())
        .where((e) => e.id == log.id);
    expect(matches, hasLength(1));
  });

  test('focus is recorded on both sides of the configured study-day boundary',
      () async {
    final now = DateTime.now();
    final day = MetricsService.studyDayDate(5, now);
    final boundary = DateTime(day.year, day.month, day.day - 1, 5);
    final start = boundary.subtract(const Duration(seconds: 30));
    final sessionId = 'boundary_${now.microsecondsSinceEpoch}';
    SharedPreferences.setMockInitialValues({
      'focus_timer_active_session_anchor_v1': jsonEncode({
        'sessionActive': true,
        'isRunning': true,
        'mode': 'pomodoro',
        'phase': 'focusing',
        'sessionLogId': sessionId,
        'studyDayStartHour': 5,
        'startTimeMs': start.millisecondsSinceEpoch,
        'savedAtMs': start.millisecondsSinceEpoch,
        'lastTickWallTimeMs': start.millisecondsSinceEpoch,
        'remainingSeconds': 60,
        'focusSecondsElapsed': 0,
        'pomodoroPresetMins': 1,
        'pomodoroTotalCycles': 2,
        'hasTarget': true,
        'subjectId': 'renal',
        'topicTitle': 'Boundary focus',
      }),
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    await timer.finishSession();
    final logs = (await DatabaseService.instance.getAllTimeLogs())
        .where((log) => log.id.startsWith(sessionId))
        .toList();
    expect(logs, hasLength(2));
    expect(logs.map((log) => log.durationSecs).toList(), [30, 30]);
    expect(logs.map((log) => MetricsService.todayKey(5, log.timestamp)).toSet(),
        hasLength(2));
    for (final log in logs) {
      await DatabaseService.instance.deleteTimeLog(log.id);
    }
  });

  test('saved review restores dated focus segments after restart', () async {
    final end = DateTime.now().subtract(const Duration(hours: 2));
    final id = 'review_restore_${end.microsecondsSinceEpoch}';
    SharedPreferences.setMockInitialValues({
      'focus_timer_active_session_anchor_v1': jsonEncode({
        'sessionActive': true,
        'isRunning': false,
        'mode': 'pomodoro',
        'phase': 'focusing',
        'awaitingReview': true,
        'sessionLogId': id,
        'studyDayStartHour': 5,
        'savedAtMs': DateTime.now().millisecondsSinceEpoch,
        'lastFocusWallTimeMs': end.millisecondsSinceEpoch,
        'focusSecondsElapsed': 120,
        'focusDaySegments': [
          {
            'day': MetricsService.todayKey(5, end),
            'seconds': 120,
            'endMs': end.millisecondsSinceEpoch
          }
        ],
        'hasTarget': true,
        'subjectId': 'renal',
        'topicTitle': 'Recovered review',
      }),
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    expect(c.read(focusTimerProvider).awaitingReview, isTrue);
    final log = await timer.finishSession();
    expect(log?.id, '${id}_0');
    expect(log?.durationSecs, 120);
    expect(log?.timestamp.millisecondsSinceEpoch, end.millisecondsSinceEpoch);
    await DatabaseService.instance.deleteTimeLog(log!.id);
  });

  test('study-day splitting follows MetricsService across spring DST',
      () async {
    final before = DateTime(2026, 3, 8, 0);
    final after = DateTime(2026, 3, 8, 12);
    if (before.timeZoneOffset == after.timeZoneOffset) return;
    final start = DateTime(2026, 3, 8, 4, 30);
    final id = 'dst_${DateTime.now().microsecondsSinceEpoch}';
    SharedPreferences.setMockInitialValues({
      'focus_timer_active_session_anchor_v1': jsonEncode({
        'sessionActive': true,
        'isRunning': true,
        'mode': 'pomodoro',
        'phase': 'focusing',
        'sessionLogId': id,
        'studyDayStartHour': 5,
        'startTimeMs': start.millisecondsSinceEpoch,
        'savedAtMs': start.millisecondsSinceEpoch,
        'lastTickWallTimeMs': start.millisecondsSinceEpoch,
        'remainingSeconds': 7200,
        'focusSecondsElapsed': 0,
        'pomodoroPresetMins': 120,
        'pomodoroTotalCycles': 2,
        'hasTarget': true,
        'subjectId': 'renal',
        'topicTitle': 'DST focus',
      }),
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    await timer.finishSession();
    final logs = (await DatabaseService.instance.getAllTimeLogs())
        .where((log) => log.id.startsWith(id))
        .toList();
    expect(logs, hasLength(2));
    expect(logs.map((log) => log.durationSecs).toList(), [5400, 1800]);
    expect(logs.map((log) => MetricsService.todayKey(5, log.timestamp)).toSet(),
        hasLength(2));
    for (final log in logs) {
      await DatabaseService.instance.deleteTimeLog(log.id);
    }
  });

  test('review outcomes control task completion and project attribution',
      () async {
    final db = await DatabaseService.instance.database;
    final now = DateTime.now();
    final project = TaskProject(
        id: 'review-project',
        name: 'Renal',
        subjectId: 'renal',
        unitName: 'Kidney',
        createdAt: now);
    await db.insert('task_projects', project.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    for (final suffix in ['open', 'done', 'else']) {
      final task = TaskItem(
          id: 'review-$suffix',
          title: 'Task $suffix',
          projectId: project.id,
          createdAt: now,
          updatedAt: now);
      await db.insert('task_items', task.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(tasksHubProvider.future);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    for (final pair in [
      (id: 'review-open', outcome: SessionOutcome.inProgress),
      (id: 'review-done', outcome: SessionOutcome.completed),
      (id: 'review-else', outcome: SessionOutcome.differentWork),
    ]) {
      final task = c
          .read(tasksHubProvider)
          .value!
          .tasks
          .firstWhere((t) => t.id == pair.id);
      timer.startTaskItemFocus(task,
          startImmediately: false, projectName: project.name);
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      timer.state =
          timer.state.copyWith(sessionActive: true, focusSecondsElapsed: 75);
      final log = await timer.finishSession(outcome: pair.outcome);
      expect(log?.durationSecs, 75);
      expect(log?.projectId,
          pair.outcome == SessionOutcome.differentWork ? null : project.id);
      expect(
          c
              .read(tasksHubProvider)
              .value!
              .tasks
              .firstWhere((t) => t.id == pair.id)
              .isCompleted,
          pair.outcome == SessionOutcome.completed);
      expect(log?.subjectId,
          pair.outcome == SessionOutcome.differentWork ? 'general' : 'renal');
      if (pair.outcome != SessionOutcome.differentWork) {
        expect(log?.chapterName, 'Kidney');
      }
      expect(
          c.read(dailyTasksProvider).completedIds.contains(pair.id), isFalse);
      timer.reset();
    }
    await db
        .delete('task_items', where: 'project_id = ?', whereArgs: [project.id]);
    await db.delete('task_projects', where: 'id = ?', whereArgs: [project.id]);
  });

  test('a waiting session cannot be replaced by a different task', () async {
    final now = DateTime.now();
    final original = TaskItem(
        id: 'keep-task', title: 'Original', createdAt: now, updatedAt: now);
    final replacement = TaskItem(
        id: 'other-task', title: 'Other', createdAt: now, updatedAt: now);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    timer.startTaskItemFocus(original, startImmediately: false);
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    timer.state = timer.state.copyWith(
        sessionActive: true, isRunning: false, focusSecondsElapsed: 90);
    timer.startTaskItemFocus(replacement);
    timer.setTask(
        subjectId: 'another',
        subjectName: 'Another',
        topicTitle: 'Other',
        topicType: 'task',
        topicId: replacement.id);
    expect(c.read(focusTimerProvider).boundTaskId, original.id);
    expect(c.read(focusTimerProvider).focusSecondsElapsed, 90);
    timer.reset();
  });

  test('a completion failure can be retried without duplicate focus time',
      () async {
    final db = await DatabaseService.instance.database;
    final now = DateTime.now();
    final project = TaskProject(
        id: 'review-retry-project', name: 'Review retry', createdAt: now);
    final task = TaskItem(
        id: 'review-retry-task',
        title: 'Retry',
        projectId: project.id,
        createdAt: now,
        updatedAt: now);
    await db.insert('task_projects', project.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    await db.insert('task_items', task.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    final flaky =
        _FlakyTasks(TasksHubState(projects: [project], tasks: [task]));
    final c = ProviderContainer(
        overrides: [tasksHubProvider.overrideWith(() => flaky)]);
    addTearDown(c.dispose);
    await c.read(tasksHubProvider.future);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    timer.startTaskItemFocus(task,
        startImmediately: false, projectName: project.name);
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    timer.state =
        timer.state.copyWith(sessionActive: true, focusSecondsElapsed: 73);
    await expectLater(timer.finishSession(outcome: SessionOutcome.completed),
        throwsStateError);
    final prefs = await SharedPreferences.getInstance();
    final anchor =
        jsonDecode(prefs.getString('focus_timer_active_session_anchor_v1')!)
            as Map<String, dynamic>;
    final logId = anchor['sessionLogId'];
    expect(anchor['pendingOutcome'], 'completed');
    timer.reset();
    timer.startOrPause();
    expect(c.read(focusTimerProvider).sessionActive, isTrue);
    expect(c.read(focusTimerProvider).isRunning, isFalse);
    final log =
        await timer.finishSession(outcome: SessionOutcome.differentWork);
    expect(log?.subjectId, 'tasks');
    expect(log?.id, '${logId}_0');
    expect(c.read(tasksHubProvider).value!.tasks.single.isCompleted, isTrue);
    final matchingLogs = (await DatabaseService.instance.getAllTimeLogs())
        .where((entry) => entry.id == log?.id);
    expect(matchingLogs, hasLength(1));
    expect(matchingLogs.single.durationSecs, 73);
    expect(prefs.getString('focus_timer_active_session_anchor_v1'), isNull);
    await db.delete('task_items', where: 'id = ?', whereArgs: [task.id]);
    await db.delete('task_projects', where: 'id = ?', whereArgs: [project.id]);
  });

  test('a removed target does not strand a saved session', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(tasksHubProvider.future);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    timer.state = timer.state.copyWith(
        sessionActive: true,
        focusSecondsElapsed: 55,
        boundTaskId: 'missing-review-task',
        topicId: 'missing-review-task',
        topicType: 'task',
        topicTitle: 'Removed task',
        hasTarget: true);
    final log = await timer.finishSession(outcome: SessionOutcome.completed);
    expect(log?.durationSecs, 55);
    expect(c.read(focusTimerProvider).completionTargetMissing, isTrue);
    expect(c.read(focusTimerProvider).sessionActive, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('focus_timer_active_session_anchor_v1'), isNull);
    await DatabaseService.instance.deleteTimeLog(log!.id);
  });

  test('confirmed discard clears the session without writing focus time',
      () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    final before = (await DatabaseService.instance.getAllTimeLogs())
        .map((log) => log.id)
        .toSet();
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    timer.state =
        timer.state.copyWith(sessionActive: true, focusSecondsElapsed: 9);
    await timer.prepareReview();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('focus_timer_active_session_anchor_v1'), isNotNull);
    await timer.discardSession();
    expect(prefs.getString('focus_timer_active_session_anchor_v1'), isNull);
    expect(c.read(focusTimerProvider).sessionActive, isFalse);
    final after = (await DatabaseService.instance.getAllTimeLogs())
        .map((log) => log.id)
        .toSet();
    expect(after, before);
  });

  test('the timer cannot restart or change target while saving a review',
      () async {
    final db = await DatabaseService.instance.database;
    final now = DateTime.now();
    final task = TaskItem(
        id: 'review-blocking', title: 'One', createdAt: now, updatedAt: now);
    final other = TaskItem(
        id: 'review-blocking-other',
        title: 'Two',
        createdAt: now,
        updatedAt: now);
    await db.insert('task_items', task.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    final tasks = _BlockingTasks(TasksHubState(tasks: [task]));
    final c = ProviderContainer(
        overrides: [tasksHubProvider.overrideWith(() => tasks)]);
    addTearDown(c.dispose);
    await c.read(tasksHubProvider.future);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    timer.startTaskItemFocus(task, startImmediately: false);
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    timer.state =
        timer.state.copyWith(sessionActive: true, focusSecondsElapsed: 80);
    final save = timer.finishSession(outcome: SessionOutcome.completed);
    await tasks.entered.future;
    timer.startOrPause();
    timer.reset();
    timer.startTaskItemFocus(other);
    expect(c.read(focusTimerProvider).isRunning, isFalse);
    expect(c.read(focusTimerProvider).boundTaskId, task.id);
    expect(c.read(focusTimerProvider).focusSecondsElapsed, 80);
    tasks.release.complete();
    expect((await save)?.durationSecs, 80);
    await db.delete('task_items', where: 'id = ?', whereArgs: [task.id]);
  });

  test('retry repairs module completion after curriculum write fails',
      () async {
    final db = await DatabaseService.instance.database;
    final now = DateTime.now();
    final task = TaskItem(
        id: 'review-module-retry',
        title: 'Video',
        moduleId: 'review-module-video',
        createdAt: now,
        updatedAt: now);
    await db.insert('task_items', task.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    final curriculum = _FlakyCurriculum();
    final c = ProviderContainer(
        overrides: [appStateProvider.overrideWith(() => curriculum)]);
    addTearDown(c.dispose);
    await c.read(tasksHubProvider.future);
    await c.read(appStateProvider.future);
    final timer = c.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    timer.startTaskItemFocus(task, startImmediately: false);
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    timer.state =
        timer.state.copyWith(sessionActive: true, focusSecondsElapsed: 61);
    await expectLater(timer.finishSession(outcome: SessionOutcome.completed),
        throwsStateError);
    expect(
        c
            .read(tasksHubProvider)
            .value!
            .tasks
            .firstWhere((t) => t.id == task.id)
            .isCompleted,
        isTrue);
    final log = await timer.finishSession(outcome: SessionOutcome.completed);
    expect(curriculum.attempts, 2);
    expect(
        c
            .read(appStateProvider)
            .value!
            .currentEdition
            .completedVideos
            .containsKey(task.moduleId),
        isTrue);
    expect(
        (await DatabaseService.instance.getAllTimeLogs())
            .where((l) => l.id == log!.id),
        hasLength(1));
    await db.delete('task_items', where: 'id = ?', whereArgs: [task.id]);
  });

  testWidgets('general-focus review stays clear and fits large text',
      (tester) async {
    final timer = FocusTimerState(
        theme: kTimerThemes.first,
        hasTarget: true,
        focusSecondsElapsed: 5400,
        breakSecondsElapsed: 1700);
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
      data: const MediaQueryData(
          size: Size(360, 700), textScaler: TextScaler.linear(2)),
      child: Scaffold(body: SessionReviewSheet(timer: timer)),
    )));
    await tester.pumpAndSettle();
    expect(find.text('General focus'), findsOneWidget);
    expect(find.text('What did you finish?'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'an interrupted save keeps its original outcome and cannot be discarded',
      (tester) async {
    SessionReviewResult? result;
    final timer = FocusTimerState(
        theme: kTimerThemes.first,
        hasTarget: true,
        subjectId: 'renal',
        topicTitle: 'Kidney',
        focusSecondsElapsed: 90,
        pendingOutcome: SessionOutcome.completed);
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () async => result =
                          await SessionReviewSheet.show(context, timer),
                      child: const Text('Open review')),
                ))));
    await tester.tap(find.text('Open review'));
    await tester.pumpAndSettle();
    expect(find.text('Discard session'), findsNothing);
    expect(
        find.text(
            'A previous save was interrupted. Retry to finish saving this session.'),
        findsOneWidget);
    await tester.ensureVisible(find.text('Worked on something else'));
    await tester.tap(find.text('Worked on something else'));
    await tester.tap(find.text('Save session'));
    await tester.pumpAndSettle();
    expect(result?.outcome, SessionOutcome.completed);
  });

  testWidgets('discarding a review requires confirmation', (tester) async {
    SessionReviewResult? result;
    final timer =
        FocusTimerState(theme: kTimerThemes.first, focusSecondsElapsed: 9);
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () async => result =
                          await SessionReviewSheet.show(context, timer),
                      child: const Text('Open review')),
                ))));
    await tester.tap(find.text('Open review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard session'));
    await tester.pumpAndSettle();
    expect(find.text('Its focus time will not be recorded.'), findsOneWidget);
    await tester.tap(find.text('Keep session'));
    await tester.pumpAndSettle();
    expect(find.text('How did it go?'), findsOneWidget);
    await tester.tap(find.text('Discard session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(result?.action, SessionReviewAction.discard);
  });

  testWidgets('review lets the user choose an outcome and the next action',
      (tester) async {
    SessionReviewResult? result;
    final timer = FocusTimerState(
        theme: kTimerThemes.first,
        hasTarget: true,
        subjectName: 'Renal project',
        subjectId: 'renal',
        topicTitle: 'Review kidney',
        focusSecondsElapsed: 125,
        breakSecondsElapsed: 20);
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () async => result =
                          await SessionReviewSheet.show(context, timer),
                      child: const Text('Open')),
                ))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Review kidney'), findsOneWidget);
    expect(find.text('Renal project'), findsOneWidget);
    await tester.ensureVisible(find.text('Finished this target'));
    await tester.tap(find.text('Finished this target'));
    await tester.tap(find.text('Save and start another'));
    await tester.pumpAndSettle();
    expect(result?.outcome, SessionOutcome.completed);
    expect(result?.action, SessionReviewAction.next);
  });
}
