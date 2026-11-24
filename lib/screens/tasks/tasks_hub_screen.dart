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
import '../../widgets/timer/task_timer_launcher.dart';

/// Redesigned Tasks Hub Screen featuring the Modulix stationery aesthetic,
/// segmented horizon pills (Today, Tomorrow, This Week, 7-Day Log),
/// rich squircle task cards, inline quick-add composer, and rolling archive.
class TasksHubScreen extends ConsumerStatefulWidget {
  const TasksHubScreen({super.key});

  @override
  ConsumerState<TasksHubScreen> createState() => _TasksHubScreenState();
}

class _TasksHubScreenState extends ConsumerState<TasksHubScreen> {
  // 0: Today, 1: Tomorrow, 2: This Week, 3: 7-Day Log
  int _selectedTab = 0;

  final TextEditingController _quickAddController = TextEditingController();
  final FocusNode _quickAddFocus = FocusNode();
  int _selectedEstimateMinutes = 25;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _quickAddController.dispose();
    _quickAddFocus.dispose();
    super.dispose();
  }

  DateTime _targetDueDateForSelectedTab() {
    final now = DateTime.now();
    switch (_selectedTab) {
      case 1:
        return now.add(const Duration(days: 1));
      case 2:
        return now.add(const Duration(days: 3));
      case 0:
      default:
        return now;
    }
  }

  Future<void> _handleQuickAdd() async {
    final text = _quickAddController.text.trim();
    if (text.isEmpty || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    try {
      final now = DateTime.now();
      final newTask = TaskItem(
        id: 'task_${now.microsecondsSinceEpoch}',
        title: text,
        dueDate: _targetDueDateForSelectedTab(),
        estimatedMinutes: _selectedEstimateMinutes,
        createdAt: now,
        updatedAt: now,
      );

      await ref.read(tasksHubProvider.notifier).addTask(newTask);
      _quickAddController.clear();
      _quickAddFocus.unfocus();
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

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
            error: (err, _) => Center(
              child: Text(
                'Error: $err',
                style: TextStyle(color: AppTheme.mutedText),
              ),
            ),
            data: (state) {
              return Column(
                children: [
                  _buildHeader(context, isDark),
                  _buildHorizonPillBar(state, isDark),
                  Expanded(
                    child: _selectedTab == 3
                        ? _build7DayLogTab(state, isDark)
                        : _buildHorizonTasksTab(state, isDark),
                  ),
                  if (_selectedTab != 3) _buildQuickAddComposer(isDark),
                ],
              );
            },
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
                  'Tasks & Study Queues',
                  style: AppTheme.headingStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Daily targets · Horizons · 7-day rolling archive',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                  ),
                ),
              ],
            ),
          ),
          ApplePressable(
            onTap: () {
              HapticFeedback.selectionClick();
              if (_selectedTab == 3) {
                setState(() => _selectedTab = 0);
              }
              _quickAddFocus.requestFocus();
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
                    'Add',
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

  Widget _buildHorizonPillBar(TasksHubState state, bool isDark) {
    final tabs = [
      {'label': 'Today', 'count': state.todayTasks.length},
      {'label': 'Tomorrow', 'count': state.tomorrowTasks.length},
      {'label': 'This Week', 'count': state.thisWeekTasks.length},
      {'label': '7-Day Log', 'count': state.completedPast7Days.length},
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF0F172A).withValues(alpha: 0.6)
              : AppTheme.cardWhite.withValues(alpha: 0.85),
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
          children: List.generate(tabs.length, (index) {
            final isSelected = _selectedTab == index;
            final item = tabs[index];
            final label = item['label'] as String;
            final count = item['count'] as int;

            return Expanded(
              child: ApplePressable(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedTab = index);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 8),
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
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? (isDark ? Colors.white : AppTheme.inkForeground)
                                : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
                          ),
                        ),
                        if (count > 0) ...[
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? (index == 3
                                      ? const Color(0xFF10B981).withValues(alpha: 0.2)
                                      : AppTheme.accentPrimary.withValues(alpha: 0.18))
                                  : (isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : Colors.black.withValues(alpha: 0.06)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$count',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? (index == 3
                                        ? const Color(0xFF10B981)
                                        : AppTheme.accentPrimary)
                                    : (isDark
                                        ? const Color(0xFF94A3B8)
                                        : AppTheme.mutedText),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildHorizonTasksTab(TasksHubState state, bool isDark) {
    List<TaskItem> tasks;
    String horizonTitle;

    switch (_selectedTab) {
      case 1:
        tasks = state.tomorrowTasks;
        horizonTitle = 'Tomorrow';
        break;
      case 2:
        tasks = state.thisWeekTasks;
        horizonTitle = 'This Week';
        break;
      case 0:
      default:
        tasks = state.todayTasks;
        horizonTitle = 'Today';
        break;
    }

    final overdueTasks = _selectedTab == 0 ? state.overdueTasks : <TaskItem>[];

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        if (overdueTasks.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: isDark ? 0.15 : 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.3),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: Color(0xFFEF4444),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${overdueTasks.length} overdue ${overdueTasks.length == 1 ? "task" : "tasks"} need attention',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final task = overdueTasks[index];
                return _buildTaskCard(task, state, isDark, isOverdue: true);
              },
              childCount: overdueTasks.length,
            ),
          ),
        ],

        if (tasks.isEmpty && overdueTasks.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _buildEmptyState(horizonTitle, isDark),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final task = tasks[index];
                  return _buildTaskCard(task, state, isDark);
                },
                childCount: tasks.length,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTaskCard(
    TaskItem task,
    TasksHubState state,
    bool isDark, {
    bool isOverdue = false,
  }) {
    final project = task.projectId != null ? state.projectById(task.projectId!) : null;

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) {
        HapticFeedback.mediumImpact();
        final deletedTask = task;
        ref.read(tasksHubProvider.notifier).deleteTask(task.id);
        ModulixToast.show(
          context,
          message: 'Task removed',
          actionLabel: 'Undo',
          onAction: () {
            ref.read(tasksHubProvider.notifier).addTask(deletedTask);
          },
        );
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 8),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: Color(0xFFEF4444),
          size: 22,
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark
              ? const Color(0xFF1E293B)
              : AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isOverdue
                ? const Color(0xFFEF4444).withValues(alpha: 0.35)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppTheme.borderLight),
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
            // Checkbox squircle
            ApplePressable(
              onTap: () {
                HapticFeedback.lightImpact();
                ref.read(tasksHubProvider.notifier).toggleComplete(task.id);
              },
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: task.isCompleted
                        ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                        : (isDark ? const Color(0xFF64748B) : const Color(0xFFCBD5E1)),
                    width: 1.6,
                  ),
                  color: task.isCompleted
                      ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                      : Colors.transparent,
                ),
                child: task.isCompleted
                    ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                    : null,
              ),
            ),
            const SizedBox(width: 12),

            // Title & meta details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    task.title,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: task.isCompleted
                          ? (isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8))
                          : (isDark ? Colors.white : AppTheme.inkForeground),
                      decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                      decorationColor: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (project != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : AppTheme.parchmentSurface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.10)
                                  : AppTheme.borderLight,
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            project.name,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: isDark ? const Color(0xFFCBD5E1) : AppTheme.inkForeground,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (task.estimatedMinutes != null && task.estimatedMinutes! > 0) ...[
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
                        const SizedBox(width: 6),
                      ],
                      if (isOverdue) ...[
                        const Text(
                          'Overdue',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFEF4444),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // Play focus launcher button
            ApplePressable(
              onTap: () => TaskTimerLauncher.launch(context, ref, task),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppTheme.accentPrimary.withValues(alpha: 0.22)
                      : AppTheme.accentPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.accentPrimary.withValues(alpha: 0.3),
                    width: 0.8,
                  ),
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 19,
                  color: AppTheme.accentPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAddComposer(bool isDark) {
    final durations = [15, 25, 45, 60];

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom > 0
            ? MediaQuery.of(context).viewInsets.bottom + 12
            : MediaQuery.paddingOf(context).bottom + 14,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E293B).withValues(alpha: 0.98)
            : AppTheme.cardWhite.withValues(alpha: 0.98),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : AppTheme.borderLight,
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0F172A).withValues(alpha: 0.55)
                        : AppTheme.parchmentSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : AppTheme.borderLight,
                      width: 0.8,
                    ),
                  ),
                  child: TextField(
                    controller: _quickAddController,
                    focusNode: _quickAddFocus,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _handleQuickAdd(),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.white : AppTheme.inkForeground,
                    ),
                    decoration: InputDecoration(
                      hintText: _selectedTab == 0
                          ? 'Quick target: e.g. Pathology Robbins Ch. 3...'
                          : _selectedTab == 1
                              ? 'Plan for Tomorrow: e.g. Pharmacology ANS...'
                              : 'This Week target: e.g. Microbiology Bacteriology...',
                      hintStyle: TextStyle(
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        color: isDark ? const Color(0xFF64748B) : AppTheme.mutedText,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ApplePressable(
                onTap: _handleQuickAdd,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: AppTheme.accentPrimary,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.accentPrimary.withValues(alpha: 0.28),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_rounded,
                              color: AppTheme.onAccent,
                              size: 17,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Add Target',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.onAccent,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'Session Pace:',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                ),
              ),
              const SizedBox(width: 8),
              for (final dur in durations) ...[
                ApplePressable(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedEstimateMinutes = dur);
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: _selectedEstimateMinutes == dur
                          ? AppTheme.accentPrimary.withValues(alpha: isDark ? 0.25 : 0.15)
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : AppTheme.parchmentSurface),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _selectedEstimateMinutes == dur
                            ? AppTheme.accentPrimary
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : AppTheme.borderLight),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      '${dur}m',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: _selectedEstimateMinutes == dur
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: _selectedEstimateMinutes == dur
                            ? AppTheme.accentPrimary
                            : (isDark ? const Color(0xFFCBD5E1) : AppTheme.mutedText),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String horizon, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : AppTheme.cardWhite,
            borderRadius: BorderRadius.circular(20),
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
                  Icons.check_circle_outline_rounded,
                  size: 28,
                  color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'All caught up for $horizon',
                style: AppTheme.headingStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : AppTheme.inkForeground,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'No pending study targets scheduled. Add a target below or build a subject project.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                ),
              ),
              const SizedBox(height: 18),
              ApplePressable(
                onTap: () => _quickAddFocus.requestFocus(),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : AppTheme.parchmentSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : AppTheme.borderLight,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add_rounded,
                        size: 16,
                        color: AppTheme.accentPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Plan a target for $horizon',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.inkForeground,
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

  Widget _build7DayLogTab(TasksHubState state, bool isDark) {
    final todayList = state.todayCompletedLog;
    final yesterdayList = state.yesterdayCompletedTasks;
    final olderList = state.olderCompletedTasks;
    final totalCount = todayList.length + yesterdayList.length + olderList.length;

    if (totalCount == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : AppTheme.cardWhite,
              borderRadius: BorderRadius.circular(20),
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
                    Icons.history_rounded,
                    size: 28,
                    color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'No completed tasks yet',
                  style: AppTheme.headingStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tasks completed over the past 7 days will be retained here before graduation.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : Colors.black.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : AppTheme.borderLight,
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.verified_outlined,
                    size: 16,
                    color: Color(0xFF10B981),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Completed tasks are retained in this rolling 7-day log before permanent graduation.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        if (todayList.isNotEmpty) ...[
          _buildLogSectionHeader('Completed Today', todayList.length, isDark),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildCompletedCard(todayList[index], isDark),
                childCount: todayList.length,
              ),
            ),
          ),
        ],

        if (yesterdayList.isNotEmpty) ...[
          _buildLogSectionHeader('Completed Yesterday', yesterdayList.length, isDark),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildCompletedCard(yesterdayList[index], isDark),
                childCount: yesterdayList.length,
              ),
            ),
          ),
        ],

        if (olderList.isNotEmpty) ...[
          _buildLogSectionHeader('Past 7 Days', olderList.length, isDark),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildCompletedCard(olderList[index], isDark),
                childCount: olderList.length,
              ),
            ),
          ),
        ],

        const SliverToBoxAdapter(
          child: SizedBox(height: 32),
        ),
      ],
    );
  }

  Widget _buildLogSectionHeader(String title, int count, bool isDark) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
              ),
            ),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompletedCard(TaskItem task, bool isDark) {
    final completedDate = task.completedAt ?? task.updatedAt;
    final timeStr = DateFormat('h:mm a').format(completedDate);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E293B).withValues(alpha: 0.4)
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : AppTheme.borderLight,
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          // Green completed squircle
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: const Color(0xFF10B981),
                width: 1.5,
              ),
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 16,
              color: Color(0xFF10B981),
            ),
          ),
          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  task.title,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.lineThrough,
                    color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                    decorationColor: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Completed at $timeStr',
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Restore Button
          ApplePressable(
            onTap: () {
              HapticFeedback.lightImpact();
              ref.read(tasksHubProvider.notifier).toggleComplete(task.id);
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
}
