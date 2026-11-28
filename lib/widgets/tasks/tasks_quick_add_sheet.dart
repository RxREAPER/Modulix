import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/task_item.dart';
import '../../models/task_project.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../animations/apple_pressable.dart';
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
    _dueDate = widget.task?.dueDate ?? widget.initialDueDate;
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
    ) ?? TasksHubNotifier.buildNewTask(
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
    final projects =
        ref.watch(tasksHubProvider.select((s) => s.value?.projects ?? []));
    final dayStartHour = ref.watch(
        appStateProvider.select((s) => s.valueOrNull?.dayStartHour ?? 5));
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final isDark = AppTheme.current.isDark;
    final canSubmit = _controller.text.trim().isNotEmpty && !_isSubmitting;

    final today = MetricsService.studyDayDate(dayStartHour);
    final tomorrow = today.add(const Duration(days: 1));

    return Container(
      decoration: BoxDecoration(
        color: TasksTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : AppTheme.borderLight,
          width: 0.8,
        ),
        boxShadow: TasksTheme.sheetShadow,
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 10, bottom: 10),
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : AppTheme.borderLight,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // Header Row
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                    widget.task == null ? 'New task' : 'Edit task',
                        style: AppTheme.headingStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: isDark ? Colors.white : AppTheme.inkForeground,
                        ),
                      ),
                      ApplePressable(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : AppTheme.parchmentSurface,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.1)
                                  : AppTheme.borderLight,
                              width: 0.8,
                            ),
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 15,
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : AppTheme.mutedText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : AppTheme.borderLight,
                ),

                // Text input container
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : AppTheme.parchmentSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : AppTheme.borderLight,
                        width: 0.8,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.circle_outlined,
                            size: 19,
                            color: isDark
                                ? const Color(0xFF64748B)
                                : AppTheme.mutedText,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            onChanged: (_) => setState(() {}),
                            focusNode: _focusNode,
                            maxLength: 120,
                            maxLines: 2,
                            minLines: 1,
                            buildCounter: (_,
                                    {required currentLength,
                                    required isFocused,
                                    required maxLength}) =>
                                null,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? Colors.white
                                  : AppTheme.inkForeground,
                            ),
                            decoration: InputDecoration(
                              hintText: 'What are you studying today?',
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              hintStyle: TextStyle(
                                fontSize: 15,
                                fontStyle: FontStyle.italic,
                                color: isDark
                                    ? const Color(0xFF64748B)
                                    : AppTheme.mutedText,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 20),
                  childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: Text(
                    'Schedule and details',
                    style: TextStyle(
                      color: AppTheme.mutedText,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  children: [
                    Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      // Today chip
                      _buildDateChip('Today', today, isDark),
                      // Tomorrow chip
                      _buildDateChip('Tomorrow', tomorrow, isDark),
                      // Custom date picker chip
                      _buildCustomDateChip(today, tomorrow, isDark),
                      // Priority picker chip
                      _buildPriorityChip(isDark),
                      // Project selector chip
                      if (projects.isNotEmpty)
                        _buildProjectChip(projects, isDark),
                    ],
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Full-width Creation Button (Point 9)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Semantics(
                    button: true,
                    enabled: canSubmit,
                    child: ApplePressable(
                      onTap: canSubmit ? _submit : null,
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: canSubmit
                              ? TasksTheme.accent
                              : TasksTheme.accentMuted,
                          borderRadius:
                              BorderRadius.circular(TasksTheme.radiusButton),
                          boxShadow: canSubmit
                              ? [
                                  BoxShadow(
                                    color: AppTheme.accentPrimary
                                        .withValues(alpha: 0.28),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.add_task_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.task == null ? 'Add task' : 'Save changes',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDateChip(String label, DateTime targetDate, bool isDark) {
    final isSelected = _dueDate != null &&
        _dueDate!.year == targetDate.year &&
        _dueDate!.month == targetDate.month &&
        _dueDate!.day == targetDate.day;

    return ApplePressable(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _dueDate = isSelected ? null : targetDate;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.accentPrimary.withValues(alpha: 0.14)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : AppTheme.parchmentSurface),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected
                ? AppTheme.accentPrimary
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppTheme.borderLight),
            width: isSelected ? 1.2 : 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_today_outlined,
              size: 13,
              color: isSelected
                  ? AppTheme.accentPrimary
                  : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? AppTheme.accentPrimary
                    : (isDark ? Colors.white : AppTheme.inkForeground),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomDateChip(DateTime today, DateTime tomorrow, bool isDark) {
    final isCustomDate = _dueDate != null &&
        !(_dueDate!.year == today.year &&
            _dueDate!.month == today.month &&
            _dueDate!.day == today.day) &&
        !(_dueDate!.year == tomorrow.year &&
            _dueDate!.month == tomorrow.month &&
            _dueDate!.day == tomorrow.day);

    final label =
        isCustomDate ? DateFormat('dd MMM').format(_dueDate!) : 'Pick Date';

    return ApplePressable(
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: _dueDate ?? now,
          firstDate: now,
          lastDate: now.add(const Duration(days: 365)),
        );
        if (picked != null) {
          setState(() => _dueDate = picked);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: isCustomDate
              ? AppTheme.accentPrimary.withValues(alpha: 0.14)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : AppTheme.parchmentSurface),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isCustomDate
                ? AppTheme.accentPrimary
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppTheme.borderLight),
            width: isCustomDate ? 1.2 : 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.event_outlined,
              size: 13,
              color: isCustomDate
                  ? AppTheme.accentPrimary
                  : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isCustomDate ? FontWeight.w600 : FontWeight.w500,
                color: isCustomDate
                    ? AppTheme.accentPrimary
                    : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
              ),
            ),
            if (isCustomDate) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _dueDate = null);
                },
                child: Icon(
                  Icons.close_rounded,
                  size: 13,
                  color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPriorityChip(bool isDark) {
    final isSet = _priority != TaskItemPriority.p4low;
    final fg = isSet
        ? TasksTheme.priorityColor(_priority.level)
        : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText);

    return ApplePressable(
      onTap: _pickPriority,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: isSet
              ? fg.withValues(alpha: 0.14)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : AppTheme.parchmentSurface),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSet
                ? fg.withValues(alpha: 0.5)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppTheme.borderLight),
            width: isSet ? 1.2 : 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.flag_outlined, size: 13, color: fg),
            const SizedBox(width: 5),
            Text(
              isSet ? _priority.label : 'Priority',
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSet ? FontWeight.w600 : FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProjectChip(List<TaskProject> projects, bool isDark) {
    final currentProject =
        projects.where((p) => p.id == _projectId).firstOrNull;
    final isSet = currentProject != null;

    return ApplePressable(
      onTap: () => _pickProject(projects),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: isSet
              ? AppTheme.accentPrimary.withValues(alpha: 0.14)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : AppTheme.parchmentSurface),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSet
                ? AppTheme.accentPrimary
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppTheme.borderLight),
            width: isSet ? 1.2 : 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSet)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _hexToColor(currentProject.colorHex),
                ),
              )
            else
              Icon(
                Icons.folder_outlined,
                size: 13,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
              ),
            if (!isSet) const SizedBox(width: 5),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Text(
                isSet ? currentProject.name : 'Project',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSet ? FontWeight.w600 : FontWeight.w500,
                  color: isSet
                      ? (isDark ? Colors.white : AppTheme.inkForeground)
                      : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPriority() async {
    HapticFeedback.selectionClick();
    final isDark = AppTheme.current.isDark;
    const levels = TaskItemPriority.values;
    final result = await showModalBottomSheet<TaskItemPriority>(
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              ...levels.map(
                (p) => ListTile(
                  leading: Icon(
                    Icons.flag_rounded,
                    color: TasksTheme.priorityColor(p.level),
                    size: 20,
                  ),
                  title: Text(
                    p.label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: isDark ? Colors.white : AppTheme.inkForeground,
                    ),
                  ),
                  onTap: () => Navigator.pop(context, p),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (result != null) setState(() => _priority = result);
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                  color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                ),
                title: Text(
                  'No track',
                  style: TextStyle(
                    fontSize: 15,
                    color:
                        isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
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
                    p.name,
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
          ),
        ),
      ),
    );
    if (result != null) {
      setState(() => _projectId = result.isEmpty ? null : result);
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
