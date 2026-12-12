import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/task_item.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';

class InlineTaskEntry extends ConsumerStatefulWidget {
  final String? projectId;
  final String? projectName;
  final int studyDayOffset;
  final ValueChanged<TaskItem>? onSaved;

  const InlineTaskEntry({
    super.key,
    this.projectId,
    this.projectName,
    this.studyDayOffset = 0,
    this.onSaved,
  });

  @override
  ConsumerState<InlineTaskEntry> createState() => _InlineTaskEntryState();
}

class _InlineTaskEntryState extends ConsumerState<InlineTaskEntry> {
  final _title = TextEditingController();
  bool _editing = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (_saving || title.isEmpty) return;
    final hub = ref.read(tasksHubProvider).valueOrNull;
    if (hub == null) {
      setState(() => _error = 'Tasks are unavailable. Try again.');
      return;
    }
    final projectId = widget.projectId;
    if (projectId != null && hub.projectById(projectId)?.isArchived != false) {
      setState(() => _error = 'This project is unavailable.');
      return;
    }
    final task = TasksHubNotifier.buildNewTask(
      title: title,
      dueDate: DateUtils.addDaysToDate(
        MetricsService.studyDayDate(hub.dayStartHour),
        widget.studyDayOffset,
      ),
      projectId: projectId,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(tasksHubProvider.notifier).addTask(task);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Couldn’t save task. Try again.';
        });
      }
      return;
    }
    if (!mounted) return;
    _title.clear();
    setState(() {
      _editing = false;
      _saving = false;
    });
    widget.onSaved?.call(task);
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = ref.watch(tasksHubProvider).hasValue;
    final accent = AppTheme.accentPrimary;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _editing
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Semantics(
                    label: 'Task title',
                    child: TextField(
                      controller: _title,
                      autofocus: true,
                      readOnly: _saving,
                      maxLength: 120,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() => _error = null),
                      onSubmitted: (_) => _save(),
                      style: TextStyle(
                        color: AppTheme.inkForeground,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        errorText: _error,
                        errorMaxLines: 2,
                        counterText: '',
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 12,
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: AppTheme.borderLight),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: accent),
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Cancel',
                  onPressed: _saving
                      ? null
                      : () {
                          _title.clear();
                          setState(() {
                            _editing = false;
                            _error = null;
                          });
                        },
                  color: AppTheme.mutedText,
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
                IconButton(
                  tooltip: 'Save task',
                  onPressed:
                      _saving || _title.text.trim().isEmpty ? null : _save,
                  color: accent,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                ),
              ],
            )
          : Row(
              children: [
                Flexible(
                  flex: 6,
                  child: TextButton.icon(
                    onPressed:
                        canAdd ? () => setState(() => _editing = true) : null,
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: Text(
                      widget.projectName == null
                          ? 'Add task'
                          : 'Add task to ${widget.projectName}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Divider(color: AppTheme.borderLight)),
              ],
            ),
    );
  }
}
