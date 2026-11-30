import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/user_rank.dart';
import 'package:modulix/widgets/analytics/editorial_podium.dart';

void main() {
  testWidgets('podium contents fit throughout the rise animation',
      (tester) async {
    const entry = LeaderboardEntry(
      id: 'test',
      displayName: 'Doctor',
      totalSeconds: 3600,
      rank: 1,
      level: UserLevel.intern,
    );
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
          body: EditorialPodium(first: entry, second: entry, third: entry)),
    ));
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
