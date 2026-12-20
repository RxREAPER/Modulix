import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/personalization_profile.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/providers/personalization_provider.dart';
import 'package:modulix/providers/syllabus_provider.dart';
import 'package:modulix/screens/settings/study_style_studio_screen.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/personalization_engine.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:modulix/theme/app_theme.dart';
import 'package:modulix/theme/modulix_theme.dart';

class _FakeAppStateNotifier extends AppStateNotifier {
  final AppState _initial;
  _FakeAppStateNotifier(this._initial);

  @override
  Future<AppState> build() async => _initial;
}

class _FakePersonalizationNotifier extends PersonalizationNotifier {
  final PersonalizationProfile _initial;
  _FakePersonalizationNotifier(this._initial);

  @override
  Future<PersonalizationProfile> build() async => _initial;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await StorageService.init();
    AppTheme.current = ModulixThemeExtension.from(preset: PalettePreset.paper);
  });

  group('PersonalizationProfile model', () {
    test('serializes defensively, caps pins at 6, and resolves full Home order', () {
      final profile = PersonalizationProfile.fromJson(const {
        'study_style': 'focus_goal',
        'style_source': 'manual',
        'pinned_subject_ids': ['a', 'b', 'c', 'd', 'e', 'f', 'g'],
        'home_section_order': ['study_goal', 'unknown_module'],
        'daily_focus_target_mins': '240',
        'preferred_study_days': [1, 2, 3, 4, 5, 6, 99],
        'chronotype': 'night_owl',
        'reminder_tone': 'gentle',
      });
      expect(profile.studyStyle, StudyStyle.focusGoal);
      expect(profile.pinnedSubjectIds.length, 6);
      expect(profile.dailyFocusTargetMins, 240);
      expect(profile.preferredStudyDays, [1, 2, 3, 4, 5, 6]);
      expect(profile.chronotype, Chronotype.nightOwl);
      expect(profile.resolvedOrder.first, HomeModuleId.studyGoal);
      expect(profile.resolvedOrder.length, HomeModuleId.values.length);
    });

    test('rejects out-of-range daily focus targets', () {
      final low =
          PersonalizationProfile.fromJson(const {'daily_focus_target_mins': 5});
      final high = PersonalizationProfile.fromJson(
          const {'daily_focus_target_mins': 2000});
      expect(low.dailyFocusTargetMins, isNull);
      expect(high.dailyFocusTargetMins, isNull);
    });
  });

  group('PersonalizationEngine offline parity', () {
    test('suggests focus_goal when solo/goal sessions dominate', () {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final logs = List.generate(
        6,
        (i) => TimeLog(
          id: 'solo_$i',
          subjectId: 'general',
          goalId: i.isEven ? 'g1' : null,
          topicType: 'standalone',
          topicTitle: 'Solo study',
          durationSecs: 1800,
          timestamp: now.subtract(Duration(days: i)),
        ),
      );
      final snap = PersonalizationEngine.computeSnapshot(
        logs: logs,
        dayStartHour: 5,
        now: now,
      );
      expect(snap.totalSessions, 6);
      expect(snap.soloGoalShare, closeTo(1.0, 0.001));
      expect(snap.suggestedStyle, StudyStyle.focusGoal);
      expect(snap.confidence, greaterThanOrEqualTo(0.65));

      final profile = PersonalizationProfile.defaults();
      expect(
        PersonalizationEngine.shouldShowSuggestion(
          profile: profile,
          snapshot: snap,
          now: now,
        ),
        isTrue,
      );

      final cooled = profile.copyWith(
        suggestionCooldownUntil: now.add(const Duration(days: 7)),
      );
      expect(
        PersonalizationEngine.shouldShowSuggestion(
          profile: cooled,
          snapshot: snap,
          now: now,
        ),
        isFalse,
      );
    });

    test('suggests planner when task/project sessions dominate', () {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final logs = List.generate(
        6,
        (i) => TimeLog(
          id: 'task_$i',
          subjectId: 'pathology',
          taskId: 't_$i',
          projectId: 'p_1',
          topicType: 'task',
          topicTitle: 'Task $i',
          durationSecs: 1800,
          timestamp: now.subtract(Duration(days: i)),
        ),
      );
      final snap = PersonalizationEngine.computeSnapshot(
        logs: logs,
        dayStartHour: 5,
        now: now,
      );
      expect(snap.suggestedStyle, StudyStyle.planner);
      expect(snap.taskProjectShare, closeTo(1.0, 0.001));
    });
  });

  group('SQLite v10 personalization persistence', () {
    test('saves and loads personalization state and snapshot', () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 10,
          onCreate: (db, _) async {
            await db.execute('''
              CREATE TABLE personalization_state (
                id TEXT PRIMARY KEY,
                payload_json TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                dirty INTEGER NOT NULL DEFAULT 0
              )
            ''');
            await db.execute('''
              CREATE TABLE personalization_snapshot (
                id TEXT PRIMARY KEY,
                payload_json TEXT NOT NULL,
                computed_at TEXT NOT NULL
              )
            ''');
          },
        ),
      );
      DatabaseService.instance.setTestDatabase(db);
      addTearDown(() async {
        DatabaseService.instance.setTestDatabase(null);
        await db.close();
      });

      final now = DateTime.now().toUtc();
      final profile = PersonalizationProfile(
        studyStyle: StudyStyle.syllabus,
        pinnedSubjectIds: const ['anatomy', 'pathology'],
        dailyFocusTargetMins: 180,
        updatedAt: now,
      );
      await DatabaseService.instance.savePersonalizationState(
        payload: profile.toDbPayload(),
        updatedAt: now,
        dirty: true,
      );
      final loaded = await DatabaseService.instance.loadPersonalizationState();
      expect(loaded, isNotNull);
      expect(loaded!.dirty, isTrue);
      final parsed = PersonalizationProfile.fromJson(loaded.payload);
      expect(parsed.studyStyle, StudyStyle.syllabus);
      expect(parsed.pinnedSubjectIds, ['anatomy', 'pathology']);
      expect(parsed.dailyFocusTargetMins, 180);
    });
  });

  group('StudyStyleStudioScreen widget layout', () {
    testWidgets('renders cleanly at 360px with 2x text scale', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWith(
              () => _FakeAppStateNotifier(
                AppState.empty.copyWith(mbbsYear: MbbsYear.thirdYear),
              ),
            ),
            activeSyllabusProvider
                .overrideWithValue(const AsyncData([])),
            personalizationSnapshotProvider.overrideWithValue(
              PersonalizationSnapshot(
                totalSessions: 6,
                totalFocusSecs: 10800,
                soloGoalShare: 0.8,
                taskProjectShare: 0.2,
                suggestedStyle: StudyStyle.focusGoal,
                confidence: 0.8,
                peakFocusHour: 7,
                avgSessionMins: 30,
                activeDaysLast7: 5,
                reasons: const ['80% of your recent focus was solo or goal-based'],
                computedAt: DateTime.utc(2026, 12, 20),
              ),
            ),
            personalizationProvider.overrideWith(
              () => _FakePersonalizationNotifier(
                PersonalizationProfile.defaults(),
              ),
            ),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: const StudyStyleStudioScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Study Style'), findsOneWidget);
      expect(find.text('Focus & Goal First'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
