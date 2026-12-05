import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/screens/analytics/daily_tasks_analytics_page.dart';
import 'package:modulix/screens/analytics/projects_analytics_page.dart';
import 'package:modulix/screens/analytics/analytics_screen.dart';
import 'package:modulix/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _BrokenHub extends TasksHubNotifier {
  @override
  Future<TasksHubState> build() async =>
      throw StateError('storage unavailable');
}

class _App extends AppStateNotifier {
  @override
  Future<AppState> build() async => const AppState();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  for (final missing in ['tasks', 'projects']) {
    test('$missing database failure surfaces as an error', () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath);
      if (missing == 'projects') {
        await db.execute('CREATE TABLE task_items (created_at INTEGER)');
      }
      DatabaseService.instance.setTestDatabase(db);
      final container = ProviderContainer();
      addTearDown(() async {
        container.dispose();
        DatabaseService.instance.setTestDatabase(null);
        await db.close();
      });
      await expectLater(
          container.read(tasksHubProvider.future), throwsA(isA<Exception>()));
      expect(container.read(tasksHubProvider).hasError, isTrue);
    });
  }

  testWidgets('both reviews offer retry when storage is unavailable',
      (tester) async {
    Future<void> show(Widget page) async {
      await tester.pumpWidget(ProviderScope(
          key: UniqueKey(),
          overrides: [
            tasksHubProvider.overrideWith(() => _BrokenHub()),
            projectFocusTotalsProvider.overrideWith((ref) async => {}),
          ],
          child: MaterialApp(home: page)));
      await tester.pumpAndSettle();
    }

    await show(const DailyTasksAnalyticsPage());
    expect(find.text('Couldn’t load tasks. Try again'), findsOneWidget);
    await show(const ProjectsAnalyticsPage());
    expect(find.text('Couldn’t load projects. Try again'), findsOneWidget);
  });

  testWidgets('Progress distinguishes storage failure from loading',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides: [
      appStateProvider.overrideWith(() => _App()),
      tasksHubProvider.overrideWith(() => _BrokenHub()),
      focusLogsReadyProvider.overrideWith((ref) async {}),
    ], child: const MaterialApp(home: AnalyticsScreen())));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Task review is temporarily unavailable'), findsOneWidget);
    expect(
        find.text('Project review is temporarily unavailable'), findsOneWidget);
    expect(find.text('Loading your review…'), findsNothing);
  });
}
