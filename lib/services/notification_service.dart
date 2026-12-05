import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/app_state.dart';
import '../models/progress_activity.dart';
import '../models/task_item.dart';
import 'database_service.dart';
import 'metrics_service.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  Future<void>? _initializing;
  Future<void>? _reminderSync;
  AppState? _pendingReminderState;

  /// Global callback dispatched when user taps any system notification
  static void Function(String? payload)? onNotificationClick;

  // Static notification IDs
  static const int idStudyReminder = 1001;
  static const int idStreakReminder = 1002;
  static const int idStreakReminderFirst = 1010;
  static const int streakReminderHorizon = 7;
  static const int idModuleTasksBriefing = 1003;
  static const int idFocusTimerRunning = 2000;
  static const int idFocusTimerEnd = 2001;
  static const int idTestNotification = 9999;

  // Channel IDs (bumped to _v2 to ensure max importance & vibration on updated devices)
  static const String channelStudyReminders = 'flowmd_study_reminders_v2';
  static const String channelStreakReminders = 'flowmd_streak_reminders_v2';
  static const String channelFocusTimer = 'flowmd_focus_timer_v2';
  static const String channelFocusTimerLive = 'flowmd_focus_timer_live_v2';

  Future<void> init() {
    if (_initialized) return Future.value();
    return _initializing ??=
        _initialize().whenComplete(() => _initializing = null);
  }

  Future<void> _initialize() async {
    if (_initialized) return;

    try {
      tz.initializeTimeZones();
      if (!kIsWeb) {
        try {
          final timeZoneInfo = await FlutterTimezone.getLocalTimezone();
          tz.setLocalLocation(tz.getLocation(timeZoneInfo.identifier));
        } catch (tzError) {
          debugPrint('[NotificationService] Timezone lookup error: $tzError');
        }
      }
    } catch (e) {
      debugPrint('[NotificationService] Timezone init error: $e');
    }

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const linuxSettings = LinuxInitializationSettings(
      defaultActionName: 'Open Modulix',
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      linux: linuxSettings,
    );

    try {
      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          debugPrint(
              '[NotificationService] Notification clicked: ${response.payload}');
          onNotificationClick?.call(response.payload);
        },
      );

      // Create Android Notification Channels
      if (!kIsWeb && Platform.isAndroid) {
        final androidImpl = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        if (androidImpl != null) {
          // Remove legacy v1/v2 channels so system resets to new max priority and sound
          try {
            await androidImpl
                .deleteNotificationChannel('flowmd_study_reminders');
            await androidImpl
                .deleteNotificationChannel('flowmd_streak_reminders');
            await androidImpl.deleteNotificationChannel('flowmd_module_tasks');
            await androidImpl
                .deleteNotificationChannel('flowmd_module_tasks_v2');
            await androidImpl.deleteNotificationChannel('flowmd_focus_timer');
          } catch (_) {}

          await androidImpl.createNotificationChannel(
            const AndroidNotificationChannel(
              channelStudyReminders,
              'Daily Study Reminders',
              description:
                  'Reminders to start your scheduled NEET-PG study blocks',
              importance: Importance.max,
              playSound: true,
              enableVibration: true,
            ),
          );
          await androidImpl.createNotificationChannel(
            const AndroidNotificationChannel(
              channelStreakReminders,
              'Streak at Risk Alerts',
              description:
                  'Evening warnings when your study streak is about to reset',
              importance: Importance.max,
              playSound: true,
              enableVibration: true,
            ),
          );
          await androidImpl.createNotificationChannel(
            const AndroidNotificationChannel(
              channelFocusTimer,
              'Focus Timer & Breaks',
              description:
                  'High-priority alerts when focus sessions and breaks finish',
              importance: Importance.max,
              playSound: true,
              enableVibration: true,
            ),
          );
          await androidImpl.createNotificationChannel(
            const AndroidNotificationChannel(
              channelFocusTimerLive,
              'Live Focus & Break Timer',
              description:
                  'Real-time countdown and stopwatch in notification shade while studying',
              importance: Importance.low,
              playSound: false,
              enableVibration: false,
              showBadge: false,
            ),
          );
        }
      }
      _initialized = true;
    } catch (e) {
      debugPrint('[NotificationService] Init failed: $e');
    }
  }

  /// Request permissions on Android 13+ and iOS
  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;

    try {
      if (Platform.isAndroid) {
        final androidImpl = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final granted =
            await androidImpl?.requestNotificationsPermission() ?? false;
        try {
          await androidImpl?.requestExactAlarmsPermission();
        } catch (_) {}
        return granted;
      } else if (Platform.isIOS || Platform.isMacOS) {
        final iosImpl = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        final granted = await iosImpl?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
        return granted;
      }
    } catch (e) {
      debugPrint('[NotificationService] Request permission error: $e');
    }
    return true;
  }

  /// Check permission status
  Future<bool> hasPermission() async {
    if (kIsWeb) return false;
    try {
      if (Platform.isAndroid) {
        final androidImpl = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        return await androidImpl?.areNotificationsEnabled() ?? false;
      }
    } catch (e) {
      debugPrint('[NotificationService] hasPermission check error: $e');
    }
    return true;
  }

  /// Safely schedule an alarm with exact mode first, and resilient fallback to inexact mode.
  /// Guarantees that notifications are scheduled across all Android versions (8 through 16) and OEM policies.
  Future<void> _safeZonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails details,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: matchDateTimeComponents,
      );
      debugPrint(
          '[NotificationService] Scheduled notification $id (exact) for $scheduledDate');
    } catch (e) {
      debugPrint(
          '[NotificationService] Exact schedule failed for $id, falling back to inexact: $e');
      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          scheduledDate,
          details,
          androidScheduleMode: AndroidScheduleMode.inexact,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: matchDateTimeComponents,
        );
        debugPrint(
            '[NotificationService] Scheduled notification $id (inexact fallback) for $scheduledDate');
      } catch (fallbackError) {
        debugPrint(
            '[NotificationService] Inexact schedule failed for $id: $fallbackError');
      }
    }
  }

  /// Helper to calculate next scheduled instance of a given time (e.g. 09:00)
  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduledDate =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  /// Schedule Daily Study Reminder
  Future<void> scheduleDailyStudyReminder({
    required TimeOfDay time,
    required String doctorName,
    required String subjectName,
  }) async {
    if (!_initialized) await init();
    try {
      final scheduledDate = _nextInstanceOfTime(time.hour, time.minute);
      final docTitle = doctorName.isEmpty ? 'Doctor' : doctorName;
      final subjectTxt =
          subjectName.isNotEmpty ? subjectName : 'today\'s curriculum';

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelStudyReminders,
          'Daily Study Reminders',
          channelDescription:
              'Reminders to start your scheduled NEET-PG study blocks',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      await _safeZonedSchedule(
        id: idStudyReminder,
        title: 'Time to Study, $docTitle',
        body:
            'Your daily targets for $subjectTxt are waiting. Let\'s make today count!',
        scheduledDate: scheduledDate,
        details: details,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint('[NotificationService] scheduleDailyStudyReminder error: $e');
    }
  }

  /// The Android plugin recalculates the first date for repeating alarms, so
  /// schedule dated one-shot reminders. Refreshing activity replenishes them.
  @visibleForTesting
  static List<tz.TZDateTime> streakReminderDates({
    required tz.TZDateTime now,
    required TimeOfDay time,
    required int dayStartHour,
    required bool studiedToday,
  }) {
    final today = MetricsService.todayKey(dayStartHour, now);
    final dates = <tz.TZDateTime>[];
    for (var offset = 0; dates.length < streakReminderHorizon; offset++) {
      final date = tz.TZDateTime(now.location, now.year, now.month,
          now.day + offset, time.hour, time.minute);
      if (!date.isAfter(now)) continue;
      if (studiedToday &&
          MetricsService.todayKey(dayStartHour, date) == today) {
        continue;
      }
      dates.add(date);
    }
    return dates;
  }

  /// Schedules at most a week of reminders, avoiding indefinite alerts when
  /// the app has not been opened for an extended period.
  Future<void> scheduleStreakReminder({
    required TimeOfDay time,
    int dayStartHour = 5,
    bool studiedToday = false,
  }) async {
    if (!_initialized) await init();
    try {
      final dates = streakReminderDates(
        now: tz.TZDateTime.now(tz.local),
        time: time,
        dayStartHour: dayStartHour,
        studiedToday: studiedToday,
      );

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelStreakReminders,
          'Streak at Risk Alerts',
          channelDescription:
              'Evening warnings when your study streak is about to reset',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      await _safeCancel(idStreakReminder);
      for (var i = 0; i < dates.length; i++) {
        await _safeZonedSchedule(
          id: idStreakReminderFirst + i,
          title: 'Keep your study streak going',
          body:
              'No study recorded today. There is still time before your study day resets.',
          scheduledDate: dates[i],
          details: details,
        );
      }
    } catch (e) {
      debugPrint('[NotificationService] scheduleStreakReminder error: $e');
    }
  }

  /// Shows or updates the ongoing live real-time chronometer notification
  Future<void> showRealtimeTimerNotification({
    required String title,
    required String subtitle,
    required bool isBreak,
    required bool isCountdown,
    required int whenMillis,
    Color? color,
  }) async {
    if (!_initialized) await init();
    try {
      final effectiveTitle = title.trim().isNotEmpty
          ? title.trim()
          : (isBreak ? 'Recharge Break' : 'Focus Session');
      final effectiveSub = subtitle.trim().isNotEmpty
          ? subtitle.trim()
          : (isBreak ? 'Taking a short rest' : 'Study block active');

      final androidDetails = AndroidNotificationDetails(
        channelFocusTimerLive,
        'Live Focus & Break Timer',
        channelDescription:
            'Real-time countdown and stopwatch in notification shade while studying',
        importance: Importance.low,
        priority: Priority.low,
        playSound: false,
        enableVibration: false,
        ongoing: true,
        autoCancel: false,
        onlyAlertOnce: true,
        showWhen: true,
        usesChronometer: true,
        chronometerCountDown: isCountdown,
        when: whenMillis,
        color: color ??
            (isBreak ? const Color(0xFF10B981) : const Color(0xFF3B82F6)),
        category: AndroidNotificationCategory.stopwatch,
        icon: '@mipmap/ic_launcher',
        subText: isBreak ? 'Break' : 'Focusing',
      );

      const darwinDetails = DarwinNotificationDetails(
        presentAlert: false,
        presentBadge: false,
        presentSound: false,
      );

      await _plugin.show(
        idFocusTimerRunning,
        effectiveTitle,
        effectiveSub,
        NotificationDetails(
          android: androidDetails,
          iOS: darwinDetails,
        ),
        payload: '/timer',
      );
    } catch (e) {
      debugPrint(
          '[NotificationService] showRealtimeTimerNotification error: $e');
    }
  }

  /// Instant notification when a focus timer starts (delegates to real-time chronometer)
  Future<void> showFocusTimerStarted({
    required String topicTitle,
    required int minutes,
  }) async {
    final targetMs = DateTime.now().millisecondsSinceEpoch +
        (minutes > 0 ? minutes : 25) * 60 * 1000;
    await showRealtimeTimerNotification(
      title: topicTitle.isNotEmpty ? topicTitle : 'Focus Session',
      subtitle: minutes > 0 ? '$minutes min session' : 'Active session',
      isBreak: false,
      isCountdown: true,
      whenMillis: targetMs,
    );
  }

  /// Instant notification when a break starts (delegates to real-time chronometer)
  Future<void> showBreakStarted({
    required int minutes,
  }) async {
    final targetMs = DateTime.now().millisecondsSinceEpoch +
        (minutes > 0 ? minutes : 5) * 60 * 1000;
    await showRealtimeTimerNotification(
      title: 'Recharge Break',
      subtitle: minutes > 0 ? '$minutes min break' : '5 min break',
      isBreak: true,
      isCountdown: true,
      whenMillis: targetMs,
    );
  }

  /// Instant notification when a focus timer session completes
  Future<void> showFocusTimerCompleted({
    required String topicTitle,
  }) async {
    if (!_initialized) await init();
    try {
      final title =
          topicTitle.trim().isNotEmpty ? topicTitle.trim() : 'Study Session';
      await _plugin.show(
        idFocusTimerEnd,
        'Focus Session Complete!',
        'Great focus on "$title"! Time for a well-deserved break.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            channelFocusTimer,
            'Focus Timer & Breaks',
            channelDescription:
                'High-priority alerts when focus sessions and breaks finish',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
    } catch (e) {
      debugPrint('[NotificationService] showFocusTimerCompleted error: $e');
    }
  }

  /// Instant notification when a break finishes
  Future<void> showBreakCompleted({
    required String topicTitle,
  }) async {
    if (!_initialized) await init();
    try {
      final title =
          topicTitle.trim().isNotEmpty ? topicTitle.trim() : 'Study Session';
      await _plugin.show(
        idFocusTimerEnd,
        'Break Finished!',
        'Break time is over. Ready to resume studying "$title"?',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            channelFocusTimer,
            'Focus Timer & Breaks',
            channelDescription:
                'High-priority alerts when focus sessions and breaks finish',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
    } catch (e) {
      debugPrint('[NotificationService] showBreakCompleted error: $e');
    }
  }

  /// Cancel running focus timer notification
  Future<void> cancelFocusTimerRunning() async {
    try {
      await _plugin.cancel(idFocusTimerRunning);
    } catch (e) {
      debugPrint('[NotificationService] cancelFocusTimerRunning error: $e');
    }
  }

  /// Schedule Focus Timer Completion Notification
  Future<void> scheduleFocusTimerEnd({
    required Duration duration,
    required String topicTitle,
    required bool isBreak,
  }) async {
    if (!_initialized) await init();
    try {
      final scheduledDate = tz.TZDateTime.now(tz.local).add(duration);
      final title = isBreak ? 'Break Finished!' : 'Focus Session Complete!';
      final body = isBreak
          ? 'Ready to get back to "$topicTitle"? Tap to resume study.'
          : 'Great focus on "$topicTitle"! Time for a well-deserved 5-minute break.';

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelFocusTimer,
          'Focus Timer & Breaks',
          channelDescription:
              'High-priority alerts when focus sessions and breaks finish',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      await _safeZonedSchedule(
        id: idFocusTimerEnd,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        details: details,
      );
    } catch (e) {
      debugPrint('[NotificationService] scheduleFocusTimerEnd error: $e');
    }
  }

  /// Cancel scheduled focus timer notification
  Future<void> cancelFocusTimerEnd() async {
    try {
      await _plugin.cancel(idFocusTimerEnd);
    } catch (e) {
      debugPrint('[NotificationService] cancelFocusTimerEnd error: $e');
    }
  }

  /// Instant test notification for user verification
  Future<void> sendTestNotification({String? doctorName}) async {
    if (!_initialized) await init();
    try {
      final doc = (doctorName != null && doctorName.trim().isNotEmpty)
          ? doctorName.trim()
          : 'Doctor';

      await _plugin.show(
        idTestNotification,
        'Modulix Notifications Active!',
        'Hello $doc! Study reminders, streak alerts, and focus timer notifications are all ready.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            channelFocusTimer,
            'Focus Timer & Breaks',
            channelDescription:
                'High-priority alerts when focus sessions and breaks finish',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
    } catch (e) {
      debugPrint('[NotificationService] sendTestNotification error: $e');
    }
  }

  /// Cancel all scheduled reminders
  Future<void> cancelAll() async {
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('[NotificationService] cancelAll error: $e');
    }
  }

  /// Checks the curriculum activity carried in an AppState snapshot.
  static bool hasCurriculumActivityToday(AppState state) {
    final now = DateTime.now();
    final today = MetricsService.todayKey(state.dayStartHour, now);
    final edition = state.currentEdition;
    return (edition.dailyHistory[today] ?? 0) > 0 ||
        (ProgressActivity.datedCompletions(
                    edition.completedQBanks, state.dayStartHour,
                    now: now)[today] ??
                0) >
            0 ||
        (ProgressActivity.datedCompletions(
                    edition.completedNotes, state.dayStartHour,
                    now: now)[today] ??
                0) >
            0;
  }

  @visibleForTesting
  Future<ProgressActivity> loadProgressActivity(AppState state) async {
    final db = await DatabaseService.instance.database;
    final taskRows = await db.query('task_items');
    final logs = await DatabaseService.instance.getAllTimeLogs();
    final now = DateTime.now();
    final edition = state.currentEdition;
    return ProgressActivity.fromRecords(
      videoHistory: edition.dailyHistory,
      qbanks: ProgressActivity.datedCompletions(
          edition.completedQBanks, state.dayStartHour,
          now: now),
      notes: ProgressActivity.datedCompletions(
          edition.completedNotes, state.dayStartHour,
          now: now),
      logs: logs,
      tasks: taskRows.map(TaskItem.fromMap).toList(),
      dayStartHour: state.dayStartHour,
      now: now,
    );
  }

  Future<void> _safeCancel(int id) async {
    try {
      await _plugin.cancel(id);
    } catch (e) {
      debugPrint('[NotificationService] Cancel error for $id: $e');
    }
  }

  /// Synchronize all scheduled reminders based on user AppState.
  /// Features Smart Streak Suppression: if progress is logged today, streak warnings are cancelled.
  Future<void> syncAllReminders(AppState state) async {
    _pendingReminderState = state;
    return _reminderSync ??= _drainReminderUpdates();
  }

  Future<void> _drainReminderUpdates() async {
    try {
      while (_pendingReminderState != null) {
        final state = _pendingReminderState!;
        _pendingReminderState = null;
        await _syncAllReminders(state);
      }
    } finally {
      _reminderSync = null;
    }
  }

  Future<void> _syncAllReminders(AppState state) async {
    if (!_initialized) await init();

    // 1. Daily Study Reminder (Fixed 08:30 AM morning kickoff)
    if (state.dailyReminderEnabled) {
      final parts = state.studyReminderTime.split(':');
      final hour = int.tryParse(parts.first) ?? 8;
      final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 30) : 30;
      await scheduleDailyStudyReminder(
        time: TimeOfDay(hour: hour, minute: minute),
        doctorName: state.doctorName,
        subjectName: '',
      );
    } else {
      await _safeCancel(idStudyReminder);
    }

    // 2. Streak alerts use the same dated study activity as Progress.
    if (state.streakReminderEnabled) {
      ProgressActivity? activity;
      try {
        activity = await loadProgressActivity(state);
      } catch (error) {
        debugPrint('[NotificationService] Streak activity unavailable: $error');
      }
      // Keep existing reminders on storage errors rather than treating an
      // unavailable history as a day with no study.
      if (activity != null) {
        final today = MetricsService.todayKey(state.dayStartHour);
        final studied = (activity.streakDays[today] ?? 0) > 0;
        final parts = state.streakReminderTime.split(':');
        final hour = int.tryParse(parts.first) ?? 20;
        final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 30) : 30;
        await scheduleStreakReminder(
          time: TimeOfDay(hour: hour, minute: minute),
          dayStartHour: state.dayStartHour,
          studiedToday: studied,
        );
      }
    } else {
      await _safeCancel(idStreakReminder);
      for (var i = 0; i < streakReminderHorizon; i++) {
        await _safeCancel(idStreakReminderFirst + i);
      }
    }

    // Cancel legacy module tasks briefing
    await _safeCancel(idModuleTasksBriefing);
  }
}
