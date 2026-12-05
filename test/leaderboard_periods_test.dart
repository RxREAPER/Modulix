import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/leaderboard_periods.dart';

void main() {
  test('offline leaderboard uses the same India-time study boundary as server',
      () {
    // 2026-12-07 04:59 in India is still Sunday in the study week.
    final before =
        LeaderboardPeriods.fromInstant(DateTime.utc(2026, 12, 6, 23, 29), 5);
    expect(before.day, DateTime.utc(2026, 12, 5, 23, 30));
    expect(before.week, DateTime.utc(2026, 11, 29, 23, 30));
    final after =
        LeaderboardPeriods.fromInstant(DateTime.utc(2026, 12, 6, 23, 30), 5);
    expect(after.day, DateTime.utc(2026, 12, 6, 23, 30));
    expect(after.week, DateTime.utc(2026, 12, 6, 23, 30));
    expect(after.month, DateTime.utc(2026, 11, 30, 23, 30));
  });
}
