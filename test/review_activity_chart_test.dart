import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/widgets/analytics/review_activity_chart.dart';

void main() {
  testWidgets('activity chart shows selected study day and actual count',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ReviewActivityChart(
      counts: const [0, 1, 4, 0, 2, 0, 3],
      today: DateTime(2026, 12, 5),
    ))));
    expect(find.text('3 completed'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('activity-day-2')));
    await tester.pumpAndSettle();
    expect(find.text('4 completed'), findsOneWidget);
    expect(find.text('Tue, 1 Dec'), findsOneWidget);
  });
}
