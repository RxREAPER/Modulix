import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/app_state.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../animations/apple_pressable.dart';
import '../animations/rolling_digit_text.dart';
import '../curriculum/subject_sketch_icon.dart';
import '../year_tag.dart';
import 'profile_customization.dart';

/// Bespoke, animated MBBS-only Year progression rail with a live Leaderboard
/// tag preview card mirroring how the user's [YearTag] appears beside their name.
/// Strictly 6 stages: 1st, 2nd, 3rd (no parts split), Final, Intern, Post-Intern.
class MbbsJourneySelector extends StatefulWidget {
  final MbbsYear? selectedYear;
  final String doctorName;
  final String avatarColorId;
  final String avatarIconId;
  final ValueChanged<MbbsYear?> onChanged;

  const MbbsJourneySelector({
    super.key,
    required this.selectedYear,
    required this.doctorName,
    required this.avatarColorId,
    required this.avatarIconId,
    required this.onChanged,
  });

  @override
  State<MbbsJourneySelector> createState() => _MbbsJourneySelectorState();
}

class _MbbsJourneySelectorState extends State<MbbsJourneySelector>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  int _lastDirection = 1;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _selectYear(MbbsYear year) {
    HapticFeedback.selectionClick();
    if (widget.selectedYear == year) {
      widget.onChanged(null);
      return;
    }
    final oldIdx =
        widget.selectedYear != null ? widget.selectedYear!.index : -1;
    _lastDirection = year.index >= oldIdx ? 1 : -1;
    widget.onChanged(year);
  }

  static _StageMeta _metaFor(MbbsYear year) => switch (year) {
        MbbsYear.firstYear => const _StageMeta(
            code: 'Y1',
            subtitle: 'Pre-clinical foundations',
            accent: Color(0xFF3B82F6),
            subjectIds: ['anatomy', 'physiology', 'biochemistry'],
            extraLabel: null,
          ),
        MbbsYear.secondYear => const _StageMeta(
            code: 'Y2',
            subtitle: 'Para-clinical diagnostics & drugs',
            accent: Color(0xFF10B981),
            subjectIds: ['pathology', 'pharmacology', 'microbiology'],
            extraLabel: null,
          ),
        MbbsYear.thirdYear => const _StageMeta(
            code: 'Y3',
            subtitle: 'Community & allied clinical core',
            accent: Color(0xFF14B8A6),
            subjectIds: [
              'community_medicine',
              'forensic_medicine',
              'ophthalmology',
              'otorhinolaryngology__ent_',
            ],
            extraLabel: null,
          ),
        MbbsYear.finalYear => const _StageMeta(
            code: 'FY',
            subtitle: 'Clinical medicine, surgery & wards',
            accent: Color(0xFF6366F1),
            subjectIds: [
              'medicine',
              'surgery',
              'obstetrics___gynaecology',
              'paediatrics',
            ],
            extraLabel: '+5 specialties',
          ),
        MbbsYear.intern => const _StageMeta(
            code: 'IN',
            subtitle: 'Compulsory rotating clinical internship',
            accent: Color(0xFFF59E0B),
            subjectIds: [],
            extraLabel: 'Wards · Casualty · Postings',
          ),
        MbbsYear.postIntern => const _StageMeta(
            code: 'PI',
            subtitle: 'Focused PG & fellowship preparation',
            accent: Color(0xFFEC4899),
            subjectIds: [],
            extraLabel: 'Full 19-subject synthesis',
          ),
      };

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final selected = widget.selectedYear;
    final stage = selected != null ? _metaFor(selected) : null;
    final accent = stage?.accent ?? AppTheme.accentPrimary;
    final activeIndex = selected?.index ?? -1;
    final displayName = widget.doctorName.trim().isNotEmpty
        ? widget.doctorName.trim()
        : 'Doctor';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardBackground,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: selected != null
              ? accent.withValues(alpha: 0.36)
              : theme.borderSubtle,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: selected != null ? 0.10 : 0.04),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'MBBS STAGE & TAG',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.15,
                    color: theme.mutedText,
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: selected != null
                    ? ApplePressable(
                        key: const ValueKey('clr'),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          widget.onChanged(null);
                        },
                        pressedScale: 0.92,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Hide tag',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                        ),
                      )
                    : Text(
                        key: const ValueKey('opt'),
                        'Optional',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: theme.mutedText.withValues(alpha: 0.8),
                        ),
                      ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Live Obsidian Leaderboard Tag Preview
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0F172A), Color(0xFF17223B)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: accent.withValues(alpha: selected != null ? 0.45 : 0.18),
              ),
            ),
            child: Row(
              children: [
                Text(
                  '#01',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: accent.withValues(alpha: 0.72),
                      width: 1.4,
                    ),
                  ),
                  child: ProfileAvatar(
                    size: 32,
                    colorId: widget.avatarColorId,
                    iconId: widget.avatarIconId,
                    doctorName: displayName,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            transitionBuilder: (child, anim) => ScaleTransition(
                              scale: Tween<double>(begin: 0.7, end: 1.0)
                                  .animate(CurvedAnimation(
                                parent: anim,
                                curve: Curves.easeOutBack,
                              )),
                              child: FadeTransition(opacity: anim, child: child),
                            ),
                            child: selected != null
                                ? YearTag(
                                    key: ValueKey(selected.id),
                                    year: selected,
                                    onDark: true,
                                    fontSize: 10,
                                  )
                                : const SizedBox.shrink(
                                    key: ValueKey('no_tag'),
                                  ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        selected != null
                            ? 'Live leaderboard preview'
                            : 'Tag hidden on leaderboard',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.white.withValues(alpha: 0.56),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected != null
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  size: 16,
                  color: Colors.white.withValues(alpha: 0.45),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 6-Node Connected Progression Rail
          LayoutBuilder(
            builder: (context, constraints) {
              const count = 6;
              final stepW = constraints.maxWidth / count;
              final targetProgress =
                  activeIndex < 0 ? 0.0 : activeIndex / (count - 1);

              final textScale =
                  MediaQuery.textScalerOf(context).scale(10) / 10;
              return SizedBox(
                height: textScale > 1.35 ? 84 : 66,
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    // Glowing painted rail connecting centers of node 0..5
                    Positioned(
                      left: stepW / 2,
                      right: stepW / 2,
                      top: 20,
                      height: 6,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: targetProgress),
                        duration: const Duration(milliseconds: 380),
                        curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                        builder: (context, progress, _) {
                          return CustomPaint(
                            painter: _JourneyRailPainter(
                              progress: progress,
                              hasSelection: selected != null,
                              accent: accent,
                              trackColor: theme.borderSubtle,
                            ),
                          );
                        },
                      ),
                    ),
                    // Interactive nodes
                    Row(
                      children: [
                        for (final year in MbbsYear.values)
                          Expanded(
                            child: _RailNode(
                              code: _metaFor(year).code,
                              shortLabel: _shortNodeLabel(year),
                              accent: _metaFor(year).accent,
                              isSelected: selected == year,
                              isReached:
                                  activeIndex >= 0 && year.index <= activeIndex,
                              pulse: _pulseController,
                              onTap: () => _selectYear(year),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),

          const SizedBox(height: 10),

          // Kinetic Stage Detail Card
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: Offset(0.08 * _lastDirection, 0),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: selected != null && stage != null
                  ? Container(
                      key: ValueKey('stage_${selected.id}'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            stage.accent
                                .withValues(alpha: theme.isDark ? 0.22 : 0.12),
                            stage.accent
                                .withValues(alpha: theme.isDark ? 0.06 : 0.03),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: stage.accent.withValues(alpha: 0.34),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  selected.label,
                                  style: AppTheme.headingStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: theme.inkForeground,
                                  ),
                                ),
                              ),
                              YearTag(year: selected, fontSize: 10.5),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            stage.subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.mutedText,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (stage.subjectIds.isNotEmpty)
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                for (final sid in stage.subjectIds)
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: theme.cardBackground
                                          .withValues(alpha: 0.85),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: stage.accent
                                            .withValues(alpha: 0.22),
                                      ),
                                    ),
                                    child: SubjectSketchIcon(
                                      subjectId: sid,
                                      size: 18,
                                      color: stage.accent,
                                    ),
                                  ),
                                if (stage.extraLabel != null)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 2),
                                    child: Text(
                                      stage.extraLabel!,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: stage.accent,
                                      ),
                                    ),
                                  ),
                              ],
                            )
                          else if (stage.extraLabel != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: stage.accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                stage.extraLabel!,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: stage.accent,
                                ),
                              ),
                            ),
                        ],
                      ),
                    )
                  : Container(
                      key: const ValueKey('stage_none'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackground.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: theme.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.touch_app_rounded,
                            size: 18,
                            color: theme.mutedText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Tap any stage along the rail to show your year beside your name.',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.mutedText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  static String _shortNodeLabel(MbbsYear y) => switch (y) {
        MbbsYear.firstYear => '1st',
        MbbsYear.secondYear => '2nd',
        MbbsYear.thirdYear => '3rd',
        MbbsYear.finalYear => 'Final',
        MbbsYear.intern => 'Intern',
        MbbsYear.postIntern => 'Post',
      };
}

class _StageMeta {
  final String code;
  final String subtitle;
  final Color accent;
  final List<String> subjectIds;
  final String? extraLabel;

  const _StageMeta({
    required this.code,
    required this.subtitle,
    required this.accent,
    required this.subjectIds,
    required this.extraLabel,
  });
}

class _RailNode extends StatelessWidget {
  final String code;
  final String shortLabel;
  final Color accent;
  final bool isSelected;
  final bool isReached;
  final Animation<double> pulse;
  final VoidCallback onTap;

  const _RailNode({
    required this.code,
    required this.shortLabel,
    required this.accent,
    required this.isSelected,
    required this.isReached,
    required this.pulse,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (isSelected)
                  AnimatedBuilder(
                    animation: pulse,
                    builder: (_, __) => Container(
                      width: 38 + pulse.value * 6,
                      height: 38 + pulse.value * 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent.withValues(alpha: 0.14 + pulse.value * 0.08),
                      ),
                    ),
                  ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  width: isSelected ? 34 : 28,
                  height: isSelected ? 34 : 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? accent
                        : isReached
                            ? accent.withValues(alpha: 0.18)
                            : theme.scaffoldBackground,
                    border: Border.all(
                      color: isSelected
                          ? accent
                          : isReached
                              ? accent.withValues(alpha: 0.65)
                              : theme.borderSubtle,
                      width: isSelected ? 2.0 : 1.4,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.34),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    code,
                    style: TextStyle(
                      fontSize: isSelected ? 10.5 : 9.5,
                      fontWeight: FontWeight.w800,
                      color: isSelected
                          ? Colors.white
                          : isReached
                              ? accent
                              : theme.mutedText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 1),
          Text(
            shortLabel,
            maxLines: 1,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected ? accent : theme.mutedText,
            ),
          ),
        ],
      ),
    );
  }
}

class _JourneyRailPainter extends CustomPainter {
  final double progress;
  final bool hasSelection;
  final Color accent;
  final Color trackColor;

  const _JourneyRailPainter({
    required this.progress,
    required this.hasSelection,
    required this.accent,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final trackPaint = Paint()
      ..color = trackColor.withValues(alpha: 0.6)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, cy), Offset(size.width, cy), trackPaint);

    if (hasSelection && progress > 0) {
      final glowPaint = Paint()
        ..color = accent.withValues(alpha: 0.25)
        ..strokeWidth = 7.0
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      canvas.drawLine(
        Offset(0, cy),
        Offset(size.width * progress, cy),
        glowPaint,
      );

      final fillPaint = Paint()
        ..color = accent
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(0, cy),
        Offset(size.width * progress, cy),
        fillPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _JourneyRailPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.hasSelection != hasSelection ||
        oldDelegate.accent != accent ||
        oldDelegate.trackColor != trackColor;
  }
}

/// Sculpted 2×2 animated deck for MBBS Target Exams (strictly no NExT)
/// paired with an integrated Exam Date countdown ring card.
class TargetExamDeck extends StatelessWidget {
  final TargetExam? selectedExam;
  final String? selectedExamDate;
  final ValueChanged<TargetExam?> onExamChanged;
  final VoidCallback onPickDate;
  final VoidCallback onClearDate;

  const TargetExamDeck({
    super.key,
    required this.selectedExam,
    required this.selectedExamDate,
    required this.onExamChanged,
    required this.onPickDate,
    required this.onClearDate,
  });

  static _ExamMeta _metaFor(TargetExam exam) => switch (exam) {
        TargetExam.universityProfs => const _ExamMeta(
            subtitle: 'Prof theory & viva',
            icon: Icons.menu_book_rounded,
            accent: Color(0xFF0EA5E9),
          ),
        TargetExam.neetPg => const _ExamMeta(
            subtitle: 'All-India PG entrance',
            icon: Icons.workspace_premium_rounded,
            accent: Color(0xFF6366F1),
          ),
        TargetExam.iniCet => const _ExamMeta(
            subtitle: 'AIIMS & INI institutes',
            icon: Icons.local_hospital_rounded,
            accent: Color(0xFF0D9488),
          ),
        TargetExam.fmge => const _ExamMeta(
            subtitle: 'Screening exam',
            icon: Icons.public_rounded,
            accent: Color(0xFFF97316),
          ),
      };

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final activeAccent = selectedExam != null
        ? _metaFor(selectedExam!).accent
        : AppTheme.accentPrimary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardBackground,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: activeAccent,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'TARGET EXAM',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.15,
                    color: theme.mutedText,
                  ),
                ),
              ),
              if (selectedExam != null)
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onExamChanged(null);
                  },
                  child: Text(
                    'Clear',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: activeAccent,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final singleCol = textScale > 1.4 || constraints.maxWidth < 280;
              final width = singleCol
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final exam in TargetExam.values)
                    SizedBox(
                      width: width,
                      child: _ExamCard(
                        exam: exam,
                        meta: _metaFor(exam),
                        selected: selectedExam == exam,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onExamChanged(selectedExam == exam ? null : exam);
                        },
                      ),
                    ),
                ],
              );
            },
          ),

          const SizedBox(height: 12),

          _ExamCountdownCard(
            selectedExamDate: selectedExamDate,
            accent: activeAccent,
            onPick: onPickDate,
            onClear: onClearDate,
          ),
        ],
      ),
    );
  }
}

class _ExamMeta {
  final String subtitle;
  final IconData icon;
  final Color accent;
  const _ExamMeta({
    required this.subtitle,
    required this.icon,
    required this.accent,
  });
}

class _ExamCard extends StatelessWidget {
  final TargetExam exam;
  final _ExamMeta meta;
  final bool selected;
  final VoidCallback onTap;

  const _ExamCard({
    required this.exam,
    required this.meta,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;

    return ApplePressable(
      onTap: onTap,
      pressedScale: 0.95,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: selected
                ? [
                    meta.accent.withValues(alpha: theme.isDark ? 0.28 : 0.14),
                    meta.accent.withValues(alpha: theme.isDark ? 0.10 : 0.04),
                  ]
                : [
                    theme.scaffoldBackground.withValues(alpha: 0.8),
                    theme.scaffoldBackground.withValues(alpha: 0.5),
                  ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? meta.accent : theme.borderSubtle,
            width: selected ? 1.8 : 1.0,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: meta.accent.withValues(alpha: 0.20),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: selected
                        ? meta.accent
                        : meta.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    meta.icon,
                    size: 17,
                    color: selected ? Colors.white : meta.accent,
                  ),
                ),
                const Spacer(),
                AnimatedScale(
                  scale: selected ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: meta.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              exam.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: theme.inkForeground,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              meta.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: selected ? meta.accent : theme.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExamCountdownCard extends StatelessWidget {
  final String? selectedExamDate;
  final Color accent;
  final VoidCallback onPick;
  final VoidCallback onClear;

  const _ExamCountdownCard({
    required this.selectedExamDate,
    required this.accent,
    required this.onPick,
    required this.onClear,
  });

  String _prettyDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final parsed = selectedExamDate != null
        ? DateTime.tryParse(selectedExamDate!)
        : null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysLeft = parsed != null
        ? DateTime(parsed.year, parsed.month, parsed.day)
            .difference(today)
            .inDays
            .clamp(0, 3650)
        : null;
    final ringFraction = daysLeft != null
        ? (1.0 - (daysLeft / 365.0)).clamp(0.08, 1.0)
        : 0.0;

    return ApplePressable(
      onTap: onPick,
      pressedScale: 0.98,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: parsed != null
              ? accent.withValues(alpha: theme.isDark ? 0.16 : 0.07)
              : theme.scaffoldBackground.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: parsed != null
                ? accent.withValues(alpha: 0.36)
                : theme.borderSubtle,
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 42,
              height: 42,
              child: CustomPaint(
                painter: _MiniCountdownRingPainter(
                  fraction: ringFraction,
                  accent: accent,
                  trackColor: theme.borderSubtle,
                ),
                child: Center(
                  child: Icon(
                    parsed != null
                        ? Icons.hourglass_bottom_rounded
                        : Icons.event_outlined,
                    size: 17,
                    color: accent,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    parsed != null ? _prettyDate(parsed) : 'Exam Date (Optional)',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: theme.inkForeground,
                    ),
                  ),
                  const SizedBox(height: 1),
                  if (daysLeft != null)
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        RollingDigitText.count(
                          count: daysLeft,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                        Text(
                          daysLeft == 1 ? ' day away' : ' days away',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: theme.mutedText,
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      'Add a date for a calm countdown ring',
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.mutedText,
                      ),
                    ),
                ],
              ),
            ),
            if (parsed != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onClear,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: theme.mutedText,
                ),
              )
            else
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: theme.mutedText,
              ),
          ],
        ),
      ),
    );
  }
}

class _MiniCountdownRingPainter extends CustomPainter {
  final double fraction;
  final Color accent;
  final Color trackColor;

  const _MiniCountdownRingPainter({
    required this.fraction,
    required this.accent,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 2.5;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );

    if (fraction > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * fraction,
        false,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniCountdownRingPainter oldDelegate) {
    return oldDelegate.fraction != fraction || oldDelegate.accent != accent;
  }
}
