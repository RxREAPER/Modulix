import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/screens/analytics/daily_tasks_analytics_page.dart';
import 'package:modulix/screens/analytics/projects_analytics_page.dart';
import 'package:modulix/screens/analytics/focus_timer_analytics_page.dart';
import 'package:modulix/theme/app_theme.dart';
import 'package:modulix/theme/modulix_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _EmptyTasks extends TasksHubNotifier {
  @override
  Future<TasksHubState> build() async => const TasksHubState();
}

void main() {
  testWidgets('both empty dashboards fit large text in every theme',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => AppTheme.current = FlowMDThemeExtension.defaultPaper);
    for (final preset in PalettePreset.values) {
      AppTheme.current = FlowMDThemeExtension.from(
          preset: preset, accent: AccentPigment.cobalt);
      for (final page in [
        const DailyTasksAnalyticsPage(),
        const ProjectsAnalyticsPage(),
        const FocusTimerAnalyticsPage()
      ]) {
        await tester.pumpWidget(ProviderScope(
          key: UniqueKey(),
          overrides: [
            tasksHubProvider.overrideWith(() => _EmptyTasks()),
            projectFocusTotalsProvider.overrideWith((ref) async => {}),
            focusLogsReadyProvider.overrideWith((ref) async {})
          ],
          child: MaterialApp(
              theme: FlowMDThemeFactory.build(
                  preset: preset, accent: AccentPigment.cobalt),
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!),
              home: page),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull,
            reason: '${preset.name}: ${page.runtimeType}');
      }
    }
  });
}
