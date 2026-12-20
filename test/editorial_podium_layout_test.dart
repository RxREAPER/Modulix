import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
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
      mbbsYear: MbbsYear.finalYear,
    );
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
          body: EditorialPodium(first: entry, second: entry, third: entry)),
    ));
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Final Yr'), findsNWidgets(3));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('podium fits 360px at 2x text scale and settles cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const first = LeaderboardEntry(
      id: 'u1',
      displayName: 'Dr. Christopher Alexander',
      totalSeconds: 18900,
      rank: 1,
      mbbsYear: MbbsYear.finalYear,
    );
    const second = LeaderboardEntry(
      id: 'u2',
      displayName: 'Aarav',
      totalSeconds: 14400,
      rank: 2,
      mbbsYear: MbbsYear.thirdYear,
    );
    const third = LeaderboardEntry(
      id: 'u3',
      displayName: 'Meera Nair',
      totalSeconds: 10800,
      rank: 3,
      mbbsYear: MbbsYear.intern,
    );

    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: const Scaffold(
        body: EditorialPodium(first: first, second: second, third: third),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('1ST'), findsOneWidget);
    expect(find.text('2ND'), findsOneWidget);
    expect(find.text('3RD'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('single-entry podium stays centered in middle slot',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const only = LeaderboardEntry(
      id: 'solo',
      displayName: 'Solo Leader',
      totalSeconds: 3600,
      rank: 1,
    );
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: EditorialPodium(first: only)),
    ));
    await tester.pumpAndSettle();
    final leaderBox = tester.getRect(find.text('Solo Leader'));
    expect(leaderBox.center.dx, closeTo(180, 12));
    expect(tester.takeException(), isNull);
  });
}
