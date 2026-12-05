import '../services/metrics_service.dart';
import 'time_log.dart';

/// Recorded focus sessions. Unfinished timer time is intentionally separate.
class FocusAnalytics {
  final List<TimeLog> logs;
  final DateTime todayStart;
  final DateTime now;
  const FocusAnalytics._(this.logs, this.todayStart, this.now);

  factory FocusAnalytics.fromLogs(List<TimeLog> source, int dayStartHour,
      {DateTime? now}) {
    final current = now ?? DateTime.now();
    final byId = <String, TimeLog>{};
    for (var i = 0; i < source.length; i++) {
      final log = source[i];
      if (log.durationSecs > 0 && !log.timestamp.isAfter(current)) {
        byId[log.id.isEmpty ? '\u0000missing-$i' : log.id] = log;
      }
    }
    final logs = byId.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return FocusAnalytics._(
        logs, MetricsService.studyDayStart(dayStartHour, current), current);
  }

  int get totalSeconds => logs.fold(0, (n, log) => n + log.durationSecs);
  List<TimeLog> get todayLogs =>
      logs.where((log) => !log.timestamp.isBefore(todayStart)).toList();
  int get todaySeconds => todayLogs.fold(0, (n, log) => n + log.durationSecs);
  List<int> dailySeconds(int days) => List.generate(days, (i) {
        final start = todayStart.subtract(Duration(days: days - 1 - i));
        final end = start.add(const Duration(days: 1));
        return logs
            .where((log) =>
                !log.timestamp.isBefore(start) && log.timestamp.isBefore(end))
            .fold(0, (sum, log) => sum + log.durationSecs);
      });
  int secondsForProject(String id) => logs
      .where((log) => log.projectId == id)
      .fold(0, (sum, log) => sum + log.durationSecs);
  static String formatDuration(int seconds) {
    if (seconds <= 0) return '0m';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainder = seconds % 60;
    return [
      if (hours > 0) '${hours}h',
      if (minutes > 0) '${minutes}m',
      if (remainder > 0) '${remainder}s'
    ].join(' ');
  }
}
