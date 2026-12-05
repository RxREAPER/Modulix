import '../services/metrics_service.dart';

/// Server leaderboard periods use India time and the member's study-day hour.
class LeaderboardPeriods {
  final DateTime day;
  final DateTime week;
  final DateTime month;
  const LeaderboardPeriods._(this.day, this.week, this.month);

  factory LeaderboardPeriods.fromInstant(DateTime now, int dayStartHour) {
    const offset = Duration(hours: 5, minutes: 30);
    final indiaClock = now.toUtc().add(offset);
    return LeaderboardPeriods._(
      MetricsService.studyDayStart(dayStartHour, indiaClock).subtract(offset),
      MetricsService.studyWeekStart(dayStartHour, indiaClock).subtract(offset),
      MetricsService.studyMonthStart(dayStartHour, indiaClock).subtract(offset),
    );
  }
}
