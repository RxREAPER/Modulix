import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/personalization_profile.dart';
import 'package:modulix/models/syllabus.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/providers/personalization_provider.dart';
import 'package:modulix/providers/syllabus_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/theme/app_theme.dart';
import 'package:modulix/theme/modulix_theme.dart';
import 'package:modulix/widgets/home/home_focus_stage_module.dart';
import 'package:modulix/widgets/home/home_study_goal_module.dart';
import 'package:modulix/widgets/home/home_syllabus_pulse_module.dart';
import 'package:modulix/widgets/profile/academic_journey_selector.dart';
import 'package:modulix/widgets/timer/goal_target_dial.dart';
import 'package:modulix/widgets/timer/study_goal_sheet.dart';

class StudyGoalSheetTestHost extends StatelessWidget {
  final int? targetMinutes;
  final ValueChanged<int?> onChanged;
  const StudyGoalSheetTestHost({
    super.key,
    required this.targetMinutes,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GoalTargetDial(
      targetMinutes: targetMinutes,
      accent: const Color(0xFF2563EB),
      onChanged: onChanged,
    );
  }
}

class _FakeAppStateNotifier extends AppStateNotifier {
  @override
  Future<AppState> build() async => AppState.empty;
}

class _FakePersonalizationNotifier extends PersonalizationNotifier {
  final PersonalizationProfile _profile;
  _FakePersonalizationNotifier(this._profile);

  @override
  Future<PersonalizationProfile> build() async => _profile;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    AppTheme.current = ModulixThemeExtension.from(preset: PalettePreset.paper);
  });

  const sampleSubjects = <Subject>[
    Subject(
      id: 'anatomy',
      name: 'Anatomy',
      displayName: 'Anatomy',
      chapters: [],
      accent: Color(0xFF3B82F6),
    ),
    Subject(
      id: 'pathology',
      name: 'Pathology',
      displayName: 'Pathology',
      chapters: [],
      accent: Color(0xFFEF4444),
    ),
  ];

  group('Redesigned Study Goal, Home modules & MBBS selectors (360px 2x)', () {
    testWidgets('Daily StudyGoalSheet renders title-free dial cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWith(_FakeAppStateNotifier.new),
            personalizationProvider.overrideWith(
              () => _FakePersonalizationNotifier(
                PersonalizationProfile(
                  dailyFocusTargetMins: 180,
                  updatedAt: DateTime.utc(2026, 12, 20),
                ),
              ),
            ),
            activeSyllabusProvider
                .overrideWithValue(const AsyncData(sampleSubjects)),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: const Scaffold(body: StudyGoalSheet()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      expect(find.text('Set in your daily study target!'), findsOneWidget);
      expect(find.text('TARGET TIME DIAL'), findsNothing);
      expect(find.text('BLOCKS'), findsNothing);
      expect(find.text('EST. FINISH'), findsNothing);
      expect(find.text('SUBJECT FOCUS'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('GoalTargetDial handles rapid scrubbing without duplicate keys',
        (tester) async {
      final target = ValueNotifier<int?>(375);
      addTearDown(target.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ValueListenableBuilder<int?>(
                valueListenable: target,
                builder: (_, mins, __) => StudyGoalSheetTestHost(
                  targetMinutes: mins,
                  onChanged: (next) => target.value = next,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Reproduces the exact ~15 × 25m → ~14 × 25m → ~15 × 25m scrub inside 180ms
      for (final m in <int?>[375, 345, 375, null, 15, null, 375]) {
        target.value = m;
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Home modules render Daily Goal, Subjects card, and hide stale Just Studied strip',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWith(_FakeAppStateNotifier.new),
            activeSyllabusProvider
                .overrideWithValue(const AsyncData(sampleSubjects)),
            personalizationProvider.overrideWith(
              () => _FakePersonalizationNotifier(
                PersonalizationProfile(
                  dailyFocusTargetMins: 240,
                  updatedAt: now.toUtc(),
                ),
              ),
            ),
            timeLogsProvider.overrideWith(
              (_) => TimeLogsNotifier()
                ..state = [
                  TimeLog(
                    id: 'old_log',
                    subjectId: 'pathology',
                    topicType: 'standalone',
                    topicTitle: 'Old Session',
                    durationSecs: 1800,
                    timestamp: now.subtract(const Duration(days: 3)),
                  ),
                ],
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    HomeFocusStageModule(),
                    HomeStudyGoalModule(),
                    HomeSyllabusPulseModule(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      expect(find.text('Old Session'), findsNothing);
      expect(find.text('Daily Study Goal'), findsOneWidget);
      expect(find.text('Subjects'), findsOneWidget);
      expect(find.text('MBBS SNAPSHOT'), findsNothing);
      expect(find.text('Just study'), findsNothing);
      expect(find.text('Open'), findsNothing);
      expect(find.textContaining('Peak'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MbbsJourneySelector & TargetExamDeck render cleanly at 360px 2x',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      MbbsYear? year = MbbsYear.thirdYear;
      TargetExam? exam = TargetExam.neetPg;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    MbbsJourneySelector(
                      selectedYear: year,
                      doctorName: 'Dr Safi',
                      avatarColorId: 'indigo',
                      avatarIconId: 'bw_cats',
                      onChanged: (y) => setState(() => year = y),
                    ),
                    const SizedBox(height: 16),
                    TargetExamDeck(
                      selectedExam: exam,
                      selectedExamDate: '2027-06-15',
                      onExamChanged: (e) => setState(() => exam = e),
                      onPickDate: () {},
                      onClearDate: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      expect(find.text('3rd Year'), findsOneWidget);
      expect(find.text('3rd Yr'), findsWidgets);
      expect(find.text('NEET PG'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
