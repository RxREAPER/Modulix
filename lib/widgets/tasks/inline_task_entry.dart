import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/task_item.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';

class InlineTaskEntry extends ConsumerStatefulWidget {
  final String? projectId;
  final ValueChanged<TaskItem>? onSaved;

  const InlineTaskEntry({super.key, this.projectId, this.onSaved});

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
      dueDate: MetricsService.studyDayDate(hub.dayStartHour),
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
    const radius = BorderRadius.all(Radius.circular(14));
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _editing
          ? Material(
              color: AppTheme.parchmentSurface,
              borderRadius: radius,
              clipBehavior: Clip.antiAlias,
              child: Container(
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: accent, width: 3)),
                ),
                padding: const EdgeInsets.only(left: 12),
                child: Row(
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
                          decoration: InputDecoration(
                            errorText: _error,
                            errorMaxLines: 2,
                            counterText: '',
                            border: InputBorder.none,
                            filled: false,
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
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: IconButton.filled(
                        tooltip: 'Save task',
                        onPressed: _saving || _title.text.trim().isEmpty
                            ? null
                            : _save,
                        icon: const Icon(Icons.arrow_upward_rounded, size: 19),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : Row(
              children: [
                TextButton.icon(
                  onPressed:
                      canAdd ? () => setState(() => _editing = true) : null,
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: const Text('Add task'),
                ),
                const SizedBox(width: 8),
                Expanded(child: Divider(color: AppTheme.borderLight)),
              ],
            ),
    );
  }
}
