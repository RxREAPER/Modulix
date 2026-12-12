import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/timer_theme.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';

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

class _TaskPickerSheetState extends ConsumerState<TaskPickerSheet> {
  String _query = '';
  bool _todayOnly = true;

  @override
  Widget build(BuildContext context) {
    final hub = ref.watch(tasksHubProvider);
    final selectedId = ref.watch(focusTimerProvider).boundTaskId;
    return Container(
      height: MediaQuery.sizeOf(context).height * .78,
      decoration: BoxDecoration(
        color: TasksTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(children: [
          const SizedBox(height: 12),
          Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                  color: AppTheme.borderLight,
                  borderRadius: BorderRadius.circular(4))),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Choose a task',
                        style: AppTheme.headingStyle(
                            fontSize: 23, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text('Choose what to focus on',
                        style:
                            TextStyle(color: AppTheme.mutedText, fontSize: 13)),
                  ])),
              IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close'),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search tasks or projects',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: AppTheme.cardWhite,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide.none),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
            child: Row(children: [
              ChoiceChip(
                  label: const Text('Today'),
                  selected: _todayOnly,
                  onSelected: (_) => setState(() => _todayOnly = true)),
              const SizedBox(width: 8),
              ChoiceChip(
                  label: const Text('All tasks'),
                  selected: !_todayOnly,
                  onSelected: (_) => setState(() => _todayOnly = false)),
            ]),
          ),
          Expanded(
              child: hub.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(
                child: Text('Could not load tasks',
                    style: TextStyle(color: AppTheme.mutedText))),
            data: (state) {
              final source = _todayOnly ? state.todayTasks : state.tasks;
              final tasks = source.where((task) {
                if (task.isCompleted) return false;
                final project = task.projectId == null
                    ? null
                    : state.projectById(task.projectId!);
                if (project != null && project.isArchived) return false;
                return _query.isEmpty ||
                    task.title.toLowerCase().contains(_query) ||
                    (project?.displayName.toLowerCase().contains(_query) ??
                        false);
              }).toList();
              tasks.sort((a, b) {
                final aGroup = a.projectId == null
                    ? ''
                    : state.projectById(a.projectId!)?.displayName ?? '';
                final bGroup = b.projectId == null
                    ? ''
                    : state.projectById(b.projectId!)?.displayName ?? '';
                return aGroup.compareTo(bGroup);
              });
              if (tasks.isEmpty) {
                return Center(
                    child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                      _query.isNotEmpty
                          ? 'No matching tasks'
                          : _todayOnly
                              ? 'No tasks scheduled for today'
                              : 'No unfinished tasks',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.mutedText)),
                ));
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                itemCount: tasks.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final task = tasks[index];
                  final project = task.projectId == null
                      ? null
                      : state.projectById(task.projectId!);
                  final group = project?.displayName ?? 'Standalone tasks';
                  final previous = index == 0 ? null : tasks[index - 1];
                  final previousGroup = previous == null
                      ? null
                      : previous.projectId == null
                          ? 'Standalone tasks'
                          : state
                                  .projectById(previous.projectId!)
                                  ?.displayName ??
                              'Standalone tasks';
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (group != previousGroup)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
                            child: Text(group,
                                style: TextStyle(
                                    color: AppTheme.mutedText,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700)),
                          ),
                        Material(
                          color: AppTheme.cardWhite,
                          borderRadius: BorderRadius.circular(15),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () {
                              widget.onSelect(SelectedTaskInfo(
                                subjectId: project?.subjectId ?? 'tasks',
                                subjectName:
                                    project?.displayName ?? 'Standalone task',
                                topicId: task.id,
                                topicTitle: task.title,
                                chapterName: project?.unitName ?? '',
                                topicType: 'task',
                                presetDurationMins: task.estimatedMinutes,
                              ));
                              Navigator.pop(context);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 13),
                              decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                      color: selectedId == task.id
                                          ? AppTheme.accentPrimary
                                          : AppTheme.borderLight)),
                              child: Row(children: [
                                Container(
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                      color: AppTheme.accentPrimary
                                          .withValues(alpha: .10),
                                      borderRadius: BorderRadius.circular(12)),
                                  child: Icon(
                                      task.moduleId != null
                                          ? Icons.play_circle_outline_rounded
                                          : project != null
                                              ? Icons.folder_outlined
                                              : Icons.notes_rounded,
                                      color: AppTheme.accentPrimary,
                                      size: 21),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(task.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              color: AppTheme.inkForeground,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600)),
                                      const SizedBox(height: 4),
                                      Text(
                                          [
                                            if (task.moduleId != null)
                                              'Video module'
                                            else if (project != null)
                                              'Project task'
                                            else
                                              'Personal task',
                                            if (task.estimatedMinutes != null &&
                                                task.estimatedMinutes! > 0)
                                              '${task.estimatedMinutes} min'
                                          ].join(' · '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              color: AppTheme.mutedText,
                                              fontSize: 12)),
                                    ])),
                                if (selectedId == task.id)
                                  Icon(Icons.check_rounded,
                                      color: AppTheme.accentPrimary)
                                else
                                  Icon(Icons.chevron_right_rounded,
                                      color: AppTheme.mutedText),
                              ]),
                            ),
                          ),
                        ),
                      ]);
                },
              );
            },
          )),
        ]),
      ),
    );
  }
}
