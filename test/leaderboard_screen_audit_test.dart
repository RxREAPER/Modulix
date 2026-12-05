import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:modulix/providers/auth_provider.dart';
import 'package:modulix/providers/leaderboard_provider.dart';
import 'package:modulix/screens/analytics/leaderboard_screen.dart';

class _Board extends LeaderboardNotifier {
  _Board(super.ref) {
    state = state.copyWith(isLoading: true);
  }
  @override
  Future<void> refreshStandings() async {}
}

void main() {
  testWidgets('loading leaderboard is not presented as an outage',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          leaderboardProvider.overrideWith((ref) => _Board(ref)),
          isAuthenticatedProvider.overrideWithValue(false),
          currentUserProvider.overrideWithValue(null),
        ],
        child: MaterialApp(
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!),
            home: const LeaderboardScreen())));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.scrollUntilVisible(find.text('Loading leaderboard…'), 250,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Loading leaderboard…'), findsOneWidget);
    expect(find.text('Leaderboard Unavailable'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
