import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/personalization_profile.dart';
import '../../providers/personalization_provider.dart';
import '../../providers/syllabus_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/feedback/modulix_toast.dart';

/// Interactive studio for configuring Study Style, Home module order,
/// pinned subjects, daily focus target, study days, chronotype, and insights.
class StudyStyleStudioScreen extends ConsumerWidget {
  const StudyStyleStudioScreen({super.key});

  static const _dailyTargets = <int?>[null, 60, 120, 180, 240, 360, 480];
  static const _dayLabels = {
    1: 'M',
    2: 'T',
    3: 'W',
    4: 'T',
    5: 'F',
    6: 'S',
    7: 'S',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTheme = context.modulixTheme;
    final profile = ref.watch(personalizationProvider).valueOrNull ??
        PersonalizationProfile.defaults();
    final snapshot = ref.watch(personalizationSnapshotProvider);
    final subjects = ref.watch(activeSyllabusProvider).valueOrNull ?? const [];
    final notifier = ref.read(personalizationProvider.notifier);
    final accent = AppTheme.accentPrimary;
    final order = profile.resolvedOrder;

    return Scaffold(
      backgroundColor: activeTheme.scaffoldBackground,
      appBar: AppBar(
        backgroundColor: activeTheme.scaffoldBackground,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: activeTheme.inkForeground),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/settings');
            }
          },
        ),
        title: Text(
          'Study Style',
          style: AppTheme.headingStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: activeTheme.inkForeground,
          ),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.paddingOf(context).bottom + 40,
        ),
        children: [
          _sectionLabel('CURATED EXPERIENCE', activeTheme.mutedText),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final useSingleCol = textScale > 1.35 || constraints.maxWidth < 300;
              final cardWidth = useSingleCol
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final style in StudyStyle.values)
                    SizedBox(
                      width: cardWidth,
                      child: _StylePreviewCard(
                        style: style,
                        selected: profile.studyStyle == style,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          notifier.setStudyStyle(style);
                          ModulixToast.showInfo(
                            context,
                            message: 'Home adapted to ${style.label}',
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),

          // Adaptive Insight Card (strictly coarse solo / task / syllabus ratios)
          _sectionLabel('ADAPTIVE INSIGHTS', activeTheme.mutedText),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: activeTheme.cardBackground,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: activeTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  snapshot.totalSessions >= 5
                      ? 'Last ${snapshot.windowDays} days · ${snapshot.totalSessions} sessions'
                      : 'Building your pattern (${snapshot.totalSessions}/5 sessions)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: activeTheme.inkForeground,
                  ),
                ),
                const SizedBox(height: 8),
                if (snapshot.totalFocusSecs > 0) ...[
                  _shareRow('Solo & goals', snapshot.soloGoalShare, accent,
                      activeTheme),
                  const SizedBox(height: 6),
                  _shareRow('Tasks & projects', snapshot.taskProjectShare,
                      const Color(0xFF0D9488), activeTheme),
                  const SizedBox(height: 6),
                  _shareRow('Syllabus modules', snapshot.syllabusShare,
                      const Color(0xFF7C3AED), activeTheme),
                ] else
                  Text(
                    'Record focus sessions to unlock personalized style suggestions.',
                    style:
                        TextStyle(fontSize: 12, color: activeTheme.mutedText),
                  ),
                if (snapshot.formattedPeakWindow != null ||
                    snapshot.avgSessionMins > 0) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      if (snapshot.formattedPeakWindow != null)
                        Text(
                          'Peak window: ${snapshot.formattedPeakWindow}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: activeTheme.inkForeground,
                          ),
                        ),
                      if (snapshot.avgSessionMins > 0)
                        Text(
                          'Avg block: ${snapshot.avgSessionMins}m',
                          style: TextStyle(
                            fontSize: 12,
                            color: activeTheme.mutedText,
                          ),
                        ),
                    ],
                  ),
                ],
                if (snapshot.reasons.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    snapshot.reasons.first,
                    style:
                        TextStyle(fontSize: 12, color: activeTheme.mutedText),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Daily Focus Target (no end date!)
          _sectionLabel('DAILY FOCUS TARGET (OPTIONAL)', activeTheme.mutedText),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mins in _dailyTargets)
                ChoiceChip(
                  label: Text(mins == null ? 'No target' : '${mins ~/ 60}h/day'),
                  selected: profile.dailyFocusTargetMins == mins,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    notifier.setDailyFocusTargetMins(mins);
                  },
                  selectedColor: accent.withValues(alpha: 0.16),
                  backgroundColor: activeTheme.cardBackground,
                ),
            ],
          ),
          const SizedBox(height: 24),

          // Study Days / Rest Days
          _sectionLabel('STUDY DAYS (REST DAYS PROTECT STREAKS)',
              activeTheme.mutedText),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var day = 1; day <= 7; day++)
                _DayTogglePill(
                  label: _dayLabels[day]!,
                  selected: profile.preferredStudyDays.contains(day),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    notifier.toggleStudyDay(day);
                  },
                ),
            ],
          ),
          const SizedBox(height: 24),

          // Chronotype
          _sectionLabel('STUDY RHYTHM', activeTheme.mutedText),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in Chronotype.values)
                ChoiceChip(
                  label: Text(type.label),
                  selected: profile.chronotype == type,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    notifier.setChronotype(type, applySuggestedSchedule: true);
                  },
                  selectedColor: accent.withValues(alpha: 0.16),
                  backgroundColor: activeTheme.cardBackground,
                ),
            ],
          ),
          const SizedBox(height: 24),

          // Home Module Order (uses Flutter 3.41+ onReorderItem — NO index adjustment!)
          Row(
            children: [
              Expanded(
                child: _sectionLabel(
                  'HOME SECTION ORDER',
                  activeTheme.mutedText,
                ),
              ),
              if (profile.homeSectionOrder.isNotEmpty) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => notifier.setHomeSectionOrder(const []),
                  child: Text(
                    'Reset',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: activeTheme.cardBackground,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: activeTheme.borderSubtle),
            ),
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: true,
              itemCount: order.length,
              onReorderItem: (oldIndex, newIndex) {
                final next = List<HomeModuleId>.from(order);
                final moved = next.removeAt(oldIndex);
                next.insert(newIndex, moved);
                notifier.setHomeSectionOrder(next);
              },
              itemBuilder: (context, index) {
                final id = order[index];
                return ListTile(
                  key: ValueKey(id.id),
                  dense: true,
                  leading: Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                  title: Text(
                    id.label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: activeTheme.inkForeground,
                    ),
                  ),
                  trailing: Icon(
                    Icons.drag_handle_rounded,
                    color: activeTheme.mutedText,
                  ),
                );
              },
            ),
          ),

          if (subjects.isNotEmpty) ...[
            const SizedBox(height: 24),
            _sectionLabel(
              'PINNED SUBJECTS (${profile.pinnedSubjectIds.length}/6)',
              activeTheme.mutedText,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final subject in subjects)
                  FilterChip(
                    label: Text(subject.name),
                    selected: profile.pinnedSubjectIds.contains(subject.id),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      notifier.togglePinnedSubject(subject.id);
                    },
                    selectedColor: accent.withValues(alpha: 0.16),
                    backgroundColor: activeTheme.cardBackground,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Changing style only adapts emphasis, ordering, and defaults. '
            'Every Modulix tool remains available from the navigation bar.',
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: activeTheme.mutedText,
            ),
          ),
        ],
      ),
    );
  }

  static Widget _sectionLabel(String text, Color color) => Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: color,
        ),
      );

  static Widget _shareRow(
    String label,
    double share,
    Color color,
    ModulixThemeExtension theme,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: theme.mutedText),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: share.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: color.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 36,
          child: Text(
            '${(share * 100).round()}%',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: theme.inkForeground,
            ),
          ),
        ),
      ],
    );
  }
}

class _StylePreviewCard extends StatelessWidget {
  final StudyStyle style;
  final bool selected;
  final VoidCallback onTap;

  const _StylePreviewCard({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeTheme = context.modulixTheme;
    final accent = AppTheme.accentPrimary;
    final order = style.defaultOrder;

    return ApplePressable(
      onTap: onTap,
      pressedScale: 0.97,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.08)
              : activeTheme.cardBackground,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? accent : activeTheme.borderSubtle,
            width: selected ? 2.0 : 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Miniature wireframe depicting top 3 emphasized Home modules
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 5),
                    constraints: BoxConstraints(minHeight: i == 0 ? 22 : 10),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: i == 0
                          ? accent.withValues(alpha: selected ? 0.42 : 0.24)
                          : activeTheme.borderSubtle.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.centerLeft,
                    padding: i == 0
                        ? const EdgeInsets.symmetric(horizontal: 6, vertical: 3)
                        : EdgeInsets.zero,
                    child: i == 0
                        ? Text(
                            order.first.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: activeTheme.inkForeground,
                            ),
                          )
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              style.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: selected ? accent : activeTheme.inkForeground,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              style.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.25,
                color: activeTheme.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayTogglePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DayTogglePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeTheme = context.modulixTheme;
    final accent = AppTheme.accentPrimary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? accent : activeTheme.cardBackground,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? accent : activeTheme.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : activeTheme.mutedText,
          ),
        ),
      ),
    );
  }
}
