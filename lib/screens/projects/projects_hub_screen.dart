import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/subjects_metadata.dart';
import '../../models/task_project.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/tasks/project_setup_catalogue_sheet.dart';

/// Unified Projects Hub housing Module Projects and Custom Projects
/// with typographic countdowns, target pacing, roadmaps, and focus timer launchers.
class ProjectsHubScreen extends ConsumerWidget {
  const ProjectsHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stateAsync = ref.watch(tasksHubProvider);
    final isDark = AppTheme.current.isDark;

    return Scaffold(
      backgroundColor: TasksTheme.background,
      body: SafeArea(
        bottom: false,
        child: stateAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: TasksTheme.accent),
          ),
          error: (err, _) => Center(
            child: Text('Error: $err', style: const TextStyle(color: TasksTheme.textSecondary)),
          ),
          data: (state) {
            final moduleProjects = state.activeProjects.where((p) => p.isModuleBased).toList();
            final customProjects = state.activeProjects.where((p) => !p.isModuleBased).toList();
            final archivedProjects = state.archivedProjects;
            final totalActive = moduleProjects.length + customProjects.length;

            return CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Top Header Row
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Projects',
                              style: TasksTheme.headlineLarge,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$totalActive active tracks',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: TasksTheme.textTertiary,
                              ),
                            ),
                          ],
                        ),
                        // + New Project button
                        ElevatedButton.icon(
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            ProjectSetupCatalogueSheet.show(context);
                          },
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('+ New Project'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TasksTheme.accent,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (totalActive == 0)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 40, 20, 40),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.folder_open_rounded,
                              size: 58,
                              color: isDark ? Colors.white24 : Colors.grey.shade300,
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'No study projects active',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: TasksTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Build auto-paced module tracks or custom milestone sprints',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: TasksTheme.textTertiary,
                              ),
                            ),
                            const SizedBox(height: 20),
                            OutlinedButton.icon(
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                ProjectSetupCatalogueSheet.show(context);
                              },
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Create First Project'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: TasksTheme.accent,
                                side: const BorderSide(color: TasksTheme.accent, width: 1.2),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else ...[
                  // Module Projects Section
                  if (moduleProjects.isNotEmpty) ...[
                    _buildSectionHeader('MODULE PROJECTS (${moduleProjects.length})', 'Auto-paced syllabus tracks'),
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildProjectCard(context, ref, moduleProjects[index], state),
                        childCount: moduleProjects.length,
                      ),
                    ),
                  ],

                  // Custom Projects Section
                  if (customProjects.isNotEmpty) ...[
                    _buildSectionHeader('CUSTOM PROJECTS (${customProjects.length})', 'Self-directed milestones and sprints'),
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildProjectCard(context, ref, customProjects[index], state),
                        childCount: customProjects.length,
                      ),
                    ),
                  ],

                  // Completed Projects Section
                  if (archivedProjects.isNotEmpty) ...[
                    _buildSectionHeader('COMPLETED PROJECTS (${archivedProjects.length})', 'Concluded and archived tracks'),
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildArchivedProjectCard(context, ref, archivedProjects[index], state),
                        childCount: archivedProjects.length,
                      ),
                    ),
                  ],
                ],

                const SliverToBoxAdapter(
                  child: SizedBox(height: 100),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, String subtitle) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TasksTheme.sectionLabel,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11.5,
                color: TasksTheme.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProjectCard(
    BuildContext context,
    WidgetRef ref,
    TaskProject project,
    TasksHubState state,
  ) {
    final isDark = AppTheme.current.isDark;
    final meta = project.subjectId != null ? subjectMeta(project.subjectId!) : null;
    final accent = meta?.accent ?? _hexToColor(project.colorHex);

    final activeTasks = state.activeTasksForProject(project.id);
    final completedTasks = state.completedTasksForProject(project.id);
    final totalTasks = activeTasks.length + completedTasks.length;
    final progress = totalTasks > 0 ? completedTasks.length / totalTasks : 0.0;

    // Typographic countdown computation
    String? countdownStr;
    bool isUrgentDeadline = false;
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
        isUrgentDeadline = true;
      } else if (days == 0) {
        countdownStr = 'Target: Today · Due in ${diff.inHours.clamp(0, 24)}h';
        isUrgentDeadline = true;
      } else {
        countdownStr = 'Target: $targetFormatted · Past due';
        isUrgentDeadline = true;
      }
    } else if (project.perDayModules != null && project.perDayModules! > 0) {
      countdownStr = 'Paced: ${project.perDayModules} modules/day';
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.55) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight,
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.push('/tasks/project/${project.id}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: Type label, name, and options
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      meta?.icon ?? (project.isModuleBased ? Icons.auto_stories_outlined : Icons.folder_outlined),
                      size: 20,
                      color: accent,
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.16 : 0.08),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        project.isModuleBased ? 'module' : 'custom',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: accent,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        project.displayName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: TasksTheme.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      '${(progress * 100).round()}%',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ],
                ),

                // Typographic Countdown Strip
                if (countdownStr != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    countdownStr,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isUrgentDeadline ? FontWeight.w600 : FontWeight.w400,
                      color: isUrgentDeadline
                          ? const Color(0xFFF59E0B)
                          : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],

                const SizedBox(height: 10),

                // Hairline Progress Bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 3.5,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.05),
                    color: accent,
                  ),
                ),

                const SizedBox(height: 12),

                // Understated Action Buttons Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '$totalTasks tasks · ${completedTasks.length} done',
                      style: const TextStyle(
                        fontSize: 12,
                        color: TasksTheme.textTertiary,
                      ),
                    ),
                    Row(
                      children: [
                        // Roadmap button
                        _buildActionPill(
                          label: 'roadmap',
                          icon: Icons.list_alt_rounded,
                          onTap: () => context.push('/tasks/project/${project.id}'),
                          isDark: isDark,
                        ),
                        const SizedBox(width: 6),
                        // Start focus session
                        _buildActionPill(
                          label: 'start focus session',
                          icon: Icons.play_arrow_rounded,
                          accent: accent,
                          onTap: () {
                            final firstTask = activeTasks.firstOrNull;
                            if (firstTask != null) {
                              ref
                                  .read(focusTimerProvider.notifier)
                                  .startTaskItemFocus(firstTask);
                              context.push('/timer');
                            } else {
                              context.push('/timer', extra: {
                                'subjectName': project.displayName,
                                'topicTitle': project.displayName,
                                'durationMins': 25,
                              });
                            }
                          },
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildArchivedProjectCard(
    BuildContext context,
    WidgetRef ref,
    TaskProject project,
    TasksHubState state,
  ) {
    final isDark = AppTheme.current.isDark;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : AppTheme.borderLight,
          width: 0.75,
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline_rounded, size: 18, color: Color(0xFF10B981)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              project.displayName,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white60 : Colors.grey.shade600,
                decoration: TextDecoration.lineThrough,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              ref.read(tasksHubProvider.notifier).toggleArchiveProject(project.id);
              ModulixToast.show(context, title: 'Project Restored', message: '${project.displayName} unarchived');
            },
            child: const Text('Restore', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildActionPill({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    required bool isDark,
    Color? accent,
  }) {
    final color = accent ?? (isDark ? Colors.white70 : Colors.black87);
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
            width: 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _hexToColor(String hex) {
    try {
      final clean = hex.replaceAll('#', '');
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return const Color(0xFF3B82F6);
    }
  }
}
