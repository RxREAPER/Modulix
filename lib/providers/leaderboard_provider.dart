import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/user_rank.dart';
import '../models/time_log.dart';
import '../models/focus_analytics.dart';
import '../models/leaderboard_periods.dart';
import '../services/auth_service.dart';
import 'app_state_provider.dart';
import 'auth_provider.dart';
import 'sync_provider.dart';
import '../services/sync_service.dart';
import 'time_log_provider.dart';

@immutable
class LeaderboardState {
  final LeaderboardScale activeScale;
  final List<LeaderboardEntry> dailyEntries;
  final List<LeaderboardEntry> weeklyEntries;
  final List<LeaderboardEntry> monthlyEntries;
  final List<LeaderboardEntry> yearlyEntries;
  final UserStanding userDailyStanding;
  final UserStanding userWeeklyStanding;
  final UserStanding userMonthlyStanding;
  final UserStanding userYearlyStanding;
  final bool isLoading;
  final bool hasRemoteData;
  final String? errorMessage;

  const LeaderboardState({
    this.activeScale = LeaderboardScale.daily,
    this.dailyEntries = const [],
    this.weeklyEntries = const [],
    this.monthlyEntries = const [],
    this.yearlyEntries = const [],
    required this.userDailyStanding,
    required this.userWeeklyStanding,
    required this.userMonthlyStanding,
    required this.userYearlyStanding,
    this.isLoading = false,
    this.hasRemoteData = false,
    this.errorMessage,
  });

  List<LeaderboardEntry> get currentEntries {
    switch (activeScale) {
      case LeaderboardScale.daily:
        return dailyEntries;
      case LeaderboardScale.weekly:
        return weeklyEntries;
      case LeaderboardScale.monthly:
        return monthlyEntries;
      case LeaderboardScale.yearly:
        return yearlyEntries;
    }
  }

  UserStanding get currentStanding {
    switch (activeScale) {
      case LeaderboardScale.daily:
        return userDailyStanding;
      case LeaderboardScale.weekly:
        return userWeeklyStanding;
      case LeaderboardScale.monthly:
        return userMonthlyStanding;
      case LeaderboardScale.yearly:
        return userYearlyStanding;
    }
  }

  LeaderboardState copyWith({
    LeaderboardScale? activeScale,
    List<LeaderboardEntry>? dailyEntries,
    List<LeaderboardEntry>? weeklyEntries,
    List<LeaderboardEntry>? monthlyEntries,
    List<LeaderboardEntry>? yearlyEntries,
    UserStanding? userDailyStanding,
    UserStanding? userWeeklyStanding,
    UserStanding? userMonthlyStanding,
    UserStanding? userYearlyStanding,
    bool? isLoading,
    bool? hasRemoteData,
    String? errorMessage,
  }) {
    return LeaderboardState(
      activeScale: activeScale ?? this.activeScale,
      dailyEntries: dailyEntries ?? this.dailyEntries,
      weeklyEntries: weeklyEntries ?? this.weeklyEntries,
      monthlyEntries: monthlyEntries ?? this.monthlyEntries,
      yearlyEntries: yearlyEntries ?? this.yearlyEntries,
      userDailyStanding: userDailyStanding ?? this.userDailyStanding,
      userWeeklyStanding: userWeeklyStanding ?? this.userWeeklyStanding,
      userMonthlyStanding: userMonthlyStanding ?? this.userMonthlyStanding,
      userYearlyStanding: userYearlyStanding ?? this.userYearlyStanding,
      isLoading: isLoading ?? this.isLoading,
      hasRemoteData: hasRemoteData ?? this.hasRemoteData,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

class LeaderboardNotifier extends StateNotifier<LeaderboardState> {
  final Ref _ref;
  Future<void>? _refreshInFlight;
  bool _refreshRequested = false;

  LeaderboardNotifier(this._ref)
      : super(const LeaderboardState(
          userDailyStanding: UserStanding(
            rank: 0,
            totalSeconds: 0,
            scale: LeaderboardScale.daily,
            level: UserLevel.intern,
          ),
          userWeeklyStanding: UserStanding(
            rank: 0,
            totalSeconds: 0,
            scale: LeaderboardScale.weekly,
            level: UserLevel.intern,
          ),
          userMonthlyStanding: UserStanding(
            rank: 0,
            totalSeconds: 0,
            scale: LeaderboardScale.monthly,
            level: UserLevel.intern,
          ),
          userYearlyStanding: UserStanding(
            rank: 0,
            totalSeconds: 0,
            scale: LeaderboardScale.yearly,
            level: UserLevel.intern,
          ),
        )) {
    _ref.listen<List<TimeLog>>(timeLogsProvider, (previous, next) {
      if (previous != null && !identical(previous, next)) {
        refreshStandings();
      }
    });
    _ref.listen<int?>(
        appStateProvider.select((value) => value.valueOrNull?.dayStartHour),
        (previous, next) {
      if (previous != next) refreshStandings();
    });
    _ref.listen(currentUserProvider, (previous, next) {
      if (previous?.id != next?.id) refreshStandings();
    });
    _ref.listen(syncStatusProvider, (previous, next) {
      if (next == SyncStatus.synced && previous != next) refreshStandings();
    });
    refreshStandings();
  }

  void switchScale(LeaderboardScale scale) {
    if (state.activeScale != scale) {
      state = state.copyWith(activeScale: scale);
    }
  }

  /// Refreshes all 4 scales: reads verified SQLite time_logs, queries Supabase if online,
  /// and displays server standings without inventing peers or ranks.
  Future<void> refreshStandings() {
    _refreshRequested = true;
    return _refreshInFlight ??= _drainRefreshes();
  }

  Future<void> _drainRefreshes() async {
    try {
      do {
        _refreshRequested = false;
        await _refreshOnce();
      } while (_refreshRequested && mounted);
    } finally {
      _refreshInFlight = null;
    }
  }

  Future<void> _refreshOnce() async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    final appState = _ref.read(appStateProvider).valueOrNull;
    final timeLogs = _ref.read(timeLogsProvider);

    final startHour = appState?.dayStartHour ?? 5;
    final now = DateTime.now();
    final periods = LeaderboardPeriods.fromInstant(now, startHour);
    final todayStart = periods.day;
    final weekStart = periods.week;
    final monthStart = periods.month;

    // ── 1. Calculate Authenticated / Local User Genuine Study Times ─────────
    int userTodaySecs = 0;
    int userWeekSecs = 0;
    int userMonthSecs = 0;
    int userAllTimeSecs = 0;

    final validLogs =
        FocusAnalytics.fromLogs(timeLogs, startHour, now: now).logs;
    for (final log in validLogs) {
      userAllTimeSecs += log.durationSecs;
      if (!log.timestamp.isBefore(todayStart)) {
        userTodaySecs += log.durationSecs;
      }
      if (!log.timestamp.isBefore(weekStart)) userWeekSecs += log.durationSecs;
      if (!log.timestamp.isBefore(monthStart)) {
        userMonthSecs += log.durationSecs;
      }
    }

    final authUser = AuthService.instance.currentUser;
    final currentUserId = authUser?.id ?? 'local_user';

    // ── 2. Query Supabase Remote Leaderboard if available ───────────────────
    List<LeaderboardEntry>? remoteDaily;
    List<LeaderboardEntry>? remoteWeekly;
    List<LeaderboardEntry>? remoteMonthly;
    List<LeaderboardEntry>? remoteYearly;
    Map<String, dynamic>? serverUserStanding;
    int? serverTotalUsers;

    final client = AuthService.instance.client;
    if (AuthService.instance.isReady && client != null) {
      try {
        final bundleRes = await client.rpc('get_leaderboard_bundle', params: {
          'p_user_id':
              (currentUserId != 'local_user' && currentUserId.isNotEmpty)
                  ? currentUserId
                  : null,
          'p_limit': 20,
        });

        if (bundleRes is Map<String, dynamic>) {
          serverTotalUsers = (bundleRes['total_users'] as num?)?.toInt();
          serverUserStanding =
              bundleRes['user_standing'] as Map<String, dynamic>?;

          List<LeaderboardEntry>? parseList(dynamic rawList) {
            if (rawList is List) {
              int r = 1;
              return rawList
                  .where((item) =>
                      (item is List && item.isNotEmpty) ||
                      item is Map<String, dynamic>)
                  .map<LeaderboardEntry>((item) {
                if (item is List) {
                  return LeaderboardEntry.fromTuple(item,
                      currentUserId: currentUserId, rank: r++);
                } else if (item is Map<String, dynamic>) {
                  final e = LeaderboardEntry.fromJson(item,
                      currentUserId: currentUserId);
                  return e.copyWith(rank: r++);
                }
                throw StateError('Invalid leaderboard entry');
              }).toList();
            }
            return null;
          }

          remoteDaily = parseList(bundleRes['daily']);
          remoteWeekly = parseList(bundleRes['weekly']);
          remoteMonthly = parseList(bundleRes['monthly']);
          remoteYearly = parseList(bundleRes['yearly']);
        }
      } catch (e) {
        // Legacy profile aggregates are not authoritative leaderboard scores.
        debugPrint('[LeaderboardNotifier] Leaderboard unavailable: $e');
      }
    }
    if (!mounted) return;
    final userLevel = UserLevel.fromSeconds(
        (serverUserStanding?['total_secs'] as num?)?.toInt() ??
            userAllTimeSecs);

    // A missing response is unavailable, not a fabricated leaderboard.
    final dailyList = remoteDaily ?? <LeaderboardEntry>[];
    final weeklyList = remoteWeekly ?? <LeaderboardEntry>[];
    final monthlyList = remoteMonthly ?? <LeaderboardEntry>[];
    final yearlyList = remoteYearly ?? <LeaderboardEntry>[];

    // Compute user standings per scale
    final dailyStanding = _calculateUserStanding(
      scale: LeaderboardScale.daily,
      userSecs:
          (serverUserStanding?['daily_secs'] as num?)?.toInt() ?? userTodaySecs,
      level: userLevel,
      entries: dailyList,
      userId: currentUserId,
      totalUsers: serverTotalUsers,
    );

    final weeklyStanding = _calculateUserStanding(
      scale: LeaderboardScale.weekly,
      userSecs:
          (serverUserStanding?['weekly_secs'] as num?)?.toInt() ?? userWeekSecs,
      level: userLevel,
      entries: weeklyList,
      userId: currentUserId,
      totalUsers: serverTotalUsers,
    );

    final monthlyStanding = _calculateUserStanding(
      scale: LeaderboardScale.monthly,
      userSecs: (serverUserStanding?['monthly_secs'] as num?)?.toInt() ??
          userMonthSecs,
      level: userLevel,
      entries: monthlyList,
      userId: currentUserId,
      totalUsers: serverTotalUsers,
    );

    final yearlyStanding = _calculateUserStanding(
      scale: LeaderboardScale.yearly,
      userSecs: (serverUserStanding?['total_secs'] as num?)?.toInt() ??
          userAllTimeSecs,
      level: userLevel,
      entries: yearlyList,
      userId: currentUserId,
      totalUsers: serverTotalUsers,
    );

    state = state.copyWith(
      dailyEntries: dailyList,
      weeklyEntries: weeklyList,
      monthlyEntries: monthlyList,
      yearlyEntries: yearlyList,
      userDailyStanding: dailyStanding,
      userWeeklyStanding: weeklyStanding,
      userMonthlyStanding: monthlyStanding,
      userYearlyStanding: yearlyStanding,
      isLoading: false,
      hasRemoteData: remoteDaily != null &&
          remoteWeekly != null &&
          remoteMonthly != null &&
          remoteYearly != null,
    );
  }

  static UserStanding _calculateUserStanding({
    required LeaderboardScale scale,
    required int userSecs,
    required UserLevel level,
    required List<LeaderboardEntry> entries,
    required String userId,
    int? totalUsers,
  }) {
    final existingIndex =
        entries.indexWhere((e) => e.isCurrentUser || e.id == userId);
    // The bundle does not report whether the user is visible. Only a row in
    // the visible top 20 establishes a public rank.
    final rank = existingIndex >= 0 ? entries[existingIndex].rank : 0;

    final percentile = rank > 0 && totalUsers != null && totalUsers > 0
        ? (rank / totalUsers * 100).clamp(0.0, 100.0)
        : 0.0;

    return UserStanding(
      rank: rank,
      totalSeconds: userSecs,
      scale: scale,
      level: level,
      percentile: percentile,
      secondsToTop20: 0,
    );
  }
}

final leaderboardProvider =
    StateNotifierProvider<LeaderboardNotifier, LeaderboardState>((ref) {
  return LeaderboardNotifier(ref);
});
