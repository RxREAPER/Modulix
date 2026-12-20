import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/personalization_provider.dart';
import '../../theme/app_theme.dart';

/// Calm, dismissible banner shown only when confidence thresholds are met.
/// Never auto-switches the user's chosen Study Style.
class HomeAdaptiveSuggestionBanner extends ConsumerWidget {
  const HomeAdaptiveSuggestionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(experienceLayoutProvider);
    final snapshot = layout.snapshot;
    if (!layout.showAdaptiveSuggestion || snapshot == null) {
      return const SizedBox.shrink();
    }
    final accent = AppTheme.accentPrimary;
    final ink = AppTheme.inkForeground;
    final muted = AppTheme.mutedText;
    final reason = snapshot.reasons.isNotEmpty
        ? snapshot.reasons.first
        : 'Based on your recent study pattern.';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: 0.24)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 16, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Try ${snapshot.suggestedStyle.label}?',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              reason,
              style: TextStyle(fontSize: 12, color: muted, height: 1.35),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                FilledButton(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    ref.read(personalizationProvider.notifier).setStudyStyle(
                          snapshot.suggestedStyle,
                          source: 'adaptive_suggestion',
                        );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Apply layout',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 10),
                TextButton(
                  onPressed: () => ref
                      .read(personalizationProvider.notifier)
                      .dismissSuggestion(),
                  child: Text(
                    'Not now',
                    style: TextStyle(fontSize: 12, color: muted),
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
