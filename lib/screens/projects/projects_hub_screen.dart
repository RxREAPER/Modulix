import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/subjects_metadata.dart';
import '../../models/task_project.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/errors/app_error_state_view.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/animations/filmic_metal_mesh_background.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/tasks/project_setup_catalogue_sheet.dart';
import '../../widgets/timer/task_timer_launcher.dart';

/// Unified Projects Hub housing Module Projects and Custom Projects
/// with typographic countdowns, target pacing, roadmaps, and focus timer launchers.
class ProjectsHubScreen extends ConsumerStatefulWidget {
  const ProjectsHubScreen({super.key});

  @override
  ConsumerState<ProjectsHubScreen> createState() => _ProjectsHubScreenState();
}

class _ProjectsHubScreenState extends ConsumerState<ProjectsHubScreen> {
  // 0: All Tracks, 1: Module Projects, 2: Custom Projects, 3: Archived
  int _selectedFilter = 0;

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(tasksHubProvider);
    final isDark = AppTheme.current.isDark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FilmicMetalMeshBackground(
        child: SafeArea(
          bottom: false,
          child: stateAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: AppTheme.accentPrimary),
            ),
            error: (error, stackTrace) => Column(
              children: [
                _buildHeader(context, 0, isDark),
                Expanded(
                  child: Center(
                    child: AppErrorStateView(
                      error: error,
                      stackTrace: stackTrace,
                      headline: 'Couldn’t load projects',
                      onRetry: () => ref.invalidate(tasksHubProvider),
                      retryLabel: 'Try again',
                    ),
                  ),
                ),
              ],
            ),
            data: (state) {
              final moduleProjects = state.activeProjects.where((p) => p.isModuleBased).toList();
              final customProjects = state.activeProjects.where((p) => !p.isModuleBased).toList();
              final archivedProjects = state.archivedProjects;
              final totalActive = moduleProjects.length + customProjects.length;

              return Column(
                children: [
                  _buildHeader(context, totalActive, isDark),
                  _buildFilterBar(moduleProjects.length, customProjects.length, archivedProjects.length, totalActive, isDark),
                  Expanded(
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        if (totalActive == 0 && archivedProjects.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: _buildEmptyState(isDark),
                          )
                        else ...[
                          // Module Projects Section
                          if ((_selectedFilter == 0 || _selectedFilter == 1) && moduleProjects.isNotEmpty) ...[
                            _buildSectionHeader('MODULE PROJECTS (${moduleProjects.length})', 'Projects linked to the library', isDark),
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) => _buildProjectCard(context, ref, moduleProjects[index], state),
                                  childCount: moduleProjects.length,
                                ),
                              ),
                            ),
                          ],

                          // Custom Projects Section
                          if ((_selectedFilter == 0 || _selectedFilter == 2) && customProjects.isNotEmpty) ...[
                            _buildSectionHeader('CUSTOM PROJECTS (${customProjects.length})', 'Self-directed milestones and sprints', isDark),
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) => _buildProjectCard(context, ref, customProjects[index], state),
                                  childCount: customProjects.length,
                                ),
                              ),
                            ),
                          ],

                          // Archived Projects Section
                          if ((_selectedFilter == 0 || _selectedFilter == 3) && archivedProjects.isNotEmpty) ...[
                            _buildSectionHeader('COMPLETED PROJECTS (${archivedProjects.length})', 'Projects you’ve archived', isDark),
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) => _buildArchivedProjectCard(context, ref, archivedProjects[index], state),
                                  childCount: archivedProjects.length,
                                ),
                              ),
                            ),
                          ],

                          // Empty filtered view
                          if (_isFilteredEmpty(moduleProjects.length, customProjects.length, archivedProjects.length))
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: _buildFilteredEmptyView(isDark),
                            ),
                        ],

                        const SliverToBoxAdapter(
                          child: SizedBox(height: 80),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  bool _isFilteredEmpty(int moduleCount, int customCount, int archivedCount) {
    if (_selectedFilter == 1 && moduleCount == 0) return true;
    if (_selectedFilter == 2 && customCount == 0) return true;
    if (_selectedFilter == 3 && archivedCount == 0) return true;
    return false;
  }

  Widget _buildHeader(BuildContext context, int totalActive, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ApplePressable(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.of(context).maybePop();
            },
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppTheme.cardWhite,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : AppTheme.borderLight,
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: isDark ? const Color(0xFFE2E8F0) : AppTheme.inkForeground,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Projects',
                  style: AppTheme.headingStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$totalActive active ${totalActive == 1 ? 'project' : 'projects'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                  ),
                ),
              ],
            ),
          ),
          // + New Project button
          ApplePressable(
            onTap: () {
              HapticFeedback.selectionClick();
              ProjectSetupCatalogueSheet.show(context);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isDark
                    ? AppTheme.accentPrimary.withValues(alpha: 0.22)
                    : AppTheme.accentPrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.accentPrimary.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: isDark ? AppTheme.accentPrimary : AppTheme.inkForeground,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'New project',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppTheme.accentPrimary : AppTheme.inkForeground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar(int moduleCount, int customCount, int archivedCount, int totalActive, bool isDark) {
    final filters = [
      {'label': 'All', 'count': totalActive, 'icon': Icons.layers_outlined},
      {'label': 'Curriculum', 'count': moduleCount, 'icon': Icons.auto_stories_outlined},
      {'label': 'Self Study', 'count': customCount, 'icon': Icons.edit_note_outlined},
      {'label': 'Archived', 'count': archivedCount, 'icon': Icons.archive_outlined},
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF0F172A).withValues(alpha: 0.6)
              : AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.10)
                : AppTheme.borderLight,
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: List.generate(filters.length, (index) {
            final isSelected = _selectedFilter == index;
            final item = filters[index];
            final label = item['label'] as String;
            final count = item['count'] as int;
            final icon = item['icon'] as IconData;

            return Expanded(
              child: ApplePressable(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedFilter = index);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 7.5),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? (isDark
                            ? const Color(0xFF1E293B)
                            : AppTheme.parchmentSurface)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: isSelected
                        ? Border.all(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : AppTheme.borderLight,
                            width: 0.8,
                          )
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icon,
                        size: 13,
                        color: isSelected
                            ? (isDark ? Colors.white : AppTheme.inkForeground)
                            : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? (isDark ? Colors.white : AppTheme.inkForeground)
                                : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (count > 0) ...[
                        const SizedBox(width: 3),
                        Text(
                          '($count)',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? (isDark ? const Color(0xFF38BDF8) : AppTheme.accentPrimary)
                                : (isDark ? const Color(0xFF64748B) : AppTheme.mutedText),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, String subtitle, bool isDark) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11.5,
                color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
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
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: TasksTheme.surface,
        borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight,
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.035),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
          onTap: () {
            HapticFeedback.lightImpact();
            if (project.isModuleBased) {
              context.push('/tasks/project/${project.id}');
            } else {
              context.push('/projects/custom/${project.id}');
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: Subject Icon, Name (Tagless), and Progress %
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.2 : 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        meta?.icon ?? (project.isModuleBased ? Icons.auto_stories_outlined : Icons.folder_outlined),
                        size: 18,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        project.displayName,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : AppTheme.inkForeground,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(progress * 100).round()}%',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 12,
                      color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                    ),
                  ],
                ),

                // Typographic Countdown Strip
                if (countdownStr != null) ...[
                  const SizedBox(height: 10),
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

                const SizedBox(height: 10),

                // Clean Footer Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '$totalTasks ${totalTasks == 1 ? 'task' : 'tasks'} · ${completedTasks.length} done',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (activeTasks.isNotEmpty)
                      ApplePressable(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          final firstTask = activeTasks.first;
                          TaskTimerLauncher.launch(context, ref, firstTask);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: isDark ? 0.18 : 0.10),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.play_arrow_rounded, size: 13, color: accent),
                              const SizedBox(width: 3),
                              Text(
                                'Focus',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ),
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
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(14),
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
          ApplePressable(
            onTap: () {
              ref.read(tasksHubProvider.notifier).toggleArchiveProject(project.id);
              ModulixToast.show(context, title: 'Project Restored', message: '${project.displayName} unarchived');
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Restore',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? const Color(0xFFCBD5E1) : AppTheme.inkForeground,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          decoration: BoxDecoration(
            color: TasksTheme.surface,
            borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppTheme.borderLight,
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : AppTheme.parchmentSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : AppTheme.borderLight,
                    width: 0.8,
                  ),
                ),
                child: Icon(
                  Icons.auto_stories_outlined,
                  size: 28,
                  color: isDark ? const Color(0xFF38BDF8) : AppTheme.accentPrimary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No study projects active',
                style: AppTheme.headingStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : AppTheme.inkForeground,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Plan your study around library topics or create your own checklist.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                ),
              ),
              const SizedBox(height: 20),
              ApplePressable(
                onTap: () {
                  HapticFeedback.selectionClick();
                  ProjectSetupCatalogueSheet.show(context);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppTheme.accentPrimary.withValues(alpha: 0.22)
                        : AppTheme.accentPrimary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.accentPrimary.withValues(alpha: 0.35),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add_rounded,
                        size: 16,
                        color: isDark ? AppTheme.accentPrimary : AppTheme.inkForeground,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Create a project',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppTheme.accentPrimary : AppTheme.inkForeground,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilteredEmptyView(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          decoration: BoxDecoration(
            color: TasksTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight,
              width: 0.8,
            ),
          ),
          child: Text(
            'No projects match this filter',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
            ),
          ),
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
