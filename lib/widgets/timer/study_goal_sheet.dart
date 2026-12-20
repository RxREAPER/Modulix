import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/study_goal.dart';
import '../../providers/study_goals_provider.dart';
import '../../providers/syllabus_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';

/// Calm sheet for creating or editing a temporary Study Goal.
/// Intentionally has no end date and no activity-type breakdown.
class StudyGoalSheet extends ConsumerStatefulWidget {
  final StudyGoal? existing;

  const StudyGoalSheet({super.key, this.existing});

  static Future<StudyGoal?> show(BuildContext context, {StudyGoal? existing}) {
    return showModalBottomSheet<StudyGoal>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StudyGoalSheet(existing: existing),
    );
  }

  @override
  ConsumerState<StudyGoalSheet> createState() => _StudyGoalSheetState();
}

class _StudyGoalSheetState extends ConsumerState<StudyGoalSheet> {
  late final TextEditingController _titleController;
  String? _subjectId;
  int? _targetMinutes;
  bool _saving = false;

  static const _targetOptions = <int?>[null, 30, 60, 120, 180, 240];

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.existing?.title ?? '');
    _subjectId = widget.existing?.subjectId;
    _targetMinutes = widget.existing?.targetMinutes;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();
    try {
      final notifier = ref.read(studyGoalsProvider.notifier);
      final StudyGoal result;
      if (widget.existing != null) {
        result = widget.existing!.copyWith(
          title: title,
          subjectId: _subjectId,
          targetMinutes: _targetMinutes,
          isActive: true,
          updatedAt: DateTime.now().toUtc(),
        );
        await notifier.updateGoal(result);
      } else {
        result = await notifier.createGoal(
          title: title,
          subjectId: _subjectId,
          targetMinutes: _targetMinutes,
        );
      }
      if (mounted) Navigator.pop(context, result);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(activeSyllabusProvider).valueOrNull ?? const [];
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final ink = AppTheme.inkForeground;
    final muted = AppTheme.mutedText;
    final accent = AppTheme.accentPrimary;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: BoxDecoration(
          color: TasksTheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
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
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.existing == null
                                ? 'New Study Goal'
                                : 'Edit Study Goal',
                            style: AppTheme.headingStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Temporary focus — no deadline, clear anytime.',
                            style: TextStyle(fontSize: 12.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _titleController,
                  autofocus: widget.existing == null,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'What are you working on?',
                    hintText: 'e.g. Revise Pathology, Deep study',
                    filled: true,
                    fillColor: AppTheme.cardWhite,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppTheme.borderLight),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppTheme.borderLight),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'TARGET TIME (OPTIONAL)',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final mins in _targetOptions)
                      ChoiceChip(
                        label: Text(mins == null
                            ? 'Open-ended'
                            : mins >= 60
                                ? '${mins ~/ 60}h'
                                : '${mins}m'),
                        selected: _targetMinutes == mins,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() => _targetMinutes = mins);
                        },
                        selectedColor: accent.withValues(alpha: 0.14),
                        backgroundColor: AppTheme.cardWhite,
                        side: BorderSide(
                          color: _targetMinutes == mins
                              ? accent
                              : AppTheme.borderLight,
                        ),
                      ),
                  ],
                ),
                if (subjects.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    'SUBJECT (OPTIONAL)',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: subjects.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        if (idx == 0) {
                          final selected = _subjectId == null;
                          return ChoiceChip(
                            label: const Text('Any'),
                            selected: selected,
                            onSelected: (_) =>
                                setState(() => _subjectId = null),
                            selectedColor: accent.withValues(alpha: 0.14),
                            backgroundColor: AppTheme.cardWhite,
                          );
                        }
                        final s = subjects[idx - 1];
                        final selected = _subjectId == s.id;
                        return ChoiceChip(
                          label: Text(s.name),
                          selected: selected,
                          onSelected: (_) => setState(
                              () => _subjectId = selected ? null : s.id),
                          selectedColor: accent.withValues(alpha: 0.14),
                          backgroundColor: AppTheme.cardWhite,
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed:
                        _titleController.text.trim().isEmpty || _saving
                            ? null
                            : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      widget.existing == null ? 'Set Study Goal' : 'Save Goal',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                if (widget.existing != null) ...[
                  const SizedBox(height: 6),
                  Center(
                    child: TextButton(
                      onPressed: () async {
                        await ref
                            .read(studyGoalsProvider.notifier)
                            .clearGoal(widget.existing!.id);
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: const Text('Clear temporary goal'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
