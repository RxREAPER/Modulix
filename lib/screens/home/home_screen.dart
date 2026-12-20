import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/personalization_profile.dart';
import '../../models/task_item.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/personalization_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/focus_timer_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/study_desk_clock.dart';
import '../../widgets/home/home_adaptive_suggestion_banner.dart';
import '../../widgets/home/home_focus_stage_module.dart';
import '../../widgets/home/home_study_goal_module.dart';
import '../../widgets/home/home_syllabus_pulse_module.dart';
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
import '../../models/task_project.dart';
import '../../widgets/tasks/project_overview_card.dart';
import '../../widgets/tasks/inline_task_entry.dart';
import '../../widgets/tasks/task_row.dart';
import '../../widgets/tasks/module_task_row.dart';
import '../../widgets/tasks/project_setup_catalogue_sheet.dart';
import '../../providers/quick_start_provider.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final appStateAsync = ref.watch(appStateProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark ||
        AppTheme.current.isDark;

    return appStateAsync.when(
      loading: () => const Scaffold(
        backgroundColor: Colors.transparent,
        body: FilmicMetalMeshBackground(
          subtle: true,
          child: SafeArea(child: DeskTasksSkeletonView()),
        ),
      ),
      error: (e, st) => Scaffold(
        backgroundColor: Colors.transparent,
        body: FilmicMetalMeshBackground(
          subtle: true,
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
        final doctorName =
            state.doctorName.isNotEmpty ? state.doctorName : 'Doctor';
        final layout = ref.watch(experienceLayoutProvider);

        Widget buildModule(HomeModuleId id) => switch (id) {
              HomeModuleId.deskClock => Padding(
                  key: const ValueKey('home_desk_clock'),
                  padding: const EdgeInsets.only(top: 18),
                  child: RepaintBoundary(
                    child: StudyDeskClock(doctorName: doctorName),
                  ),
                ),
              HomeModuleId.focusStage => const SizedBox.shrink(
                  key: ValueKey('home_focus_stage_top_only'),
                ),
              HomeModuleId.studyGoal => const Padding(
                  key: ValueKey('home_study_goal'),
                  padding: EdgeInsets.only(top: 16),
                  child: RepaintBoundary(child: HomeStudyGoalModule()),
                ),
              HomeModuleId.todayAgenda => const Padding(
                  key: ValueKey('home_today_agenda'),
                  padding: EdgeInsets.fromLTRB(20, 22, 20, 0),
                  child: RepaintBoundary(child: HomeTasksCard()),
                ),
              HomeModuleId.projects => const Padding(
                  key: ValueKey('home_projects'),
                  padding: EdgeInsets.fromLTRB(20, 22, 20, 0),
                  child: RepaintBoundary(child: HomeProjectsCard()),
                ),
              HomeModuleId.syllabusPulse => const Padding(
                  key: ValueKey('home_syllabus_pulse'),
                  padding: EdgeInsets.only(top: 16),
                  child: RepaintBoundary(child: HomeSyllabusPulseModule()),
                ),
            };

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: FilmicMetalMeshBackground(
            subtle: true,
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
                                          : Colors.black
                                              .withValues(alpha: 0.07),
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
                            color: AppTheme.inkForeground,
                            letterSpacing: -0.3,
                            height: 1.15,
                          ),
                        ),
                      ),

                      // ①b Non-permanent top reactive strip for the very latest session
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: RepaintBoundary(
                          child: HomeFocusStageModule(),
                        ),
                      ),

                      // ② Adaptive suggestion banner (only shown when high-confidence)
                      if (layout.showAdaptiveSuggestion)
                        const Padding(
                          padding: EdgeInsets.only(top: 16),
                          child: HomeAdaptiveSuggestionBanner(),
                        ),

                      // ③ Style-curated Home modules (order & emphasis adapt smoothly)
                      for (final moduleId in layout.moduleOrder)
                        buildModule(moduleId),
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

class HomeTasksCard extends ConsumerStatefulWidget {
  const HomeTasksCard({super.key});

  @override
  ConsumerState<HomeTasksCard> createState() => _HomeTasksCardState();
}

class _HomeTasksCardState extends ConsumerState<HomeTasksCard> {
  String? _lastAddedId;

  @override
  Widget build(BuildContext context) {
    ref.watch(appThemeDataProvider);
    final tasksState = ref.watch(tasksHubProvider).valueOrNull;
    final timerState = ref.watch(focusTimerProvider);
    final isDark = AppTheme.current.isDark;

    final todayTasks = tasksState?.todayTasks
            .where((task) => task.projectId == null || task.projectId!.isEmpty)
            .toList() ??
        const <TaskItem>[];
    final completedTasks = tasksState?.todayCompletedTasks
            .where((task) => task.projectId == null || task.projectId!.isEmpty)
            .toList() ??
        const <TaskItem>[];
    final allTasks = [
      ...todayTasks.where((task) => task.id == _lastAddedId),
      ...todayTasks.where((task) => task.id != _lastAddedId),
      ...completedTasks,
    ];

    final totalCount = allTasks.length;
    final completedCount = completedTasks.length;
    final pendingCount = todayTasks.length;
    final isAllDone = totalCount > 0 && completedCount == totalCount;
    final quickStartState = ref.watch(quickStartProvider);
    final hasTutorial =
        !quickStartState.isDismissed && !quickStartState.isAllCompleted;

    String? tutorialTitle;
    String? tutorialSubtitle;
    VoidCallback? tutorialAction;
    VoidCallback? tutorialComplete;

    if (hasTutorial) {
      if (!quickStartState.hasFocused) {
        tutorialTitle = 'Start your first focus session';
        tutorialSubtitle = 'Tutorial · Tap to open timer';
        tutorialAction = () {
          HapticFeedback.lightImpact();
          context.push('/timer');
        };
        tutorialComplete = () {
          ref.read(quickStartProvider.notifier).completeNextPending();
          ModulixToast.show(context,
              title: 'Tutorial Target', message: 'Focus task checked off');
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
          ModulixToast.show(context,
              title: 'Tutorial Target', message: 'Curriculum task checked off');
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
          ModulixToast.show(context,
              title: 'Tutorial Target', message: 'Personalization checked off');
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
                        fontWeight:
                            isAllDone ? FontWeight.w700 : FontWeight.w600,
                        color: isAllDone
                            ? (isDark
                                ? const Color(0xFF34D399)
                                : const Color(0xFF059669))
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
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

          if (tasksState != null)
            Padding(
              key: TourTargetRegistry.keyFor(TourTargetId.todaysTasksTarget),
              padding: const EdgeInsets.only(bottom: 8),
              child: InlineTaskEntry(
                onSaved: (task) => setState(() => _lastAddedId = task.id),
              ),
            ),
          ...[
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
              return _buildTaskRow(
                context: context,
                ref: ref,
                task: task,
                timerState: timerState,
                isDark: isDark,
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
  }) {
    final project = task.projectId == null
        ? null
        : ref.read(tasksHubProvider).valueOrNull?.projectById(task.projectId!);
    final isDone = task.isCompleted;
    final isFocusActive =
        timerState.isRunning && timerState.boundTaskId == task.id;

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
              ? (isDone
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.white.withValues(alpha: 0.12))
              : (isDone
                  ? Colors.black.withValues(alpha: 0.04)
                  : Colors.black.withValues(alpha: 0.08)),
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
                    ref
                        .read(tasksHubProvider.notifier)
                        .toggleTaskComplete(task.id);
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
                          ? (isDark
                              ? const Color(0xFF64748B)
                              : const Color(0xFF94A3B8))
                          : AppTheme.inkForeground,
                      decoration: isDone ? TextDecoration.lineThrough : null,
                      decorationColor: isDark
                          ? const Color(0xFF64748B)
                          : const Color(0xFF94A3B8),
                      height: 1.25,
                    ),
                  ),
                  if (task.estimatedMinutes != null &&
                      task.estimatedMinutes! > 0) ...[
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 11,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : AppTheme.mutedText,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${task.estimatedMinutes}m',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : AppTheme.mutedText,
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
            onTap: () => TaskTimerLauncher.prepare(context, ref, task),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: isFocusActive
                    ? (isDark
                        ? const Color(0xFF0369A1)
                        : const Color(0xFF0284C7))
                    : (isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.05)),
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
        child: (task.moduleId?.isNotEmpty ?? false)
            ? Material(
                color: TasksTheme.surface,
                borderRadius: BorderRadius.circular(15),
                child: ModuleTaskRow(
                  task: task,
                  projectTitle: project?.displayName,
                  onToggle: () => ref
                      .read(tasksHubProvider.notifier)
                      .toggleTaskComplete(task.id),
                  onPlay: () => TaskTimerLauncher.prepare(context, ref, task),
                ),
              )
            : rowContent,
      ),
    );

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
    final hub = ref.watch(tasksHubProvider);
    final state = hub.valueOrNull;
    final projects = state?.activeProjects ?? const <TaskProject>[];
    final accents = ProjectOverviewCard.accentsFor(projects);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Projects', style: TasksTheme.headlineLarge),
            ),
            TextButton(
              onPressed: () => context.push('/projects'),
              child: const Text('See all'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (state == null)
          if (hub.hasError)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => ref.invalidate(tasksHubProvider),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry loading projects'),
              ),
            )
          else
            const LinearProgressIndicator()
        else if (projects.isEmpty)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.inkForeground,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              side: BorderSide(color: TasksTheme.border),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
            ),
            onPressed: () => ProjectSetupCatalogueSheet.show(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create a project'),
          )
        else
          for (final project in projects)
            Padding(
              key: ValueKey(project.id),
              padding: const EdgeInsets.only(bottom: 18),
              child: _HomeProjectPanel(
                project: project,
                state: state,
                accent: accents[project.id]!,
              ),
            ),
      ],
    );
  }
}

class _HomeProjectPanel extends ConsumerWidget {
  final TaskProject project;
  final TasksHubState state;
  final Color accent;

  const _HomeProjectPanel({
    required this.project,
    required this.state,
    required this.accent,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = state.activeTasksForProject(project.id);
    final now = DateTime.now();
    final today = <TaskItem>[];
    final later = <TaskItem>[];
    for (final task in pending) {
      (task.isDueToday(state.dayStartHour, now) ? today : later).add(task);
    }
    today.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final preview = [...today, ...later].take(3);
    final title = project.displayName;
    return Material(
      color: TasksTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: TasksTheme.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProjectOverviewCard(
            project: project,
            state: state,
            accent: accent,
            embedded: true,
            onOpen: () => context.push(project.isModuleBased
                ? '/tasks/project/${project.id}'
                : '/projects/custom/${project.id}'),
          ),
          if (pending.isNotEmpty) ...[
            Divider(height: 1, color: TasksTheme.divider),
            for (final task in preview)
              if (task.moduleId?.isNotEmpty ?? false)
                ModuleTaskRow(
                  key: ValueKey(task.id),
                  task: task,
                  onToggle: () => ref
                      .read(tasksHubProvider.notifier)
                      .toggleTaskComplete(task.id),
                  onPlay: () => TaskTimerLauncher.prepare(context, ref, task),
                )
              else
                TaskRow(
                  key: ValueKey(task.id),
                  task: task,
                  onToggle: () => ref
                      .read(tasksHubProvider.notifier)
                      .toggleTaskComplete(task.id),
                  onPlay: () => TaskTimerLauncher.prepare(context, ref, task),
                ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 16, 5),
            child: InlineTaskEntry(projectId: project.id, projectName: title),
          ),
        ],
      ),
    );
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
