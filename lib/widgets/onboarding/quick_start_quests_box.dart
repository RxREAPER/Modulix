import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/quick_start_provider.dart';
import '../../theme/app_theme.dart';
import '../animations/apple_pressable.dart';

class QuickStartQuestsBox extends ConsumerWidget {
  final VoidCallback? onPersonalizeClock;

  const QuickStartQuestsBox({
    super.key,
    this.onPersonalizeClock,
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Center(
        child: ApplePressable(
          pressedScale: 0.95,
          onTap: notifier.toggleCollapse,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded, size: 14, color: accent),
                const SizedBox(width: 7),
                Text(
                  'Resident Quick-Start (${state.completedCount}/${state.totalCount})',
                  style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.unfold_more_rounded,
                  size: 14,
                  color: isDark ? Colors.white70 : AppTheme.mutedText,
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
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: border, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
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
                padding: const EdgeInsets.all(7.5),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.20 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.35),
                    width: 1.0,
                  ),
                ),
                child: Icon(Icons.auto_awesome_rounded, size: 16, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'RESIDENT QUICK-START',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Build your clinical study rhythm',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.0,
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

          const SizedBox(height: 14),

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
                  minHeight: 5,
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

          const SizedBox(height: 16),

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
                      color: Color(0xFF10B981), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'All 4 Milestones Reached! Desk setup complete.',
                      style: TextStyle(
                        fontSize: 12.5,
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
                        'Clear Desk',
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
            const SizedBox(height: 10),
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
            const SizedBox(height: 10),
            _buildQuestRow(
              context: context,
              title: 'Explore your 19 MBBS Subjects',
              isDone: state.hasExploredCurriculum,
              accent: accent,
              isDark: isDark,
              onTap: () {
                HapticFeedback.lightImpact();
                notifier.markCurriculumVisited();
                context.push('/curriculum');
              },
            ),
            const SizedBox(height: 10),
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: isDone ? 0.03 : 0.06)
              : (isDone ? Colors.black.withValues(alpha: 0.02) : AppTheme.parchmentSurface),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: isDone ? 0.05 : 0.08)
                : AppTheme.borderLight,
            width: 0.8,
          ),
        ),
        child: Row(
          children: [
            // Checkmark Icon Container
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: isDone
                    ? const Color(0xFF10B981)
                    : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white),
                shape: BoxShape.circle,
                border: isDone
                    ? null
                    : Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.25)
                            : Colors.grey.shade400,
                        width: 1.5,
                      ),
              ),
              child: isDone
                  ? const Center(
                      child: Icon(Icons.check_rounded, size: 14, color: Colors.white),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13,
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
              size: 12,
              color: isDone
                  ? const Color(0xFF10B981)
                  : (isDark ? Colors.white54 : AppTheme.mutedText),
            ),
          ],
        ),
      ),
    );
  }
}
