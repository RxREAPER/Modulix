import 'package:flutter/material.dart';

import '../../models/user_rank.dart';
import '../../theme/app_theme.dart';
import '../animations/apple_pressable.dart';
import '../year_tag.dart';

/// Floating tinted-glass sticky dock displaying personal rank, MBBS YearTag,
/// focus duration, optional real gap to #20, and quick Focus launch orb.
class PersonalStandingDock extends StatelessWidget {
  final UserStanding standing;
  final VoidCallback onStartFocus;
  final int? gapToTop20Seconds;

  const PersonalStandingDock({
    super.key,
    required this.standing,
    required this.onStartFocus,
    this.gapToTop20Seconds,
  });

  String _fmtGap(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    if (h > 0 && m > 0) return '${h}h ${m}m to Top 20';
    if (h > 0) return '${h}h to Top 20';
    if (m > 0) return '${m}m to Top 20';
    return '<1m to Top 20';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final accent = AppTheme.accentPrimary;
    final base = AppTheme.cardBackground;
    final surface = Color.lerp(base, accent, isDark ? 0.22 : 0.10)!;

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: accent.withValues(alpha: isDark ? 0.34 : 0.22),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.12),
              offset: const Offset(0, 6),
              blurRadius: 20,
            ),
          ],
        ),
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'YOUR STANDING',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                    color: AppTheme.mutedText,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '#${standing.rank}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (standing.mbbsYear != null)
                      YearTag(year: standing.mbbsYear, fontSize: 10.0),
                  ],
                ),
              ],
            ),
            const SizedBox(width: 14),
            Container(
              height: 30,
              width: 1,
              color: AppTheme.inkForeground
                  .withValues(alpha: isDark ? 0.12 : 0.08),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${standing.formattedDuration} studied',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.inkForeground,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (gapToTop20Seconds != null && gapToTop20Seconds! > 0) ...[
                    const SizedBox(height: 1),
                    Text(
                      _fmtGap(gapToTop20Seconds!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            ApplePressable(
              onTap: onStartFocus,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.36),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
