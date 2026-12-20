import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/user_rank.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/widgets/year_tag.dart';

void main() {
  group('MBBS Year & Target Exam enums', () {
    test('MbbsYear has 6 stages without 3rd year split and parses defensively', () {
      expect(MbbsYear.values.map((y) => y.label).toList(), [
        '1st Year',
        '2nd Year',
        '3rd Year',
        'Final Year',
        'Intern',
        'Post-Intern',
      ]);
      expect(MbbsYear.tryParse('third_year'), MbbsYear.thirdYear);
      expect(MbbsYear.tryParse('third_year_p1'), isNull);
      expect(MbbsYear.tryParse(''), isNull);
      expect(MbbsYear.tryParse(null), isNull);
      expect(MbbsYear.tryParse(42), isNull);
    });

    test('TargetExam omits NExT and parses defensively', () {
      expect(TargetExam.values.map((e) => e.label).toList(), [
        'University Profs',
        'NEET PG',
        'INI-CET',
        'FMGE',
      ]);
      expect(TargetExam.tryParse('neet_pg'), TargetExam.neetPg);
      expect(TargetExam.tryParse('next'), isNull);
      expect(TargetExam.tryParse(null), isNull);
    });

    test('AppState serializes and clears nullable MBBS profile fields', () {
      final initial = AppState.empty.copyWith(
        mbbsYear: MbbsYear.finalYear,
        targetExam: TargetExam.neetPg,
        targetExamDate: '2027-05-15',
      );
      final roundTrip = AppState.fromJson(initial.toJson());
      expect(roundTrip.mbbsYear, MbbsYear.finalYear);
      expect(roundTrip.targetExam, TargetExam.neetPg);
      expect(roundTrip.targetExamDate, '2027-05-15');

      final cleared = roundTrip.copyWith(
        mbbsYear: null,
        targetExam: null,
        targetExamDate: null,
      );
      expect(cleared.mbbsYear, isNull);
      expect(cleared.targetExam, isNull);
      expect(cleared.targetExamDate, isNull);
    });
  });

  group('LeaderboardEntry & Scale deserialization', () {
    test('LeaderboardScale contains Daily, Weekly, Monthly, and All time', () {
      expect(LeaderboardScale.values, [
        LeaderboardScale.daily,
        LeaderboardScale.weekly,
        LeaderboardScale.monthly,
        LeaderboardScale.yearly,
      ]);
      expect(LeaderboardScale.daily.label, 'Daily');
      expect(LeaderboardScale.weekly.label, 'Weekly');
      expect(LeaderboardScale.monthly.label, 'Monthly');
      expect(LeaderboardScale.yearly.label, 'All time');
    });

    test('Defensive json parsing handles fallback fields and mbbs_year', () {
      final json = {
        'id': 'user-123',
        'display_name': 'Dr. Alistair',
        'daily_study_secs': 18000,
        'rank': 4,
        'avatar_color_id': 'amber',
        'avatar_icon_id': 'stethoscope',
        'mbbs_year': 'third_year',
      };

      final entry = LeaderboardEntry.fromJson(json, currentUserId: 'user-123');
      expect(entry.id, 'user-123');
      expect(entry.displayName, 'Dr. Alistair');
      expect(entry.totalSeconds, 18000);
      expect(entry.rank, 4);
      expect(entry.isCurrentUser, isTrue);
      expect(entry.formattedDuration, '5h 0m');
      expect(entry.mbbsYear, MbbsYear.thirdYear);
    });

    test('fromTuple supports legacy 6-element and new 7-element tuples with year at index 6', () {
      final legacy = LeaderboardEntry.fromTuple(
        const ['u1', 'Dr. Legacy', 3600, 'indigo', 'letter', 90000],
        rank: 1,
      );
      expect(legacy.mbbsYear, isNull);
      expect(legacy.totalSeconds, 3600);

      final withYear = LeaderboardEntry.fromTuple(
        const ['u2', 'Dr. Final', 7200, 'emerald', 'letter', 120000, 'final_year'],
        currentUserId: 'u2',
        rank: 2,
      );
      expect(withYear.mbbsYear, MbbsYear.finalYear);
      expect(withYear.isCurrentUser, isTrue);
      expect(withYear.formattedDuration, '2h 0m');
    });
  });

  group('YearTag widget', () {
    testWidgets('renders tag label when year is set and nothing when null', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                YearTag(year: MbbsYear.thirdYear),
                YearTag(year: null),
              ],
            ),
          ),
        ),
      );
      expect(find.text('3rd Yr'), findsOneWidget);
      expect(find.text('Unset'), findsNothing);
    });
  });

  group('MetricsService 5 AM Study Period Rollovers', () {
    test('Day boundary: 03:00 AM belongs to previous day, 05:01 AM belongs to today', () {
      final earlyMorning = DateTime(2026, 10, 26, 3, 0);
      final pastCutoff = DateTime(2026, 10, 26, 5, 1);

      expect(MetricsService.todayKey(5, earlyMorning), '2026-10-25');
      expect(MetricsService.todayKey(5, pastCutoff), '2026-10-26');
      expect(MetricsService.studyDayStart(5, earlyMorning), DateTime(2026, 10, 25, 5, 0));
      expect(MetricsService.studyDayStart(5, pastCutoff), DateTime(2026, 10, 26, 5, 0));
    });

    test('Week boundary: Monday 03:00 AM belongs to previous week, 05:01 AM starts new week', () {
      final earlyMonday = DateTime(2026, 10, 26, 3, 0);
      final newWeekMonday = DateTime(2026, 10, 26, 5, 1);

      expect(MetricsService.studyWeekStart(5, earlyMonday), DateTime(2026, 10, 19, 5, 0));
      expect(MetricsService.studyWeekStart(5, newWeekMonday), DateTime(2026, 10, 26, 5, 0));
    });

    test('Month boundary: 1st of month 03:00 AM belongs to previous month, 05:01 AM starts new month', () {
      final earlyFirstOfMonth = DateTime(2026, 11, 1, 3, 0);
      final newMonthPastCutoff = DateTime(2026, 11, 1, 5, 1);

      expect(MetricsService.studyMonthStart(5, earlyFirstOfMonth), DateTime(2026, 10, 1, 5, 0));
      expect(MetricsService.studyMonthStart(5, newMonthPastCutoff), DateTime(2026, 11, 1, 5, 0));
    });
  });
}
