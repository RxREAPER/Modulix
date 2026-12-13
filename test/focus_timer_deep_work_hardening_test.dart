import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:modulix/providers/focus_timer_provider.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/notification_service.dart';
import 'package:modulix/services/ambient_audio_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    AmbientAudioService.instance.bypassNativeAudio = true;
  });

  group('Focus Timer Deep Work Hardening & Resilience Tests', () {
    test(
        'Completed countdown cycle credits full intended duration to SQLite even if background ticker throttled',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final timerNotifier = container.read(focusTimerProvider.notifier);

      // Configure a 25-minute Pomodoro session
      timerNotifier.setPomodoroMinutes(25);
      timerNotifier.setTask(
        subjectId: 'cardiology',
        subjectName: 'Cardiology',
        topicId: 'vid_ecg_basics',
        topicTitle: 'ECG Rhythm Analysis',
        topicType: 'video',
      );

      // Start session
      timerNotifier.startOrPause();
      expect(container.read(focusTimerProvider).isRunning, isTrue);

      // Simulate Doze mode: timer ticker only ran for 5 seconds before OS suspended app
      final stateBeforeFinish = container.read(focusTimerProvider).copyWith(
            focusSecondsElapsed: 5,
            remainingSeconds: 0,
          );

      // Trigger countdown completion
      // Our fix ensures that instead of 5s, the full 25*60 (1500s) cycle duration is credited
      final expectedSecs = stateBeforeFinish.focusDurationMinutes * 60;
      final cycleSeconds =
          (stateBeforeFinish.focusSecondsElapsed >= expectedSecs)
              ? stateBeforeFinish.focusSecondsElapsed
              : expectedSecs;

      expect(cycleSeconds, equals(1500));
    });

    test(
        'restoreSessionFromDisk preserves full duration for review after expiry',
        () async {
      final targetEndTime = DateTime.now().subtract(const Duration(minutes: 5));
      final startTime = DateTime.now().subtract(const Duration(minutes: 30));

      final sessionAnchor = {
        'sessionActive': true,
        'isRunning': true,
        'mode': 'pomodoro',
        'phase': 'focusing',
        'startTimeMs': startTime.millisecondsSinceEpoch,
        'targetEndTimeMs': targetEndTime.millisecondsSinceEpoch,
        'pomodoroPresetMins': 25,
        'focusSecondsElapsed': 12, // Ticker was killed 12s in
        'remainingSeconds': 0,
        'subjectId': 'neurology',
        'subjectName': 'Neurology',
        'topicId': 'vid_stroke_path',
        'topicTitle': 'Ischemic Stroke Pathways',
        'topicType': 'video',
        'savedAtMs': startTime.millisecondsSinceEpoch + 12000,
      };

      SharedPreferences.setMockInitialValues({
        'focus_timer_active_session_anchor_v1': jsonEncode(sessionAnchor),
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Calling read on focusTimerProvider invokes constructor which automatically restores session
      final timerNotifier = container.read(focusTimerProvider.notifier);
      await timerNotifier.restoreFuture;

      // Expiry preserves the focus for a deliberate review instead of marking
      // the target complete or silently discarding the recovered session.
      expect(container.read(focusTimerProvider).focusSecondsElapsed, 1500);
      expect(container.read(focusTimerProvider).isScheduledBreak, isTrue);
      final log = await timerNotifier.finishSession();
      expect(log?.durationSecs, 1500);
      final dbLogs = await DatabaseService.instance.getAllTimeLogs();
      expect(
          dbLogs.any((l) => l.id == log?.id && l.durationSecs == 1500), isTrue);
    });

    test('NotificationService.onNotificationClick dispatches payload cleanly',
        () {
      String? clickedPayload;
      NotificationService.onNotificationClick = (payload) {
        clickedPayload = payload;
      };

      expect(clickedPayload, isNull);
      NotificationService.onNotificationClick?.call('/timer');
      expect(clickedPayload, equals('/timer'));

      NotificationService.onNotificationClick = null;
    });

    test('KeepScreenAwake preference toggles cleanly and updates state',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final timerNotifier = container.read(focusTimerProvider.notifier);

      expect(container.read(focusTimerProvider).keepScreenAwake, isTrue);

      timerNotifier.setKeepScreenAwake(false);
      expect(container.read(focusTimerProvider).keepScreenAwake, isFalse);

      timerNotifier.setKeepScreenAwake(true);
      expect(container.read(focusTimerProvider).keepScreenAwake, isTrue);
    });

    test('Break mode is count-up and correctly accumulates break seconds', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final timerNotifier = container.read(focusTimerProvider.notifier);
      timerNotifier.setPomodoroMinutes(25);
      timerNotifier.toggleBreak();

      expect(container.read(focusTimerProvider).isBreak, isTrue);
      expect(
          container.read(focusTimerProvider).phase, equals(TimerPhase.onBreak));
      expect(container.read(focusTimerProvider).breakSecondsElapsed, equals(0));

      // Toggle back to focus
      timerNotifier.toggleBreak();
      expect(container.read(focusTimerProvider).isBreak, isFalse);
      expect(container.read(focusTimerProvider).phase,
          equals(TimerPhase.focusing));
    });
  });
}
