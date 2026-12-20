import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/task_item.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../animations/apple_pressable.dart';

/// Bouncy, spring-animated inline task composer shared by Daily (Today) and
/// every Project card. Morphs smoothly from a tactile pill button into a
/// rounded glowing composer and back.
class InlineTaskEntry extends ConsumerStatefulWidget {
  final bool initiallyEditing;
  final String? projectId;
  final String? projectName;
  final ValueChanged<TaskItem>? onSaved;

  const InlineTaskEntry({
    super.key,
    this.initiallyEditing = false,
    this.projectId,
    this.projectName,
    this.onSaved,
  });

  @override
  ConsumerState<InlineTaskEntry> createState() => _InlineTaskEntryState();
}

class _InlineTaskEntryState extends ConsumerState<InlineTaskEntry> {
  final _title = TextEditingController();
  late bool _editing = widget.initiallyEditing;
  bool _saving = false;
  String? _error;
  int _morphGen = 0;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _openEditor() {
    HapticFeedback.selectionClick();
    setState(() {
      _morphGen++;
      _editing = true;
      _error = null;
    });
  }

  void _closeEditor() {
    HapticFeedback.selectionClick();
    _title.clear();
    setState(() {
      _morphGen++;
      _editing = false;
      _error = null;
    });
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
    HapticFeedback.mediumImpact();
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
      _morphGen++;
      _editing = false;
      _saving = false;
    });
    widget.onSaved?.call(task);
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = ref.watch(tasksHubProvider).hasValue;
    final accent = AppTheme.accentPrimary;
    final isDark = AppTheme.current.isDark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final sizeDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 340);
    final morphDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 320);
    final hasText = _title.text.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: AnimatedSize(
        duration: sizeDuration,
        curve: reduceMotion ? Curves.linear : const Cubic(0.22, 1.0, 0.36, 1.0),
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: morphDuration,
          switchInCurve: Curves.linear,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) {
            if (reduceMotion) return child;
            final fadeAnim = CurvedAnimation(
              parent: anim,
              curve: const Interval(0.0, 0.72, curve: Curves.easeOut),
            );
            final bounceAnim = CurvedAnimation(
              parent: anim,
              curve: const Cubic(0.175, 0.885, 0.32, 1.275),
            );
            return FadeTransition(
              opacity: fadeAnim,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.90, end: 1.0).animate(bounceAnim),
                alignment: Alignment.centerLeft,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.0, 0.14),
                    end: Offset.zero,
                  ).animate(bounceAnim),
                  child: child,
                ),
              ),
            );
          },
          child: _editing
              ? Container(
                  key: ValueKey('composer_$_morphGen'),
                  padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : accent.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: _error != null
                          ? const Color(0xFFEF4444)
                          : accent.withValues(alpha: hasText ? 0.65 : 0.32),
                      width: hasText ? 1.5 : 1.1,
                    ),
                    boxShadow: hasText
                        ? [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.16),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: hasText ? 0.18 : 0.10),
                        ),
                        child: Icon(
                          Icons.edit_rounded,
                          size: 13,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Semantics(
                          label: 'Task title',
                          child: TextField(
                            controller: _title,
                            autofocus: true,
                            readOnly: _saving,
                            maxLength: 120,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.done,
                            onChanged: (_) => setState(() => _error = null),
                            onSubmitted: (_) => _save(),
                            style: TextStyle(
                              color: AppTheme.inkForeground,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: widget.projectName == null
                                  ? 'What needs doing?'
                                  : 'Add to ${widget.projectName}…',
                              hintStyle: TextStyle(
                                color: AppTheme.mutedText.withValues(alpha: 0.65),
                                fontWeight: FontWeight.w500,
                                fontSize: 14,
                              ),
                              errorText: _error,
                              errorMaxLines: 2,
                              counterText: '',
                              filled: false,
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cancel',
                        visualDensity: VisualDensity.compact,
                        onPressed: _saving ? null : _closeEditor,
                        color: AppTheme.mutedText,
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                      const SizedBox(width: 2),
                      Tooltip(
                        message: 'Save task',
                        child: AnimatedScale(
                          scale: hasText ? 1.0 : 0.86,
                          duration: const Duration(milliseconds: 220),
                          curve: const Cubic(0.175, 0.885, 0.32, 1.275),
                          child: ApplePressable(
                            pressedScale: 0.88,
                            onTap: _saving || !hasText ? null : _save,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: hasText
                                    ? accent
                                    : AppTheme.mutedText.withValues(alpha: 0.16),
                                boxShadow: hasText
                                    ? [
                                        BoxShadow(
                                          color: accent.withValues(alpha: 0.34),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ]
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: _saving
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(
                                      Icons.arrow_upward_rounded,
                                      size: 18,
                                      color: hasText
                                          ? Colors.white
                                          : AppTheme.mutedText,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : Row(
                  key: ValueKey('trigger_$_morphGen'),
                  children: [
                    Flexible(
                      flex: 8,
                      child: ApplePressable(
                        pressedScale: 0.92,
                        onTap: canAdd ? _openEditor : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.fromLTRB(6, 6, 13, 6),
                          decoration: BoxDecoration(
                            color: canAdd
                                ? accent.withValues(alpha: isDark ? 0.16 : 0.09)
                                : AppTheme.mutedText.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: canAdd
                                  ? accent.withValues(alpha: isDark ? 0.36 : 0.24)
                                  : AppTheme.borderLight,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: canAdd
                                      ? accent
                                      : AppTheme.mutedText.withValues(alpha: 0.3),
                                ),
                                child: const Icon(
                                  Icons.add_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  widget.projectName == null
                                      ? 'Add task'
                                      : 'Add task to ${widget.projectName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: canAdd ? accent : AppTheme.mutedText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        height: 1,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppTheme.borderLight,
                              AppTheme.borderLight.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
