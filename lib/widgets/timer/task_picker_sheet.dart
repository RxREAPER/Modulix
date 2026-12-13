import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/timer_theme.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/syllabus_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../tasks/project_overview_card.dart';

class SelectedTaskInfo {
  final String subjectId;
  final String subjectName;
  final String? topicId;
  final String? boundTaskId;
  final String topicTitle;
  final String chapterName;
  final String topicType; // 'video' | 'task' | 'standalone'
  final int? presetDurationMins;

  const SelectedTaskInfo({
    required this.subjectId,
    required this.subjectName,
    this.topicId,
    this.boundTaskId,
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
              final source = _todayOnly
                  ? [...state.overdueTasks, ...state.todayTasks]
                  : state.tasks;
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
                final byName = aGroup.compareTo(bGroup);
                if (byName != 0) return byName;
                return (a.projectId ?? '').compareTo(b.projectId ?? '');
              });
              if (tasks.isEmpty) {
                return Center(
                    child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                      _query.isNotEmpty
                          ? 'No matching tasks'
                          : _todayOnly
                              ? 'No tasks due today or overdue'
                              : 'No unfinished tasks',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.mutedText)),
                ));
              }
              final projectAccents =
                  ProjectOverviewCard.accentsFor(state.activeProjects);
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                itemCount: tasks.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final task = tasks[index];
                  final project = task.projectId == null
                      ? null
                      : state.projectById(task.projectId!);
                  final editionTag = task.tags
                      .where((tag) => tag.startsWith('modulix:edition:'))
                      .firstOrNull;
                  final edition =
                      editionTag?.substring('modulix:edition:'.length);
                  final video = task.moduleId == null
                      ? null
                      : ref
                          .watch(moduleVideoProvider(
                              (edition: edition, id: task.moduleId!)))
                          .valueOrNull;
                  final projectSubject = project?.subjectId?.trim();
                  final videoSubject = video?.subjectId.trim();
                  final subjectId =
                      projectSubject != null && projectSubject.isNotEmpty
                          ? projectSubject
                          : videoSubject != null && videoSubject.isNotEmpty
                              ? videoSubject
                              : 'tasks';
                  final dayLabel = task.dueDate == null
                      ? null
                      : task.isDueToday(state.dayStartHour)
                          ? 'Today'
                          : task.isOverdue(state.dayStartHour)
                              ? 'Overdue'
                              : task.isDueTomorrow(state.dayStartHour)
                                  ? 'Tomorrow'
                                  : DateFormat.MMMd().format(task.dueDate!);
                  final projectAccent =
                      projectAccents[project?.id] ?? AppTheme.accentPrimary;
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
                        if (index == 0 ||
                            task.projectId != previous?.projectId ||
                            group != previousGroup)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
                            child: Row(children: [
                              Container(
                                  width: 4,
                                  height: 16,
                                  decoration: BoxDecoration(
                                      color: projectAccent,
                                      borderRadius: BorderRadius.circular(4))),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(group,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: AppTheme.mutedText,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700))),
                            ]),
                          ),
                        Material(
                          color: AppTheme.cardWhite,
                          borderRadius: BorderRadius.circular(15),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () {
                              widget.onSelect(SelectedTaskInfo(
                                subjectId: subjectId,
                                subjectName:
                                    project?.displayName ?? 'Standalone task',
                                topicId: task.moduleId ?? task.id,
                                boundTaskId: task.id,
                                topicTitle: task.title,
                                chapterName: project?.unitName ?? '',
                                topicType:
                                    task.moduleId == null ? 'task' : 'video',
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
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                      color:
                                          projectAccent.withValues(alpha: .10),
                                      borderRadius: BorderRadius.circular(12)),
                                  child: video != null
                                      ? Text(
                                          '${video.assignedNumber ?? video.serialNumber}',
                                          style: TextStyle(
                                              color: projectAccent,
                                              fontWeight: FontWeight.w800))
                                      : Icon(
                                          task.moduleId != null
                                              ? Icons
                                                  .play_circle_outline_rounded
                                              : project != null
                                                  ? Icons.folder_outlined
                                                  : Icons.notes_rounded,
                                          color: projectAccent,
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
                                            if (video != null)
                                              'Video ${video.assignedNumber ?? video.serialNumber}'
                                            else if (task.moduleId != null)
                                              'Video module'
                                            else if (project != null)
                                              'Project task'
                                            else
                                              'Personal task',
                                            if (dayLabel != null) dayLabel,
                                            if (video != null &&
                                                video.durationLabel.isNotEmpty)
                                              video.durationLabel
                                            else if (task.estimatedMinutes !=
                                                    null &&
                                                task.estimatedMinutes! > 0)
                                              '${task.estimatedMinutes} min estimate'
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
