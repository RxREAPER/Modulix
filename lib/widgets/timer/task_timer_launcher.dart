import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/task_item.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../feedback/modulix_toast.dart';

/// Centralized launcher for task-bound focus timer sessions.
/// Guards against accidental session overwrite when a study timer is actively ticking.
class TaskTimerLauncher {
  const TaskTimerLauncher._();

  static void prepare(BuildContext context, WidgetRef ref, TaskItem task) {
    final timer = ref.read(focusTimerProvider);
    if (timer.sessionActive || timer.isRunning || timer.isAutoBreak) {
      if (timer.boundTaskId != task.id) {
        ModulixToast.showInfo(context,
            message: 'Finish your current focus session first.');
      }
      context.push('/timer');
      return;
    }
    final projectId = task.projectId;
    final project = projectId == null
        ? null
        : ref.read(tasksHubProvider).valueOrNull?.projectById(projectId);
    ref.read(focusTimerProvider.notifier).startTaskItemFocus(
          task,
          startImmediately: false,
          projectName: project?.displayName,
        );
    context.push('/timer');
  }

  static void launch(BuildContext context, WidgetRef ref, TaskItem task) {
    final timerState = ref.read(focusTimerProvider);
    if (timerState.sessionActive ||
        timerState.isRunning ||
        timerState.isAutoBreak) {
      if (timerState.boundTaskId != task.id) {
        ModulixToast.showInfo(context,
            message: 'Finish your current focus session first.');
      }
      context.push('/timer');
      return;
    }

    // Standard launch: no active conflict
    HapticFeedback.mediumImpact();
    ref.read(focusTimerProvider.notifier).startTaskItemFocus(task);
    context.push('/timer');
    ModulixToast.showInfo(
      context,
      message: 'Focus session initialized · ${task.title}',
      icon: Icons.play_arrow_rounded,
    );
  }
}
