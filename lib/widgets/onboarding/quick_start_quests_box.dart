import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/quick_start_provider.dart';
import '../../theme/app_theme.dart';
import '../animations/apple_pressable.dart';

class QuickStartQuestsBox extends ConsumerWidget {
  final VoidCallback? onPersonalizeClock;
  final bool isEmbedded;

  const QuickStartQuestsBox({
    super.key,
    this.onPersonalizeClock,
    this.isEmbedded = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(quickStartProvider);
    final notifier = ref.read(quickStartProvider.notifier);

    if (state.isDismissed) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark ||
        AppTheme.current.isDark;
    final bg = isDark
        ? const Color(0xFF1E293B)
        : AppTheme.cardWhite;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : AppTheme.sketchBorderColor;
    final accent = isDark ? const Color(0xFF38BDF8) : AppTheme.accentPrimary;

    return AnimatedSize(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      child: state.isCollapsed
          ? _buildCollapsedPill(context, state, notifier, bg, border, accent, isDark)
          : _buildExpandedCard(context, state, notifier, bg, border, accent, isDark),
    );
  }

  /// Compact single-line progress pill
  Widget _buildCollapsedPill(
    BuildContext context,
    QuickStartState state,
    QuickStartNotifier notifier,
    Color bg,
    Color border,
    Color accent,
    bool isDark,
  ) {
    return Container(
      margin: EdgeInsets.only(bottom: isEmbedded ? 10 : 0),
      padding: EdgeInsets.symmetric(horizontal: isEmbedded ? 0 : 20, vertical: isEmbedded ? 2 : 6),
      child: Center(
        child: ApplePressable(
          pressedScale: 0.95,
          onTap: notifier.toggleCollapse,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A).withValues(alpha: 0.85) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: accent.withValues(alpha: isDark ? 0.40 : 0.28), width: 1.1),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: isDark ? 0.15 : 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded, size: 13, color: accent),
                const SizedBox(width: 7),
                Text(
                  'Getting Started (${state.completedCount}/${state.totalCount})',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.unfold_more_rounded,
                  size: 13,
                  color: accent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Full expanded hero box
  Widget _buildExpandedCard(
    BuildContext context,
    QuickStartState state,
    QuickStartNotifier notifier,
    Color bg,
    Color border,
    Color accent,
    bool isDark,
  ) {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: isEmbedded ? 0 : 20,
        vertical: isEmbedded ? 2 : 10,
      ).copyWith(bottom: isEmbedded ? 12 : 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isEmbedded
            ? accent.withValues(alpha: isDark ? 0.08 : 0.04)
            : bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.35 : 0.22),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: isDark ? 0.12 : 0.04),
            blurRadius: 14,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Header Row ────────────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(7.0),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.20 : 0.10),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.35),
                    width: 1.0,
                  ),
                ),
                child: Icon(Icons.auto_awesome_rounded, size: 15, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'GETTING STARTED',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Build your daily study rhythm',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFFCBD5E1) : AppTheme.inkForeground,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                children: [
                  // Progress Pill
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: state.isAllCompleted
                          ? (isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5))
                          : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${state.completedCount} of ${state.totalCount}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: state.isAllCompleted
                            ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                            : accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Collapse Button
                  ApplePressable(
                    pressedScale: 0.88,
                    onTap: notifier.toggleCollapse,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.expand_less_rounded,
                        size: 16,
                        color: isDark ? Colors.white70 : AppTheme.mutedText,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ── Progress Bar ──────────────────────────────────────────────────
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.0, end: state.progress),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 4,
                  backgroundColor: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.06),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    state.isAllCompleted
                        ? const Color(0xFF10B981)
                        : accent,
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // ── Celebration Banner when All Complete ──────────────────────────
          if (state.isAllCompleted) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF064E3B).withValues(alpha: 0.5)
                    : const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? const Color(0xFF059669) : const Color(0xFFA7F3D0),
                  width: 1.0,
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded,
                      color: Color(0xFF10B981), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'All setup tasks complete! Workspace is ready.',
                      style: TextStyle(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w700,
                        color: isDark ? const Color(0xFFA7F3D0) : const Color(0xFF065F46),
                      ),
                    ),
                  ),
                  ApplePressable(
                    pressedScale: 0.92,
                    onTap: notifier.dismiss,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Dismiss',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            // ── 4 Actionable Quests ─────────────────────────────────────────
            _buildQuestRow(
              context: context,
              title: 'Set your first daily study target',
              isDone: state.hasSetTarget,
              accent: accent,
              isDark: isDark,
              onTap: () {
                HapticFeedback.lightImpact();
                context.push('/daily-tasks');
              },
            ),
            const SizedBox(height: 8),
            _buildQuestRow(
              context: context,
              title: 'Complete a 10-minute focus session',
              isDone: state.hasFocused,
              accent: accent,
              isDark: isDark,
              onTap: () {
                HapticFeedback.lightImpact();
                context.push('/timer');
              },
            ),
            const SizedBox(height: 8),
            _buildQuestRow(
              context: context,
              title: 'Explore the curriculum',
              isDone: state.hasExploredCurriculum,
              accent: accent,
              isDark: isDark,
              onTap: () {
                HapticFeedback.lightImpact();
                notifier.markCurriculumVisited();
                context.push('/curriculum');
              },
            ),
            const SizedBox(height: 8),
            _buildQuestRow(
              context: context,
              title: 'Personalize your study desk clock',
              isDone: state.hasPersonalizedClock,
              accent: accent,
              isDark: isDark,
              onTap: () {
                HapticFeedback.lightImpact();
                notifier.markClockPersonalized();
                if (onPersonalizeClock != null) {
                  onPersonalizeClock!();
                } else {
                  context.push('/settings?from=/');
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuestRow({
    required BuildContext context,
    required String title,
    required bool isDone,
    required Color accent,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return ApplePressable(
      pressedScale: 0.98,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: isDark
              ? (isDone
                  ? Colors.white.withValues(alpha: 0.025)
                  : const Color(0xFF0F172A).withValues(alpha: 0.80))
              : (isDone
                  ? Colors.black.withValues(alpha: 0.02)
                  : Colors.white),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDone
                ? (isDark ? Colors.white.withValues(alpha: 0.05) : AppTheme.borderLight)
                : accent.withValues(alpha: isDark ? 0.35 : 0.25),
            width: isDone ? 0.8 : 1.0,
          ),
          boxShadow: isDone
              ? null
              : [
                  BoxShadow(
                    color: accent.withValues(alpha: isDark ? 0.08 : 0.03),
                    blurRadius: 6,
                    offset: const Offset(0, 1.5),
                  ),
                ],
        ),
        child: Row(
          children: [
            // Checkmark Icon Container with accent indicator
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: isDone
                    ? const Color(0xFF10B981)
                    : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white),
                shape: BoxShape.circle,
                border: isDone
                    ? null
                    : Border.all(
                        color: accent.withValues(alpha: 0.55),
                        width: 1.5,
                      ),
              ),
              child: isDone
                  ? const Center(
                      child: Icon(Icons.check_rounded, size: 13, color: Colors.white),
                    )
                  : Center(
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
            ),
            const SizedBox(width: 9),

            // Setup Tour Badge Tag
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1.5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.18 : 0.10),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: accent.withValues(alpha: isDark ? 0.30 : 0.20),
                  width: 0.75,
                ),
              ),
              child: Text(
                'SETUP',
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: accent,
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Task title
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isDone ? FontWeight.w500 : FontWeight.w600,
                  decoration: isDone ? TextDecoration.lineThrough : null,
                  decorationColor: isDark ? Colors.white38 : Colors.grey.shade500,
                  color: isDone
                      ? (isDark ? Colors.white38 : AppTheme.mutedText)
                      : (isDark ? Colors.white : AppTheme.inkForeground),
                ),
              ),
            ),
            Icon(
              isDone ? Icons.done_all_rounded : Icons.arrow_forward_ios_rounded,
              size: 11,
              color: isDone
                  ? const Color(0xFF10B981)
                  : accent.withValues(alpha: isDark ? 0.8 : 0.7),
            ),
          ],
        ),
      ),
    );
  }
}
