import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/subjects_metadata.dart';
import '../../models/study_goal.dart';
import '../../providers/study_goals_provider.dart';
import '../../providers/syllabus_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../animations/apple_pressable.dart';
import 'goal_subject_deck.dart';
import 'goal_target_dial.dart';

/// Bespoke animated sheet for creating or editing a temporary Study Goal.
/// Intentionally has no end date and no activity-type microanalytics.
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

  static const _quickPrompts = <String>[
    'Deep study block',
    'High-yield revision',
    'Active recall',
    'Finish pending unit',
  ];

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
    final theme = context.modulixTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final accent = _subjectId != null
        ? subjectMeta(_subjectId!).accent
        : AppTheme.accentPrimary;
    final canSave = _titleController.text.trim().isNotEmpty && !_saving;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.90;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: theme.scaffoldBackground,
            gradient: RadialGradient(
              center: const Alignment(0.75, -0.95),
              radius: 1.35,
              colors: [
                accent.withValues(alpha: theme.isDark ? 0.16 : 0.10),
                theme.scaffoldBackground,
              ],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(
              top: BorderSide(
                color: accent.withValues(alpha: 0.28),
                width: 1.2,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle & Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 12, 8),
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.borderSubtle,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.34),
                              ),
                            ),
                            child: Icon(
                              Icons.flag_rounded,
                              size: 20,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.existing == null
                                      ? 'New Study Goal'
                                      : 'Edit Study Goal',
                                  style: AppTheme.headingStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                    color: theme.inkForeground,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  'Temporary focus — no deadline, clear anytime.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: Icon(
                              Icons.close_rounded,
                              color: theme.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Scrollable body
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Goal Title Composer
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          decoration: BoxDecoration(
                            color: theme.cardBackground,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: _titleController.text.trim().isNotEmpty
                                  ? accent.withValues(alpha: 0.42)
                                  : theme.borderSubtle,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'INTENTION',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.15,
                                  color: theme.mutedText,
                                ),
                              ),
                              TextField(
                                controller: _titleController,
                                autofocus: widget.existing == null,
                                textCapitalization: TextCapitalization.sentences,
                                onChanged: (_) => setState(() {}),
                                style: AppTheme.headingStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: theme.inkForeground,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                  contentPadding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  hintText: 'e.g. Revise Pathology',
                                  hintStyle: AppTheme.headingStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w500,
                                    color:
                                        theme.mutedText.withValues(alpha: 0.48),
                                  ),
                                ),
                              ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 200),
                                alignment: Alignment.topLeft,
                                child: _titleController.text.trim().isEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            for (final p in _quickPrompts)
                                              ApplePressable(
                                                onTap: () {
                                                  HapticFeedback.selectionClick();
                                                  setState(() {
                                                    _titleController.text = p;
                                                    _titleController.selection =
                                                        TextSelection.collapsed(
                                                      offset: p.length,
                                                    );
                                                  });
                                                },
                                                pressedScale: 0.94,
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 10,
                                                    vertical: 5,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: accent.withValues(
                                                        alpha: 0.08),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999),
                                                    border: Border.all(
                                                      color: accent.withValues(
                                                          alpha: 0.22),
                                                    ),
                                                  ),
                                                  child: Text(
                                                    p,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: accent,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Heavy Animated Radial Target Time Instrument
                        GoalTargetDial(
                          targetMinutes: _targetMinutes,
                          accent: accent,
                          onChanged: (mins) =>
                              setState(() => _targetMinutes = mins),
                        ),

                        if (subjects.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          GoalSubjectDeck(
                            subjects: subjects,
                            selectedSubjectId: _subjectId,
                            onChanged: (id) => setState(() => _subjectId = id),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Pinned bottom CTA dock
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackground.withValues(alpha: 0.95),
                    border: Border(
                      top: BorderSide(
                        color: theme.borderSubtle.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ApplePressable(
                        onTap: canSave ? _save : null,
                        pressedScale: 0.97,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          width: double.infinity,
                          height: 54,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: canSave
                                ? LinearGradient(
                                    colors: [
                                      accent,
                                      Color.lerp(
                                        accent,
                                        const Color(0xFF0F172A),
                                        0.16,
                                      )!,
                                    ],
                                  )
                                : null,
                            color: canSave
                                ? null
                                : theme.borderSubtle.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: canSave
                                ? [
                                    BoxShadow(
                                      color: accent.withValues(alpha: 0.32),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ]
                                : null,
                          ),
                          child: _saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      widget.existing == null
                                          ? Icons.bolt_rounded
                                          : Icons.check_rounded,
                                      size: 19,
                                      color: canSave
                                          ? Colors.white
                                          : theme.mutedText,
                                    ),
                                    const SizedBox(width: 7),
                                    Flexible(
                                      child: Text(
                                        widget.existing == null
                                            ? 'Lock In Study Goal'
                                            : 'Save Changes',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: canSave
                                              ? Colors.white
                                              : theme.mutedText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      if (widget.existing != null) ...[
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed: () async {
                            HapticFeedback.lightImpact();
                            await ref
                                .read(studyGoalsProvider.notifier)
                                .clearGoal(widget.existing!.id);
                            if (context.mounted) Navigator.pop(context);
                          },
                          child: Text(
                            'Clear temporary goal',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: theme.mutedText,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
