import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/task_item.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/focus_timer_provider.dart';
import '../../theme/app_theme.dart';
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
import '../../widgets/onboarding/quick_start_quests_box.dart';
import 'package:intl/intl.dart';
import '../../data/subjects_metadata.dart';
import '../../models/task_project.dart';
import '../../widgets/tasks/project_setup_catalogue_sheet.dart';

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

                      // ③ Tasks & Study Queues Section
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
    final timerState = ref.watch(focusTimerProvider);
    final isDark = AppTheme.current.isDark;

    final todayTasks = tasksState?.todayTasks ?? const [];
    final completedTasks = tasksState?.todayCompletedTasks ?? const [];
    final allTasks = [...todayTasks, ...completedTasks];

    final totalCount = allTasks.length;
    final completedCount = completedTasks.length;
    final pendingCount = todayTasks.length;
    final isAllDone = totalCount > 0 && completedCount == totalCount;
    final completedTodayLogCount = tasksState?.todayCompletedLog.length ?? completedCount;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(20),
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
                      'Tasks & Study Queues',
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
                          ? 'No targets'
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

          // Embedded Quick Start Setup Quests
          const QuickStartQuestsBox(isEmbedded: true),

          // Active Tasks List Area
          if (allTasks.isEmpty)
            ApplePressable(
              onTap: () => context.push('/tasks'),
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
                      'Add your first study task or project...',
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
            ...allTasks.take(4).map((task) {
              final isFirst = task.id == allTasks.first.id;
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

          // Understated 7-day completed tasks summary strip
          const SizedBox(height: 10),
          ApplePressable(
            onTap: () => context.push('/tasks/completed'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.035)
                    : Colors.black.withValues(alpha: 0.025),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.black.withValues(alpha: 0.04),
                  width: 0.5,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.history_rounded,
                    size: 15,
                    color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      completedTodayLogCount > 0
                          ? '$completedTodayLogCount completed today · View 7-day log'
                          : 'View 7-day completed task log',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 10,
                    color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  ),
                ],
              ),
            ),
          ),
        ],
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
        color: isDark ? const Color(0xFF1E293B) : AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(20),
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
          // Header: Title, active count, New button, and View Hub button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'Study Projects',
                style: AppTheme.headingStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.inkForeground,
                  letterSpacing: -0.2,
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
                            'View Hub',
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
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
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
                child: Column(
                  children: [
                    Icon(
                      Icons.folder_open_rounded,
                      size: 26,
                      color: isDark ? const Color(0xFF38BDF8) : AppTheme.accentPrimary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No active study projects',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.inkForeground,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Organize MBBS curriculum tracks or custom self-study sprints.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: (isDark ? const Color(0xFF38BDF8) : AppTheme.accentPrimary)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '+ Create First Project',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? const Color(0xFF38BDF8) : AppTheme.accentPrimary,
                        ),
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

    return Container(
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
          // Title & Pill Row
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Understated mode pill (lowercase, muted tinted background)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  project.isModuleBased ? 'module' : 'custom',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$totalTasks total · ${completedTasks.length} done',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                ),
              ),
              Text(
                '${(progress * 100).toInt()}%',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ],
          ),

          // Quick actions row
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ApplePressable(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (project.isModuleBased) {
                      context.push('/tasks/project/${project.id}');
                    } else {
                      context.push('/projects/custom/${project.id}');
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.black.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Roadmap',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.inkForeground,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ApplePressable(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    final firstTask = activeTasks.isNotEmpty ? activeTasks.first : null;
                    if (firstTask != null) {
                      TaskTimerLauncher.launch(context, ref, firstTask);
                    } else {
                      context.push('/timer', extra: {
                        'subjectName': project.name,
                        'topicTitle': 'Sprint: ${project.name}',
                      });
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Start Focus',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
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
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'Doctor';
  final lower = trimmed.toLowerCase();
  if (lower == 'doctor') return 'Doctor';
  if (lower.startsWith('dr.') || lower.startsWith('dr ')) {
    final rest = trimmed.substring(3).trim();
    return 'Dr. ${rest.isNotEmpty ? rest[0].toUpperCase() + rest.substring(1) : ''}';
  }
  if (lower.startsWith('dr') && trimmed.length > 2) {
    final rest = trimmed.substring(2).trim();
    return 'Dr. ${rest.isNotEmpty ? rest[0].toUpperCase() + rest.substring(1) : ''}';
  }
  return 'Dr. ${trimmed[0].toUpperCase() + trimmed.substring(1)}';
}
