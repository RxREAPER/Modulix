import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/user_rank.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/leaderboard_provider.dart';
import '../../providers/sync_provider.dart';
import '../../services/study_presence_service.dart';
import '../../services/sync_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/analytics/analytics_kit.dart';
import '../../widgets/analytics/community_names_strip.dart';
import '../../widgets/analytics/editorial_podium.dart';
import '../../widgets/analytics/personal_standing_dock.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/animations/filmic_metal_mesh_background.dart';
import '../../widgets/profile/profile_customization.dart';
import '../../widgets/year_tag.dart';
import '../auth/auth_screen.dart';

/// Modulix Focus Leaderboard Screen.
/// Built on the unified Filmic background + theme-harmonious tinted glass
/// (`docs/DESIGN_SYSTEM.md`). Top 20 only, `YearTag` beside users when set,
/// zero level badges, zero filter chips, zero synthetic peer rows.
class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  static String _formatGap(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    if (m > 0) return '${m}m';
    return '<1m';
  }

  /// Computes a live IST reset countdown from the user's `dayStartHour`.
  static String _resetCountdown(LeaderboardScale scale, int dayStartHour) {
    if (scale == LeaderboardScale.yearly) return 'Cumulative focus';
    final istNow = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    DateTime nextReset;
    switch (scale) {
      case LeaderboardScale.daily:
        nextReset = DateTime(istNow.year, istNow.month, istNow.day, dayStartHour);
        if (!nextReset.isAfter(istNow)) {
          nextReset = nextReset.add(const Duration(days: 1));
        }
        break;
      case LeaderboardScale.weekly:
        final daysToMon = (DateTime.monday - istNow.weekday + 7) % 7;
        nextReset = DateTime(
            istNow.year, istNow.month, istNow.day + daysToMon, dayStartHour);
        if (!nextReset.isAfter(istNow)) {
          nextReset = nextReset.add(const Duration(days: 7));
        }
        break;
      case LeaderboardScale.monthly:
        nextReset = DateTime(istNow.year, istNow.month, 1, dayStartHour);
        if (!nextReset.isAfter(istNow)) {
          nextReset = DateTime(istNow.year, istNow.month + 1, 1, dayStartHour);
        }
        break;
      case LeaderboardScale.yearly:
        return 'Cumulative focus';
    }
    final diff = nextReset.difference(istNow);
    final days = diff.inDays;
    final hours = diff.inHours % 24;
    final mins = diff.inMinutes % 60;
    if (days > 0) return 'Resets in ${days}d ${hours}h';
    if (hours > 0) return 'Resets in ${hours}h ${mins}m';
    return 'Resets in ${mins.clamp(1, 59)}m';
  }

  void _showEntrySheet(
    BuildContext context, {
    required LeaderboardEntry entry,
    required LeaderboardEntry? leader,
    required LeaderboardEntry? above,
    required LeaderboardScale scale,
  }) {
    HapticFeedback.selectionClick();
    final isDark = AppTheme.current.isDark;
    final accent = AppTheme.accentPrimary;
    final opaqueBase = AppTheme.cardBackground;
    final sheetColor = Color.lerp(opaqueBase, accent, isDark ? 0.14 : 0.05)!;
    final gapLeader =
        leader != null && entry.rank > 1 ? leader.totalSeconds - entry.totalSeconds : 0;
    final gapAbove =
        above != null && entry.rank > 1 ? above.totalSeconds - entry.totalSeconds : 0;

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: sheetColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.mutedText.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),
                ProfileAvatar(
                  size: 62,
                  colorId: entry.avatarColorId,
                  iconId: entry.avatarIconId,
                  doctorName: entry.displayName,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      entry.displayName,
                      textAlign: TextAlign.center,
                      style: AppTypography.sectionHeading(fontSize: 20),
                    ),
                    if (entry.mbbsYear != null)
                      YearTag(year: entry.mbbsYear, fontSize: 10.5),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '#${entry.rank} · ${scale.label}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: accent,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    AnalyticsKpiTile(
                      value: entry.formattedDuration,
                      label: scale.label,
                    ),
                    if (gapAbove > 0)
                      AnalyticsKpiTile(
                        value: _formatGap(gapAbove),
                        label: 'Behind #${above!.rank}',
                      ),
                    if (gapLeader > 0 && (above == null || above.rank != 1))
                      AnalyticsKpiTile(
                        value: _formatGap(gapLeader),
                        label: 'Behind #1',
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appThemeDataProvider);
    final isAuthenticated = ref.watch(isAuthenticatedProvider);
    final user = ref.watch(currentUserProvider);
    final leaderboardState = ref.watch(leaderboardProvider);
    final dayStartHour =
        ref.watch(appStateProvider.select((s) => s.valueOrNull?.dayStartHour)) ??
            5;
    final activeScale = leaderboardState.activeScale;
    final entries = leaderboardState.currentEntries;
    final standing = leaderboardState.currentStanding;
    final syncStatus = ref.watch(syncStatusProvider);
    final accent = AppTheme.accentPrimary;

    final first = entries.isNotEmpty ? entries[0] : null;
    final second = entries.length > 1 ? entries[1] : null;
    final third = entries.length > 2 ? entries[2] : null;
    final listEntries = entries.length > 3 ? entries.sublist(3) : const <LeaderboardEntry>[];
    final leaderSecs = first != null && first.totalSeconds > 0
        ? first.totalSeconds
        : 1;

    final myIndex = entries.indexWhere((e) => e.isCurrentUser);
    final myEntry = myIndex >= 0 ? entries[myIndex] : null;
    final aboveMe = myIndex > 0 ? entries[myIndex - 1] : null;
    final gapToTop20 = (!standing.isInTop20 && entries.length >= 20)
        ? (entries[19].totalSeconds - standing.totalSeconds)
            .clamp(0, 1 << 30)
        : null;

    final canPop = ModalRoute.of(context)?.canPop ?? false;
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        try {
          context.go('/analytics');
        } catch (_) {}
      },
      child: Scaffold(
        backgroundColor: AppTheme.paperBackground,
        body: FilmicMetalMeshBackground(
          child: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                Column(
                  children: [
                    // ── Clean Minimal Header ────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
                      child: Row(
                        children: [
                          IconButton(
                            icon: Icon(Icons.arrow_back_rounded,
                                color: AppTheme.inkForeground),
                            onPressed: () {
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/analytics');
                              }
                            },
                          ),
                          Expanded(
                            child: Text(
                              'Focus Leaderboard',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.headingStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.inkForeground,
                              ),
                            ),
                          ),
                          Consumer(
                            builder: (context, ref, _) {
                              final count = ref
                                  .watch(studyPresenceProvider)
                                  .activeDoctorsCount;
                              if (count <= 0) return const SizedBox.shrink();
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: const Color(0xFF10B981)
                                        .withValues(alpha: 0.30),
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Color(0xFF10B981),
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '$count live',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF059669),
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    // ── Scrollable Body ─────────────────────────────────────
                    Expanded(
                      child: RefreshIndicator(
                        color: accent,
                        backgroundColor: AppTheme.cardBackground,
                        onRefresh: () => ref
                            .read(leaderboardProvider.notifier)
                            .refreshStandings(),
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: EdgeInsets.fromLTRB(
                            16,
                            6,
                            16,
                            standing.isInTop20
                                ? (MediaQuery.paddingOf(context).bottom + 24)
                                : (MediaQuery.paddingOf(context).bottom + 104),
                          ),
                          children: [
                            // Sign-in card or subtle sync indicator
                            _AuthLeaderboardStatusBanner(
                              isAuthenticated: isAuthenticated,
                              user: user,
                              hasRemoteData: leaderboardState.hasRemoteData,
                              isLoading: leaderboardState.isLoading,
                              syncStatus: syncStatus,
                            ),

                            // Sliding scale rail (Daily | Weekly | Monthly | All time)
                            AnalyticsRangeRail<LeaderboardScale>(
                              options: const [
                                (value: LeaderboardScale.daily, label: 'Daily'),
                                (value: LeaderboardScale.weekly, label: 'Weekly'),
                                (value: LeaderboardScale.monthly, label: 'Monthly'),
                                (value: LeaderboardScale.yearly, label: 'All time'),
                              ],
                              selected: activeScale,
                              onChanged: (scale) => ref
                                  .read(leaderboardProvider.notifier)
                                  .switchScale(scale),
                              accent: accent,
                            ),
                            const SizedBox(height: 10),

                            // Live reset countdown (quiet text, no box)
                            Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    activeScale == LeaderboardScale.yearly
                                        ? Icons.all_inclusive_rounded
                                        : Icons.schedule_rounded,
                                    size: 13,
                                    color: accent,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      _resetCountdown(
                                          activeScale, dayStartHour),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.mutedText,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 260),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              child: KeyedSubtree(
                                key: ValueKey(activeScale),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (entries.isEmpty) ...[
                                      const SizedBox(height: 20),
                                      AnalyticsSurface(
                                        accent: accent,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 22, vertical: 28),
                                        child: Column(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(14),
                                              decoration: BoxDecoration(
                                                color: accent.withValues(
                                                    alpha: 0.12),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                Icons.military_tech_outlined,
                                                size: 32,
                                                color: accent,
                                              ),
                                            ),
                                            const SizedBox(height: 14),
                                            Text(
                                              leaderboardState.isLoading
                                                  ? 'Loading leaderboard…'
                                                  : leaderboardState.hasRemoteData
                                                      ? 'No Standings Recorded Yet'
                                                      : 'Leaderboard Unavailable',
                                              style: AppTypography.sectionHeading(
                                                  fontSize: 16),
                                              textAlign: TextAlign.center,
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              leaderboardState.isLoading
                                                  ? 'Fetching current standings.'
                                                  : leaderboardState.hasRemoteData
                                                      ? 'No visible study records are available yet.'
                                                      : 'Connect to refresh the leaderboard.',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: AppTheme.mutedText,
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                    ] else ...[
                                      EditorialPodium(
                                        first: first,
                                        second: second,
                                        third: third,
                                        onEntryTap: (entry) {
                                          final idx = entries.indexWhere(
                                              (e) => e.id == entry.id);
                                          _showEntrySheet(
                                            context,
                                            entry: entry,
                                            leader: first,
                                            above: idx > 0
                                                ? entries[idx - 1]
                                                : null,
                                            scale: activeScale,
                                          );
                                        },
                                      ),

                                      // Compact real climb strip if current user is in Top 20
                                      if (myEntry != null) ...[
                                        const SizedBox(height: 12),
                                        _MyClimbStrip(
                                          entry: myEntry,
                                          above: aboveMe,
                                          accent: accent,
                                          formatGap: _formatGap,
                                        ),
                                      ],
                                      const SizedBox(height: 14),
                                    ],

                                    if (listEntries.isNotEmpty) ...[
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 4, vertical: 4),
                                        child: Text(
                                          'TOP 20',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.0,
                                            color: AppTheme.mutedText,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      AnalyticsSurface(
                                        accent: accent,
                                        padding: EdgeInsets.zero,
                                        radius: 22,
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(21),
                                          child: ListView.separated(
                                            shrinkWrap: true,
                                            physics:
                                                const NeverScrollableScrollPhysics(),
                                            itemCount: listEntries.length,
                                            separatorBuilder: (_, __) => Divider(
                                              height: 1,
                                              thickness: 0.7,
                                              indent: 58,
                                              endIndent: 14,
                                              color: AppTheme.inkForeground
                                                  .withValues(
                                                      alpha: AppTheme
                                                              .current.isDark
                                                          ? 0.07
                                                          : 0.05),
                                            ),
                                            itemBuilder: (context, index) {
                                              final entry = listEntries[index];
                                              final entryIndex = index + 3;
                                              return _LeaderboardRow(
                                                entry: entry,
                                                fraction: (entry.totalSeconds /
                                                        leaderSecs)
                                                    .clamp(0.0, 1.0),
                                                onTap: () => _showEntrySheet(
                                                  context,
                                                  entry: entry,
                                                  leader: first,
                                                  above: entryIndex > 0
                                                      ? entries[entryIndex - 1]
                                                      : null,
                                                  scale: activeScale,
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 24),
                            const CommunityNamesStrip(),
                            const SizedBox(height: 10),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                if (standing.rank > 0 && !standing.isInTop20)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: PersonalStandingDock(
                      standing: standing,
                      gapToTop20Seconds: gapToTop20,
                      onStartFocus: () => context.push('/timer'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MyClimbStrip extends StatelessWidget {
  final LeaderboardEntry entry;
  final LeaderboardEntry? above;
  final Color accent;
  final String Function(int seconds) formatGap;

  const _MyClimbStrip({
    required this.entry,
    required this.above,
    required this.accent,
    required this.formatGap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final isLeading = entry.rank == 1 || above == null;
    final gapSecs = isLeading
        ? 0
        : (above!.totalSeconds - entry.totalSeconds).clamp(0, 1 << 30);
    final ratio = isLeading || above!.totalSeconds <= 0
        ? 1.0
        : (entry.totalSeconds / above!.totalSeconds).clamp(0.0, 1.0);
    final leadText = isLeading
        ? '#1 · Leading standings'
        : gapSecs <= 0
            ? '#${entry.rank} · Tied with #${above!.rank}'
            : '#${entry.rank} · ${formatGap(gapSecs)} behind #${above!.rank}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.16 : 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.28 : 0.18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isLeading
                    ? Icons.workspace_premium_rounded
                    : Icons.trending_up_rounded,
                size: 15,
                color: accent,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  leadText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.inkForeground,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                entry.formattedDuration,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (!isLeading) ...[
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 3.5,
                color: accent,
                backgroundColor: accent.withValues(alpha: 0.16),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  final LeaderboardEntry entry;
  final double fraction;
  final VoidCallback onTap;

  const _LeaderboardRow({
    required this.entry,
    required this.fraction,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final isUser = entry.isCurrentUser;
    final accent = AppTheme.accentPrimary;

    return InkWell(
      onTap: onTap,
      child: Container(
        color: isUser
            ? accent.withValues(alpha: isDark ? 0.16 : 0.08)
            : Colors.transparent,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: fraction,
                child: Container(
                  height: 2.0,
                  color: (isUser ? accent : AppTheme.mutedText)
                      .withValues(alpha: isUser ? 0.55 : (isDark ? 0.18 : 0.14)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '#${entry.rank}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: isUser ? accent : AppTheme.mutedText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ProfileAvatar(
                    size: 30,
                    colorId: entry.avatarColorId,
                    iconId: entry.avatarIconId,
                    doctorName: entry.displayName,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                entry.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: isUser
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: isUser
                                      ? accent
                                      : AppTheme.inkForeground,
                                ),
                              ),
                            ),
                            if (isUser) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'YOU',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: accent,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (entry.mbbsYear != null) ...[
                          const SizedBox(height: 3),
                          YearTag(year: entry.mbbsYear, fontSize: 9.5),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    entry.formattedDuration,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: isUser ? accent : AppTheme.inkForeground,
                      fontFeatures: const [FontFeature.tabularFigures()],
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

class _AuthLeaderboardStatusBanner extends StatelessWidget {
  final bool isAuthenticated;
  final dynamic user;
  final bool hasRemoteData;
  final bool isLoading;
  final SyncStatus syncStatus;

  const _AuthLeaderboardStatusBanner({
    required this.isAuthenticated,
    required this.user,
    required this.hasRemoteData,
    required this.isLoading,
    required this.syncStatus,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentPrimary;
    final isDark = AppTheme.current.isDark;

    if (!isAuthenticated) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: Color.lerp(
            AppTheme.cardBackground,
            accent,
            isDark ? 0.18 : 0.08,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: accent.withValues(alpha: isDark ? 0.28 : 0.20),
          ),
        ),
        child: Builder(
          builder: (context) {
            final textScale =
                MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
            final labelRow = Row(
              children: [
                Icon(Icons.public_rounded, size: 17, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sign in to join global standings',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkForeground,
                    ),
                  ),
                ),
              ],
            );
            final signInButton = ApplePressable(
              onTap: () {
                HapticFeedback.lightImpact();
                AuthScreen.show(context);
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Sign In',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            );
            if (textScale > 1.35) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  labelRow,
                  const SizedBox(height: 10),
                  signInButton,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: labelRow),
                const SizedBox(width: 10),
                signInButton,
              ],
            );
          },
        ),
      );
    }

    final synced =
        hasRemoteData && syncStatus == SyncStatus.synced && !isLoading;
    final indicator = synced ? const Color(0xFF059669) : AppTheme.mutedText;
    final statusText = isLoading
        ? 'Syncing standings…'
        : hasRemoteData
            ? (synced ? 'Live · synced' : 'Updates after sync')
            : 'Leaderboard unavailable';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 4, right: 4),
      child: Row(
        children: [
          Container(
            width: 6.5,
            height: 6.5,
            decoration: BoxDecoration(color: indicator, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              statusText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: indicator,
              ),
            ),
          ),
          Icon(
            synced ? Icons.cloud_done_outlined : Icons.cloud_outlined,
            size: 14,
            color: indicator,
          ),
        ],
      ),
    );
  }
}
