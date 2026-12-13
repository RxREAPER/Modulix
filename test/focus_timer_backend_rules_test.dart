import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:modulix/models/timer_theme.dart';
import 'package:modulix/models/daily_desk_task.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/providers/focus_timer_provider.dart';
import 'package:modulix/providers/daily_tasks_provider.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:modulix/services/database_service.dart';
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
    await DatabaseService.instance.clearAllTimeLogs();
  });

  group('Focus Timer Pillar 1: Finite State Machine & Boundary Clamping', () {
    test('Focus preset steppers clamp correctly within [1, 300] minutes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);

      notifier.setPomodoroMinutes(25);
      expect(container.read(focusTimerProvider).pomodoroPresetMins, equals(25));
      expect(container.read(focusTimerProvider).remainingSeconds, equals(1500));

      // Lower boundary clamp
      notifier.setPomodoroMinutes(-10);
      expect(container.read(focusTimerProvider).pomodoroPresetMins, equals(1));
      expect(container.read(focusTimerProvider).remainingSeconds, equals(60));

      // Upper boundary clamp
      notifier.setPomodoroMinutes(500);
      expect(container.read(focusTimerProvider).pomodoroPresetMins, equals(300));
      expect(container.read(focusTimerProvider).remainingSeconds, equals(18000));

      // Delta adjustment
      notifier.setPomodoroMinutes(50);
      notifier.adjustPomodoroMinutes(5);
      expect(container.read(focusTimerProvider).pomodoroPresetMins, equals(55));
      notifier.adjustPomodoroMinutes(-100);
      expect(container.read(focusTimerProvider).pomodoroPresetMins, equals(1));
    });

    test('Short break steppers clamp correctly within [1, 60] minutes', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);

      notifier.setPomodoroBreakMinutes(5);
      expect(container.read(focusTimerProvider).pomodoroBreakMins, equals(5));

      notifier.setPomodoroBreakMinutes(-5);
      expect(container.read(focusTimerProvider).pomodoroBreakMins, equals(1));

      notifier.setPomodoroBreakMinutes(100);
      expect(container.read(focusTimerProvider).pomodoroBreakMins, equals(60));

      notifier.adjustPomodoroBreakMinutes(-10);
      expect(container.read(focusTimerProvider).pomodoroBreakMins, equals(50));
    });

    test('Pomodoro cycle count clamps within [1, 12] cycles', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);

      notifier.setPomodoroTotalCycles(4);
      expect(container.read(focusTimerProvider).pomodoroTotalCycles, equals(4));

      notifier.setPomodoroTotalCycles(0);
      expect(container.read(focusTimerProvider).pomodoroTotalCycles, equals(1));

      notifier.setPomodoroTotalCycles(20);
      expect(container.read(focusTimerProvider).pomodoroTotalCycles, equals(12));

      notifier.adjustPomodoroTotalCycles(-2);
      expect(container.read(focusTimerProvider).pomodoroTotalCycles, equals(10));
    });

    test('Long break duration and interval clamp within [1, 60] and [1, 12]', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);

      notifier.setPomodoroLongBreakMinutes(15);
      expect(container.read(focusTimerProvider).pomodoroLongBreakMins, equals(15));
      notifier.setPomodoroLongBreakMinutes(-5);
      expect(container.read(focusTimerProvider).pomodoroLongBreakMins, equals(1));
      notifier.setPomodoroLongBreakMinutes(90);
      expect(container.read(focusTimerProvider).pomodoroLongBreakMins, equals(60));

      notifier.setPomodoroLongBreakInterval(4);
      expect(container.read(focusTimerProvider).pomodoroLongBreakInterval, equals(4));
      notifier.setPomodoroLongBreakInterval(0);
      expect(container.read(focusTimerProvider).pomodoroLongBreakInterval, equals(1));
      notifier.setPomodoroLongBreakInterval(15);
      expect(container.read(focusTimerProvider).pomodoroLongBreakInterval, equals(12));
    });

    test('Module preset clamps within [1, 300] and initializes remainingSeconds', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);

      notifier.setModulePreset(15);
      expect(container.read(focusTimerProvider).modulePresetMins, equals(15));
      expect(container.read(focusTimerProvider).remainingSeconds, equals(900));

      notifier.setModulePreset(0);
      expect(container.read(focusTimerProvider).modulePresetMins, equals(1));
      expect(container.read(focusTimerProvider).remainingSeconds, equals(60));
    });

    test('Mode changes recompute remainingSeconds accurately', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);
      notifier.setPomodoroMinutes(30);

      // Pomodoro countdown: 30 * 60 = 1800s
      notifier.changeMode(TimerMode.pomodoro);
      expect(container.read(focusTimerProvider).remainingSeconds, equals(1800));

      // Count-up: 0s
      notifier.changeMode(TimerMode.countUp);
      expect(container.read(focusTimerProvider).remainingSeconds, equals(0));

      // Module-linked countdown: modulePresetMins * 60
      notifier.setModulePreset(20);
      notifier.changeMode(TimerMode.moduleLinked);
      expect(container.read(focusTimerProvider).remainingSeconds, equals(1200));
    });

    test('Universal count-up break preserves focus remaining seconds', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);
      notifier.setPomodoroMinutes(25);

      // Simulate partial focus session (e.g., 1000s left of 1500s)
      notifier.state = notifier.state.copyWith(
        phase: TimerPhase.focusing,
        remainingSeconds: 1000,
        focusSecondsElapsed: 500,
        hasTarget: true,
      );

      // Toggle break
      notifier.toggleBreak();
      final breakState = container.read(focusTimerProvider);
      expect(breakState.phase, equals(TimerPhase.onBreak));
      expect(breakState.isBreak, isTrue);
      expect(breakState.breakSecondsElapsed, equals(0));
      // Focus remaining seconds preserved
      expect(breakState.remainingSeconds, equals(1000));

      // Toggle back to focus
      notifier.toggleBreak();
      final focusState = container.read(focusTimerProvider);
      expect(focusState.phase, equals(TimerPhase.focusing));
      expect(focusState.isBreak, isFalse);
      expect(focusState.remainingSeconds, equals(1000));
      expect(focusState.focusSecondsElapsed, equals(500));
    });

    test('Pomodoro cycle stepping and reset behavior', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);
      notifier.setPomodoroTotalCycles(3);

      expect(container.read(focusTimerProvider).pomodoroCurrentCycle, equals(1));
      notifier.nextPomodoroCycle();
      expect(container.read(focusTimerProvider).pomodoroCurrentCycle, equals(2));
      notifier.nextPomodoroCycle();
      expect(container.read(focusTimerProvider).pomodoroCurrentCycle, equals(3));
      // Wraps around to 1
      notifier.nextPomodoroCycle();
      expect(container.read(focusTimerProvider).pomodoroCurrentCycle, equals(1));

      // Long break detection formula
      notifier.state = notifier.state.copyWith(
        pomodoroCompletedCycles: 3,
        pomodoroLongBreakInterval: 4,
      );
      final nextCompleted = container.read(focusTimerProvider).pomodoroCompletedCycles + 1; // 4
      final isLong = (nextCompleted % container.read(focusTimerProvider).pomodoroLongBreakInterval == 0);
      expect(isLong, isTrue);

      // Reset cycles
      notifier.resetPomodoroCycles();
      expect(container.read(focusTimerProvider).pomodoroCompletedCycles, equals(0));
      expect(container.read(focusTimerProvider).pomodoroCurrentCycle, equals(1));
      expect(container.read(focusTimerProvider).isLongBreak, isFalse);
    });
  });

  group('Focus Timer Pillar 2: Task Binding & Interlinking Synapse', () {
    test('startTaskFocus binds DailyDeskTask and initializes state', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);
      const task = DailyDeskTask(
        id: 'desk_task_anat_1',
        title: 'Brachial Plexus Review',
        subject: MedicalSubject.anatomy,
        category: TaskCategory.video,
        estimatedMinutes: 35,
      );

      notifier.startTaskFocus(task);
      final state = container.read(focusTimerProvider);

      expect(state.boundTaskId, equals('desk_task_anat_1'));
      expect(state.isTaskBound, isTrue);
      expect(state.hasTarget, isTrue);
      expect(state.subjectId, equals('anat'));
      expect(state.subjectName, equals('Anatomy'));
      expect(state.topicTitle, equals('Brachial Plexus Review'));
      expect(state.pomodoroPresetMins, equals(35));
      expect(state.remainingSeconds, equals(35 * 60));
      expect(state.sessionActive, isTrue);
      expect(state.isRunning, isTrue);
    });

    test('startTaskItemFocus binds TasksHub TaskItem and initializes state', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);
      final item = TaskItem(
        id: 'task_hub_path_1',
        title: 'Cellular Adaptations High-Yield',
        note: 'Pathology',
        moduleId: 'vid_path_101',
        estimatedMinutes: 20,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      notifier.startTaskItemFocus(item,
          startImmediately: false, projectName: 'Pathology revision');
      final prepared = container.read(focusTimerProvider);
      expect(prepared.boundTaskId, item.id);
      expect(prepared.subjectName, 'Pathology revision');
      expect(prepared.sessionActive, isFalse);
      expect(prepared.isRunning, isFalse);

      notifier.startTaskItemFocus(item);
      final state = container.read(focusTimerProvider);

      expect(state.boundTaskId, equals('task_hub_path_1'));
      expect(state.isTaskBound, isTrue);
      expect(state.hasTarget, isTrue);
      expect(state.topicId, equals('vid_path_101'));
      expect(state.topicTitle, equals('Cellular Adaptations High-Yield'));
      expect(state.topicType, equals('video'));
      expect(state.pomodoroPresetMins, equals(20));
      expect(state.remainingSeconds, equals(20 * 60));
    });

    test('unbindTask reverts to General Focus while preserving session structure', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);
      notifier.startTaskFocus(const DailyDeskTask(
        id: 'desk_task_1',
        title: 'Cardiology ECG',
        subject: MedicalSubject.medicine,
      ));

      expect(container.read(focusTimerProvider).isTaskBound, isTrue);

      notifier.unbindTask();
      final state = container.read(focusTimerProvider);

      expect(state.boundTaskId, isNull);
      expect(state.isTaskBound, isFalse);
      expect(state.hasTarget, isFalse);
      expect(state.subjectId, equals('general'));
      expect(state.subjectName, equals('General Focus'));
      expect(state.topicTitle, equals('General Focus Session'));
    });

    test('Explicit task completion on finishSession is idempotent', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final deskNotifier = container.read(dailyTasksProvider.notifier);
      const taskItem = DailyDeskTask(
        id: 'task_auto_comp_1',
        title: 'Pharmacokinetics Notes',
        subject: MedicalSubject.pharmacology,
      );

      deskNotifier.setTasks([taskItem]);
      expect(container.read(dailyTasksProvider).completedIds.contains('task_auto_comp_1'), isFalse);

      final timerNotifier = container.read(focusTimerProvider.notifier);
      timerNotifier.startTaskFocus(taskItem);
      timerNotifier.state = timerNotifier.state.copyWith(focusSecondsElapsed: 300);

      // Finish session
      await timerNotifier.finishSession(outcome: SessionOutcome.completed);

      // Task is completed in dailyTasksProvider
      expect(container.read(dailyTasksProvider).completedIds.contains('task_auto_comp_1'), isTrue);

      // Running finishSession again on completed task does not toggle it off
      timerNotifier.startTaskFocus(taskItem);
      timerNotifier.state = timerNotifier.state.copyWith(focusSecondsElapsed: 120);
      await timerNotifier.finishSession(outcome: SessionOutcome.completed);

      expect(container.read(dailyTasksProvider).completedIds.contains('task_auto_comp_1'), isTrue);
    });
  });

  group('Focus Timer Pillar 3: Multi-Track Ambient Audio Mixer', () {
    test('AmbientSoundOption catalog is well-formed with valid categories', () {
      expect(kAmbientSounds.length, equals(10));
      final ids = <String>{};
      for (final sound in kAmbientSounds) {
        expect(ids.contains(sound.id), isFalse, reason: 'Duplicate ID: ${sound.id}');
        ids.add(sound.id);
        expect(sound.label.isNotEmpty, isTrue);
        expect(sound.assetFileName.endsWith('.mp3'), isTrue);
        expect(sound.category, isIn([AmbientCategory.weather, AmbientCategory.nature, AmbientCategory.focus]));
      }
    });

    test('Ambient presets map valid track IDs with volumes within [0.0, 1.0]', () {
      expect(kAmbientPresets.length, equals(4));
      final allSoundIds = kAmbientSounds.map((s) => s.id).toSet();

      for (final preset in kAmbientPresets) {
        expect(preset.name.isNotEmpty, isTrue);
        expect(preset.trackVolumes.isNotEmpty, isTrue);
        for (final entry in preset.trackVolumes.entries) {
          expect(allSoundIds.contains(entry.key), isTrue, reason: 'Invalid sound ID in preset: ${entry.key}');
          expect(entry.value, greaterThanOrEqualTo(0.0));
          expect(entry.value, lessThanOrEqualTo(1.0));
        }
      }
    });

    test('AmbientAudioService backward-compatibility activeId getter', () {
      final service = AmbientAudioService.instance;
      expect(service.activeId, equals('none'));
    });
  });

  group('Focus Timer Pillar 4: Display & Waveform Telemetry', () {
    test('Regular timer retains focus value throughout a break', () {
      final countdown = FocusTimerState(theme: kTimerThemes.first, hasTarget: true,
          remainingSeconds: 900, focusSecondsElapsed: 600, breakSecondsElapsed: 42,
          phase: TimerPhase.onBreak);
      expect(countdown.regularDisplaySeconds, 900);
      final countUp = countdown.copyWith(mode: TimerMode.countUp);
      expect(countUp.regularDisplaySeconds, 600);
      expect(countUp.copyWith(breakSecondsElapsed: 200).regularDisplaySeconds, 600);
    });

    test('Theme catalog has valid colors and luminance classifications', () {
      expect(kTimerThemes.length, greaterThanOrEqualTo(6));
      expect(kTimerThemes.map((theme) => theme.id), isNot(contains('studio_light')));
      for (final theme in kTimerThemes) {
        expect(theme.id.isNotEmpty, isTrue);
        expect(theme.name.isNotEmpty, isTrue);
        expect(theme.paletteColors.length, greaterThanOrEqualTo(4));
        if (theme.id == 'forest_petals') {
          expect(theme.isLight, isFalse);
          expect(theme.hasVideo, isTrue);
        }
      }
    });

    test('Full time formatter produces exact HH:MM:SS format', () {
      String fmtFull(int secs) {
        final h = secs ~/ 3600;
        final m = (secs % 3600) ~/ 60;
        final s = secs % 60;
        return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
      }

      expect(fmtFull(0), equals('00:00:00'));
      expect(fmtFull(59), equals('00:00:59'));
      expect(fmtFull(60), equals('00:01:00'));
      expect(fmtFull(1500), equals('00:25:00'));
      expect(fmtFull(3600), equals('01:00:00'));
      expect(fmtFull(3665), equals('01:01:05'));
    });
  });

  group('Focus Timer Pillar 5: Zen Bedside Flip Clock Layout Logic', () {
    test('Dynamic flip digits split MM:SS vs HH:MM with corner seconds', () {
      Map<String, dynamic> computeFlipDigits(int effectiveSeconds) {
        final bool hasHours = effectiveSeconds >= 3600;
        final int card1Value;
        final int card2Value;
        final String? cornerSeconds;

        if (hasHours) {
          final h = effectiveSeconds ~/ 3600;
          final m = (effectiveSeconds % 3600) ~/ 60;
          final s = effectiveSeconds % 60;
          card1Value = h;
          card2Value = m;
          cornerSeconds = s.toString().padLeft(2, '0');
        } else {
          final m = effectiveSeconds ~/ 60;
          final s = effectiveSeconds % 60;
          card1Value = m;
          card2Value = s;
          cornerSeconds = null;
        }

        return {
          'card1': card1Value.toString().padLeft(2, '0'),
          'card2': card2Value.toString().padLeft(2, '0'),
          'corner': cornerSeconds,
        };
      }

      // Under 1 hour: 25 minutes
      final d25 = computeFlipDigits(25 * 60 + 14);
      expect(d25['card1'], equals('25'));
      expect(d25['card2'], equals('14'));
      expect(d25['corner'], isNull);

      // Under 1 hour: 59m 59s
      final d59 = computeFlipDigits(3599);
      expect(d59['card1'], equals('59'));
      expect(d59['card2'], equals('59'));
      expect(d59['corner'], isNull);

      // Exactly 1 hour: 01:00 with :00 corner
      final d60 = computeFlipDigits(3600);
      expect(d60['card1'], equals('01'));
      expect(d60['card2'], equals('00'));
      expect(d60['corner'], equals('00'));

      // 2 hours 15 min 42 sec
      final d135 = computeFlipDigits(2 * 3600 + 15 * 60 + 42);
      expect(d135['card1'], equals('02'));
      expect(d135['card2'], equals('15'));
      expect(d135['corner'], equals('42'));
    });
  });

  group('Focus Timer Pillar 6: Mini-Timer Overlay & Display Consistency', () {
    test('MiniTimerOverlay displays breakSecondsElapsed during break regardless of mode', () {
      int computeMiniDisplaySecs({
        required bool isBreak,
        required TimerMode mode,
        required int focusSecondsElapsed,
        required int breakSecondsElapsed,
        required int remainingSeconds,
      }) {
        return isBreak
            ? breakSecondsElapsed
            : (mode == TimerMode.countUp
                ? focusSecondsElapsed
                : remainingSeconds);
      }

      // 1. Break in Pomodoro mode
      expect(
        computeMiniDisplaySecs(
          isBreak: true,
          mode: TimerMode.pomodoro,
          focusSecondsElapsed: 1200,
          breakSecondsElapsed: 85,
          remainingSeconds: 300,
        ),
        equals(85), // correctly shows break seconds, NOT preserved remaining 300s!
      );

      // 2. Break in Count-Up mode
      expect(
        computeMiniDisplaySecs(
          isBreak: true,
          mode: TimerMode.countUp,
          focusSecondsElapsed: 2400,
          breakSecondsElapsed: 120,
          remainingSeconds: 0,
        ),
        equals(120),
      );

      // 3. Focusing in Pomodoro mode
      expect(
        computeMiniDisplaySecs(
          isBreak: false,
          mode: TimerMode.pomodoro,
          focusSecondsElapsed: 300,
          breakSecondsElapsed: 0,
          remainingSeconds: 1200,
        ),
        equals(1200),
      );

      // 4. Focusing in Count-Up mode
      expect(
        computeMiniDisplaySecs(
          isBreak: false,
          mode: TimerMode.countUp,
          focusSecondsElapsed: 450,
          breakSecondsElapsed: 0,
          remainingSeconds: 0,
        ),
        equals(450),
      );
    });

    test('KeepScreenAwake persists and updates state', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);
      expect(container.read(focusTimerProvider).keepScreenAwake, isTrue);

      notifier.setKeepScreenAwake(false);
      expect(container.read(focusTimerProvider).keepScreenAwake, isFalse);

      notifier.setKeepScreenAwake(true);
      expect(container.read(focusTimerProvider).keepScreenAwake, isTrue);
    });
  });

  group('Focus Timer Pillar 7: Session Completion & SQLite Logging', () {
    test('0-second focus session cannot be recorded and returns null', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);
      notifier.setPomodoroMinutes(25);
      expect(container.read(focusTimerProvider).focusSecondsElapsed, equals(0));

      final log = await notifier.finishSession();
      expect(log, isNull);

      final dbLogs = await DatabaseService.instance.getAllTimeLogs();
      expect(dbLogs.isEmpty, isTrue);
    });

    test('Valid session inserts normalized TimeLog into SQLite', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);
      notifier.setTask(
        subjectId: 'microbiology',
        subjectName: 'Microbiology',
        topicId: 'vid_micro_bac',
        topicTitle: 'Gram Positive Cocci',
        chapterName: 'Bacteriology',
        topicType: 'video',
      );

      notifier.state = notifier.state.copyWith(
        focusSecondsElapsed: 1800,
        sessionActive: true,
      );

      final log = await notifier.finishSession();
      expect(log, isNotNull);
      expect(log!.subjectId, equals('microbiology'));
      expect(log.topicTitle, equals('Gram Positive Cocci'));
      expect(log.chapterName, equals('Bacteriology'));
      expect(log.durationSecs, equals(1800));

      // Verify in SQLite
      final dbLogs = await DatabaseService.instance.getAllTimeLogs();
      expect(dbLogs.any((l) => l.subjectId == 'microbiology' && l.durationSecs == 1800), isTrue);
    });

    test('resetSessionForSameTask resets timer but retains study target', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(focusTimerProvider.notifier);
      notifier.setTask(
        subjectId: 'biochemistry',
        subjectName: 'Biochemistry',
        topicId: 'vid_enzymes_1',
        topicTitle: 'Enzyme Kinetics',
        topicType: 'video',
        durationMins: 30,
      );

      notifier.state = notifier.state.copyWith(
        focusSecondsElapsed: 1800,
        breakSecondsElapsed: 300,
        sessionActive: true,
        isRunning: true,
      );

      notifier.resetSessionForSameTask();
      final state = container.read(focusTimerProvider);

      expect(state.isRunning, isFalse);
      expect(state.phase, equals(TimerPhase.idle));
      expect(state.sessionActive, isFalse);
      expect(state.focusSecondsElapsed, equals(0));
      expect(state.breakSecondsElapsed, equals(0));
      expect(state.remainingSeconds, equals(1800)); // 30m * 60
      expect(state.hasTarget, isTrue);
      expect(state.subjectId, equals('biochemistry'));
      expect(state.topicTitle, equals('Enzyme Kinetics'));
    });
  });
}
