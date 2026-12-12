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
    final isAlreadyBound = timerState.boundTaskId == task.id;

    if (isAlreadyBound && (timerState.isRunning || timerState.isAutoBreak)) {
      // Already running on this specific task: smoothly navigate to timer screen
      HapticFeedback.lightImpact();
      context.push('/timer');
      return;
    }

    if (timerState.isRunning || timerState.isAutoBreak) {
      // Conflict: An active timer is already ticking on another target
      final activeTarget = timerState.topicTitle.isNotEmpty
          ? timerState.topicTitle
          : (timerState.subjectName.isNotEmpty
              ? timerState.subjectName
              : 'Active Study');

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Switch Focus Target?'),
          content: Text(
            'A focus session is currently in progress for "$activeTarget".\n\n'
            'Do you want to stop that session and start focusing on "${task.title}"?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Keep Current'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.of(ctx).pop();
                ref.read(focusTimerProvider.notifier).startTaskItemFocus(task);
                context.push('/timer');
                ModulixToast.showInfo(
                  context,
                  message: 'Focus session switched · ${task.title}',
                  icon: Icons.play_arrow_rounded,
                );
              },
              child: const Text('Switch Focus'),
            ),
          ],
        ),
      );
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
