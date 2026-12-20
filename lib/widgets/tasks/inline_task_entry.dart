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
              ? Padding(
                  key: ValueKey('composer_$_morphGen'),
                  padding: const EdgeInsets.fromLTRB(4, 2, 2, 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Open task-ring anchor so typing feels inline with real tasks
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            width: 19,
                            height: 19,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _error != null
                                    ? const Color(0xFFEF4444)
                                    : (hasText
                                        ? accent
                                        : AppTheme.mutedText
                                            .withValues(alpha: 0.45)),
                                width: hasText ? 2.0 : 1.5,
                              ),
                            ),
                            child: hasText
                                ? Center(
                                    child: Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: accent,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Semantics(
                              label: 'Task title',
                              child: TextField(
                                controller: _title,
                                autofocus: true,
                                readOnly: _saving,
                                maxLength: 120,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                textInputAction: TextInputAction.done,
                                onChanged: (_) => setState(() => _error = null),
                                onSubmitted: (_) => _save(),
                                style: TextStyle(
                                  color: AppTheme.inkForeground,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.1,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  hintText: widget.projectName == null
                                      ? 'Type a task…'
                                      : 'Add to ${widget.projectName}…',
                                  hintStyle: TextStyle(
                                    color: AppTheme.mutedText
                                        .withValues(alpha: 0.55),
                                    fontWeight: FontWeight.w500,
                                    fontSize: 14.5,
                                  ),
                                  counterText: '',
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Cancel',
                            visualDensity: VisualDensity.compact,
                            onPressed: _saving ? null : _closeEditor,
                            color: AppTheme.mutedText.withValues(alpha: 0.72),
                            icon: const Icon(Icons.close_rounded, size: 17),
                          ),
                          AnimatedScale(
                            scale: (hasText || _saving) ? 1.0 : 0.76,
                            duration: const Duration(milliseconds: 220),
                            curve: const Cubic(0.175, 0.885, 0.32, 1.275),
                            child: AnimatedOpacity(
                              opacity: (hasText || _saving) ? 1.0 : 0.28,
                              duration: const Duration(milliseconds: 180),
                              child: IconButton(
                                tooltip: 'Save task',
                                visualDensity: VisualDensity.compact,
                                onPressed:
                                    _saving || !hasText ? null : _save,
                                icon: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: (hasText || _saving)
                                        ? accent
                                        : AppTheme.mutedText
                                            .withValues(alpha: 0.22),
                                  ),
                                  alignment: Alignment.center,
                                  child: _saving
                                      ? const SizedBox(
                                          width: 13,
                                          height: 13,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Icon(
                                          Icons.arrow_upward_rounded,
                                          size: 16,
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
                      // Animated laser hairline drawing outward as you type
                      SizedBox(
                        height: 2,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              height: 1,
                              color: AppTheme.borderLight.withValues(alpha: 0.7),
                            ),
                            TweenAnimationBuilder<double>(
                              tween: Tween<double>(
                                end: _error != null || hasText ? 1.0 : 0.22,
                              ),
                              duration: const Duration(milliseconds: 280),
                              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                              builder: (_, factor, __) => FractionallySizedBox(
                                widthFactor: factor,
                                child: Container(
                                  height: 1.8,
                                  decoration: BoxDecoration(
                                    color: _error != null
                                        ? const Color(0xFFEF4444)
                                        : accent,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 5, left: 31),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFEF4444),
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
