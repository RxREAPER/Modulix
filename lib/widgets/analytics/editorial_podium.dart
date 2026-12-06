import 'package:flutter/material.dart';
import '../../models/user_rank.dart';
import '../../theme/app_theme.dart';
import '../profile/profile_customization.dart';

class EditorialPodium extends StatelessWidget {
  final LeaderboardEntry? first;
  final LeaderboardEntry? second;
  final LeaderboardEntry? third;
  final ValueChanged<LeaderboardEntry>? onEntryTap;

  const EditorialPodium({
    super.key,
    this.first,
    this.second,
    this.third,
    this.onEntryTap,
  });

  @override
  Widget build(BuildContext context) {
    final entries =
        [first, second, third].whereType<LeaderboardEntry>().toList();
    if (entries.isEmpty) return const SizedBox.shrink();
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(children: [
          for (int i = 0; i < entries.length; i++)
            _StandingRow(entry: entries[i], index: i, onTap: onEntryTap),
        ]));
  }
}

class _StandingRow extends StatelessWidget {
  final LeaderboardEntry entry;
  final int index;
  final ValueChanged<LeaderboardEntry>? onTap;
  const _StandingRow(
      {required this.entry, required this.index, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final champion = entry.rank == 1;
    final accent = AppTheme.accentPrimary;
    return TweenAnimationBuilder<double>(
        key: ValueKey('${entry.id}-${entry.rank}'),
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : Duration(milliseconds: 480 + 120 * index),
        curve: Curves.easeOutCubic,
        builder: (_, value, child) => Opacity(
            opacity: value,
            child: Transform.translate(
                offset: Offset(18 * (1 - value), 0), child: child)),
        child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
                color: Color.alphaBlend(
                    accent.withValues(alpha: champion ? .14 : .035),
                    AppTheme.cardBackground),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                        color: champion
                            ? accent.withValues(alpha: .5)
                            : AppTheme.cardBorder)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: onTap == null ? null : () => onTap!(entry),
                    child: Padding(
                        padding: EdgeInsets.all(champion ? 18 : 14),
                        child: Row(children: [
                          Text(entry.rank.toString().padLeft(2, '0'),
                              style: AppTypography.metricValue(
                                  fontSize: champion ? 28 : 20)),
                          const SizedBox(width: 12),
                          ProfileAvatar(
                              size: champion ? 48 : 36,
                              colorId: entry.avatarColorId,
                              iconId: entry.avatarIconId,
                              doctorName: entry.displayName),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(entry.displayName,
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.inkForeground)),
                                Text(entry.formattedDuration,
                                    style:
                                        TextStyle(color: AppTheme.mutedText)),
                              ])),
                          if (onTap != null)
                            Icon(Icons.chevron_right,
                                size: 18, color: AppTheme.mutedText),
                        ]))))));
  }
}
