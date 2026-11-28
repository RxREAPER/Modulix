import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/task_item.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/focus_timer_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../services/metrics_service.dart';
import '../../widgets/study_desk_clock.dart';
import '../../widgets/profile/profile_customization.dart';
import '../../widgets/animations/page_entrance.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/animations/filmic_metal_mesh_background.dart';
import '../../services/tour/app_tour_controller.dart';
import '../../widgets/errors/app_error_state_view.dart';
import '../../widgets/loading/app_shimmer.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/brand/modulix_logo.dart';
import '../../services/sync_service.dart';
import '../../widgets/timer/task_timer_launcher.dart';
import 'package:intl/intl.dart';
import '../../data/subjects_metadata.dart';
import '../../models/task_project.dart';
import '../../widgets/tasks/project_setup_catalogue_sheet.dart';
import '../../providers/quick_start_provider.dart';
import '../../widgets/tasks/tasks_quick_add_sheet.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final appStateAsync = ref.watch(appStateProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark || AppTheme.current.isDark;

    return appStateAsync.when(
      loading: () => const Scaffold(
        backgroundColor: Colors.transparent,
        body: FilmicMetalMeshBackground(
          child: SafeArea(child: DeskTasksSkeletonView()),
        ),
      ),
      error: (e, st) => Scaffold(
        backgroundColor: Colors.transparent,
        body: FilmicMetalMeshBackground(
          child: SafeArea(
            child: AppErrorStateView(
              error: e,
              stackTrace: st,
              onRetry: () => ref.refresh(appStateProvider),
            ),
          ),
        ),
      ),
      data: (state) {
        final doctorName = state.doctorName.isNotEmpty ? state.doctorName : 'Doctor';

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: FilmicMetalMeshBackground(
            child: SafeArea(
              bottom: false,
              child: RefreshIndicator(
                color: AppTheme.accentPrimary,
                backgroundColor: AppTheme.cardWhite,
                onRefresh: () async {
                  HapticFeedback.lightImpact();
                  await SyncService.instance.syncFull(ref, forceFull: true);
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: EdgeInsets.only(
                    top: 14,
                    bottom: MediaQuery.paddingOf(context).bottom + 100.0,
                  ),
                  child: PageEntrance(
                    staggerMs: 35,
                    durationMs: 220,
                    slideY: 12.0,
                    children: [
                      // ① Sleek Brand Bar (without sync tag)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Sleek brand mark inside smooth transparent container
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 46,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.06)
                                        : Colors.black.withValues(alpha: 0.035),
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.12)
                                          : Colors.black.withValues(alpha: 0.07),
                                      width: 0.6,
                                    ),
                                  ),
                                  child: const Center(
                                    child: ModulixLogo(
                                      size: 30,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Modulix',
                                  style: AppTheme.headingStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                    color: AppTheme.inkForeground,
                                  ),
                                ),
                              ],
                            ),
                            // Right profile avatar linking directly to /settings
                            ProfileAvatar(
                              size: 38,
                              colorId: state.avatarColorId,
                              iconId: state.avatarIconId,
                              doctorName: doctorName,
                              onTap: () => context.push('/settings'),
                            ),
                          ],
                        ),
                      ),

                      // Editorial Title: Focus, Dr. [Name] in EBGaramond Italic
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 4),
                        child: Text(
                          'Focus, ${_formatDoctorTitle(doctorName)}',
                          style: AppTheme.headingStyle(
                            fontSize: 29,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: -0.3,
                            height: 1.15,
                          ),
                        ),
                      ),

                      // ② Standout Unified Hero Clock Card (with generous breathing room for the gradient)
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: RepaintBoundary(child: StudyDeskClock(doctorName: doctorName)),
                      ),

                      // ③ Today Section
                      const Padding(
                        padding: EdgeInsets.fromLTRB(20, 24, 20, 0),
                        child: RepaintBoundary(child: HomeTasksCard()),
                      ),

                      // ④ Study Projects Section
                      const Padding(
                        padding: EdgeInsets.fromLTRB(20, 24, 20, 0),
                        child: RepaintBoundary(child: HomeProjectsCard()),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class HomeTasksCard extends ConsumerWidget {
  const HomeTasksCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final tasksState = ref.watch(tasksHubProvider).valueOrNull;
    final today = MetricsService.studyDayDate(tasksState?.dayStartHour ?? 5);
    final timerState = ref.watch(focusTimerProvider);
    final isDark = AppTheme.current.isDark;

    final todayTasks = tasksState?.todayTasks ?? const [];
    final completedTasks = tasksState?.todayCompletedTasks ?? const [];
    final allTasks = [...todayTasks, ...completedTasks];

    final totalCount = allTasks.length;
    final completedCount = completedTasks.length;
    final pendingCount = todayTasks.length;
    final isAllDone = totalCount > 0 && completedCount == totalCount;
    final quickStartState = ref.watch(quickStartProvider);
    final hasTutorial = !quickStartState.isDismissed && !quickStartState.isAllCompleted;

    String? tutorialTitle;
    String? tutorialSubtitle;
    VoidCallback? tutorialAction;
    VoidCallback? tutorialComplete;

    if (hasTutorial) {
      if (!quickStartState.hasSetTarget) {
        tutorialTitle = 'Add your first task';
        tutorialSubtitle = 'Getting started';
        tutorialAction = () {
          HapticFeedback.lightImpact();
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => TasksQuickAddSheet(initialDueDate: today),
          );
        };
        tutorialComplete = () {
          ref.read(quickStartProvider.notifier).completeNextPending();
          ModulixToast.show(context, title: 'Tutorial Target', message: 'Target task checked off');
        };
      } else if (!quickStartState.hasFocused) {
        tutorialTitle = 'Start your first focus session';
        tutorialSubtitle = 'Tutorial · Tap to open timer';
        tutorialAction = () {
          HapticFeedback.lightImpact();
          context.push('/timer');
        };
        tutorialComplete = () {
          ref.read(quickStartProvider.notifier).completeNextPending();
          ModulixToast.show(context, title: 'Tutorial Target', message: 'Focus task checked off');
        };
      } else if (!quickStartState.hasExploredCurriculum) {
        tutorialTitle = 'Explore the library';
        tutorialSubtitle = 'Browse subjects and topics';
        tutorialAction = () {
          HapticFeedback.lightImpact();
          ref.read(quickStartProvider.notifier).markCurriculumVisited();
          context.push('/curriculum');
        };
        tutorialComplete = () {
          ref.read(quickStartProvider.notifier).markCurriculumVisited();
          ModulixToast.show(context, title: 'Tutorial Target', message: 'Curriculum task checked off');
        };
      } else if (!quickStartState.hasPersonalizedClock) {
        tutorialTitle = 'Personalize your study clock';
        tutorialSubtitle = 'Tutorial · Tap to customize';
        tutorialAction = () {
          HapticFeedback.lightImpact();
          ref.read(quickStartProvider.notifier).markClockPersonalized();
          context.push('/settings');
        };
        tutorialComplete = () {
          ref.read(quickStartProvider.notifier).markClockPersonalized();
          ModulixToast.show(context, title: 'Tutorial Target', message: 'Personalization checked off');
        };
      }
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: TasksTheme.surface,
        borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05),
          width: 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.04),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Title, pending count, and View all button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Today',
                      style: AppTheme.headingStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.inkForeground,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      totalCount == 0
                          ? 'No tasks today'
                          : isAllDone
                              ? 'All done'
                              : '$pendingCount pending',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: isAllDone ? FontWeight.w700 : FontWeight.w600,
                        color: isAllDone
                            ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                            : AppTheme.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Add task',
                onPressed: () => TasksQuickAddSheet.show(context, initialDueDate: today),
                icon: const Icon(Icons.add_circle_outline_rounded),
                color: AppTheme.accentPrimary,
                visualDensity: VisualDensity.compact,
              ),
              ApplePressable(
                pressedScale: 0.92,
                onTap: () => context.push('/tasks'),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : AppTheme.parchmentSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : AppTheme.borderLight,
                      width: 0.75,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View all',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.inkForeground,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 9.5,
                        color: AppTheme.inkForeground,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Active Tasks List Area (with organic tutorial quest integrated as a temporary task)
          if (allTasks.isEmpty && !hasTutorial)
            ApplePressable(
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => TasksQuickAddSheet(initialDueDate: today),
              ),
              child: Container(
                key: TourTargetRegistry.keyFor(TourTargetId.todaysTasksTarget),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.04)
                      : Colors.black.withValues(alpha: 0.025),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.05),
                    width: 0.75,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_circle_outline_rounded,
                      size: 15,
                      color: isDark ? const Color(0xFF38BDF8) : AppTheme.accentPrimary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Add a task',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            if (hasTutorial && tutorialTitle != null)
              _buildTutorialTaskRow(
                context: context,
                ref: ref,
                title: tutorialTitle,
                subtitle: tutorialSubtitle ?? 'Tutorial Target',
                onTap: tutorialAction ?? () {},
                onComplete: tutorialComplete ?? () {},
                isDark: isDark,
              ),
            ...allTasks.take(hasTutorial ? 3 : 4).map((task) {
              final isFirst = !hasTutorial && task.id == allTasks.first.id;
              return _buildTaskRow(
                context: context,
                ref: ref,
                task: task,
                timerState: timerState,
                isDark: isDark,
                isFirst: isFirst,
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildTutorialTaskRow({
    required BuildContext context,
    required WidgetRef ref,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required VoidCallback onComplete,
    required bool isDark,
  }) {
    final accent = isDark ? const Color(0xFF38BDF8) : AppTheme.accentPrimary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ApplePressable(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF0F172A).withValues(alpha: 0.75)
                : Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: accent.withValues(alpha: isDark ? 0.45 : 0.35),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: isDark ? 0.16 : 0.08),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Check-off circle on left to mark tutorial quest complete
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  onComplete();
                },
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: accent.withValues(alpha: 0.60),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Title and tutorial hint
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.inkForeground,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 11,
                          color: accent,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: accent,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Action button on right
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.10),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTaskRow({
    required BuildContext context,
    required WidgetRef ref,
    required TaskItem task,
    required FocusTimerState timerState,
    required bool isDark,
    required bool isFirst,
  }) {
    final isDone = task.isCompleted;
    final isFocusActive = timerState.isRunning && timerState.boundTaskId == task.id;

    final rowContent = Container(
      decoration: BoxDecoration(
        color: isDark
            ? (isDone
                ? const Color(0xFF0F172A).withValues(alpha: 0.35)
                : const Color(0xFF0F172A).withValues(alpha: 0.65))
            : (isDone
                ? const Color(0xFFF1F5F9).withValues(alpha: 0.70)
                : Colors.white),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: isDark
              ? (isDone ? Colors.white.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.12))
              : (isDone ? Colors.black.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.08)),
          width: 0.75,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.03),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Check-off circle on left with emerald animation
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              final willBeDone = !isDone;
              ref.read(tasksHubProvider.notifier).toggleTaskComplete(task.id);
              if (willBeDone) {
                ModulixToast.showUndo(
                  context,
                  message: 'Completed "${task.title}"',
                  onUndo: () {
                    ref.read(tasksHubProvider.notifier).toggleTaskComplete(task.id);
                  },
                );
              }
            },
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? const Color(0xFF10B981) : Colors.transparent,
                  border: Border.all(
                    color: isDone
                        ? const Color(0xFF10B981)
                        : (isDark
                            ? Colors.white.withValues(alpha: 0.35)
                            : const Color(0xFF94A3B8)),
                    width: 1.5,
                  ),
                ),
                child: isDone
                    ? const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Task title & estimate
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => TasksQuickAddSheet.show(context, task: task),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  task.title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isDone ? FontWeight.w400 : FontWeight.w600,
                    color: isDone
                        ? (isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8))
                        : AppTheme.inkForeground,
                    decoration: isDone ? TextDecoration.lineThrough : null,
                    decorationColor: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                    height: 1.25,
                  ),
                ),
                if (task.estimatedMinutes != null && task.estimatedMinutes! > 0) ...[
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 11,
                        color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${task.estimatedMinutes}m',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Play launcher button on right
          ApplePressable(
            onTap: () => TaskTimerLauncher.launch(context, ref, task),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: isFocusActive
                    ? (isDark ? const Color(0xFF0369A1) : const Color(0xFF0284C7))
                    : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05)),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.play_arrow_rounded,
                size: 18,
                color: isFocusActive ? Colors.white : AppTheme.inkForeground,
              ),
            ),
          ),
        ],
      ),
    );

    final dismissibleRow = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: ValueKey('home_task_dismiss_${task.id}'),
        direction: DismissDirection.endToStart,
        onDismissed: (_) {
          HapticFeedback.lightImpact();
          final taskToDelete = task;
          ref.read(tasksHubProvider.notifier).deleteTask(task.id);
          ModulixToast.showUndo(
            context,
            message: 'Task removed',
            onUndo: () {
              ref.read(tasksHubProvider.notifier).addTask(taskToDelete);
            },
          );
        },
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            color: Colors.red.withValues(alpha: 0.15),
          ),
          child: const Icon(
            Icons.delete_outline_rounded,
            size: 20,
            color: Colors.redAccent,
          ),
        ),
        child: rowContent,
      ),
    );

    if (isFirst) {
      return KeyedSubtree(
        key: ValueKey(task.id),
        child: Container(
          key: TourTargetRegistry.keyFor(TourTargetId.todaysTasksTarget),
          child: dismissibleRow,
        ),
      );
    }

    return KeyedSubtree(
      key: ValueKey(task.id),
      child: dismissibleRow,
    );
  }
}

class HomeProjectsCard extends ConsumerWidget {
  const HomeProjectsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final tasksState = ref.watch(tasksHubProvider).valueOrNull;
    final isDark = AppTheme.current.isDark;

    final activeProjects = tasksState?.activeProjects ?? const [];

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: TasksTheme.surface,
        borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05),
          width: 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.04),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Title, active count, New button, and View all button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Projects',
                      style: AppTheme.headingStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.inkForeground,
                        letterSpacing: -0.2,
                      ),
                    ),
                    Text(
                      activeProjects.isEmpty
                          ? 'Your study plans'
                          : '${activeProjects.length} active',
                      style: TextStyle(fontSize: 11.5, color: AppTheme.mutedText),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ApplePressable(
                    pressedScale: 0.92,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ProjectSetupCatalogueSheet.show(context);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0284C7) : AppTheme.accentPrimary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add_rounded, size: 13, color: Colors.white),
                          SizedBox(width: 3),
                          Text(
                            'New',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ApplePressable(
                    pressedScale: 0.92,
                    onTap: () => context.push('/projects'),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : AppTheme.parchmentSurface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : AppTheme.borderLight,
                          width: 0.75,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'View projects',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.inkForeground,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 9.5,
                            color: AppTheme.inkForeground,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Content Area
          if (activeProjects.isEmpty)
            ApplePressable(
              onTap: () {
                HapticFeedback.selectionClick();
                ProjectSetupCatalogueSheet.show(context);
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.04)
                      : Colors.black.withValues(alpha: 0.025),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.05),
                    width: 0.75,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_circle_outline_rounded,
                      size: 15,
                      color: isDark ? const Color(0xFF38BDF8) : AppTheme.accentPrimary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Create a project',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            ...activeProjects.take(2).map((project) {
              return _buildProjectItem(
                context: context,
                ref: ref,
                project: project,
                state: tasksState,
                isDark: isDark,
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildProjectItem({
    required BuildContext context,
    required WidgetRef ref,
    required TaskProject project,
    required TasksHubState? state,
    required bool isDark,
  }) {
    final meta = project.subjectId != null ? subjectMeta(project.subjectId!) : null;
    final accent = meta?.accent ?? _hexToColor(project.colorHex);

    final activeTasks = state?.activeTasksForProject(project.id) ?? const [];
    final completedTasks = state?.completedTasksForProject(project.id) ?? const [];
    final totalTasks = activeTasks.length + completedTasks.length;
    final progress = totalTasks > 0 ? completedTasks.length / totalTasks : 0.0;

    // Typographic countdown
    String? countdownStr;
    if (project.deadline != null) {
      final now = DateTime.now();
      final diff = project.deadline!.difference(now);
      final days = diff.inDays;
      final targetFormatted = DateFormat('MMM d').format(project.deadline!);
      if (days > 1) {
        final paceStr = project.perDayModules != null && project.perDayModules! > 0
            ? ' · ${project.perDayModules} modules/day'
            : '';
        countdownStr = 'Target: $targetFormatted · $days days remaining$paceStr';
      } else if (days == 1) {
        countdownStr = 'Target: $targetFormatted · 1 day remaining';
      } else if (days == 0) {
        countdownStr = 'Target: Today · Due in ${diff.inHours.clamp(0, 24)}h';
      } else {
        countdownStr = 'Target: $targetFormatted · Past due';
      }
    } else if (project.perDayModules != null && project.perDayModules! > 0) {
      countdownStr = 'Paced: ${project.perDayModules} modules/day';
    }

    return ApplePressable(
      onTap: () {
        HapticFeedback.lightImpact();
        if (project.isModuleBased) {
          context.push('/tasks/project/${project.id}');
        } else {
          context.push('/projects/custom/${project.id}');
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF0F172A).withValues(alpha: 0.65)
              : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
            width: 0.75,
          ),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title & Icon Row (Tagless, less distracting)
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.30),
                      width: 0.75,
                    ),
                  ),
                  child: Icon(
                    project.isModuleBased ? Icons.menu_book_rounded : Icons.star_rounded,
                    size: 16,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    project.name,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${(progress * 100).toInt()}%',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 11,
                  color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                ),
              ],
            ),

            // Typographic countdown
            if (countdownStr != null) ...[
              const SizedBox(height: 8),
              Text(
                countdownStr,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],

            // Hairline progress bar & percentage
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 3.5,
                backgroundColor: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.06),
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$totalTasks ${totalTasks == 1 ? 'task' : 'tasks'} · ${completedTasks.length} done',
              style: TextStyle(
                fontSize: 11,
                color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Color _hexToColor(String hex) {
    final clean = hex.replaceAll('#', '');
    if (clean.length == 6) {
      return Color(int.parse('0xFF$clean'));
    } else if (clean.length == 8) {
      return Color(int.parse('0x$clean'));
    }
    return const Color(0xFF6366F1);
  }
}

String _formatDoctorTitle(String name) {
  final displayName = name.trim().replaceFirst(
    RegExp(r'^(?:dr(?:\s+|\.\s*|$))+', caseSensitive: false),
    '',
  );
  if (displayName.isEmpty || displayName.toLowerCase() == 'doctor') {
    return 'Doctor';
  }
  return 'Dr. ${displayName[0].toUpperCase()}${displayName.substring(1)}';
}
