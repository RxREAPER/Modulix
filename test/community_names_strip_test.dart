import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/widgets/analytics/community_names_strip.dart';

void main() {
  testWidgets('name strip is scrollable and fits large text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(2)),
        child: Scaffold(body: CommunityNamesStrip()),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.text('SAMPLE STUDY COMMUNITY'), findsOneWidget);
    final list = tester.widget<ListView>(find.byType(ListView));
    expect(list.scrollDirection, Axis.horizontal);
    expect(list.childrenDelegate.estimatedChildCount, 59);
    await tester.drag(find.byType(ListView), const Offset(-250, 0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
