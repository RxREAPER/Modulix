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
import '../animations/apple_pressable.dart';

/// Minimal quick-add sheet that docks above the soft keyboard.
/// Pure white surface, single-line text input, due date, project selector,
/// and priority picker. No tags, no under-text, no sketch borders.
class TasksQuickAddSheet extends ConsumerStatefulWidget {
  final DateTime? initialDueDate;
  final String? initialProjectId;

  const TasksQuickAddSheet({
    super.key,
    this.initialDueDate,
    this.initialProjectId,
  });

  @override
  ConsumerState<TasksQuickAddSheet> createState() => _TasksQuickAddSheetState();
}

class _TasksQuickAddSheetState extends ConsumerState<TasksQuickAddSheet> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  DateTime? _dueDate;
  String? _projectId;
  TaskItemPriority _priority = TaskItemPriority.p4low;
  String? _selectedType;
  int? _estimatedMinutes;

  static const _taskTypes = [
    (name: 'Video', icon: Icons.play_circle_outline_rounded, duration: 35, color: Color(0xFF3B82F6)),
    (name: 'Q-Bank', icon: Icons.quiz_outlined, duration: 40, color: Color(0xFF10B981)),
    (name: 'Notes', icon: Icons.description_outlined, duration: 25, color: Color(0xFFF59E0B)),
    (name: 'Revision', icon: Icons.replay_rounded, duration: 20, color: Color(0xFF8B5CF6)),
  ];

  @override
  void initState() {
    super.initState();
    _dueDate = widget.initialDueDate;
    _projectId = widget.initialProjectId;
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
    if (title.isEmpty) return;
    final notifier = ref.read(tasksHubProvider.notifier);
    final task = TasksHubNotifier.buildNewTask(
      title: title,
      dueDate: _dueDate,
      projectId: _projectId,
      priority: _priority,
      estimatedMinutes: _estimatedMinutes,
      tags: _selectedType != null ? [_selectedType!] : const [],
    );
    await notifier.addTask(task);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(
        tasksHubProvider.select((s) => s.value?.projects ?? []));
    final dayStartHour = ref.watch(
        appStateProvider.select((s) => s.valueOrNull?.dayStartHour ?? 5));
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    final isDark = AppTheme.current.isDark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : AppTheme.cardWhite,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.10) : AppTheme.borderLight,
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.only(bottom: bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : AppTheme.borderLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Text input row
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
              child: Row(
                children: [
                  Icon(
                    Icons.circle_outlined,
                    size: 20,
                    color: isDark ? const Color(0xFF64748B) : AppTheme.mutedText,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      maxLength: 120,
                      buildCounter: (_, {required currentLength, required isFocused, required maxLength}) => null,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                        color: isDark ? Colors.white : AppTheme.inkForeground,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Add a study target...',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                        hintStyle: TextStyle(
                          fontSize: 15,
                          fontStyle: FontStyle.italic,
                          color: isDark ? const Color(0xFF64748B) : AppTheme.mutedText,
                        ),
                      ),
                    ),
                  ),
                  ApplePressable(
                    onTap: _submit,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppTheme.accentPrimary,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Tactile Task Type Selector Pills (Video, Q-Bank, Notes, Revision)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: _taskTypes.map((type) {
                    final isSelected = _selectedType == type.name;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ApplePressable(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            if (_selectedType == type.name) {
                              _selectedType = null;
                              _estimatedMinutes = null;
                            } else {
                              _selectedType = type.name;
                              _estimatedMinutes = type.duration;
                            }
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? type.color.withValues(alpha: 0.15)
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.05)
                                    : AppTheme.parchmentSurface),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: isSelected
                                  ? type.color.withValues(alpha: 0.6)
                                  : (isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : AppTheme.borderLight),
                              width: isSelected ? 1.4 : 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                type.icon,
                                size: 14,
                                color: isSelected
                                    ? type.color
                                    : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '${type.name} · ${type.duration}m',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  color: isSelected
                                      ? type.color
                                      : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            Divider(
              height: 1,
              color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight,
            ),

            // Accessory bar
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  // Due date
                  _AccessoryChip(
                    icon: Icons.calendar_today_outlined,
                    label: _dueDate == null
                        ? 'Date'
                        : _formatDate(_dueDate!, dayStartHour),
                    isActive: _dueDate != null,
                    onTap: _pickDate,
                  ),
                  const SizedBox(width: 6),

                  // Priority
                  _AccessoryChip(
                    icon: Icons.flag_outlined,
                    label: _priority == TaskItemPriority.p4low
                        ? 'Priority'
                        : _priority.label,
                    isActive: _priority != TaskItemPriority.p4low,
                    accentColor: _priority == TaskItemPriority.p4low
                        ? null
                        : TasksTheme.priorityColor(_priority.level),
                    onTap: _pickPriority,
                  ),
                  const SizedBox(width: 6),

                  // Project
                  if (projects.isNotEmpty)
                    _AccessoryChip(
                      icon: Icons.folder_outlined,
                      label: _projectId == null
                          ? 'Project'
                          : (projects
                                  .where((p) => p.id == _projectId)
                                  .firstOrNull
                                  ?.name ??
                              'Project'),
                      isActive: _projectId != null,
                      onTap: () => _pickProject(projects),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      builder: (ctx, child) => Theme(
        data: TasksTheme.themeData,
        child: child!,
      ),
    );
    if (picked != null) setState(() => _dueDate = picked);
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
          color: isDark ? const Color(0xFF1E293B) : AppTheme.cardWhite,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.1) : AppTheme.borderLight,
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
          color: isDark ? const Color(0xFF1E293B) : AppTheme.cardWhite,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.1) : AppTheme.borderLight,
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
                    color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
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

  static String _formatDate(DateTime d, [int dayStartHour = 5]) {
    final studyDate = MetricsService.studyDayDate(dayStartHour);
    final tomorrow = studyDate.add(const Duration(days: 1));
    final dd = DateTime(d.year, d.month, d.day);
    if (dd == studyDate) return 'Today';
    if (dd == tomorrow) return 'Tomorrow';
    return '${d.month}/${d.day}';
  }

  static Color _hexToColor(String hex) {
    try {
      final clean = hex.replaceAll('#', '');
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return TasksTheme.textTertiary;
    }
  }
}

class _AccessoryChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final Color? accentColor;
  final VoidCallback onTap;

  const _AccessoryChip({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final fg = isActive
        ? (accentColor ?? AppTheme.accentPrimary)
        : (isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText);
    return ApplePressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isActive
              ? (accentColor ?? AppTheme.accentPrimary).withValues(alpha: 0.14)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : AppTheme.parchmentSurface),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isActive
                ? (accentColor ?? AppTheme.accentPrimary).withValues(alpha: 0.4)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppTheme.borderLight),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(label, style: TextStyle(fontSize: 12, color: fg, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}
