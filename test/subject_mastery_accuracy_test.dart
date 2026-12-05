import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/syllabus.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/providers/syllabus_provider.dart';
import 'package:modulix/screens/analytics/subject_mastery_analytics_page.dart';

class _App extends AppStateNotifier {
  @override
  Future<AppState> build() async => const AppState(editions: {
        'marrow_8': EditionState(completedQBanks: {'q': '2026-12-01T09:00:00'})
      });
}

void main() {
  testWidgets('counts Q-Banks stored in ordinary chapters', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const subjects = [
      Subject(
          id: 'anatomy',
          name: 'Anatomy',
          displayName: 'Anatomy',
          accent: Colors.blue,
          chapters: [
            Chapter(name: 'Unit', videos: [], qbanks: [
              QBankTopic(
                  id: 'q',
                  title: 'Question bank',
                  subjectId: 'anatomy',
                  chapterName: 'Unit',
                  totalMcqs: 5,
                  serialNumber: 1)
            ]),
          ])
    ];
    await tester.pumpWidget(ProviderScope(overrides: [
      appStateProvider.overrideWith(() => _App()),
      activeSyllabusProvider.overrideWithValue(const AsyncValue.data(subjects)),
    ], child: const MaterialApp(home: SubjectMasteryAnalyticsPage())));
    await tester.pumpAndSettle();
    expect(find.text('1 of 1 items completed'), findsOneWidget);
    expect(find.text('QBank: 1/1'), findsOneWidget);
  });
  testWidgets('shows an unavailable state when syllabus fails to load',
      (tester) async {
    await tester.pumpWidget(ProviderScope(overrides: [
      appStateProvider.overrideWith(() => _App()),
      activeSyllabusProvider.overrideWithValue(
          AsyncValue.error(StateError('missing'), StackTrace.current)),
    ], child: const MaterialApp(home: SubjectMasteryAnalyticsPage())));
    await tester.pumpAndSettle();
    expect(find.text('Couldn’t load subjects. Try again'), findsOneWidget);
  });
  testWidgets(
      'an empty subject does not show an invented completion percentage',
      (tester) async {
    const subjects = [
      Subject(
          id: 'anatomy',
          name: 'Anatomy',
          displayName: 'Anatomy',
          accent: Colors.blue,
          chapters: [])
    ];
    await tester.pumpWidget(ProviderScope(overrides: [
      appStateProvider.overrideWith(() => _App()),
      activeSyllabusProvider.overrideWithValue(const AsyncValue.data(subjects)),
    ], child: const MaterialApp(home: SubjectMasteryAnalyticsPage())));
    await tester.pumpAndSettle();
    expect(find.text('No curriculum items available'), findsOneWidget);
    expect(find.text('0%'), findsNothing);
  });
  testWidgets('subject review fits large text on a narrow screen',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const subjects = [
      Subject(
          id: 'anatomy',
          name: 'Anatomy and detailed revision',
          displayName: 'Anatomy',
          accent: Colors.blue,
          chapters: [
            Chapter(name: 'Unit', videos: [], qbanks: [
              QBankTopic(
                  id: 'q',
                  title: 'Questions',
                  subjectId: 'anatomy',
                  chapterName: 'Unit',
                  totalMcqs: 5,
                  serialNumber: 1)
            ])
          ])
    ];
    await tester.pumpWidget(ProviderScope(
        overrides: [
          appStateProvider.overrideWith(() => _App()),
          activeSyllabusProvider
              .overrideWithValue(const AsyncValue.data(subjects))
        ],
        child: MaterialApp(
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!),
            home: const SubjectMasteryAnalyticsPage())));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
