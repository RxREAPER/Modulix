import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:modulix/providers/quick_start_provider.dart';
import 'package:modulix/widgets/onboarding/quick_start_quests_box.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QuickStartQuestsBox & Notifier Tests', () {
    testWidgets('renders all 4 quests and toggles collapse smoothly', (tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: QuickStartQuestsBox(),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Check header and quests exist
      expect(find.text('RESIDENT QUICK-START'), findsOneWidget);
      expect(find.text('Set your first daily study target'), findsOneWidget);
      expect(find.text('Complete a 10-minute focus session'), findsOneWidget);
      expect(find.text('Explore your 19 MBBS Subjects'), findsOneWidget);
      expect(find.text('Personalize your study desk clock'), findsOneWidget);

      // Tap collapse button (expand_less_rounded)
      await tester.tap(find.byIcon(Icons.expand_less_rounded));
      await tester.pumpAndSettle();

      // Should now be collapsed into the single-line capsule
      expect(find.textContaining('Resident Quick-Start'), findsOneWidget);
      expect(find.text('Set your first daily study target'), findsNothing);

      // Tap collapsed capsule to expand back
      await tester.tap(find.textContaining('Resident Quick-Start'));
      await tester.pumpAndSettle();

      // Full box is visible again
      expect(find.text('RESIDENT QUICK-START'), findsOneWidget);
      expect(find.text('Set your first daily study target'), findsOneWidget);
    });

    testWidgets('shows celebratory banner when all quests are completed', (tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            quickStartProvider.overrideWith((ref) => QuickStartNotifier(
                  ref,
                  const QuickStartState(
                    hasSetTarget: true,
                    hasFocused: true,
                    hasExploredCurriculum: true,
                    hasPersonalizedClock: true,
                  ),
                )),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: QuickStartQuestsBox(),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('All 4 Milestones Reached! Desk setup complete.'), findsOneWidget);
      expect(find.text('Clear Desk'), findsOneWidget);

      // Tap Clear Desk
      await tester.tap(find.text('Clear Desk'));
      await tester.pumpAndSettle();

      // Should be dismissed
      expect(find.text('RESIDENT QUICK-START'), findsNothing);
    });
  });
}
