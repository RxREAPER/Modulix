import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/in_situ_hint_pill.dart';
import '../../widgets/tasks/project_setup_catalogue_sheet.dart';
import '../../widgets/tasks/tasks_bucket_row.dart';
import '../../widgets/tasks/tasks_theme_wrapper.dart';

class TasksHubScreen extends ConsumerWidget {
  const TasksHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stateAsync = ref.watch(tasksHubProvider);

    return TasksThemeWrapper(
      child: Scaffold(
        backgroundColor: TasksTheme.background,
        body: SafeArea(
          bottom: false,
          child: stateAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: TasksTheme.accent),
            ),
            error: (err, _) => Center(child: Text('Error: $err')),
            data: (state) {
              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                    slivers: [
                      // Header
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
                          child: Text(
                            'Tasks',
                            style: TasksTheme.headlineLarge,
                          ),
                        ),
                      ),

                      // Feature Hint Box (Collapsible & Dismissible)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(20, 0, 20, 14),
                          child: InSituHintPill(
                            prefKey: 'hint_tasks_hub_seen',
                            title: 'TASKS & STUDY QUEUES',
                            message:
                                'Organize daily study goals across Today, Tomorrow, and This Week, or build dedicated subject projects with custom pacing.',
                            icon: Icons.checklist_rounded,
                            tapToDismiss: false,
                          ),
                        ),
                      ),

                      // Time Buckets
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TasksBucketRow(
                              icon: const Icon(
                                Icons.wb_sunny_outlined,
                                color: Color(0xFF22C55E),
                                size: 24,
                              ),
                              label: 'Today',
                              estimatedHours: state.todayEstimatedHours,
                              taskCount: state.todayTasks.length,
                              onTap: () => context.push('/tasks/today'),
                            ),
                            TasksBucketRow(
                              icon: const Icon(
                                Icons.wb_twilight_outlined,
                                color: Color(0xFFF97316),
                                size: 24,
                              ),
                              label: 'Tomorrow',
                              estimatedHours: state.tomorrowEstimatedHours,
                              taskCount: state.tomorrowTasks.length,
                              onTap: () => context.push('/tasks/tomorrow'),
                            ),
                            TasksBucketRow(
                              icon: const Icon(
                                Icons.calendar_month_outlined,
                                color: Color(0xFF3B82F6),
                                size: 24,
                              ),
                              label: 'This Week',
                              estimatedHours: state.thisWeekEstimatedHours,
                              taskCount: state.thisWeekTasks.length,
                              onTap: () => context.push('/tasks/this-week'),
                            ),
                            if (state.overdueTasks.isNotEmpty)
                              TasksBucketRow(
                                icon: const Icon(
                                  Icons.error_outline_rounded,
                                  color: Color(0xFFEF4444),
                                  size: 24,
                                ),
                                label: 'Overdue',
                                taskCount: state.overdueTasks.length,
                                onTap: () => context.push('/tasks/today'),
                              ),
                          ],
                        ),
                      ),

                      const SliverToBoxAdapter(
                        child: SizedBox(height: 24),
                      ),

                      // Completed Tasks Section
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'COMPLETED (7-DAY LOG)',
                                style: TasksTheme.sectionLabel,
                              ),
                              Text(
                                '${state.completedPast7Days.length}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: TasksTheme.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SliverToBoxAdapter(
                        child: SizedBox(height: 8),
                      ),

                      SliverToBoxAdapter(
                        child: TasksBucketRow(
                          icon: const Icon(
                            Icons.task_alt_rounded,
                            color: Color(0xFF10B981),
                            size: 24,
                          ),
                          label: 'Completed Tasks',
                          taskCount: state.completedPast7Days.length,
                          onTap: () => context.push('/tasks/completed'),
                        ),
                      ),

                      const SliverToBoxAdapter(
                        child: SizedBox(height: 24),
                      ),

                      // Projects Section Header & Shortcut
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'PROJECTS',
                                style: TasksTheme.sectionLabel,
                              ),
                              Text(
                                '${state.activeProjects.length}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: TasksTheme.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SliverToBoxAdapter(
                        child: SizedBox(height: 8),
                      ),

                      SliverToBoxAdapter(
                        child: TasksBucketRow(
                          icon: const Icon(
                            Icons.folder_outlined,
                            color: TasksTheme.accent,
                            size: 24,
                          ),
                          label: 'Projects Hub',
                          taskCount: state.activeProjects.length,
                          onTap: () => context.go('/projects'),
                        ),
                      ),

                      // Add Project Button Row
                      SliverToBoxAdapter(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ProjectSetupCatalogueSheet.show(context);
                            },
                            splashColor: TasksTheme.accent.withValues(alpha: 0.08),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 14,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    color: TasksTheme.accent,
                                    size: 22,
                                  ),
                                  SizedBox(width: 14),
                                  Text(
                                    'New Project...',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: TasksTheme.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Bottom spacing for Nav Bar
                      const SliverToBoxAdapter(
                        child: SizedBox(height: 100),
                      ),
                    ],
                  );
            },
          ),
        ),
      ),
    );
  }
}
