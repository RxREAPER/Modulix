import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/widgets/study_desk_clock.dart';

Finder get dial => find.descendant(
      of: find.byType(StudyDeskClock),
      matching: find.byType(CustomPaint),
    );

Offset dotPosition(WidgetTester tester) {
  final canvas = TestRecordingCanvas();
  tester.widget<CustomPaint>(dial).painter!.paint(canvas, tester.getSize(dial));
  final dot = canvas.invocations.map((record) => record.invocation).singleWhere(
        (call) =>
            call.memberName == #drawCircle && call.positionalArguments[1] == 4,
      );
  return dot.positionalArguments.first as Offset;
}

void main() {
  testWidgets('returning after a long navigation or pause snaps the dot',
      (tester) async {
    var now = DateTime(2026, 12, 13, 12);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      home: Scaffold(body: StudyDeskClock(now: () => now)),
    ));
    expect(dotPosition(tester), const Offset(36, 3));

    navigator.currentState!.push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('Another page')),
    ));
    await tester.pumpAndSettle();
    now = DateTime(2026, 12, 13, 12, 17, 30);
    await tester.pump(const Duration(seconds: 2));
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(dotPosition(tester), const Offset(36, 69));
    expect(tester.binding.hasScheduledFrame, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    now = DateTime(2026, 12, 13, 17, 20, 15);
    await tester.pump(const Duration(seconds: 2));
    expect(dotPosition(tester), const Offset(36, 69));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(dotPosition(tester), const Offset(69, 36));
  });

  testWidgets('the dot crosses the minute boundary in one step',
      (tester) async {
    var now = DateTime(2026, 12, 13, 12, 10, 59);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: StudyDeskClock(now: () => now)),
    ));
    now = DateTime(2026, 12, 13, 12, 11);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 400));
    // Halfway between second 59 and 0, the dot is still near the top.
    final halfway = dotPosition(tester);
    expect(halfway.dx, closeTo(34.27, .02));
    expect(halfway.dy, closeTo(3.05, .02));
    await tester.pump(const Duration(milliseconds: 400));
    expect(dotPosition(tester), const Offset(36, 3));
  });

  testWidgets('clock fits narrow layout with large text and reduced motion',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(290, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var now = DateTime(2026, 12, 13, 23, 20, 14);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(2),
          alwaysUse24HourFormat: true,
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: Scaffold(body: StudyDeskClock(now: () => now)),
    ));
    expect(find.bySemanticsLabel('23:20, Sunday, 13 December'), findsOneWidget);
    now = DateTime(2026, 12, 13, 23, 20, 15);
    await tester.pump(const Duration(seconds: 1));
    expect(dotPosition(tester), const Offset(69, 36));
    expect(tester.takeException(), isNull);
  });
}
