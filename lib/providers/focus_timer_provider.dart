import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/timer_theme.dart';
import '../models/time_log.dart';
import '../models/daily_desk_task.dart';
import '../models/study_goal.dart';
import '../models/task_item.dart';
import 'time_log_provider.dart';
import 'app_state_provider.dart';
import 'daily_tasks_provider.dart';
import 'study_goals_provider.dart';
import 'tasks_hub_provider.dart';
import '../services/notification_service.dart';
import '../services/database_service.dart';
import '../services/analytics_service.dart';
import '../services/metrics_service.dart';
import '../services/sync_service.dart';
import '../services/ambient_audio_service.dart';
import '../services/study_presence_service.dart';
import '../services/alarm_clock_service.dart';

enum TimerMode { pomodoro, countUp, moduleLinked }

enum TimerPhase { idle, focusing, onBreak }

enum SessionOutcome { inProgress, completed, differentWork }

class _FocusDaySegment {
  _FocusDaySegment(
      {required this.day, required this.seconds, required this.end});
  final String day;
  int seconds;
  DateTime end;

  Map<String, dynamic> toJson() => {
        'day': day,
        'seconds': seconds,
        'endMs': end.millisecondsSinceEpoch,
      };
}

class FocusTimerState {
  final bool isRunning;

  /// Focus is paused while an automatic count-up break is active.
  final bool isAutoBreak;

  /// Session-scoped automatic Pomodoro transitions.
  final bool autoStartBreak;
  final bool autoStartFocus;
  final bool isScheduledBreak;
  final bool isFinalBreak;
  final int breakRemainingSeconds;
  final bool awaitingReview;
  final SessionOutcome? pendingOutcome;
  final bool completionTargetMissing;
  final TimerPhase phase;
  final TimerMode mode;
  final int remainingSeconds;
  final int focusSecondsElapsed;
  final int breakSecondsElapsed;
  final String subjectId;
  final String subjectName;
  final String? topicId;
  final String topicTitle;
  final String chapterName;
  final String topicType;
  final int pomodoroPresetMins;
  final int pomodoroBreakMins;
  final int modulePresetMins;
  final int pomodoroTotalCycles;
  final int pomodoroCurrentCycle;
  final int pomodoroCompletedCycles;
  final int pomodoroLongBreakMins;
  final int pomodoroLongBreakInterval;
  final bool isLongBreak;
  final TimerThemeData theme;
  final String activeSoundId;
  final bool sessionActive;
  final bool hasTarget;
  final String? boundTaskId;
  final String? boundGoalId;
  final bool keepScreenAwake;

  const FocusTimerState({
    this.isRunning = false,
    this.isAutoBreak = false,
    this.autoStartBreak = false,
    this.autoStartFocus = false,
    this.isScheduledBreak = false,
    this.isFinalBreak = false,
    this.breakRemainingSeconds = 0,
    this.awaitingReview = false,
    this.pendingOutcome,
    this.completionTargetMissing = false,
    this.phase = TimerPhase.idle,
    this.mode = TimerMode.pomodoro,
    this.remainingSeconds = 0,
    this.focusSecondsElapsed = 0,
    this.breakSecondsElapsed = 0,
    this.subjectId = '',
    this.subjectName = 'No Target Selected',
    this.topicId,
    this.topicTitle = 'Select a task or mode to start',
    this.chapterName = '',
    this.topicType = 'standalone',
    this.pomodoroPresetMins = 25,
    this.pomodoroBreakMins = 5,
    this.modulePresetMins = 15,
    this.pomodoroTotalCycles = 4,
    this.pomodoroCurrentCycle = 1,
    this.pomodoroCompletedCycles = 0,
    this.pomodoroLongBreakMins = 15,
    this.pomodoroLongBreakInterval = 4,
    this.isLongBreak = false,
    required this.theme,
    this.activeSoundId = 'none',
    this.sessionActive = false,
    this.hasTarget = false,
    this.boundTaskId,
    this.boundGoalId,
    this.keepScreenAwake = true,
  });

  bool get isBreak => isAutoBreak || phase == TimerPhase.onBreak;

  /// The regular timer always displays focus time, including during a break.
  int get regularDisplaySeconds => !hasTarget
      ? 0
      : (mode == TimerMode.countUp ? focusSecondsElapsed : remainingSeconds);
  int get pomodoroMinutes => pomodoroPresetMins;
  int get focusDurationMinutes =>
      mode == TimerMode.moduleLinked ? modulePresetMins : pomodoroPresetMins;
  bool get isTaskBound => boundTaskId != null && boundTaskId!.isNotEmpty;
  bool get isGoalBound => boundGoalId != null && boundGoalId!.isNotEmpty;
  bool get hasReviewableTarget =>
      isTaskBound ||
      isGoalBound ||
      (topicId != null && topicId!.isNotEmpty) ||
      (subjectId.isNotEmpty && subjectId != 'general');

  String get primaryActionLabel {
    if (awaitingReview || pendingOutcome != null) return 'REVIEW';
    if (isRunning) return isBreak ? 'PAUSE BREAK' : 'PAUSE FOCUS';
    if (isAutoBreak) return 'RESUME FOCUS';
    if (isScheduledBreak) {
      final full =
          (isLongBreak ? pomodoroLongBreakMins : pomodoroBreakMins) * 60;
      return breakRemainingSeconds < full ? 'RESUME BREAK' : 'START BREAK';
    }
    if (sessionActive &&
        pomodoroCompletedCycles > 0 &&
        mode == TimerMode.pomodoro &&
        remainingSeconds == focusDurationMinutes * 60) {
      return 'START FOCUS';
    }
    return sessionActive ? 'RESUME FOCUS' : 'START';
  }

  FocusTimerState copyWith({
    bool? isRunning,
    bool? isAutoBreak,
    bool? autoStartBreak,
    bool? autoStartFocus,
    bool? isScheduledBreak,
    bool? isFinalBreak,
    int? breakRemainingSeconds,
    bool? awaitingReview,
    SessionOutcome? pendingOutcome,
    bool clearPendingOutcome = false,
    bool? completionTargetMissing,
    TimerPhase? phase,
    TimerMode? mode,
    int? remainingSeconds,
    int? focusSecondsElapsed,
    int? breakSecondsElapsed,
    String? subjectId,
    String? subjectName,
    String? topicId,
    String? topicTitle,
    String? chapterName,
    String? topicType,
    int? pomodoroPresetMins,
    int? pomodoroBreakMins,
    int? modulePresetMins,
    int? pomodoroTotalCycles,
    int? pomodoroCurrentCycle,
    int? pomodoroCompletedCycles,
    int? pomodoroLongBreakMins,
    int? pomodoroLongBreakInterval,
    bool? isLongBreak,
    TimerThemeData? theme,
    String? activeSoundId,
    bool? sessionActive,
    bool? hasTarget,
    String? boundTaskId,
    bool clearBoundTask = false,
    String? boundGoalId,
    bool clearBoundGoal = false,
    bool? keepScreenAwake,
  }) {
    return FocusTimerState(
      isRunning: isRunning ?? this.isRunning,
      isAutoBreak: isAutoBreak ?? this.isAutoBreak,
      autoStartBreak: autoStartBreak ?? this.autoStartBreak,
      autoStartFocus: autoStartFocus ?? this.autoStartFocus,
      isScheduledBreak: isScheduledBreak ?? this.isScheduledBreak,
      isFinalBreak: isFinalBreak ?? this.isFinalBreak,
      breakRemainingSeconds:
          breakRemainingSeconds ?? this.breakRemainingSeconds,
      awaitingReview: awaitingReview ?? this.awaitingReview,
      pendingOutcome:
          clearPendingOutcome ? null : pendingOutcome ?? this.pendingOutcome,
      completionTargetMissing:
          completionTargetMissing ?? this.completionTargetMissing,
      phase: phase ?? this.phase,
      mode: mode ?? this.mode,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      focusSecondsElapsed: focusSecondsElapsed ?? this.focusSecondsElapsed,
      breakSecondsElapsed: breakSecondsElapsed ?? this.breakSecondsElapsed,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      topicId: topicId ?? this.topicId,
      topicTitle: topicTitle ?? this.topicTitle,
      chapterName: chapterName ?? this.chapterName,
      topicType: topicType ?? this.topicType,
      pomodoroPresetMins: pomodoroPresetMins ?? this.pomodoroPresetMins,
      pomodoroBreakMins: pomodoroBreakMins ?? this.pomodoroBreakMins,
      modulePresetMins: modulePresetMins ?? this.modulePresetMins,
      pomodoroTotalCycles: pomodoroTotalCycles ?? this.pomodoroTotalCycles,
      pomodoroCurrentCycle: pomodoroCurrentCycle ?? this.pomodoroCurrentCycle,
      pomodoroCompletedCycles:
          pomodoroCompletedCycles ?? this.pomodoroCompletedCycles,
      pomodoroLongBreakMins:
          pomodoroLongBreakMins ?? this.pomodoroLongBreakMins,
      pomodoroLongBreakInterval:
          pomodoroLongBreakInterval ?? this.pomodoroLongBreakInterval,
      isLongBreak: isLongBreak ?? this.isLongBreak,
      theme: theme ?? this.theme,
      activeSoundId: activeSoundId ?? this.activeSoundId,
      sessionActive: sessionActive ?? this.sessionActive,
      hasTarget: hasTarget ?? this.hasTarget,
      boundTaskId: clearBoundTask ? null : (boundTaskId ?? this.boundTaskId),
      boundGoalId: clearBoundGoal ? null : (boundGoalId ?? this.boundGoalId),
      keepScreenAwake: keepScreenAwake ?? this.keepScreenAwake,
    );
  }
}

final focusTimerProvider =
    StateNotifierProvider<FocusTimerNotifier, FocusTimerState>((ref) {
  return FocusTimerNotifier(ref);
});

class FocusTimerNotifier extends StateNotifier<FocusTimerState>
    with WidgetsBindingObserver {
  static const _prefKeepAwakeKey = 'focus_timer_keep_screen_awake';
  static const _prefSessionAnchorKey = 'focus_timer_active_session_anchor_v1';
  final Ref _ref;
  Future<TimeLog> _recordFocusLog(TimeLog draft, String? taskId) async {
    String? projectId;
    if (taskId != null && taskId.isNotEmpty) {
      try {
        final hub = _ref.read(tasksHubProvider).valueOrNull;
        if (hub != null) {
          for (final task in hub.tasks) {
            if (task.id == taskId) {
              projectId = task.projectId;
              break;
            }
          }
        } else {
          // The timer can finish before the Tasks Hub provider hydrates.
          // Resolve directly from the same local task store in that case.
          final db = await DatabaseService.instance.database;
          final rows = await db.query('task_items',
              columns: ['project_id'],
              where: 'id = ?',
              whereArgs: [taskId],
              limit: 1);
          if (rows.isNotEmpty) projectId = rows.first['project_id']?.toString();
        }
      } catch (error) {
        debugPrint('[FocusTimerNotifier] Could not resolve project: $error');
      }
    }
    final resolvedTaskId =
        (taskId != null && taskId.isNotEmpty) ? taskId : draft.taskId;
    final log = TimeLog(
        id: draft.id,
        subjectId: draft.subjectId,
        topicId: draft.topicId,
        taskId: resolvedTaskId,
        goalId: draft.goalId,
        projectId: projectId,
        topicType: draft.topicType,
        topicTitle: draft.topicTitle,
        chapterName: draft.chapterName,
        durationSecs: draft.durationSecs,
        timestamp: draft.timestamp);
    await _ref.read(timeLogsProvider.notifier).logTime(log);
    return log;
  }

  Timer? _ticker;
  DateTime? _sessionStartTime;
  DateTime? _sessionTargetEndTime;
  DateTime? _lastTickWallTime;
  DateTime? _lastFocusWallTime;
  int _studyDayStartHour = 5;
  final List<_FocusDaySegment> _focusSegments = [];
  int _lastPersistSeconds = 0;
  String? _sessionLogId;
  Future<void> _anchorWrite = Future.value();
  Future<void> _timerServices = Future.value();
  int _timerServiceGeneration = 0;
  Future<void>? _restoreFuture;
  Future<void> get restoreFuture => _restoreFuture ?? Future.value();

  FocusTimerNotifier(this._ref)
      : super(FocusTimerState(theme: kTimerThemes.first)) {
    _loadKeepAwakePreference();
    WidgetsBinding.instance.addObserver(this);
    _restoreFuture = restoreSessionFromDisk();
  }

  Future<void> _loadKeepAwakePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_prefKeepAwakeKey);
      if (!mounted) return;
      if (saved != null) {
        state = state.copyWith(keepScreenAwake: saved);
      }
    } catch (_) {}
  }

  /// Persist current active session to disk for crash, background kill, and reboot recovery
  Future<void> _persistSessionAnchor() {
    if (!state.sessionActive) return _clearPersistedSessionAnchor();
    final map = <String, dynamic>{
      'sessionActive': state.sessionActive,
      'isRunning': state.isRunning,
      'isAutoBreak': state.isAutoBreak,
      'autoStartBreak': state.autoStartBreak,
      'autoStartFocus': state.autoStartFocus,
      'isScheduledBreak': state.isScheduledBreak,
      'isFinalBreak': state.isFinalBreak,
      'breakRemainingSeconds': state.breakRemainingSeconds,
      'awaitingReview': state.awaitingReview,
      'pendingOutcome': state.pendingOutcome?.name,
      'sessionLogId': _sessionLogId,
      'startTimeMs': _sessionStartTime?.millisecondsSinceEpoch,
      'targetEndTimeMs': _sessionTargetEndTime?.millisecondsSinceEpoch,
      'lastTickWallTimeMs': _lastTickWallTime?.millisecondsSinceEpoch,
      'lastFocusWallTimeMs': _lastFocusWallTime?.millisecondsSinceEpoch,
      'studyDayStartHour': _studyDayStartHour,
      'focusDaySegments':
          _focusSegments.map((segment) => segment.toJson()).toList(),
      'mode': state.mode.name,
      'phase': state.phase.name,
      'subjectId': state.subjectId,
      'subjectName': state.subjectName,
      'topicId': state.topicId,
      'topicTitle': state.topicTitle,
      'chapterName': state.chapterName,
      'topicType': state.topicType,
      'pomodoroPresetMins': state.pomodoroPresetMins,
      'pomodoroBreakMins': state.pomodoroBreakMins,
      'modulePresetMins': state.modulePresetMins,
      'pomodoroTotalCycles': state.pomodoroTotalCycles,
      'pomodoroCurrentCycle': state.pomodoroCurrentCycle,
      'pomodoroCompletedCycles': state.pomodoroCompletedCycles,
      'pomodoroLongBreakMins': state.pomodoroLongBreakMins,
      'pomodoroLongBreakInterval': state.pomodoroLongBreakInterval,
      'isLongBreak': state.isLongBreak,
      'remainingSeconds': state.remainingSeconds,
      'focusSecondsElapsed': state.focusSecondsElapsed,
      'breakSecondsElapsed': state.breakSecondsElapsed,
      'hasTarget': state.hasTarget,
      'boundTaskId': state.boundTaskId,
      'boundGoalId': state.boundGoalId,
      'activeSoundId': state.activeSoundId,
      'savedAtMs': DateTime.now().millisecondsSinceEpoch,
    };
    final encoded = jsonEncode(map);
    _anchorWrite = _anchorWrite.catchError((Object _) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_prefSessionAnchorKey, encoded)) {
        throw StateError('Could not save the focus session');
      }
    });
    return _anchorWrite;
  }

  /// Serialize clears with prior writes so an old timer cannot reappear.
  Future<void> _clearPersistedSessionAnchor() {
    _anchorWrite = _anchorWrite.catchError((Object _) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.remove(_prefSessionAnchorKey)) {
        throw StateError('Could not clear the focus session');
      }
    });
    return _anchorWrite;
  }

  void _persistInBackground() {
    unawaited(_persistSessionAnchor().catchError((Object error) {
      debugPrint('[FocusTimerNotifier] Could not persist session: $error');
    }));
  }

  void _clearInBackground() {
    unawaited(_clearPersistedSessionAnchor().catchError((Object error) {
      debugPrint('[FocusTimerNotifier] Could not clear session: $error');
    }));
  }

  /// Restore the same state machine used while the app is visible. Wall time is
  /// reconciled from the last accounted instant, including each timed break.
  Future<void> restoreSessionFromDisk() =>
      _restoreFuture ??= _restoreSessionFromDiskOnce();

  Future<void> _restoreSessionFromDiskOnce() async {
    if (!mounted) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final raw = prefs.getString(_prefSessionAnchorKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> ||
          decoded['sessionActive'] != true) {
        return;
      }
      int? optionalNumber(String key) {
        final value = decoded[key];
        if (value is num) return value.toInt();
        return int.tryParse(value?.toString() ?? '');
      }

      int number(String key, int fallback) => optionalNumber(key) ?? fallback;
      final now = DateTime.now();
      final startMs = optionalNumber('startTimeMs');
      final storedAtMs = number('savedAtMs', now.millisecondsSinceEpoch);
      final savedAtMs =
          storedAtMs > 0 ? storedAtMs : now.millisecondsSinceEpoch;
      final storedLastMs = number('lastTickWallTimeMs', savedAtMs);
      final lastMs = storedLastMs > 0 ? storedLastMs : savedAtMs;
      final mode = TimerMode.values.firstWhere((v) => v.name == decoded['mode'],
          orElse: () => TimerMode.pomodoro);
      final phase = TimerPhase.values.firstWhere(
          (v) => v.name == decoded['phase'],
          orElse: () => TimerPhase.focusing);
      final pendingOutcome = SessionOutcome.values
          .where((value) => value.name == decoded['pendingOutcome'])
          .firstOrNull;
      var remaining = number('remainingSeconds', 0).clamp(0, 1 << 31);
      final targetMs = optionalNumber('targetEndTimeMs');
      // Older anchors could record zero while still holding a valid deadline.
      if (remaining <= 0 &&
          decoded['isRunning'] == true &&
          phase != TimerPhase.onBreak &&
          mode != TimerMode.countUp &&
          targetMs != null) {
        remaining = ((targetMs - lastMs) / 1000).ceil().clamp(0, 86400);
      }
      _sessionStartTime =
          DateTime.fromMillisecondsSinceEpoch(startMs ?? savedAtMs);
      _sessionLogId = decoded['sessionLogId']?.toString();
      if (_sessionLogId == null || _sessionLogId!.isEmpty) {
        _sessionLogId = 'focus_${startMs ?? savedAtMs}';
      }
      _lastTickWallTime = DateTime.fromMillisecondsSinceEpoch(lastMs);
      final lastFocusMs = optionalNumber('lastFocusWallTimeMs');
      _lastFocusWallTime = lastFocusMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lastFocusMs);
      _studyDayStartHour = number('studyDayStartHour',
              _ref.read(appStateProvider).valueOrNull?.dayStartHour ?? 5)
          .clamp(0, 23);
      _focusSegments.clear();
      final segments = decoded['focusDaySegments'];
      var unassigned = number('focusSecondsElapsed', 0).clamp(0, 1 << 31);
      if (segments is List) {
        for (final item in segments) {
          if (item is! Map ||
              item['day'] is! String ||
              item['endMs'] is! num ||
              item['seconds'] is! num) {
            continue;
          }
          final seconds = (item['seconds'] as num).toInt().clamp(0, unassigned);
          if (seconds == 0) continue;
          _focusSegments.add(_FocusDaySegment(
            day: item['day'] as String,
            seconds: seconds,
            end: DateTime.fromMillisecondsSinceEpoch(
                (item['endMs'] as num).toInt()),
          ));
          unassigned -= seconds;
        }
      }
      if (unassigned > 0) {
        _appendLegacyFocus(
            unassigned,
            _lastFocusWallTime ??
                DateTime.fromMillisecondsSinceEpoch(savedAtMs));
      }
      state = state.copyWith(
        sessionActive: true,
        isRunning: decoded['isRunning'] == true && pendingOutcome == null,
        isAutoBreak: decoded['isRunning'] != true &&
            decoded['isAutoBreak'] == true &&
            pendingOutcome == null,
        autoStartBreak: decoded['autoStartBreak'] == true,
        autoStartFocus: decoded['autoStartFocus'] == true,
        isScheduledBreak: decoded['isScheduledBreak'] == true,
        isFinalBreak: decoded['isFinalBreak'] == true,
        breakRemainingSeconds:
            number('breakRemainingSeconds', 0).clamp(0, 86400),
        awaitingReview: decoded['awaitingReview'] == true,
        pendingOutcome: pendingOutcome,
        mode: mode,
        phase: phase,
        subjectId: decoded['subjectId']?.toString() ?? '',
        subjectName: decoded['subjectName']?.toString() ?? 'General Focus',
        topicId: decoded['topicId']?.toString(),
        topicTitle:
            decoded['topicTitle']?.toString() ?? 'General Focus Session',
        chapterName: decoded['chapterName']?.toString() ?? '',
        topicType: decoded['topicType']?.toString() ?? 'general',
        pomodoroPresetMins: number('pomodoroPresetMins', 25).clamp(1, 300),
        pomodoroBreakMins: number('pomodoroBreakMins', 5).clamp(1, 60),
        modulePresetMins: number('modulePresetMins', 15).clamp(1, 300),
        pomodoroTotalCycles: number('pomodoroTotalCycles', 4).clamp(1, 12),
        pomodoroCurrentCycle: number('pomodoroCurrentCycle', 1).clamp(1, 12),
        pomodoroCompletedCycles:
            number('pomodoroCompletedCycles', 0).clamp(0, 12),
        pomodoroLongBreakMins: number('pomodoroLongBreakMins', 15).clamp(1, 60),
        pomodoroLongBreakInterval:
            number('pomodoroLongBreakInterval', 4).clamp(1, 12),
        isLongBreak: decoded['isLongBreak'] == true,
        focusSecondsElapsed: number('focusSecondsElapsed', 0).clamp(0, 1 << 31),
        breakSecondsElapsed: number('breakSecondsElapsed', 0).clamp(0, 1 << 31),
        remainingSeconds: remaining,
        hasTarget: decoded['hasTarget'] == true,
        boundTaskId: decoded['boundTaskId']?.toString(),
        boundGoalId: decoded['boundGoalId']?.toString(),
        activeSoundId: decoded['activeSoundId']?.toString() ?? 'none',
      );
      _advanceTo(now, notify: false);
      if (!mounted) return;
      _refreshTimerServices();
      if (state.isRunning || state.isAutoBreak) {
        _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      }
      await _persistSessionAnchor();
    } catch (e) {
      debugPrint('[FocusTimerNotifier] restoreSessionFromDisk error: $e');
    }
  }

  Future<void> _saveKeepAwakePreference(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKeepAwakeKey, value);
    } catch (_) {}
  }

  void setKeepScreenAwake(bool value) {
    state = state.copyWith(keepScreenAwake: value);
    _saveKeepAwakePreference(value);
  }

  void setTask({
    required String subjectId,
    required String subjectName,
    String? topicId,
    String? boundTaskId,
    required String topicTitle,
    String chapterName = '',
    required String topicType,
    int? durationMins,
  }) {
    if (state.sessionActive || _finishInFlight != null) return;
    final bool isCountUpType = topicType.toLowerCase() == 'qbank' ||
        topicType.toLowerCase() == 'notes';
    final newMode = isCountUpType ? TimerMode.countUp : TimerMode.pomodoro;
    final int presetMins = (durationMins != null && durationMins > 0)
        ? durationMins
        : state.pomodoroPresetMins;
    final int nextSeconds =
        (newMode == TimerMode.countUp) ? 0 : (presetMins * 60);

    state = state.copyWith(
      hasTarget: true,
      boundTaskId: boundTaskId ?? (topicType == 'task' ? topicId : null),
      clearBoundTask:
          boundTaskId == null && (topicType != 'task' || topicId == null),
      clearBoundGoal: true,
      subjectId: subjectId,
      subjectName: subjectName,
      topicId: topicId,
      topicTitle: topicTitle,
      chapterName: chapterName,
      topicType: topicType,
      mode: newMode,
      pomodoroPresetMins: presetMins,
      remainingSeconds: nextSeconds,
    );
  }

  /// Binds the timer directly to a DailyDeskTask and immediately starts focus session
  void startTaskFocus(DailyDeskTask task) {
    if (state.sessionActive || _finishInFlight != null) return;
    final int presetMins =
        (task.estimatedMinutes != null && task.estimatedMinutes! > 0)
            ? task.estimatedMinutes!
            : 25;
    _ticker?.cancel();

    state = state.copyWith(
      boundTaskId: task.id,
      hasTarget: true,
      subjectId: task.subject.shortCode.toLowerCase(),
      subjectName: task.subject.label,
      topicId: task.id,
      topicTitle: task.title,
      chapterName: task.subject.label,
      topicType: task.category.name,
      mode: TimerMode.pomodoro,
      pomodoroPresetMins: presetMins,
      remainingSeconds: presetMins * 60,
      focusSecondsElapsed: 0,
      breakSecondsElapsed: 0,
      phase: TimerPhase.focusing,
      sessionActive: true,
      isRunning: false,
      isAutoBreak: false,
    );

    // Immediately begin ticking
    startOrPause();
  }

  /// Binds the timer directly to a TasksHub [TaskItem] and optionally starts the session.
  void startTaskItemFocus(
    TaskItem task, {
    bool startImmediately = true,
    String? projectName,
  }) {
    if (state.sessionActive || _finishInFlight != null) return;
    final int presetMins =
        (task.estimatedMinutes != null && task.estimatedMinutes! > 0)
            ? task.estimatedMinutes!
            : 25;
    final project = task.projectId == null
        ? null
        : _ref.read(tasksHubProvider).valueOrNull?.projectById(task.projectId!);
    final subject = project?.subjectId?.trim();

    _ticker?.cancel();

    state = state.copyWith(
      boundTaskId: task.id,
      hasTarget: true,
      subjectId: subject == null || subject.isEmpty ? 'tasks' : subject,
      subjectName: projectName ?? project?.displayName ?? 'Standalone task',
      topicId: task.moduleId ?? task.id,
      topicTitle: task.title,
      chapterName: project?.unitName ?? '',
      topicType: task.moduleId != null ? 'video' : 'task',
      mode: TimerMode.pomodoro,
      pomodoroPresetMins: presetMins,
      remainingSeconds: presetMins * 60,
      focusSecondsElapsed: 0,
      breakSecondsElapsed: 0,
      phase: TimerPhase.focusing,
      sessionActive: startImmediately,
      isRunning: false,
      isAutoBreak: false,
    );

    if (startImmediately) startOrPause();
  }

  /// Prepares a temporary Study Goal target without immediately starting ticks.
  void selectGoalTarget({
    required String goalId,
    required String title,
    String? subjectId,
    TimerMode mode = TimerMode.countUp,
    int? presetMins,
  }) {
    if (state.sessionActive || _finishInFlight != null) return;
    final mins = (presetMins != null && presetMins > 0)
        ? presetMins
        : state.pomodoroPresetMins;
    state = state.copyWith(
      clearBoundTask: true,
      boundGoalId: goalId,
      hasTarget: true,
      subjectId: (subjectId != null && subjectId.trim().isNotEmpty)
          ? subjectId.trim()
          : 'general',
      subjectName: 'Study goal',
      topicId: null,
      topicTitle: title,
      chapterName: '',
      topicType: 'standalone',
      mode: mode,
      pomodoroPresetMins: mins,
      remainingSeconds: mode == TimerMode.countUp ? 0 : mins * 60,
    );
  }

  /// Starts focus on a temporary Study Goal (no end date, no activity split).
  void startGoalFocus(
    StudyGoal goal, {
    bool startImmediately = true,
    TimerMode mode = TimerMode.countUp,
    int? presetMins,
  }) {
    if (state.sessionActive || _finishInFlight != null) return;
    final mins = (presetMins != null && presetMins > 0)
        ? presetMins
        : state.pomodoroPresetMins;
    _ticker?.cancel();
    state = state.copyWith(
      clearBoundTask: true,
      boundGoalId: goal.id,
      hasTarget: true,
      subjectId: (goal.subjectId != null && goal.subjectId!.isNotEmpty)
          ? goal.subjectId!
          : 'general',
      subjectName: 'Study goal',
      topicId: null,
      topicTitle: goal.title,
      chapterName: '',
      topicType: 'standalone',
      mode: mode,
      pomodoroPresetMins: mins,
      remainingSeconds: mode == TimerMode.countUp ? 0 : mins * 60,
      focusSecondsElapsed: 0,
      breakSecondsElapsed: 0,
      phase: TimerPhase.focusing,
      sessionActive: startImmediately,
      isRunning: false,
      isAutoBreak: false,
    );
    if (startImmediately) startOrPause();
  }

  /// Starts zero-friction Solo Study without forcing a task or project.
  void startSoloStudy({
    String? subjectId,
    String? subjectName,
    String? note,
    TimerMode mode = TimerMode.countUp,
    int? presetMins,
    bool startImmediately = true,
  }) {
    if (state.sessionActive || _finishInFlight != null) return;
    final cleanSubjId = (subjectId != null && subjectId.trim().isNotEmpty)
        ? subjectId.trim()
        : 'general';
    final cleanSubjName = (subjectName != null && subjectName.trim().isNotEmpty)
        ? subjectName.trim()
        : 'Solo study';
    final cleanNote = (note != null && note.trim().isNotEmpty)
        ? note.trim()
        : (cleanSubjId == 'general' ? 'Solo study' : '$cleanSubjName · Study');
    final mins = (presetMins != null && presetMins > 0)
        ? presetMins
        : state.pomodoroPresetMins;
    _ticker?.cancel();
    state = state.copyWith(
      clearBoundTask: true,
      clearBoundGoal: true,
      hasTarget: true,
      subjectId: cleanSubjId,
      subjectName: cleanSubjName,
      topicId: null,
      topicTitle: cleanNote,
      chapterName: '',
      topicType: 'standalone',
      mode: mode,
      pomodoroPresetMins: mins,
      remainingSeconds: mode == TimerMode.countUp ? 0 : mins * 60,
      focusSecondsElapsed: 0,
      breakSecondsElapsed: 0,
      phase: TimerPhase.focusing,
      sessionActive: startImmediately,
      isRunning: false,
      isAutoBreak: false,
    );
    if (startImmediately) startOrPause();
  }

  /// Unbinds current task or goal from the timer, reverting to general session
  void unbindTask() {
    state = state.copyWith(
      clearBoundTask: true,
      clearBoundGoal: true,
      hasTarget: false,
      subjectId: 'general',
      subjectName: 'General Focus',
      topicTitle: 'General Focus Session',
    );
  }

  /// Toggles the bound desk task completed status in-situ without leaving timer
  Future<void> toggleBoundTaskCompleted() async {
    final taskId = state.boundTaskId;
    if (taskId == null || taskId.isEmpty) return;
    if (taskId.startsWith('task_')) {
      await _ref.read(tasksHubProvider.notifier).toggleComplete(taskId);
    } else {
      await _ref.read(dailyTasksProvider.notifier).toggleTask(taskId);
    }
  }

  void changeMode(TimerMode newMode) {
    if (state.isRunning || state.sessionActive) return;
    state = state.copyWith(
      hasTarget: true,
      mode: newMode,
      remainingSeconds: _computeRemaining(mode: newMode),
    );
  }

  void setPomodoroMinutes(int mins) {
    if (state.isRunning || state.sessionActive) return;
    final clamped = mins.clamp(1, 300);
    state = state.copyWith(
      hasTarget: true,
      pomodoroPresetMins: clamped,
      remainingSeconds: state.phase != TimerPhase.onBreak
          ? clamped * 60
          : state.remainingSeconds,
    );
  }

  void setPomodoroPreset(int mins) => setPomodoroMinutes(mins);

  void adjustPomodoroMinutes(int delta) {
    if (state.isRunning || state.sessionActive) return;
    final clamped = (state.pomodoroPresetMins + delta).clamp(1, 300);
    state = state.copyWith(
      hasTarget: true,
      pomodoroPresetMins: clamped,
      remainingSeconds: state.phase != TimerPhase.onBreak
          ? clamped * 60
          : state.remainingSeconds,
    );
  }

  void setPomodoroBreakMinutes(int mins) {
    if (state.isRunning || state.sessionActive) return;
    final clamped = mins.clamp(1, 60);
    state = state.copyWith(
      pomodoroBreakMins: clamped,
      remainingSeconds: state.phase == TimerPhase.onBreak
          ? clamped * 60
          : state.remainingSeconds,
    );
  }

  void adjustPomodoroBreakMinutes(int delta) {
    if (state.isRunning || state.sessionActive) return;
    final clamped = (state.pomodoroBreakMins + delta).clamp(1, 60);
    state = state.copyWith(
      pomodoroBreakMins: clamped,
      remainingSeconds: state.phase == TimerPhase.onBreak
          ? clamped * 60
          : state.remainingSeconds,
    );
  }

  void setPomodoroTotalCycles(int cycles) {
    if (state.isRunning || state.sessionActive) return;
    final clamped = cycles.clamp(1, 12);
    state = state.copyWith(
      pomodoroTotalCycles: clamped,
      pomodoroLongBreakInterval: clamped,
    );
  }

  void adjustPomodoroTotalCycles(int delta) {
    if (state.isRunning || state.sessionActive) return;
    final clamped = (state.pomodoroTotalCycles + delta).clamp(1, 12);
    state = state.copyWith(
      pomodoroTotalCycles: clamped,
      pomodoroLongBreakInterval: clamped,
    );
  }

  void setPomodoroLongBreakMinutes(int mins) {
    if (state.isRunning || state.sessionActive) return;
    final clamped = mins.clamp(1, 60);
    state = state.copyWith(pomodoroLongBreakMins: clamped);
  }

  void adjustPomodoroLongBreakMinutes(int delta) {
    if (state.isRunning || state.sessionActive) return;
    final clamped = (state.pomodoroLongBreakMins + delta).clamp(1, 60);
    state = state.copyWith(pomodoroLongBreakMins: clamped);
  }

  void setPomodoroLongBreakInterval(int interval) {
    if (state.isRunning || state.sessionActive) return;
    final clamped = interval.clamp(1, 12);
    state = state.copyWith(pomodoroLongBreakInterval: clamped);
  }

  void resetPomodoroCycles() {
    state = state.copyWith(
      pomodoroCompletedCycles: 0,
      pomodoroCurrentCycle: 1,
      isLongBreak: false,
    );
  }

  void nextPomodoroCycle() {
    final next = state.pomodoroCurrentCycle < state.pomodoroTotalCycles
        ? state.pomodoroCurrentCycle + 1
        : 1;
    state = state.copyWith(
      pomodoroCurrentCycle: next,
      phase: TimerPhase.focusing,
      remainingSeconds: state.pomodoroPresetMins * 60,
    );
  }

  void setModulePreset(int mins) {
    if (state.isRunning || state.sessionActive) return;
    final clamped = mins.clamp(1, 300);
    state = state.copyWith(
      hasTarget: true,
      modulePresetMins: clamped,
      remainingSeconds: clamped * 60,
    );
  }

  void setAutomaticTransitions({bool? autoBreak, bool? autoFocus}) {
    if (state.sessionActive) return;
    state = state.copyWith(
      autoStartBreak: autoBreak,
      autoStartFocus: autoFocus,
    );
  }

  void startOrPause() {
    if (_finishInFlight != null || state.pendingOutcome != null) return;
    _advanceTo(DateTime.now());
    if (state.awaitingReview) return;
    final now = DateTime.now();
    if (state.isRunning) {
      _ticker?.cancel();
      state = state.copyWith(
        isRunning: false,
        isAutoBreak: state.phase == TimerPhase.focusing,
      );
      _lastTickWallTime = now;
      if (state.isAutoBreak) {
        _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      }
      StudyPresenceService.instance.stopFocusSession();
      if (!state.isAutoBreak) AmbientAudioService.instance.onTimerPause();
    } else {
      _advanceTo(now);
      _ticker?.cancel();
      if (_sessionStartTime == null) {
        _studyDayStartHour =
            (_ref.read(appStateProvider).valueOrNull?.dayStartHour ?? 5)
                .clamp(0, 23);
      }
      _sessionStartTime ??= now;
      _sessionLogId ??= 'focus_${now.microsecondsSinceEpoch}';
      _lastTickWallTime = now;
      final phase =
          state.phase == TimerPhase.idle ? TimerPhase.focusing : state.phase;
      final remaining = phase == TimerPhase.focusing &&
              state.mode != TimerMode.countUp &&
              state.remainingSeconds <= 0
          ? state.focusDurationMinutes * 60
          : state.remainingSeconds;
      state = state.copyWith(
        isRunning: true,
        isAutoBreak: false,
        sessionActive: true,
        phase: phase,
        remainingSeconds: remaining,
      );
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      AmbientAudioService.instance.onTimerStartOrResume();
      if (phase == TimerPhase.focusing) {
        StudyPresenceService.instance.startFocusSession(
            subjectName: state.subjectName, topicTitle: state.topicTitle);
      }
      AnalyticsService.instance.logTimerStarted(
          mode: state.mode.name,
          subject: state.subjectName,
          durationMins: state.remainingSeconds ~/ 60);
    }
    _refreshTimerServices();
    _persistInBackground();
  }

  /// Manual breaks are open-ended; a scheduled Pomodoro break has its own
  /// countdown and can also be ended early by this control.
  void toggleBreak() {
    if (_finishInFlight != null || state.pendingOutcome != null) return;
    if (state.isAutoBreak) {
      startOrPause();
      return;
    }
    _advanceTo(DateTime.now());
    if (state.awaitingReview) return;
    final now = DateTime.now();
    if (state.phase == TimerPhase.onBreak) {
      if (state.isFinalBreak) {
        state = state.copyWith(
            phase: TimerPhase.focusing,
            isRunning: false,
            isScheduledBreak: false,
            isFinalBreak: false,
            breakRemainingSeconds: 0,
            awaitingReview: true);
        _ticker?.cancel();
        _lastTickWallTime = null;
        AmbientAudioService.instance.onTimerPause();
        StudyPresenceService.instance.stopFocusSession();
        _refreshTimerServices();
        _persistInBackground();
        return;
      }
      final nextRemaining = state.isScheduledBreak
          ? state.focusDurationMinutes * 60
          : (state.remainingSeconds > 0
              ? state.remainingSeconds
              : _computeRemaining());
      state = state.copyWith(
          phase: TimerPhase.focusing,
          isScheduledBreak: false,
          isLongBreak: false,
          breakRemainingSeconds: 0,
          remainingSeconds: nextRemaining);
      if (state.isRunning) {
        StudyPresenceService.instance.startFocusSession(
            subjectName: state.subjectName, topicTitle: state.topicTitle);
      }
    } else {
      StudyPresenceService.instance.stopFocusSession();
      state = state.copyWith(
          phase: TimerPhase.onBreak,
          isScheduledBreak: false,
          isLongBreak: false,
          breakRemainingSeconds: 0);
      if (state.sessionActive && !state.isRunning) {
        state = state.copyWith(isRunning: true);
        _ticker?.cancel();
        _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
        AmbientAudioService.instance.onTimerStartOrResume();
      }
    }
    _lastTickWallTime = now;
    _refreshTimerServices();
    _persistInBackground();
  }

  /// Freeze the session while the review is open. Cancelling leaves it paused
  /// so elapsed review time is never accidentally credited as study or rest.
  Future<void> prepareReview() async {
    _advanceTo(DateTime.now());
    _ticker?.cancel();
    _lastTickWallTime = null;
    state = state.copyWith(isRunning: false, isAutoBreak: false);
    AmbientAudioService.instance.onTimerPause();
    StudyPresenceService.instance.stopFocusSession();
    _refreshTimerServices();
    await _persistSessionAnchor();
  }

  void setTheme(TimerThemeData theme) {
    state = state.copyWith(theme: theme);
  }

  void setSound(String soundId) {
    state = state.copyWith(activeSoundId: soundId);
  }

  Future<TimeLog?>? _finishInFlight;

  Future<TimeLog?> finishSession({
    SessionOutcome outcome = SessionOutcome.inProgress,
    String? noteOverride,
  }) {
    final pending = _finishInFlight;
    if (pending != null) return pending;
    final future = _finishSessionOnce(outcome, noteOverride: noteOverride);
    _finishInFlight = future;
    return future.whenComplete(() {
      if (identical(_finishInFlight, future)) _finishInFlight = null;
    });
  }

  Future<TimeLog?> _finishSessionOnce(
    SessionOutcome outcome, {
    String? noteOverride,
  }) async {
    await prepareReview();
    if (state.focusSecondsElapsed == 0) return null;
    outcome = state.pendingOutcome ?? outcome;
    state = state.copyWith(pendingOutcome: outcome);
    final snapshot = state;
    final differentWork = outcome == SessionOutcome.differentWork;
    final hasExplicitSubject = !differentWork &&
        snapshot.subjectId.isNotEmpty &&
        snapshot.subjectId != 'general';
    final effectiveSubjectId =
        hasExplicitSubject ? snapshot.subjectId : 'general';
    final cleanNote = noteOverride?.trim();
    final effectiveTopicTitle = (cleanNote != null && cleanNote.isNotEmpty)
        ? cleanNote
        : differentWork
            ? 'General Focus'
            : snapshot.hasReviewableTarget && snapshot.topicTitle.isNotEmpty
                ? snapshot.topicTitle
                : (hasExplicitSubject
                    ? '${snapshot.subjectName} Focus'
                    : 'General Focus');
    _sessionLogId ??= 'focus_${DateTime.now().microsecondsSinceEpoch}';
    // Persist the stable ID and frozen duration before writing to SQLite, so a
    // retry after interruption replaces the same record instead of adding one.
    if (snapshot.sessionActive) await _persistSessionAnchor();
    final assigned = _focusSegments.fold<int>(
        0, (total, segment) => total + segment.seconds);
    if (assigned < snapshot.focusSecondsElapsed) {
      _appendLegacyFocus(snapshot.focusSecondsElapsed - assigned,
          _lastFocusWallTime ?? DateTime.now());
      if (snapshot.sessionActive) await _persistSessionAnchor();
    }
    TimeLog? log;
    for (var index = 0; index < _focusSegments.length; index++) {
      final segment = _focusSegments[index];
      final boundTask = differentWork ? null : snapshot.boundTaskId;
      final boundGoal = differentWork ? null : snapshot.boundGoalId;
      final draft = TimeLog(
        id: '${_sessionLogId}_$index',
        subjectId: effectiveSubjectId,
        topicId: differentWork ? null : snapshot.topicId,
        taskId: boundTask,
        goalId: boundGoal,
        topicType: differentWork ? 'general' : snapshot.topicType,
        topicTitle: effectiveTopicTitle,
        chapterName: differentWork ? '' : snapshot.chapterName,
        durationSecs: segment.seconds,
        timestamp: segment.end,
      );
      log = await _recordFocusLog(draft, boundTask);
    }
    var targetMissing = false;
    if (outcome == SessionOutcome.completed) {
      final goalId = snapshot.boundGoalId;
      final taskId = snapshot.boundTaskId;
      if (goalId != null && goalId.isNotEmpty) {
        await _ref.read(studyGoalsProvider.notifier).clearGoal(goalId);
      } else if (taskId != null && taskId.isNotEmpty) {
        final hub = await _ref.read(tasksHubProvider.future);
        final desk = _ref.read(dailyTasksProvider.notifier);
        await desk.loadFuture;
        final inHub = hub.tasks.any((task) => task.id == taskId);
        final inDesk = _ref
            .read(dailyTasksProvider)
            .tasks
            .any((task) => task.id == taskId);
        if (!inHub && !inDesk) {
          targetMissing = true;
        }
        if (inHub) {
          await _ref.read(tasksHubProvider.notifier).markTaskComplete(taskId);
        }
        if (inDesk) await desk.markTaskComplete(taskId);
      } else if (snapshot.topicId != null && snapshot.topicId!.isNotEmpty) {
        await _ref.read(appStateProvider.future);
        final id = snapshot.topicId!;
        if (snapshot.topicType == 'video') {
          await _ref.read(appStateProvider.notifier).markVideoComplete(id);
        } else if (snapshot.topicType == 'qbank') {
          await _ref.read(appStateProvider.notifier).markQBankComplete(id);
        } else if (snapshot.topicType == 'notes') {
          await _ref.read(appStateProvider.notifier).markNotesComplete(id);
        }
      }
    }
    AnalyticsService.instance.logTimerCompleted(
        mode: snapshot.mode.name,
        subject: effectiveSubjectId,
        durationMins: snapshot.focusSecondsElapsed ~/ 60,
        breakMins: snapshot.breakSecondsElapsed ~/ 60);
    SyncService.instance.schedulePush(_ref);
    await _clearPersistedSessionAnchor();
    state = state.copyWith(
        sessionActive: false,
        focusSecondsElapsed: 0,
        isRunning: false,
        isAutoBreak: false,
        awaitingReview: false,
        completionTargetMissing: targetMissing,
        clearPendingOutcome: true);
    _sessionLogId = null;
    _sessionStartTime = null;
    _lastFocusWallTime = null;
    _focusSegments.clear();
    _lastPersistSeconds = 0;
    return log;
  }

  void reset() {
    if (_finishInFlight != null || state.pendingOutcome != null) return;
    _ticker?.cancel();
    _sessionStartTime = null;
    _sessionLogId = null;
    _lastPersistSeconds = 0;
    _sessionTargetEndTime = null;
    _lastTickWallTime = null;
    _lastFocusWallTime = null;
    _focusSegments.clear();
    AmbientAudioService.instance.onTimerPause();
    StudyPresenceService.instance.stopFocusSession();
    state = FocusTimerState(
      theme: state.theme,
      activeSoundId: state.activeSoundId,
      hasTarget: false,
      remainingSeconds: 0,
      keepScreenAwake: state.keepScreenAwake,
    );
    _refreshTimerServices();
    _clearInBackground();
  }

  /// Clear the persisted anchor before reporting a confirmed discard.
  Future<void> discardSession() async {
    if (_finishInFlight != null || state.pendingOutcome != null) {
      throw StateError('A session save is already in progress');
    }
    reset();
    await _anchorWrite;
  }

  void resetSessionForSameTask() {
    if (_finishInFlight != null || state.pendingOutcome != null) return;
    _ticker?.cancel();
    _sessionStartTime = null;
    _sessionLogId = null;
    _lastPersistSeconds = 0;
    _sessionTargetEndTime = null;
    _lastTickWallTime = null;
    _lastFocusWallTime = null;
    _focusSegments.clear();
    AmbientAudioService.instance.onTimerPause();
    StudyPresenceService.instance.stopFocusSession();
    final rem = state.mode == TimerMode.pomodoro
        ? state.pomodoroPresetMins * 60
        : (state.mode == TimerMode.moduleLinked
            ? state.modulePresetMins * 60
            : 0);
    state = state.copyWith(
      isRunning: false,
      phase: TimerPhase.idle,
      sessionActive: false,
      isAutoBreak: false,
      isScheduledBreak: false,
      isFinalBreak: false,
      breakRemainingSeconds: 0,
      awaitingReview: false,
      pomodoroCompletedCycles: 0,
      pomodoroCurrentCycle: 1,
      focusSecondsElapsed: 0,
      breakSecondsElapsed: 0,
      remainingSeconds: rem,
      hasTarget: true,
    );
    _refreshTimerServices();
    _clearInBackground();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncWithWallClock();
      _ticker?.cancel();
      if (this.state.isRunning || this.state.isAutoBreak) {
        _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _ticker?.cancel();
      _persistInBackground();
    }
  }

  void _syncWithWallClock() => _advanceTo(DateTime.now());

  void _tick() {
    _advanceTo(DateTime.now());
    _checkPeriodicPersist();
  }

  void _checkPeriodicPersist() {
    final totalElapsed = state.focusSecondsElapsed + state.breakSecondsElapsed;
    if (totalElapsed - _lastPersistSeconds >= 5) {
      _lastPersistSeconds = totalElapsed;
      _persistInBackground();
    }
  }

  /// Applies only whole, previously unaccounted wall-clock seconds. Automatic
  /// transitions are reconciled in order, even after process death or sleep.
  void _advanceTo(DateTime now, {bool notify = true}) {
    final last = _lastTickWallTime;
    if (last == null || (!state.isRunning && !state.isAutoBreak)) return;
    var elapsed = now.difference(last).inSeconds;
    if (elapsed <= 0) return;
    var cursor = last;
    _lastTickWallTime = last.add(Duration(seconds: elapsed));
    var transitioned = false;
    while (elapsed > 0 && (state.isRunning || state.isAutoBreak)) {
      if (state.isAutoBreak ||
          (state.phase == TimerPhase.onBreak && !state.isScheduledBreak)) {
        state = state.copyWith(
            breakSecondsElapsed: state.breakSecondsElapsed + elapsed);
        cursor = cursor.add(Duration(seconds: elapsed));
        elapsed = 0;
      } else if (state.phase == TimerPhase.onBreak) {
        final step = elapsed < state.breakRemainingSeconds
            ? elapsed
            : state.breakRemainingSeconds;
        state = state.copyWith(
            breakSecondsElapsed: state.breakSecondsElapsed + step,
            breakRemainingSeconds: state.breakRemainingSeconds - step);
        elapsed -= step;
        cursor = cursor.add(Duration(seconds: step));
        if (state.breakRemainingSeconds <= 0) {
          final finalBreak = state.isFinalBreak;
          state = state.copyWith(
              phase: TimerPhase.focusing,
              isScheduledBreak: false,
              isFinalBreak: false,
              isLongBreak: false,
              awaitingReview: finalBreak,
              remainingSeconds:
                  finalBreak ? 0 : state.focusDurationMinutes * 60,
              isRunning: !finalBreak && state.autoStartFocus);
          transitioned = true;
          if (notify &&
              (_ref
                      .read(appStateProvider)
                      .valueOrNull
                      ?.focusTimerAlertsEnabled ??
                  true)) {
            NotificationService.instance
                .showBreakCompleted(topicTitle: state.topicTitle);
          }
        }
      } else if (state.mode == TimerMode.countUp) {
        state = state.copyWith(
            focusSecondsElapsed: state.focusSecondsElapsed + elapsed,
            remainingSeconds: state.remainingSeconds + elapsed);
        _appendFocusInterval(cursor, elapsed);
        cursor = cursor.add(Duration(seconds: elapsed));
        _lastFocusWallTime = cursor;
        elapsed = 0;
      } else {
        final step =
            elapsed < state.remainingSeconds ? elapsed : state.remainingSeconds;
        state = state.copyWith(
            focusSecondsElapsed: state.focusSecondsElapsed + step,
            remainingSeconds: state.remainingSeconds - step);
        elapsed -= step;
        if (step > 0) _appendFocusInterval(cursor, step);
        cursor = cursor.add(Duration(seconds: step));
        if (step > 0) _lastFocusWallTime = cursor;
        if (state.remainingSeconds <= 0) {
          final completed = state.pomodoroCompletedCycles + 1;
          final isLast = state.mode != TimerMode.pomodoro ||
              completed >= state.pomodoroTotalCycles;
          final interval = state.pomodoroLongBreakInterval.clamp(1, 12);
          final longBreak = completed % interval == 0;
          state = state.copyWith(
            pomodoroCompletedCycles: completed,
            pomodoroCurrentCycle: isLast
                ? state.pomodoroCurrentCycle
                : state.pomodoroCurrentCycle + 1,
            isLongBreak: longBreak,
            awaitingReview: isLast && state.mode != TimerMode.pomodoro,
            phase: state.mode == TimerMode.pomodoro
                ? TimerPhase.onBreak
                : TimerPhase.focusing,
            isScheduledBreak: state.mode == TimerMode.pomodoro,
            isFinalBreak: isLast && state.mode == TimerMode.pomodoro,
            breakRemainingSeconds: state.mode == TimerMode.pomodoro
                ? (longBreak
                        ? state.pomodoroLongBreakMins
                        : state.pomodoroBreakMins) *
                    60
                : 0,
            isRunning: state.mode == TimerMode.pomodoro && state.autoStartBreak,
          );
          transitioned = true;
          if (notify &&
              (_ref
                      .read(appStateProvider)
                      .valueOrNull
                      ?.focusTimerAlertsEnabled ??
                  true)) {
            NotificationService.instance
                .showFocusTimerCompleted(topicTitle: state.topicTitle);
          }
        }
      }
    }
    if (transitioned) {
      if (!state.isRunning) {
        _ticker?.cancel();
        _lastTickWallTime = null;
        StudyPresenceService.instance.stopFocusSession();
        AmbientAudioService.instance.onTimerPause();
      } else if (state.phase == TimerPhase.focusing) {
        StudyPresenceService.instance.startFocusSession(
            subjectName: state.subjectName, topicTitle: state.topicTitle);
      } else {
        StudyPresenceService.instance.stopFocusSession();
      }
      _refreshTimerServices();
      _persistInBackground();
    }
  }

  void _appendLegacyFocus(int seconds, DateTime end) {
    final key = MetricsService.todayKey(_studyDayStartHour, end);
    while (seconds > 0) {
      if (_focusSegments.isEmpty ||
          _focusSegments.last.day != key ||
          _focusSegments.last.seconds >= 86400) {
        _focusSegments.add(_FocusDaySegment(day: key, seconds: 0, end: end));
      }
      final segment = _focusSegments.last;
      final count = seconds.clamp(0, 86400 - segment.seconds);
      segment.seconds += count;
      segment.end = end;
      seconds -= count;
    }
  }

  /// Keep each credited second in the study day where the focus took place.
  void _appendFocusInterval(DateTime start, int seconds) {
    var cursor = start;
    var left = seconds;
    while (left > 0) {
      // MetricsService defines a study day by subtracting the configured
      // duration before reading the local date. Construct the next boundary in
      // that shifted timeline so this stays consistent across DST changes.
      final adjusted = cursor.subtract(Duration(hours: _studyDayStartHour));
      final shiftedMidnight = adjusted.isUtc
          ? DateTime.utc(adjusted.year, adjusted.month, adjusted.day + 1)
          : DateTime(adjusted.year, adjusted.month, adjusted.day + 1);
      final boundary = shiftedMidnight.add(Duration(hours: _studyDayStartHour));
      final count = (boundary.difference(cursor).inMilliseconds / 1000)
          .ceil()
          .clamp(1, left);
      final end = cursor.add(Duration(seconds: count));
      final stamp = end.isBefore(boundary)
          ? end
          : boundary.subtract(const Duration(microseconds: 1));
      _appendLegacyFocus(count, stamp);
      cursor = end;
      left -= count;
    }
  }

  void _refreshTimerServices() {
    final generation = ++_timerServiceGeneration;
    final active = state.isRunning || state.isAutoBreak;
    final timedBreak =
        state.phase == TimerPhase.onBreak && state.isScheduledBreak;
    final seconds =
        timedBreak ? state.breakRemainingSeconds : state.remainingSeconds;
    final countdown = state.isRunning &&
        (timedBreak ||
            (state.phase == TimerPhase.focusing &&
                state.mode != TimerMode.countUp));
    final deadline = countdown && seconds > 0
        ? (_lastTickWallTime ?? DateTime.now()).add(Duration(seconds: seconds))
        : null;
    _sessionTargetEndTime = deadline;
    final alerts =
        _ref.read(appStateProvider).valueOrNull?.focusTimerAlertsEnabled ??
            true;
    final title = state.topicTitle;
    // Native cancellation and rescheduling are asynchronous. Serialize them so
    // a late cancel from an earlier phase cannot erase the current deadline.
    _timerServices = _timerServices.catchError((Object _) {}).then((_) async {
      await NotificationService.instance.cancelFocusTimerEnd();
      await AlarmClockService.instance.cancelAlarm();
      if (generation != _timerServiceGeneration) return;
      if (!active) {
        await NotificationService.instance.cancelFocusTimerRunning();
        return;
      }
      if (alerts && deadline != null) {
        final remaining = deadline.difference(DateTime.now());
        if (remaining > Duration.zero) {
          await NotificationService.instance.scheduleFocusTimerEnd(
              duration: remaining, topicTitle: title, isBreak: timedBreak);
          if (generation != _timerServiceGeneration) return;
          await AlarmClockService.instance.scheduleAlarm(
              targetTime: deadline, title: title, isBreak: timedBreak);
        }
      }
    });
    if (active) _updateRealtimeNotification();
  }

  void _updateRealtimeNotification() {
    final appState = _ref.read(appStateProvider).valueOrNull;
    final alertsEnabled = appState?.focusTimerAlertsEnabled ?? true;
    final liveEnabled = appState?.liveTimerNotificationEnabled ?? true;
    if (!alertsEnabled ||
        !liveEnabled ||
        (!state.isRunning && !state.isAutoBreak)) {
      NotificationService.instance.cancelFocusTimerRunning();
      return;
    }

    final isBreak = state.isBreak;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final int whenMs;
    final bool isCountdown;

    if (isBreak) {
      isCountdown = state.isScheduledBreak && state.isRunning;
      whenMs = isCountdown
          ? (_sessionTargetEndTime?.millisecondsSinceEpoch ??
              nowMs + state.breakRemainingSeconds * 1000)
          : nowMs - (state.breakSecondsElapsed * 1000);
    } else if (state.mode == TimerMode.countUp) {
      isCountdown = false;
      whenMs = nowMs - (state.focusSecondsElapsed * 1000);
    } else {
      isCountdown = true;
      if (_sessionTargetEndTime != null) {
        whenMs = _sessionTargetEndTime!.millisecondsSinceEpoch;
      } else {
        whenMs = nowMs + (state.remainingSeconds * 1000);
      }
    }

    final title = isBreak
        ? (state.isLongBreak ? 'Long Break' : 'Recharge Break')
        : (state.topicTitle.trim().isNotEmpty &&
                state.topicTitle != 'Select a task or mode to start'
            ? state.topicTitle.trim()
            : 'General Focus');

    final subtitle = isBreak
        ? (state.isLongBreak
            ? 'Recharging between cycles'
            : (state.isScheduledBreak ? 'Timed break' : 'Resting (Count-up)'))
        : (state.subjectName.isNotEmpty &&
                state.subjectName != 'No Target Selected'
            ? '${state.subjectName} · ${state.mode == TimerMode.pomodoro ? "Pomodoro" : "Count-Up"}'
            : (state.mode == TimerMode.countUp
                ? 'Count-Up Mode'
                : 'Pomodoro Focus'));

    NotificationService.instance.showRealtimeTimerNotification(
      title: title,
      subtitle: subtitle,
      isBreak: isBreak,
      isCountdown: isCountdown,
      whenMillis: whenMs,
      color: isBreak ? const Color(0xFF10B981) : const Color(0xFF3B82F6),
    );
  }

  int _computeRemaining({TimerMode? mode}) {
    final m = mode ?? state.mode;
    switch (m) {
      case TimerMode.pomodoro:
        return state.pomodoroPresetMins * 60;
      case TimerMode.moduleLinked:
        return state.modulePresetMins * 60;
      case TimerMode.countUp:
        return 0;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    NotificationService.instance.cancelFocusTimerRunning();
    super.dispose();
  }
}
