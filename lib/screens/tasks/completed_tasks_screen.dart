import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../models/task_item.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/animations/filmic_metal_mesh_background.dart';
import '../../widgets/feedback/modulix_toast.dart';

/// 7-day rolling window archive for completed tasks with smart categorization
/// and instant restore capability. Complies with authentic Modulix styling.
class CompletedTasksScreen extends ConsumerWidget {
  const CompletedTasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stateAsync = ref.watch(tasksHubProvider);
    final isDark = AppTheme.current.isDark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FilmicMetalMeshBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(context, isDark),
              Expanded(
                child: stateAsync.when(
                  loading: () => Center(
                    child: CircularProgressIndicator(color: AppTheme.accentPrimary),
                  ),
                  error: (err, _) => Center(
                    child: Text(
                      'Error: $err',
                      style: TextStyle(color: AppTheme.mutedText),
                    ),
                  ),
                  data: (state) {
                    final todayList = state.todayCompletedLog;
                    final yesterdayList = state.yesterdayCompletedTasks;
                    final olderList = state.olderCompletedTasks;
                    final totalCount = todayList.length + yesterdayList.length + olderList.length;

                    if (totalCount == 0) {
                      return _buildEmptyState(isDark);
                    }

                    return CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.05)
                                    : AppTheme.parchmentSurface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : AppTheme.borderLight,
                                  width: 0.8,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.info_outline_rounded,
                                    size: 16,
                                    color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Retained for 7 days. Tap any checkmark to restore to active queue.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        if (todayList.isNotEmpty) ...[
                          _buildSectionHeader('TODAY (${todayList.length})', isDark),
                          _buildTaskList(context, ref, todayList, state, isDark),
                        ],

                        if (yesterdayList.isNotEmpty) ...[
                          _buildSectionHeader('YESTERDAY (${yesterdayList.length})', isDark),
                          _buildTaskList(context, ref, yesterdayList, state, isDark),
                        ],

                        if (olderList.isNotEmpty) ...[
                          _buildSectionHeader('PAST 7 DAYS (${olderList.length})', isDark),
                          _buildTaskList(context, ref, olderList, state, isDark),
                        ],

                        const SliverToBoxAdapter(
                          child: SizedBox(height: 40),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isDark) {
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
                  'Completed Tasks',
                  style: AppTheme.headingStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '7-day rolling archive · Tap check to restore',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight,
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
              blurRadius: 14,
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
                color: isDark ? Colors.white.withValues(alpha: 0.06) : AppTheme.parchmentSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight,
                  width: 0.8,
                ),
              ),
              child: Icon(
                Icons.inventory_2_outlined,
                size: 26,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No completed targets yet',
              style: AppTheme.headingStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                fontStyle: FontStyle.italic,
                color: isDark ? Colors.white : AppTheme.inkForeground,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Finished targets from the past 7 days will be archived here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
          ),
        ),
      ),
    );
  }

  Widget _buildTaskList(
    BuildContext context,
    WidgetRef ref,
    List<TaskItem> list,
    TasksHubState state,
    bool isDark,
  ) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final task = list[index];
            final project = task.projectId != null ? state.projectById(task.projectId!) : null;

            String typeTag = 'task';
            if (task.moduleId != null && task.moduleId!.isNotEmpty) {
              typeTag = 'module';
            } else if (task.projectId != null && task.projectId!.isNotEmpty) {
              typeTag = 'custom';
            }

            final completedTimeStr = task.completedAt != null
                ? DateFormat('h:mm a').format(task.completedAt!)
                : null;

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : AppTheme.cardWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight,
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Tap checkmark to restore
                  ApplePressable(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      ref.read(tasksHubProvider.notifier).toggleComplete(task.id);
                      ModulixToast.show(
                        context,
                        title: 'Target Restored',
                        message: 'Restored "${task.title}" to active queue',
                      );
                    },
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: Icon(Icons.check_rounded, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),

                  // Title and source
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                            color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : AppTheme.parchmentSurface,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                typeTag,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white70 : AppTheme.mutedText,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                            if (project != null) ...[
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  project.displayName,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            if (completedTimeStr != null) ...[
                              const SizedBox(width: 6),
                              Text(
                                completedTimeStr,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark ? const Color(0xFF64748B) : AppTheme.mutedText,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
          childCount: list.length,
        ),
      ),
    );
  }
}
