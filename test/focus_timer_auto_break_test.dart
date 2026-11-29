import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/providers/focus_timer_provider.dart';
import 'package:modulix/services/ambient_audio_service.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

  for (final mode in TimerMode.values) {
    test('${mode.name}: pause counts break and resume preserves focus',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final timer = container.read(focusTimerProvider.notifier);
      await timer.restoreFuture;
      timer.changeMode(mode);
      timer.startOrPause();
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      timer.startOrPause();
      final paused = container.read(focusTimerProvider);
      expect(paused.isRunning, isFalse);
      expect(paused.isAutoBreak, isTrue);
      expect(paused.isBreak, isTrue);

      timer.didChangeAppLifecycleState(AppLifecycleState.paused);
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      timer.didChangeAppLifecycleState(AppLifecycleState.resumed);
      final rested = container.read(focusTimerProvider);
      expect(rested.breakSecondsElapsed, greaterThanOrEqualTo(1));
      expect(rested.focusSecondsElapsed, paused.focusSecondsElapsed);
      expect(rested.remainingSeconds, paused.remainingSeconds);

      timer.startOrPause();
      final resumed = container.read(focusTimerProvider);
      expect(resumed.isRunning, isTrue);
      expect(resumed.isAutoBreak, isFalse);
      expect(resumed.isBreak, isFalse);
      expect(resumed.remainingSeconds, paused.remainingSeconds);
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      final focused = container.read(focusTimerProvider);
      expect(focused.focusSecondsElapsed,
          greaterThan(resumed.focusSecondsElapsed));
      expect(focused.breakSecondsElapsed, resumed.breakSecondsElapsed);

      timer.startOrPause();
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      timer.toggleBreak(); // End Break is also a focus-resume action.
      expect(container.read(focusTimerProvider).breakSecondsElapsed,
          greaterThan(resumed.breakSecondsElapsed));
      expect(container.read(focusTimerProvider).isRunning, isTrue);
      timer.reset();
      expect(container.read(focusTimerProvider).isAutoBreak, isFalse);
    });
  }

  test('restart restores automatic break without crediting it as focus',
      () async {
    final lastTick = DateTime.now().subtract(const Duration(seconds: 37));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        'focus_timer_active_session_anchor_v1',
        jsonEncode({
          'sessionActive': true,
          'isRunning': false,
          'isAutoBreak': true,
          'phase': 'focusing',
          'mode': 'pomodoro',
          'focusSecondsElapsed': 123,
          'remainingSeconds': 777,
          'breakSecondsElapsed': 5,
          'lastTickWallTimeMs': lastTick.millisecondsSinceEpoch,
          'savedAtMs': lastTick.millisecondsSinceEpoch,
        }));
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final timer = container.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    final restored = container.read(focusTimerProvider);
    expect(restored.isAutoBreak, isTrue);
    expect(restored.breakSecondsElapsed, greaterThanOrEqualTo(42));
    expect(restored.focusSecondsElapsed, 123);
    expect(restored.remainingSeconds, 777);
    final log = await timer.finishSession();
    expect(log?.durationSecs, 123);
    expect(container.read(focusTimerProvider).isAutoBreak, isFalse);
    timer.reset();
  });
}
