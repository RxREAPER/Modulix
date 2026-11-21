import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/models/syllabus.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  group('Defensive Parsing & Model Deserialization Tests (Rule 4D)', () {
    test('AppState.fromJson safely parses non-boolean and malformed boolean representations', () {
      final json = {
        'onboardingDone': 1,
        'dailyReminderEnabled': 'true',
        'streakReminderEnabled': 0,
        'moduleTasksReminderEnabled': 'false',
        'focusTimerAlertsEnabled': '1',
        'liveTimerNotificationEnabled': '0',
        'isLeaderboardAnonymous': 'false',
        'leaderboardVisible': 1,
        'doctorName': 'Dr. Test',
        'dayStartHour': '5',
      };

      final state = AppState.fromJson(json);

      expect(state.onboardingDone, isTrue);
      expect(state.dailyReminderEnabled, isTrue);
      expect(state.streakReminderEnabled, isFalse);
      expect(state.moduleTasksReminderEnabled, isFalse);
      expect(state.focusTimerAlertsEnabled, isTrue);
      expect(state.liveTimerNotificationEnabled, isFalse);
      expect(state.isLeaderboardAnonymous, isFalse);
      expect(state.leaderboardVisible, isTrue);
      expect(state.dayStartHour, equals(5));
    });

    test('TimeLog.fromJson safely handles numeric IDs and malformed string/duration inputs', () {
      final json = {
        'id': 12345,
        'subjectId': 99,
        'topicId': 1001,
        'topicType': 'video',
        'topicTitle': 'Anatomy of Heart',
        'chapterName': 'Thorax',
        'durationSecs': '1800',
        'timestamp': '2026-11-21T18:00:00Z',
      };

      final log = TimeLog.fromJson(json);

      expect(log.id, equals('12345'));
      expect(log.subjectId, equals('99'));
      expect(log.topicId, equals('1001'));
      expect(log.durationSecs, equals(1800));
      expect(log.topicTitle, equals('Anatomy of Heart'));
    });

    test('StorageService load and getCurriculumSortMode defensively handle raw objects in memory', () {
      final storage = StorageService.instance;
      final mode = storage.getCurriculumSortMode();
      expect(mode, isNotEmpty);
      expect(['default', 'name', 'progress', 'videos'].contains(mode), isTrue);

      final appState = storage.load();
      expect(appState, isNotNull);
    });
  });

  group('Mathematical Invariants & MetricsService Hardening', () {
    test('computeDailyBatch returns empty list instead of throwing StateError when subject is missing', () {
      const edition = EditionState();
      const plan = StudyPlan(
        targetSubject: 'non_existent_subject_id_123',
        targetDate: '2026-12-01',
        videosPerDay: 5,
      );
      final subjects = <Subject>[];

      expect(
        () => MetricsService.computeDailyBatch(edition, plan, subjects),
        returnsNormally,
      );

      final batch = MetricsService.computeDailyBatch(edition, plan, subjects);
      expect(batch, isEmpty);
    });

    test('lastNDays respects 5:00 AM study rollover boundary with custom test timestamp', () {
      // 02:00 AM on Nov 21st belongs to study day Nov 20th under 5:00 AM rollover
      final refTime = DateTime(2026, 11, 21, 2, 0, 0);
      final history = {
        '2026-11-20': 5,
        '2026-11-19': 3,
      };

      final days = MetricsService.lastNDays(history, 2, dayStartHour: 5, now: refTime);
      expect(days.length, equals(2));
      expect(days[0].count, equals(3));
      expect(days[1].count, equals(5));
    });
  });
}
