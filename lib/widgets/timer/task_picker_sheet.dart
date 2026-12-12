import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/timer_theme.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../animations/apple_pressable.dart';

class SelectedTaskInfo {
  final String subjectId;
  final String subjectName;
  final String? topicId;
  final String topicTitle;
  final String chapterName;
  final String topicType; // 'video' | 'task' | 'standalone'
  final int? presetDurationMins;

  const SelectedTaskInfo({
    required this.subjectId,
    required this.subjectName,
    this.topicId,
    required this.topicTitle,
    this.chapterName = '',
    required this.topicType,
    this.presetDurationMins,
  });
}

class TaskPickerSheet extends ConsumerStatefulWidget {
  final ValueChanged<SelectedTaskInfo> onSelect;
  final TimerThemeData? theme;

  const TaskPickerSheet({super.key, required this.onSelect, this.theme});

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<SelectedTaskInfo> onSelect,
    TimerThemeData? theme,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 280),
        reverseDuration: Duration(milliseconds: 220),
      ),
      builder: (ctx) => TaskPickerSheet(onSelect: onSelect, theme: theme),
    );
  }

  @override
  ConsumerState<TaskPickerSheet> createState() => _TaskPickerSheetState();
}

class _TaskPickerSheetState extends ConsumerState<TaskPickerSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final timerTheme = widget.theme ?? ref.watch(focusTimerProvider).theme;
    final accent = timerTheme.accentColor;
    final textPrimary = AppTheme.inkForeground;
    final textSecondary = AppTheme.mutedText;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.72,
          decoration: BoxDecoration(
            color: AppTheme.cardWhite.withValues(alpha: 0.95),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: AppTheme.borderLight,
              width: 1.2,
            ),
          ),
          child: Column(
            children: [
              // Grab handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 4),
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: textSecondary.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Header
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Icon(Icons.track_changes_rounded,
                            color: accent, size: 20),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Select Target',
                            style: AppTheme.headingStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          Text(
                            'Choose a task or project target',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppTheme.parchmentSurface,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 6),

              // Minimalist Pill Tabs
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppTheme.parchmentSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderLight, width: 1.0),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.30),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: Colors.white,
                  unselectedLabelColor: textSecondary,
                  labelStyle: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13),
                  unselectedLabelStyle: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13),
                  tabs: const [
                    Tab(text: 'Today'),
                    Tab(text: 'All tasks'),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: TextField(
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search tasks or projects',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: AppTheme.parchmentSurface,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Tab Views
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // 1. Daily Tasks Tab
                    _buildDailyTasksTab(accent, textPrimary, textSecondary),

                    // 2. Module Based Tasks Tab
                    _buildModuleTasksTab(accent, textPrimary, textSecondary),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDailyTasksTab(
      Color accent, Color textPrimary, Color textSecondary) {
    final tasksHubAsync = ref.watch(tasksHubProvider);
    final tasksHub = tasksHubAsync.valueOrNull ?? const TasksHubState();
    if (tasksHubAsync.isLoading && !tasksHubAsync.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }
    if (tasksHubAsync.hasError && !tasksHubAsync.hasValue) {
      return Center(
          child: Text('Could not load tasks',
              style: TextStyle(color: textSecondary)));
    }
    bool matches(String title, String? project) =>
        _query.isEmpty ||
        title.toLowerCase().contains(_query) ||
        (project?.toLowerCase().contains(_query) ?? false);
    final todayTasks = tasksHub.todayTasks
        .where((t) => matches(
            t.title,
            t.projectId == null
                ? null
                : tasksHub.projectById(t.projectId!)?.displayName))
        .toList();
    final completedTasks = tasksHub.todayCompletedTasks
        .where((t) => matches(
            t.title,
            t.projectId == null
                ? null
                : tasksHub.projectById(t.projectId!)?.displayName))
        .toList();
    final projects = {for (final p in tasksHub.projects) p.id: p};

    if (todayTasks.isEmpty && completedTasks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.checklist_rounded,
                  size: 40, color: textSecondary.withValues(alpha: 0.5)),
              const SizedBox(height: 12),
              Text(
                _query.isEmpty
                    ? 'No tasks scheduled for today'
                    : 'No matching tasks',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Add a task or choose one from a project.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
      children: [
        if (todayTasks.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 2),
            child: Text(
              "TODAY'S TASKS",
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: textSecondary,
              ),
            ),
          ),
          ...todayTasks.map((task) {
            final project =
                task.projectId != null ? projects[task.projectId] : null;
            final durationMins = task.estimatedMinutes;

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ApplePressable(
                pressedScale: 0.98,
                onPressed: () {
                  widget.onSelect(SelectedTaskInfo(
                    subjectId: project?.subjectId ?? 'tasks',
                    subjectName: project?.displayName ?? 'Standalone task',
                    topicId: task.id,
                    topicTitle: task.title,
                    chapterName: project?.unitName ?? '',
                    topicType: 'task',
                    presetDurationMins: durationMins,
                  ));
                  Navigator.pop(context);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.cardWhite,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderLight, width: 1.0),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Icon(Icons.play_arrow_rounded,
                              color: accent, size: 18),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                            if (project != null) ...[
                              const SizedBox(height: 3),
                              Text(
                                project.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: accent,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (durationMins != null && durationMins > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.parchmentSurface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: AppTheme.borderLight, width: 0.8),
                          ),
                          child: Text(
                            '${durationMins}m',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
        if (completedTasks.isNotEmpty) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 2),
            child: Text(
              'COMPLETED TODAY',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: textSecondary,
              ),
            ),
          ),
          ...completedTasks.map((task) {
            return Opacity(
              opacity: 0.55,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.parchmentSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderLight, width: 0.8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_rounded,
                          size: 18, color: Color(0xFF10B981)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          task.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.lineThrough,
                            color: textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildModuleTasksTab(
      Color accent, Color textPrimary, Color textSecondary) {
    final hub = ref.watch(tasksHubProvider);
    return hub.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => Center(
          child: Text('Could not load project tasks',
              style: TextStyle(color: textSecondary))),
      data: (state) {
        final tasks = state.tasks.where((task) {
          if (task.isCompleted) return false;
          final project = task.projectId == null
              ? null
              : state.projectById(task.projectId!);
          if (project != null && project.isArchived) return false;
          return _query.isEmpty ||
              task.title.toLowerCase().contains(_query) ||
              (project?.displayName.toLowerCase().contains(_query) ?? false);
        }).toList();
        if (tasks.isEmpty) {
          return Center(
              child: Text(
                  _query.isEmpty ? 'No unfinished tasks' : 'No matching tasks',
                  style: TextStyle(color: textSecondary)));
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
          itemCount: tasks.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final task = tasks[index];
            final project = task.projectId == null
                ? null
                : state.projectById(task.projectId!);
            return ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              leading: Icon(Icons.play_circle_outline_rounded, color: accent),
              title: Text(task.title,
                  style: TextStyle(
                      color: textPrimary, fontWeight: FontWeight.w600)),
              subtitle: Text(project?.displayName ?? 'Standalone task',
                  style: TextStyle(color: textSecondary)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                widget.onSelect(SelectedTaskInfo(
                  subjectId: project?.subjectId ?? 'tasks',
                  subjectName: project?.displayName ?? 'Standalone task',
                  topicId: task.id,
                  topicTitle: task.title,
                  chapterName: project?.unitName ?? '',
                  topicType: 'task',
                  presetDurationMins: task.estimatedMinutes,
                ));
                Navigator.pop(context);
              },
            );
          },
        );
      },
    );
  }
}
