import 'package:flutter/material.dart';

import '../../providers/focus_timer_provider.dart';
import '../../theme/app_theme.dart';

enum SessionReviewAction { finish, next, discard }

class SessionReviewResult {
  const SessionReviewResult(this.outcome, this.action, {this.note});
  final SessionOutcome outcome;
  final SessionReviewAction action;
  final String? note;
}

/// Records a deliberate outcome without assuming that focused time completed a task.
class SessionReviewSheet extends StatefulWidget {
  const SessionReviewSheet({super.key, required this.timer});

  final FocusTimerState timer;

  static Future<SessionReviewResult?> show(
      BuildContext context, FocusTimerState timer) {
    return showModalBottomSheet<SessionReviewResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SessionReviewSheet(timer: timer),
    );
  }

  @override
  State<SessionReviewSheet> createState() => _SessionReviewSheetState();
}

class _SessionReviewSheetState extends State<SessionReviewSheet> {
  SessionOutcome _outcome = SessionOutcome.inProgress;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _outcome = widget.timer.pendingOutcome ?? SessionOutcome.inProgress;
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard this session?'),
        content: const Text('Its focus time will not be recorded.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep session')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Discard')),
        ],
      ),
    );
    if (discard == true && mounted) {
      Navigator.pop(
          context, SessionReviewResult(_outcome, SessionReviewAction.discard));
    }
  }

  String _duration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    return hours > 0 ? '${hours}h ${minutes}m' : '${minutes}m ${secs}s';
  }

  @override
  Widget build(BuildContext context) {
    final timer = widget.timer;
    final accent = timer.theme.accentColor;
    final hasTarget =
        timer.hasReviewableTarget && timer.topicTitle.trim().isNotEmpty;
    final ink = AppTheme.inkForeground;
    final muted = AppTheme.mutedText;

    Widget outcome(
        SessionOutcome value, IconData icon, String title, String detail) {
      final selected = _outcome == value;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: selected ? accent.withValues(alpha: .09) : AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: timer.pendingOutcome == null
                ? () => setState(() => _outcome = value)
                : null,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: selected ? accent : AppTheme.borderLight),
              ),
              child: Row(children: [
                Icon(icon, color: selected ? accent : muted, size: 22),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 14)),
                      const SizedBox(height: 3),
                      Text(detail,
                          style: TextStyle(color: muted, fontSize: 12)),
                    ])),
                if (selected)
                  Icon(Icons.check_circle_rounded, color: accent, size: 20),
              ]),
            ),
          ),
        ),
      );
    }

    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .90),
      decoration: BoxDecoration(
        color: AppTheme.paperBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                      color: AppTheme.borderLight,
                      borderRadius: BorderRadius.circular(4))),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('SESSION REVIEW',
                          style: TextStyle(
                              color: accent,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.3)),
                      const SizedBox(height: 4),
                      Text('How did it go?',
                          style: TextStyle(
                              color: ink,
                              fontSize: 23,
                              fontWeight: FontWeight.w900)),
                    ])),
                IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Close review',
                    icon: const Icon(Icons.close_rounded)),
              ]),
              const SizedBox(height: 14),
              Flexible(
                  child: SingleChildScrollView(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                          color: AppTheme.cardWhite,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppTheme.borderLight)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(hasTarget ? timer.topicTitle : 'General focus',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: ink,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800)),
                            if (hasTarget) ...[
                              const SizedBox(height: 4),
                              Text(timer.subjectName,
                                  style: TextStyle(color: muted, fontSize: 12)),
                            ],
                            const SizedBox(height: 14),
                            Wrap(spacing: 24, runSpacing: 8, children: [
                              Text(
                                  'FOCUS  ${_duration(timer.focusSecondsElapsed)}',
                                  style: TextStyle(
                                      color: ink,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800)),
                              Text(
                                  'BREAK  ${_duration(timer.breakSecondsElapsed)}',
                                  style: TextStyle(
                                      color: muted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800)),
                            ]),
                          ]),
                    ),
                    if (timer.pendingOutcome != null) ...[
                      const SizedBox(height: 16),
                      Text(
                          'A previous save was interrupted. Retry to finish saving this session.',
                          style: TextStyle(color: muted, fontSize: 12)),
                    ],
                    if (hasTarget) ...[
                      const SizedBox(height: 20),
                      Text(
                          timer.isGoalBound
                              ? 'Keep working on this goal?'
                              : 'What did you finish?',
                          style: TextStyle(
                              color: ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                          'Your focus time will be saved whichever you choose.',
                          style: TextStyle(color: muted, fontSize: 12)),
                      const SizedBox(height: 12),
                      if (timer.isGoalBound) ...[
                        outcome(
                            SessionOutcome.inProgress,
                            Icons.timelapse_rounded,
                            'Keep goal active',
                            'Save study time and continue later'),
                        outcome(
                            SessionOutcome.completed,
                            Icons.flag_rounded,
                            'Save & clear goal',
                            'Archive this temporary study goal'),
                        outcome(
                            SessionOutcome.differentWork,
                            Icons.swap_horiz_rounded,
                            'Worked on something else',
                            'Save the time as general focus'),
                      ] else ...[
                        outcome(
                            SessionOutcome.inProgress,
                            Icons.timelapse_rounded,
                            'Still working on it',
                            'Keep this task open'),
                        outcome(
                            SessionOutcome.completed,
                            Icons.task_alt_rounded,
                            'Finished this target',
                            'Mark the selected task or topic complete'),
                        outcome(
                            SessionOutcome.differentWork,
                            Icons.swap_horiz_rounded,
                            'Worked on something else',
                            'Save the time as general focus'),
                      ],
                    ],
                    if (!timer.isTaskBound && !timer.isGoalBound) ...[
                      const SizedBox(height: 16),
                      Text(
                        'What were you studying? (Optional)',
                        style: TextStyle(
                          color: ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _noteController,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'e.g. Robbins Ch. 4, revision',
                          filled: true,
                          fillColor: AppTheme.cardWhite,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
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
                    ],
                  ]))),
              const SizedBox(height: 12),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      final note = _noteController.text.trim();
                      Navigator.pop(
                        context,
                        SessionReviewResult(
                          _outcome,
                          SessionReviewAction.finish,
                          note: note.isEmpty ? null : note,
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16))),
                    child: const Text('Save session',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  )),
              Row(children: [
                Expanded(
                    child: TextButton(
                  onPressed: () {
                    final note = _noteController.text.trim();
                    Navigator.pop(
                      context,
                      SessionReviewResult(
                        _outcome,
                        SessionReviewAction.next,
                        note: note.isEmpty ? null : note,
                      ),
                    );
                  },
                  child: const FittedBox(child: Text('Save and start another')),
                )),
                if (timer.pendingOutcome == null)
                  Expanded(
                      child: TextButton(
                    onPressed: _confirmDiscard,
                    child: const Text('Discard session'),
                  )),
              ]),
            ]),
          )),
    );
  }
}
