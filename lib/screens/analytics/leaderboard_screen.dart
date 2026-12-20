import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/user_rank.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/leaderboard_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/analytics/editorial_podium.dart';
import '../../widgets/analytics/community_names_strip.dart';
import '../../widgets/analytics/personal_standing_dock.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/profile/profile_customization.dart';
import '../../widgets/year_tag.dart';
import '../../providers/auth_provider.dart';
import '../../providers/sync_provider.dart';
import '../../services/sync_service.dart';
import '../../services/study_presence_service.dart';
import '../auth/auth_screen.dart';

/// Modulix Focus Leaderboard Screen.
/// Displays Top 20 standings across Daily, Weekly, Monthly, and All-time scales,
/// with each member's selected MBBS year tag and personal standing dock.
class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  @override
  Widget build(BuildContext context) {
    ref.watch(appThemeDataProvider);
    final isAuthenticated = ref.watch(isAuthenticatedProvider);
    final user = ref.watch(currentUserProvider);
    final leaderboardState = ref.watch(leaderboardProvider);
    final activeScale = leaderboardState.activeScale;
    final entries = leaderboardState.currentEntries;
    final standing = leaderboardState.currentStanding;
    final syncStatus = ref.watch(syncStatusProvider);

    LeaderboardEntry? first;
    LeaderboardEntry? second;
    LeaderboardEntry? third;
    List<LeaderboardEntry> listEntries = [];

    if (entries.isNotEmpty) first = entries[0];
    if (entries.length > 1) second = entries[1];
    if (entries.length > 2) third = entries[2];
    if (entries.length > 3) listEntries = entries.sublist(3);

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
        appBar: AppBar(
          backgroundColor: AppTheme.paperBackground,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: AppTheme.inkForeground),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/analytics');
              }
            },
          ),
          title: Text(
            'Focus Leaderboard',
            style: AppTheme.headingStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppTheme.inkForeground,
            ),
          ),
          actions: [
            Consumer(
              builder: (context, ref, _) {
                final presence = ref.watch(studyPresenceProvider);
                final count = presence.activeDoctorsCount;
                if (count <= 0) return const SizedBox.shrink();
                return Center(
                  child: Container(
                    margin: const EdgeInsets.only(right: 16),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.28),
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
                        const SizedBox(width: 6),
                        Text(
                          '$count in focus',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF047857),
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        body: Stack(
          children: [
            RefreshIndicator(
              color: AppTheme.accentPrimary,
              backgroundColor: AppTheme.paperBackground,
              onRefresh: () =>
                  ref.read(leaderboardProvider.notifier).refreshStandings(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  standing.isInTop20
                      ? (MediaQuery.paddingOf(context).bottom + 24)
                      : (MediaQuery.paddingOf(context).bottom + 100),
                ),
                children: [
                  // ── 0. Global Auth & Standing Status Banner ───────────────────
                  _AuthLeaderboardStatusBanner(
                    isAuthenticated: isAuthenticated,
                    user: user,
                    hasRemoteData: leaderboardState.hasRemoteData,
                    isLoading: leaderboardState.isLoading,
                    syncStatus: syncStatus,
                  ),

                  // ── 1. Tactile 4-Way Spring Switcher ─────────────────────────
                  _TactileScaleSwitcher(
                    activeScale: activeScale,
                    onScaleChanged: (scale) {
                      HapticFeedback.selectionClick();
                      ref.read(leaderboardProvider.notifier).switchScale(scale);
                    },
                  ),
                  const SizedBox(height: 12),

                  // ── 2. Reset Countdown & Cycle Info Banner ───────────────────
                  _ResetReminderBanner(activeScale: activeScale),
                  const SizedBox(height: 16),

                  // ── Animated Scale Transition Wrapper ───────────────────────
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: KeyedSubtree(
                      key: ValueKey(activeScale),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (entries.isEmpty) ...[
                            const SizedBox(height: 32),
                            Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: AppTheme.accentSubtle,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.military_tech_outlined,
                                        size: 36,
                                        color: AppTheme.accentPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      leaderboardState.isLoading
                                          ? 'Loading leaderboard…'
                                          : leaderboardState.hasRemoteData
                                              ? 'No Standings Recorded Yet'
                                              : 'Leaderboard Unavailable',
                                      style: AppTheme.headingStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.inkForeground,
                                      ),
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
                                        height: 1.4,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 32),
                          ] else ...[
                            // ── 3. Editorial Top 3 Podium ────────────────────────
                            EditorialPodium(
                              first: first,
                              second: second,
                              third: third,
                            ),
                            const SizedBox(height: 16),
                          ],

                          // ── 4. Ranks 4 to 20 Section Header ──────────────────
                          if (listEntries.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4.0, vertical: 8.0),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'TOP 20',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.1,
                                      color: AppTheme.mutedText,
                                    ),
                                  ),
                                  Text(
                                    '${activeScale.label} Standings',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: AppTheme.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),

                            // ── 5. Single Cohesive Card for Ranks 4-20 ─────────
                            Container(
                              decoration: BoxDecoration(
                                color: AppTheme.current.isDark
                                    ? const Color(0xFF1E293B)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AppTheme.current.isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : const Color(0xFFE2E8F0),
                                  width: 0.6,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                        alpha: AppTheme.current.isDark
                                            ? 0.2
                                            : 0.03),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: listEntries.length,
                                separatorBuilder: (context, index) => Divider(
                                  height: 1,
                                  thickness: 0.6,
                                  indent: 52,
                                  endIndent: 14,
                                  color: AppTheme.current.isDark
                                      ? Colors.white.withValues(alpha: 0.06)
                                      : const Color(0xFFF1F5F9),
                                ),
                                itemBuilder: (context, index) {
                                  final entry = listEntries[index];
                                  return _LeaderboardRow(entry: entry);
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  const CommunityNamesStrip(),
                  const SizedBox(height: 12),
                ],
              ),
            ),

            // ── 6. Sticky Personal Standing Dock (If outside Top 20) ───────────
            if (standing.rank > 0 && !standing.isInTop20)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: PersonalStandingDock(
                  standing: standing,
                  onStartFocus: () => context.push('/timer'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Modern Tactile Segmented Sliding Capsule Switcher
class _TactileScaleSwitcher extends StatelessWidget {
  final LeaderboardScale activeScale;
  final ValueChanged<LeaderboardScale> onScaleChanged;

  const _TactileScaleSwitcher({
    required this.activeScale,
    required this.onScaleChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final activeIndex = activeScale.index;

    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : AppTheme.borderLight.withValues(alpha: 0.7),
          width: 0.6,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth =
              constraints.maxWidth / LeaderboardScale.values.length;
          final tabHeight = constraints.maxHeight;

          return Stack(
            children: [
              // Fluid Sliding Capsule Pill
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: activeIndex * tabWidth,
                top: 0,
                width: tabWidth,
                height: tabHeight,
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF334155) : Colors.white,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: [
                      BoxShadow(
                        color:
                            Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              // Interactive tabs
              Row(
                children: LeaderboardScale.values.map((scale) {
                  final isSelected = scale == activeScale;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onScaleChanged(scale),
                      child: Container(
                        height: tabHeight,
                        alignment: Alignment.center,
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 180),
                          style: TextStyle(
                            fontSize: 12.0,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected
                                ? AppTheme.inkForeground
                                : AppTheme.mutedText,
                          ),
                          child: Text(scale.label),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Clean Reset Reminder & Schedule Countdown Text (Not in a box)
class _ResetReminderBanner extends StatelessWidget {
  final LeaderboardScale activeScale;

  const _ResetReminderBanner({required this.activeScale});

  @override
  Widget build(BuildContext context) {
    final String countdownText;
    final IconData icon;

    switch (activeScale) {
      case LeaderboardScale.daily:
        countdownText = 'Daily: each member’s study-day start (India time)';
        icon = Icons.access_time_rounded;
        break;
      case LeaderboardScale.weekly:
        countdownText =
            'Week: Monday at each member’s study-day start (India time)';
        icon = Icons.date_range_rounded;
        break;
      case LeaderboardScale.monthly:
        countdownText =
            'Month: 1st at each member’s study-day start (India time)';
        icon = Icons.calendar_month_rounded;
        break;
      case LeaderboardScale.yearly:
        countdownText = 'All-time standings use cumulative verified focus totals';
        icon = Icons.timer_outlined;
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 13, color: AppTheme.accentPrimary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              countdownText,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
                color: AppTheme.mutedText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Modern soft pastel pill row for Ranks 4 to 20
class _LeaderboardRow extends StatelessWidget {
  final LeaderboardEntry entry;

  const _LeaderboardRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final isUser = entry.isCurrentUser;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      color: isUser
          ? (isDark
              ? const Color(0xFF1E1B4B).withValues(alpha: 0.35)
              : const Color(0xFFEEF2FF).withValues(alpha: 0.6))
          : Colors.transparent,
      child: Row(
        children: [
          // Circular Rank Pod
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isUser
                  ? AppTheme.accentPrimary.withValues(alpha: 0.15)
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.black.withValues(alpha: 0.04)),
              border: Border.all(
                color: isUser
                    ? AppTheme.accentPrimary.withValues(alpha: 0.3)
                    : (isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : AppTheme.borderLight.withValues(alpha: 0.5)),
                width: 0.8,
              ),
            ),
            child: Center(
              child: Text(
                '#${entry.rank.toString().padLeft(2, '0')}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'monospace',
                  color: isUser ? AppTheme.accentPrimary : AppTheme.mutedText,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Doctor Avatar
          ProfileAvatar(
            size: 28,
            colorId: entry.avatarColorId,
            iconId: entry.avatarIconId,
            doctorName: entry.displayName,
          ),
          const SizedBox(width: 10),

          // Doctor Name & '(You)'
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    entry.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: isUser ? FontWeight.w700 : FontWeight.w600,
                      color: isUser
                          ? AppTheme.accentPrimary
                          : AppTheme.inkForeground,
                    ),
                  ),
                ),
                if (isUser) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: AppTheme.accentPrimary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'YOU',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: AppTheme.accentPrimary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Selected MBBS Year Tag
          if (entry.mbbsYear != null) ...[
            YearTag(year: entry.mbbsYear, fontSize: 10),
            const SizedBox(width: 8),
          ],

          // Verified Duration Capsule
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isUser
                  ? AppTheme.accentPrimary.withValues(alpha: 0.15)
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : const Color(0xFFF1F5F9)),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isUser
                    ? AppTheme.accentPrimary.withValues(alpha: 0.25)
                    : (isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : AppTheme.borderLight.withValues(alpha: 0.6)),
                width: 0.8,
              ),
            ),
            child: Text(
              entry.formattedDuration,
              style: TextStyle(
                fontSize: 12.0,
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
                color: isUser ? AppTheme.accentPrimary : AppTheme.inkForeground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Informational & Authentication status banner for global leaderboard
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
    if (!isAuthenticated) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: AppTheme.accentPrimary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppTheme.accentPrimary.withValues(alpha: 0.22),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppTheme.accentPrimary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.public_rounded,
                size: 16,
                color: AppTheme.accentPrimary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Compete on Global Leaderboard',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkForeground,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Sign in to share your study hours.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.mutedText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ApplePressable(
              onTap: () {
                HapticFeedback.lightImpact();
                AuthScreen.show(context);
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.accentPrimary,
                  borderRadius: BorderRadius.circular(10),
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
            ),
          ],
        ),
      );
    }

    final email = (user?.email as String?) ?? 'Doctor';
    final synced =
        hasRemoteData && syncStatus == SyncStatus.synced && !isLoading;
    final indicator = synced ? const Color(0xFF047857) : AppTheme.mutedText;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: indicator.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: indicator.withValues(alpha: 0.22),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: indicator,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isLoading
                  ? 'Refreshing leaderboard • Signed in as $email'
                  : hasRemoteData
                      ? (syncStatus == SyncStatus.synced
                          ? 'Global ranking active • Signed in as $email'
                          : 'Global ranking • Scores update after sync')
                      : 'Leaderboard unavailable • Signed in as $email',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: indicator),
            ),
          ),
          Icon(synced ? Icons.cloud_done_outlined : Icons.cloud_outlined,
              size: 14, color: indicator),
        ],
      ),
    );
  }
}
