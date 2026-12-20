import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/personalization_provider.dart';
import '../../providers/syllabus_provider.dart';
import '../../providers/curriculum_sort_provider.dart';
import '../../models/app_state.dart';
import '../../models/syllabus.dart';
import '../../theme/app_theme.dart';
import '../../widgets/curriculum/curriculum_search_bar.dart';
import '../../widgets/curriculum/modern_subject_folder_card.dart';
import '../../widgets/profile/profile_customization.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../services/tour/app_tour_controller.dart';
import '../../widgets/errors/app_error_state_view.dart';
import '../../widgets/loading/app_shimmer.dart';
import '../../widgets/in_situ_hint_pill.dart';

class CurriculumScreen extends ConsumerWidget {
  const CurriculumScreen({super.key});

  Color _yearBadgeColor(String year) {
    switch (year) {
      case '1st Year':
        return const Color(0xFF2563EB); // Royal Blue
      case '2nd Year':
        return const Color(0xFFDC2626); // Crimson
      case '3rd Year':
        return const Color(0xFF0D9488); // Teal
      case 'Final Year':
        return const Color(0xFF7C3AED); // Purple
      case 'Revision':
        return const Color(0xFFD97706); // Amber
      default:
        return AppTheme.primaryBlue;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final syllabus = ref.watch(activeSyllabusProvider);
    final completionMap = ref.watch(syllabusMetricsProvider);
    final appState = ref.watch(appStateProvider).value;
    final sortMode = ref.watch(curriculumSortProvider);
    final recentTimestamps = ref.watch(recentSubjectsProvider);
    final layout = ref.watch(experienceLayoutProvider);

    return Scaffold(
      backgroundColor: AppTheme.paperBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.paperBackground,
        title: Row(
          children: [
            Text(
              'Library',
              style: AppTheme.headingStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: AppTheme.inkForeground,
              ),
            ),
          ],
        ),
        actions: [
          if (appState != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: ProfileAvatar(
                size: 42,
                colorId: appState.avatarColorId,
                iconId: appState.avatarIconId,
                doctorName: appState.doctorName,
                onTap: () => context.go('/settings?from=/curriculum'),
              ),
            ),
        ],
      ),
      body: syllabus.when(
        loading: () => const CurriculumSkeletonView(),
        error: (e, st) => AppErrorStateView(
          error: e,
          stackTrace: st,
          onRetry: () => ref.refresh(activeSyllabusProvider),
        ),
        data: (subjects) {

          // Prepare sorted subjects
          final sortedSubjects = List<Subject>.from(subjects);
          if (sortMode == CurriculumSortMode.mostRecent) {
            sortedSubjects.sort((a, b) {
              final timeA = recentTimestamps[a.id] ?? 0;
              final timeB = recentTimestamps[b.id] ?? 0;
              if (timeA != timeB) {
                return timeB.compareTo(timeA); // descending
              }
              return subjects.indexOf(a).compareTo(subjects.indexOf(b));
            });
          }

          // Prepare year groups for year-wise sort
          final Map<String, List<Subject>> yearGroups = {};
          for (final year in kCurriculumYears) {
            yearGroups[year] = [];
          }
          for (final s in subjects) {
            final year = kSubjectYearMap[s.id] ?? 'Final Year';
            yearGroups.putIfAbsent(year, () => []).add(s);
          }

          final List<Widget> slivers = [
            // Top Pinned / Header Controls
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Live Search Bar
                    CurriculumSearchBar(subjects: subjects),

                    // Pinned or selected MBBS year quick-jump shelf
                    Builder(builder: (context) {
                      final yearLabel = appState?.mbbsYear?.label;
                      final featured = layout.pinnedSubjectIds.isNotEmpty
                          ? subjects
                              .where((s) => layout.pinnedSubjectIds.contains(s.id))
                              .toList()
                          : (yearLabel != null
                              ? subjects
                                  .where((s) => kSubjectYearMap[s.id] == yearLabel)
                                  .toList()
                              : const <Subject>[]);
                      if (featured.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              layout.pinnedSubjectIds.isNotEmpty
                                  ? 'PINNED FOR YOU'
                                  : 'FOR ${yearLabel!.toUpperCase()}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                                color: AppTheme.mutedText,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (final s in featured) ...[
                                    ApplePressable(
                                      onTap: () => context
                                          .push('/curriculum/${s.id}'),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 7),
                                        decoration: BoxDecoration(
                                          color: AppTheme.accentPrimary
                                              .withValues(alpha: 0.08),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: AppTheme.accentPrimary
                                                .withValues(alpha: 0.2),
                                          ),
                                        ),
                                        child: Text(
                                          s.name,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.inkForeground,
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
                        ),
                      );
                    }),

                    if (appState?.isSelfStudyEdition == true)
                      Container(
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.accentPrimary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color:
                                AppTheme.accentPrimary.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                              color: AppTheme.accentPrimary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppState.selfStudyTrackingNote,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: AppTheme.inkForeground
                                      .withValues(alpha: 0.88),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // In-Situ Feature Hint Box: 19 MBBS Subjects & Editions
                    const InSituHintPill(
                      prefKey: 'hint_curriculum_catalog_seen',
                      title: '19 MBBS SUBJECTS & EDITIONS',
                      message:
                          'Browse video modules, Q-Banks, and notes across Editions 6.5, 8, and 8.5 with real-time completion tracking.',
                      icon: Icons.menu_book_rounded,
                      margin: EdgeInsets.only(top: 14),
                      tapToDismiss: false,
                    ),

                    const SizedBox(height: 18),

                    // 3. Filter Chips
                    RepaintBoundary(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _CurriculumSortFilterChip(
                              label: 'Default',
                              isSelected:
                                  sortMode == CurriculumSortMode.defaultOrder,
                              onTap: () {
                                FocusScope.of(context).unfocus();
                                FocusManager.instance.primaryFocus?.unfocus();
                                ref
                                    .read(curriculumSortProvider.notifier)
                                    .setMode(CurriculumSortMode.defaultOrder);
                              },
                            ),
                            const SizedBox(width: 8),
                            _CurriculumSortFilterChip(
                              label: 'Most Recent',
                              isSelected:
                                  sortMode == CurriculumSortMode.mostRecent,
                              onTap: () {
                                FocusScope.of(context).unfocus();
                                FocusManager.instance.primaryFocus?.unfocus();
                                ref
                                    .read(curriculumSortProvider.notifier)
                                    .setMode(CurriculumSortMode.mostRecent);
                              },
                            ),
                            const SizedBox(width: 8),
                            _CurriculumSortFilterChip(
                              label: 'Year Wise',
                              isSelected:
                                  sortMode == CurriculumSortMode.yearWise,
                              onTap: () {
                                FocusScope.of(context).unfocus();
                                FocusManager.instance.primaryFocus?.unfocus();
                                ref
                                    .read(curriculumSortProvider.notifier)
                                    .setMode(CurriculumSortMode.yearWise);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    ],
                  ),
                ),
              ),
          ];

          // 5. Grid presentation based on active sort mode
          if (sortMode == CurriculumSortMode.yearWise) {
            for (final year in kCurriculumYears) {
              final groupSubjects = yearGroups[year] ?? [];
              if (groupSubjects.isEmpty) continue;

              slivers.add(
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 4.0,
                          height: 18.0,
                          decoration: BoxDecoration(
                            color: _yearBadgeColor(year),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          year,
                          style: AppTheme.headingStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.inkForeground,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${groupSubjects.length} ${groupSubjects.length == 1 ? "Subject" : "Subjects"}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );

              slivers.add(
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.94,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final subject = groupSubjects[index];
                        final completion =
                            completionMap?[subject.id] ?? 0.0;

                        final card = ModernSubjectFolderCard(
                          subject: subject,
                          completion: completion,
                          onTap: () {
                            FocusScope.of(context).unfocus();
                            FocusManager.instance.primaryFocus?.unfocus();
                            context.push('/curriculum/${subject.id}');
                          },
                        );

                        if (year == kCurriculumYears.first) {
                          if (index == 0) {
                            return Container(
                              key: TourTargetRegistry.keyFor(TourTargetId.curriculumSubject1),
                              child: card,
                            );
                          }
                          if (index == 1) {
                            return Container(
                              key: TourTargetRegistry.keyFor(TourTargetId.curriculumSubject2),
                              child: card,
                            );
                          }
                        }

                        return card;
                      },
                      childCount: groupSubjects.length,
                    ),
                  ),
                ),
              );
            }

            slivers.add(
              SliverToBoxAdapter(
                child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 100.0),
              ),
            );
          } else {
            slivers.add(
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                    18, 0, 18, MediaQuery.paddingOf(context).bottom + 100.0),
                sliver: SliverGrid(
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.94,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final subject = sortedSubjects[index];
                      final completion = completionMap?[subject.id] ?? 0.0;

                      final card = ModernSubjectFolderCard(
                        subject: subject,
                        completion: completion,
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          FocusManager.instance.primaryFocus?.unfocus();
                          context.push('/curriculum/${subject.id}');
                        },
                      );

                      if (index == 0) {
                        return Container(
                          key: TourTargetRegistry.keyFor(TourTargetId.curriculumSubject1),
                          child: card,
                        );
                      }
                      if (index == 1) {
                        return Container(
                          key: TourTargetRegistry.keyFor(TourTargetId.curriculumSubject2),
                          child: card,
                        );
                      }

                      return card;
                    },
                    childCount: sortedSubjects.length,
                  ),
                ),
              ),
            );
          }

          return NotificationListener<ScrollStartNotification>(
            onNotification: (_) {
              FocusScope.of(context).unfocus();
              FocusManager.instance.primaryFocus?.unfocus();
              return false;
            },
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () {
                FocusScope.of(context).unfocus();
                FocusManager.instance.primaryFocus?.unfocus();
              },
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics()),
                slivers: slivers,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CurriculumSortFilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _CurriculumSortFilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ApplePressable(
      onTap: onTap,
      pressedScale: 0.94,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6.5),
        decoration: isSelected
            ? BoxDecoration(
                color: AppTheme.accentPrimary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.accentPrimary,
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.accentPrimary.withValues(alpha: 0.28),
                    offset: const Offset(1.5, 2),
                    blurRadius: 2,
                  ),
                ],
              )
            : BoxDecoration(
                color: AppTheme.cardWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.borderLight,
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.inkForeground.withValues(alpha: 0.04),
                    offset: const Offset(1, 1),
                    blurRadius: 0,
                  ),
                ],
              ),
        child: Text(
          label,
          style: AppTypography.compactAction(
            fontSize: 12.0,
            fontWeight: FontWeight.w600,
            color: isSelected ? AppTheme.onAccent : AppTheme.inkForeground,
            letterSpacing: 0.1,
          ),
        ),
      ),
    );
  }
}

