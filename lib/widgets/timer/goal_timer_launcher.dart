import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/study_goal.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/study_goals_provider.dart';
import '../feedback/modulix_toast.dart';

/// Centralized launcher for Study Goal and 1-tap Solo Study focus sessions.
class GoalTimerLauncher {
  const GoalTimerLauncher._();

  static void launchGoal(
    BuildContext context,
    WidgetRef ref,
    StudyGoal goal, {
    bool startImmediately = true,
  }) {
    final timer = ref.read(focusTimerProvider);
    if (timer.sessionActive || timer.isRunning || timer.isAutoBreak) {
      if (timer.boundGoalId != goal.id) {
        ModulixToast.showInfo(
          context,
          message: 'Finish your current focus session first.',
        );
      }
      context.push('/timer');
      return;
    }
    HapticFeedback.mediumImpact();
    ref.read(focusTimerProvider.notifier).startGoalFocus(
          goal,
          startImmediately: startImmediately,
        );
    context.push('/timer');
  }

  static void launchSolo(
    BuildContext context,
    WidgetRef ref, {
    String? subjectId,
    String? subjectName,
    String? note,
    TimerMode mode = TimerMode.countUp,
    int? presetMins,
    bool startImmediately = true,
  }) {
    final timer = ref.read(focusTimerProvider);
    if (timer.sessionActive || timer.isRunning || timer.isAutoBreak) {
      context.push('/timer');
      return;
    }
    HapticFeedback.mediumImpact();
    final mins = presetMins ?? 25;
    ref.read(recentSoloPresetsProvider.notifier).record(
          RecentSoloPreset(
            subjectId: subjectId,
            subjectName: subjectName,
            mode: mode == TimerMode.countUp ? 'countUp' : 'pomodoro',
            presetMins: mins,
          ),
        );
    ref.read(focusTimerProvider.notifier).startSoloStudy(
          subjectId: subjectId,
          subjectName: subjectName,
          note: note,
          mode: mode,
          presetMins: presetMins,
          startImmediately: startImmediately,
        );
    context.push('/timer');
  }
}
