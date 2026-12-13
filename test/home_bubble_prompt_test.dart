import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/providers/quick_start_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/screens/home/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _EmptyTasks extends TasksHubNotifier {
  @override
  Future<TasksHubState> build() async => const TasksHubState();
}

void main() {
  testWidgets('Today shows its empty state and inline task entry', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(overrides: [
      tasksHubProvider.overrideWith(_EmptyTasks.new),
      quickStartProvider.overrideWith((ref) => QuickStartNotifier(
            ref, const QuickStartState(isDismissed: true),
          )),
    ], child: const MaterialApp(home: Scaffold(body: HomeTasksCard()))));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('No tasks today'), findsOneWidget);
    expect(find.text('Add task'), findsOneWidget);
    expect(find.text('View all'), findsOneWidget);
  });
}
