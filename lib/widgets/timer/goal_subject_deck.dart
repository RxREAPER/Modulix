import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/subjects_metadata.dart';
import '../../models/syllabus.dart';
import '../../providers/curriculum_sort_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../animations/apple_pressable.dart';
import '../curriculum/subject_sketch_icon.dart';

/// Refined, animated subject selector built specifically for temporary Study Goals.
/// Uses Modulix's bespoke [SubjectSketchIcon] artwork, subject accent wash,
/// MBBS year-segment filter rail with sliding indicator, optional inline search,
/// and a live hero preview banner for the selected subject.
class GoalSubjectDeck extends StatefulWidget {
  final List<Subject> subjects;
  final String? selectedSubjectId;
  final ValueChanged<String?> onChanged;

  const GoalSubjectDeck({
    super.key,
    required this.subjects,
    required this.selectedSubjectId,
    required this.onChanged,
  });

  @override
  State<GoalSubjectDeck> createState() => _GoalSubjectDeckState();
}

class _GoalSubjectDeckState extends State<GoalSubjectDeck> {
  static const List<String> _filters = [
    'All',
    '1st Year',
    '2nd Year',
    '3rd Year',
    'Final Year',
  ];

  String _activeFilter = 'All';
  bool _searching = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _shortFilterLabel(String filter) => switch (filter) {
        '1st Year' => '1st',
        '2nd Year' => '2nd',
        '3rd Year' => '3rd',
        'Final Year' => 'Final',
        _ => 'All',
      };

  List<Subject> get _filteredSubjects {
    final q = _searchController.text.trim().toLowerCase();
    return widget.subjects.where((s) {
      if (_activeFilter != 'All') {
        final year = kSubjectYearMap[s.id];
        if (year != _activeFilter) return false;
      }
      if (q.isNotEmpty) {
        return s.name.toLowerCase().contains(q) ||
            s.id.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }

  Subject? get _selectedSubject {
    final id = widget.selectedSubjectId;
    if (id == null) return null;
    for (final s in widget.subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final selected = _selectedSubject;
    final selectedMeta = selected != null ? subjectMeta(selected.id) : null;
    final accent = selectedMeta?.accent ?? AppTheme.accentPrimary;
    final filtered = _filteredSubjects;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: theme.cardBackground,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: selected != null
              ? accent.withValues(alpha: 0.35)
              : theme.borderSubtle,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: selected != null ? 0.10 : 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with inline search toggle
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
                  'SUBJECT FOCUS',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.15,
                    color: theme.mutedText,
                  ),
                ),
              ),
              ApplePressable(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _searching = !_searching;
                    if (!_searching) _searchController.clear();
                  });
                },
                pressedScale: 0.92,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: _searching
                        ? accent.withValues(alpha: 0.14)
                        : theme.scaffoldBackground,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: _searching
                          ? accent.withValues(alpha: 0.45)
                          : theme.borderSubtle,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _searching ? Icons.close_rounded : Icons.search_rounded,
                        size: 13,
                        color: _searching ? accent : theme.mutedText,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _searching ? 'Close' : 'Find',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _searching ? accent : theme.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Live Selected Subject Hero Banner
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.12),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            ),
            child: selected != null && selectedMeta != null
                ? _SelectedSubjectHero(
                    key: ValueKey('sel_${selected.id}'),
                    subject: selected,
                    meta: selectedMeta,
                    onClear: () {
                      HapticFeedback.selectionClick();
                      widget.onChanged(null);
                    },
                  )
                : _AnySubjectHero(
                    key: const ValueKey('sel_any'),
                    accent: AppTheme.accentPrimary,
                  ),
          ),

          // Optional animated inline search bar
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _searching
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: theme.inkForeground,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 18,
                          color: theme.mutedText,
                        ),
                        hintText: 'Filter 19 MBBS subjects…',
                        hintStyle: TextStyle(
                          fontSize: 13,
                          color: theme.mutedText.withValues(alpha: 0.7),
                        ),
                        filled: true,
                        fillColor: theme.scaffoldBackground,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: theme.borderSubtle),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: theme.borderSubtle),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: accent, width: 1.4),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),

          const SizedBox(height: 12),

          // Animated Sliding MBBS Year Filter Rail
          _YearFilterRail(
            filters: _filters,
            active: _activeFilter,
            accent: accent,
            labelOf: _shortFilterLabel,
            onSelect: (f) {
              HapticFeedback.selectionClick();
              setState(() => _activeFilter = f);
            },
          ),

          const SizedBox(height: 12),

          // Animated Subject Emblem Card Carousel
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            child: filtered.isEmpty
                ? SizedBox(
                    key: const ValueKey('empty'),
                    height: 82,
                    child: Center(
                      child: Text(
                        'No subjects match “${_searchController.text.trim()}”',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: theme.mutedText,
                        ),
                      ),
                    ),
                  )
                : SizedBox(
                    key: ValueKey('grid_$_activeFilter'),
                    height: (MediaQuery.textScalerOf(context).scale(12) / 12) >
                            1.35
                        ? 156
                        : 114,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      clipBehavior: Clip.none,
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final subject = filtered[index];
                        final isSelected =
                            widget.selectedSubjectId == subject.id;
                        return _SubjectEmblemCard(
                          subject: subject,
                          selected: isSelected,
                          index: index,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.onChanged(isSelected ? null : subject.id);
                          },
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _SelectedSubjectHero extends StatelessWidget {
  final Subject subject;
  final SubjectMeta meta;
  final VoidCallback onClear;

  const _SelectedSubjectHero({
    super.key,
    required this.subject,
    required this.meta,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final year = kSubjectYearMap[subject.id];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            meta.accent.withValues(alpha: theme.isDark ? 0.24 : 0.14),
            meta.accent.withValues(alpha: theme.isDark ? 0.08 : 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: meta.accent.withValues(alpha: 0.42),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.isDark
                  ? meta.bgDark
                  : Colors.white.withValues(alpha: 0.92),
              border: Border.all(
                color: meta.accent.withValues(alpha: 0.55),
                width: 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: meta.accent.withValues(alpha: 0.25),
                  blurRadius: 12,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: SubjectSketchIcon(
              subjectId: subject.id,
              size: 24,
              color: meta.accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  subject.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.headingStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: theme.inkForeground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  year != null ? '$year · Focus logs tagged' : 'Focus logs tagged',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: meta.accent,
                  ),
                ),
              ],
            ),
          ),
          ApplePressable(
            onTap: onClear,
            pressedScale: 0.9,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.cardBackground.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: meta.accent.withValues(alpha: 0.3)),
              ),
              child: Text(
                'Clear',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: theme.inkForeground,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnySubjectHero extends StatelessWidget {
  final Color accent;
  const _AnySubjectHero({super.key, required this.accent});

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.scaffoldBackground.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.10),
              border: Border.all(color: accent.withValues(alpha: 0.25)),
            ),
            alignment: Alignment.center,
            child: Icon(Icons.auto_awesome_mosaic_rounded,
                size: 20, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Any subject',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: theme.inkForeground,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'Optional — pick one below to tint & organize',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: theme.mutedText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _YearFilterRail extends StatelessWidget {
  final List<String> filters;
  final String active;
  final Color accent;
  final String Function(String) labelOf;
  final ValueChanged<String> onSelect;

  const _YearFilterRail({
    required this.filters,
    required this.active,
    required this.accent,
    required this.labelOf,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final activeIndex = filters.indexOf(active).clamp(0, filters.length - 1);

    return Container(
      height: 36,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.scaffoldBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderSubtle.withValues(alpha: 0.8)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / filters.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                left: activeIndex * segmentWidth,
                top: 0,
                bottom: 0,
                width: segmentWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: theme.cardBackground,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.35),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: theme.isDark ? 0.25 : 0.06),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (final f in filters)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(f),
                        child: Center(
                          child: Text(
                            labelOf(f),
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: f == active
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: f == active ? accent : theme.mutedText,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SubjectEmblemCard extends StatelessWidget {
  final Subject subject;
  final bool selected;
  final int index;
  final VoidCallback onTap;

  const _SubjectEmblemCard({
    required this.subject,
    required this.selected,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final meta = subjectMeta(subject.id);
    final year = kSubjectYearMap[subject.id];
    final delayMs = (index * 30).clamp(0, 240);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 10),
            child: child,
          ),
        );
      },
      child: ApplePressable(
        onTap: onTap,
        pressedScale: 0.94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          width: 114,
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 9),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: selected
                  ? [
                      meta.accent.withValues(alpha: theme.isDark ? 0.30 : 0.16),
                      meta.accent.withValues(alpha: theme.isDark ? 0.14 : 0.06),
                    ]
                  : [
                      theme.scaffoldBackground,
                      theme.cardBackground,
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
                      color: meta.accent.withValues(alpha: 0.22),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: selected
                          ? meta.accent.withValues(alpha: 0.20)
                          : meta.accent.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: SubjectSketchIcon(
                      subjectId: subject.id,
                      size: 20,
                      color: meta.accent,
                    ),
                  ),
                  const Spacer(),
                  AnimatedScale(
                    scale: selected ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutBack,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: meta.accent,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              if (year != null)
                Text(
                  year.toUpperCase(),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: selected ? meta.accent : theme.mutedText,
                  ),
                ),
              const SizedBox(height: 1),
              Text(
                meta.displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  color: theme.inkForeground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
