import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/app_state.dart';
import '../../providers/app_state_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/feedback/modulix_toast.dart';

class SyllabusEditionScreen extends ConsumerWidget {
  const SyllabusEditionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeEdition =
        ref.watch(appStateProvider.select((s) => s.valueOrNull?.activeEdition)) ??
            'marrow_8';
    final notifier = ref.read(appStateProvider.notifier);

    final canPop = ModalRoute.of(context)?.canPop ?? false;
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        try {
          context.go('/settings');
        } catch (_) {}
      },
      child: Scaffold(
        backgroundColor: AppTheme.paperBackground,
        appBar: AppBar(
          backgroundColor: AppTheme.paperBackground,
          elevation: 0,
          centerTitle: false,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: AppTheme.inkForeground),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/settings');
              }
            },
          ),
        title: Text(
          'Syllabus Edition',
          style: AppTheme.headingStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppTheme.inkForeground,
          ),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
        children: [
          Text(
            'AVAILABLE EDITIONS',
            style: AppTypography.sectionMicroHeader(
              fontSize: 10.5,
              letterSpacing: 1.1,
              color: AppTheme.mutedText,
            ),
          ),
          const SizedBox(height: 12),

          // Edition 8 Card
          _EditionCard(
            editionId: 'marrow_8',
            title: 'Edition 8',
            editionTag: 'CURRENT STANDARD (2024–2026)',
            subjectsCount: 19,
            videosCount: 848,
            isActive: activeEdition == 'marrow_8',
            badgeColor: AppTheme.primaryBlue,
            onSelect: () {
              if (activeEdition != 'marrow_8') {
                notifier.switchEdition('marrow_8');
                ModulixToast.showSuccess(
                  context,
                  message: 'Switched active syllabus to Edition 8',
                );
              }
            },
          ),

          const SizedBox(height: 16),

          // Edition 6.5 Card
          _EditionCard(
            editionId: 'marrow_6_5',
            title: 'Edition 6.5',
            editionTag: 'CLASSIC FOUNDATION',
            subjectsCount: 19,
            videosCount: 792,
            isActive: activeEdition == 'marrow_6_5',
            badgeColor: Colors.teal,
            onSelect: () {
              if (activeEdition != 'marrow_6_5') {
                notifier.switchEdition('marrow_6_5');
                ModulixToast.showSuccess(
                  context,
                  message: 'Switched active syllabus to Edition 6.5',
                );
              }
            },
          ),

          const SizedBox(height: 16),

          // Self-Study Option Card
          _SelfStudyCard(
            isActive: activeEdition == 'self_study',
            onSelect: () {
              if (activeEdition != 'self_study') {
                notifier.switchEdition('self_study');
                ModulixToast.showInfo(
                  context,
                  message: 'Switched to Self-Study mode',
                );
              }
            },
          ),
        ],
      ),
    ),
  );
}
}

class _SelfStudyCard extends StatelessWidget {
  final bool isActive;
  final VoidCallback onSelect;

  const _SelfStudyCard({
    required this.isActive,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentPrimary;
    return ApplePressable(
      pressedScale: 0.98,
      onPressed: onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? accent : AppTheme.borderLight,
            width: isActive ? 2.0 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: isActive
                  ? accent.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: isActive ? 10 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'TEXTBOOKS & NOTES',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                      color: accent,
                    ),
                  ),
                ),
                const Spacer(),
                if (isActive)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_rounded,
                            color: Colors.white, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          'ACTIVE',
                          style: AppTypography.microBadge(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Text(
                    'Tap to activate',
                    style: AppTypography.compactAction(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.mutedText,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Self-Study',
              style: AppTypography.cardTitle(
                fontSize: 17.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.inkForeground,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: accent.withValues(alpha: 0.18),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppState.selfStudyTrackingNote,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: AppTheme.inkForeground.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditionCard extends StatelessWidget {
  final String editionId;
  final String title;
  final String editionTag;
  final int subjectsCount;
  final int videosCount;
  final bool isActive;
  final Color badgeColor;
  final VoidCallback onSelect;

  const _EditionCard({
    required this.editionId,
    required this.title,
    required this.editionTag,
    required this.subjectsCount,
    required this.videosCount,
    required this.isActive,
    required this.badgeColor,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return ApplePressable(
      pressedScale: 0.98,
      onPressed: onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? badgeColor : AppTheme.borderLight,
            width: isActive ? 2.0 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: isActive
                  ? badgeColor.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: isActive ? 10 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      editionTag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                        color: badgeColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (isActive)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_rounded, color: Colors.white, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          'ACTIVE',
                          style: AppTypography.microBadge(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Text(
                    'Tap to activate',
                    style: AppTypography.compactAction(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.mutedText,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: AppTypography.cardTitle(
                fontSize: 17.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.inkForeground,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _StatBadge(
                      icon: Icons.menu_book_rounded,
                      label: '$subjectsCount Subjects',
                    ),
                    const SizedBox(width: 8),
                    _StatBadge(
                      icon: Icons.play_circle_outline_rounded,
                      label: '$videosCount Videos',
                    ),
                  ],
                ),
                if (!isActive)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 5),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide(color: AppTheme.cardBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: onSelect,
                    child: Text(
                      'Activate',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.inkForeground,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const _StatBadge({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.parchmentSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderLight, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppTheme.mutedText),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppTheme.inkForeground,
            ),
          ),
        ],
      ),
    );
  }
}
