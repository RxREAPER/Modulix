import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/task_item.dart';
import '../../models/task_project.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../feedback/modulix_toast.dart';

/// Modal quick-add sheet redesigned to authentic Modulix stationery aesthetics.
/// Strictly NO timer chips or duration pills. Clean typography, date chips,
/// project selector, priority flag, and full-width creation button.
class TasksQuickAddSheet extends ConsumerStatefulWidget {
  final DateTime? initialDueDate;
  final String? initialProjectId;
  final TaskItem? task;

  const TasksQuickAddSheet({
    super.key,
    this.initialDueDate,
    this.initialProjectId,
    this.task,
  });

  static Future<void> show(
    BuildContext context, {
    DateTime? initialDueDate,
    String? initialProjectId,
    TaskItem? task,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TasksQuickAddSheet(
        initialDueDate: initialDueDate,
        initialProjectId: initialProjectId,
        task: task,
      ),
    );
  }

  @override
  ConsumerState<TasksQuickAddSheet> createState() => _TasksQuickAddSheetState();
}

class _TasksQuickAddSheetState extends ConsumerState<TasksQuickAddSheet> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  DateTime? _dueDate;
  String? _projectId;
  TaskItemPriority _priority = TaskItemPriority.p4low;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.task?.title ?? '';
    _dueDate = widget.task != null
        ? widget.task!.dueDate
        : widget.initialDueDate ??
            (widget.initialProjectId == null
                ? null
                : MetricsService.studyDayDate(
                    ref.read(appStateProvider).valueOrNull?.dayStartHour ?? 5));
    _projectId = widget.task?.projectId ?? widget.initialProjectId;
    _priority = widget.task?.priority ?? TaskItemPriority.p4low;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _controller.text.trim();
    if (title.isEmpty || _isSubmitting) return;
    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();
    final notifier = ref.read(tasksHubProvider.notifier);
    final task = widget.task?.copyWith(
          title: title,
          dueDate: _dueDate,
          projectId: _projectId,
          priority: _priority,
          updatedAt: DateTime.now(),
        ) ??
        TasksHubNotifier.buildNewTask(
          title: title,
          dueDate: _dueDate,
          projectId: _projectId,
          priority: _priority,
        );
    try {
      if (widget.task == null) {
        await notifier.addTask(task);
      } else {
        await notifier.updateTask(task);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        ModulixToast.show(
          context,
          title: 'Couldn’t save task',
          message: 'Your draft is still here. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hub = ref.watch(tasksHubProvider);
    final projects = hub.valueOrNull?.projects
            .where(
              (project) => !project.isArchived || project.id == _projectId,
            )
            .toList() ??
        <TaskProject>[];
    final project = projects.where((p) => p.id == _projectId).firstOrNull;
    final canSubmit = _controller.text.trim().isNotEmpty && !_isSubmitting;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: TasksTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: TasksTheme.sheetShadow,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                      child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                              color: AppTheme.borderLight,
                              borderRadius: BorderRadius.circular(4)))),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                        child: Text(
                            widget.task == null ? 'New task' : 'Edit task',
                            style: AppTheme.headingStyle(
                                fontSize: 19, fontWeight: FontWeight.w700))),
                    IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                        tooltip: 'Close'),
                  ]),
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.cardWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.borderLight),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: .035),
                            blurRadius: 12,
                            offset: const Offset(0, 3))
                      ],
                    ),
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 15, 14, 12),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.radio_button_unchecked_rounded,
                                  color: AppTheme.accentPrimary, size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: TextField(
                                controller: _controller,
                                focusNode: _focusNode,
                                onChanged: (_) => setState(() {}),
                                maxLength: 120,
                                minLines: 1,
                                maxLines: 3,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _submit(),
                                decoration: const InputDecoration(
                                    hintText: 'What do you want to do?',
                                    border: InputBorder.none,
                                    counterText: '',
                                    isDense: true,
                                    filled: false,
                                    contentPadding: EdgeInsets.zero),
                              )),
                            ]),
                      ),
                      Divider(
                          height: 1, indent: 46, color: AppTheme.borderLight),
                      _choiceRow(
                        icon: Icons.folder_outlined,
                        title: project?.displayName ?? 'Standalone task',
                        onTap: hub.isLoading || hub.hasError
                            ? null
                            : () => _pickProject(projects),
                      ),
                    ]),
                  ),
                  if (hub.isLoading) const LinearProgressIndicator(),
                  if (hub.hasError)
                    Text('Could not load projects',
                        style: TextStyle(color: AppTheme.mutedText)),
                  const SizedBox(height: 8),
                  SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: canSubmit ? _submit : null,
                        child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Text(widget.task == null
                                ? 'Add task'
                                : 'Save changes')),
                      )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choiceRow(
      {required IconData icon,
      required String title,
      required VoidCallback? onTap}) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            Icon(icon, color: AppTheme.accentPrimary),
            const SizedBox(width: 12),
            Expanded(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13))),
            Icon(Icons.chevron_right_rounded, color: AppTheme.mutedText),
          ]),
        ),
      ),
    );
  }

  Future<void> _pickProject(List<TaskProject> projects) async {
    HapticFeedback.selectionClick();
    final isDark = AppTheme.current.isDark;
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: BoxDecoration(
          color: TasksTheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.1)
                : AppTheme.borderLight,
            width: 0.8,
          ),
        ),
        child: SafeArea(
          child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .65),
              child: ListView(
                shrinkWrap: true,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 8),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  ListTile(
                    leading: Icon(
                      Icons.cancel_outlined,
                      size: 20,
                      color:
                          isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                    ),
                    title: Text(
                      'Standalone task',
                      style: TextStyle(
                        fontSize: 15,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : AppTheme.mutedText,
                      ),
                    ),
                    onTap: () => Navigator.pop(context, ''),
                  ),
                  ...projects.map(
                    (p) => ListTile(
                      leading: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _hexToColor(p.colorHex),
                        ),
                      ),
                      title: Text(
                        p.displayName,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white : AppTheme.inkForeground,
                        ),
                      ),
                      onTap: () => Navigator.pop(context, p.id),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              )),
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _projectId = result.isEmpty ? null : result;
        if (widget.task == null && _projectId != null && _dueDate == null) {
          _dueDate = MetricsService.studyDayDate(
              ref.read(appStateProvider).valueOrNull?.dayStartHour ?? 5);
        }
      });
    }
  }

  static Color _hexToColor(String hex) {
    try {
      final clean = hex.replaceAll('#', '');
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return AppTheme.accentPrimary;
    }
  }
}
