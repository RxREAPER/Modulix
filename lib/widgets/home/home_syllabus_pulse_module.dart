import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/app_state.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/curriculum_sort_provider.dart';
import '../../providers/personalization_provider.dart';
import '../../providers/syllabus_provider.dart';
import '../../theme/app_theme.dart';
import '../animations/apple_pressable.dart';
import '../year_tag.dart';

/// Displays the user's MBBS year, optional target exam countdown, and pinned
/// subjects (falling back to subjects matching their selected MBBS year).
class HomeSyllabusPulseModule extends ConsumerWidget {
  const HomeSyllabusPulseModule({super.key});

  String? _countdownLabel(String? isoDate) {
    if (isoDate == null || isoDate.trim().isEmpty) return null;
    final target = DateTime.tryParse(isoDate.trim());
    if (target == null) return null;
    final today = DateTime.now();
    final days = DateTime(target.year, target.month, target.day)
        .difference(DateTime(today.year, today.month, today.day))
        .inDays;
    if (days < 0) return null;
    if (days == 0) return 'Exam today';
    if (days == 1) return '1 day left';
    return '$days days left';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider).valueOrNull;
    final layout = ref.watch(experienceLayoutProvider);
    final subjects = ref.watch(activeSyllabusProvider).valueOrNull ?? const [];
    if (appState == null) return const SizedBox.shrink();

    final accent = AppTheme.accentPrimary;
    final ink = AppTheme.inkForeground;
    final muted = AppTheme.mutedText;
    final countdown = _countdownLabel(appState.targetExamDate);
    final yearLabel = appState.mbbsYear?.label;

    final featuredSubjects = layout.pinnedSubjectIds.isNotEmpty
        ? subjects
            .where((s) => layout.pinnedSubjectIds.contains(s.id))
            .toList()
        : (yearLabel != null
            ? subjects
                .where((s) => kSubjectYearMap[s.id] == yearLabel)
                .take(6)
                .toList()
            : subjects.take(4).toList());

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  layout.pinnedSubjectIds.isNotEmpty
                      ? 'PINNED SUBJECTS'
                      : 'MBBS SNAPSHOT',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: muted,
                  ),
                ),
                const Spacer(),
                if (appState.mbbsYear != null)
                  YearTag(year: appState.mbbsYear, fontSize: 10),
              ],
            ),
            if (appState.targetExam != null || countdown != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        if (appState.targetExam != null)
                          appState.targetExam!.label,
                        if (countdown != null) countdown,
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => context.go('/curriculum'),
                    child: Text(
                      'Library',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (appState.isSelfStudyEdition) ...[
              const SizedBox(height: 8),
              Text(
                AppState.selfStudyTrackingNote,
                style: TextStyle(fontSize: 11.5, color: muted, height: 1.35),
              ),
            ],
            if (featuredSubjects.isNotEmpty) ...[
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final subject in featuredSubjects) ...[
                      ApplePressable(
                        onTap: () => context.push('/curriculum/${subject.id}'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Text(
                            subject.name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
