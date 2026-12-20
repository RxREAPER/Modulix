import 'package:flutter/foundation.dart';
import 'app_state.dart';

/// Timeframe scale for competitive standings.
enum LeaderboardScale {
  daily,
  weekly,
  monthly,
  yearly;

  String get label {
    switch (this) {
      case LeaderboardScale.daily:
        return 'Daily';
      case LeaderboardScale.weekly:
        return 'Weekly';
      case LeaderboardScale.monthly:
        return 'Monthly';
      case LeaderboardScale.yearly:
        return 'All time';
    }
  }
}

/// Leaderboard row representing a ranked doctor in the Top 20.
@immutable
class LeaderboardEntry {
  final String id;
  final String displayName;
  final int totalSeconds;
  final int rank;
  final String avatarColorId;
  final String avatarIconId;
  final bool isCurrentUser;
  final MbbsYear? mbbsYear;

  const LeaderboardEntry({
    required this.id,
    required this.displayName,
    required this.totalSeconds,
    required this.rank,
    this.avatarColorId = 'indigo',
    this.avatarIconId = 'letter',
    this.isCurrentUser = false,
    this.mbbsYear,
  });

  String get formattedDuration {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    if (h > 0) {
      return '${h}h ${m}m';
    }
    return '${m}m';
  }

  LeaderboardEntry copyWith({
    String? id,
    String? displayName,
    int? totalSeconds,
    int? rank,
    String? avatarColorId,
    String? avatarIconId,
    bool? isCurrentUser,
    MbbsYear? mbbsYear,
    bool clearMbbsYear = false,
  }) {
    return LeaderboardEntry(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      rank: rank ?? this.rank,
      avatarColorId: avatarColorId ?? this.avatarColorId,
      avatarIconId: avatarIconId ?? this.avatarIconId,
      isCurrentUser: isCurrentUser ?? this.isCurrentUser,
      mbbsYear: clearMbbsYear ? null : (mbbsYear ?? this.mbbsYear),
    );
  }

  factory LeaderboardEntry.fromJson(
    Map<String, dynamic> json, {
    String? currentUserId,
  }) {
    final uid = json['id']?.toString() ?? json['user_id']?.toString() ?? '';
    final rawSecs = _parseInt(json['total_seconds']) ??
        _parseInt(json['daily_study_secs']) ??
        _parseInt(json['weekly_study_secs']) ??
        _parseInt(json['monthly_study_secs']) ??
        _parseInt(json['total_study_secs']) ??
        _parseInt(json['secs']) ??
        0;
    final rankVal = _parseInt(json['rank']) ?? 0;
    final name = json['display_name']?.toString() ??
        json['doctor_name']?.toString() ??
        json['name']?.toString() ??
        'Dr. Colleague';

    return LeaderboardEntry(
      id: uid,
      displayName: name,
      totalSeconds: rawSecs,
      rank: rankVal,
      avatarColorId: json['avatar_color_id']?.toString() ?? 'indigo',
      avatarIconId: json['avatar_icon_id']?.toString() ?? 'letter',
      isCurrentUser: currentUserId != null &&
          currentUserId.isNotEmpty &&
          uid == currentUserId,
      mbbsYear: MbbsYear.tryParse(json['mbbs_year']),
    );
  }

  /// Parses compact tuple [id, displayName, scaleSecs, colorId, iconId, legacyTotalSecs, mbbsYear].
  /// Index 5 is kept on the server only for older clients and intentionally ignored here.
  factory LeaderboardEntry.fromTuple(
    List<dynamic> tuple, {
    String? currentUserId,
    int rank = 0,
  }) {
    if (tuple.isEmpty) {
      return LeaderboardEntry(
        id: '',
        displayName: 'Dr. Colleague',
        totalSeconds: 0,
        rank: rank,
      );
    }
    final uid = tuple[0]?.toString() ?? '';
    final name = tuple.length > 1
        ? (tuple[1]?.toString() ?? 'Dr. Colleague')
        : 'Dr. Colleague';
    final rawSecs = tuple.length > 2 ? (_parseInt(tuple[2]) ?? 0) : 0;
    final color =
        tuple.length > 3 ? (tuple[3]?.toString() ?? 'indigo') : 'indigo';
    final icon =
        tuple.length > 4 ? (tuple[4]?.toString() ?? 'letter') : 'letter';
    final year = tuple.length > 6 ? MbbsYear.tryParse(tuple[6]) : null;

    return LeaderboardEntry(
      id: uid,
      displayName: name,
      totalSeconds: rawSecs,
      rank: rank,
      avatarColorId: color,
      avatarIconId: icon,
      isCurrentUser: currentUserId != null &&
          currentUserId.isNotEmpty &&
          uid == currentUserId,
      mbbsYear: year,
    );
  }
}

/// Personal standing representation for the logged-in user.
@immutable
class UserStanding {
  final int rank;
  final int totalSeconds;
  final LeaderboardScale scale;
  final MbbsYear? mbbsYear;
  final double percentile;

  const UserStanding({
    required this.rank,
    required this.totalSeconds,
    required this.scale,
    this.mbbsYear,
    this.percentile = 0.0,
  });

  bool get isInTop20 => rank > 0 && rank <= 20;

  String get formattedDuration {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    if (h > 0) {
      return '${h}h ${m}m';
    }
    return '${m}m';
  }
}

int? _parseInt(dynamic val) {
  if (val == null) return null;
  if (val is num) return val.toInt();
  if (val is String) {
    return int.tryParse(val) ?? double.tryParse(val)?.toInt();
  }
  return null;
}
