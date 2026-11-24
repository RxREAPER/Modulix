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
                child: QuickStartQuestsBox(isEmbedded: true),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Check header and quests exist with general, non-medical terminology
      expect(find.text('GETTING STARTED'), findsOneWidget);
      expect(find.text('Build your daily study rhythm'), findsOneWidget);
      expect(find.text('Set your first daily study target'), findsOneWidget);
      expect(find.text('Complete a 10-minute focus session'), findsOneWidget);
      expect(find.text('Explore the curriculum'), findsOneWidget);
      expect(find.text('Personalize your study desk clock'), findsOneWidget);

      // Verify special SETUP tour badges exist for all 4 quests
      expect(find.text('SETUP'), findsNWidgets(4));

      // Tap collapse button (expand_less_rounded)
      await tester.tap(find.byIcon(Icons.expand_less_rounded));
      await tester.pumpAndSettle();

      // Should now be collapsed into the single-line capsule
      expect(find.textContaining('Getting Started'), findsOneWidget);
      expect(find.text('Set your first daily study target'), findsNothing);

      // Tap collapsed capsule to expand back
      await tester.tap(find.textContaining('Getting Started'));
      await tester.pumpAndSettle();

      // Full box is visible again
      expect(find.text('GETTING STARTED'), findsOneWidget);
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
                child: QuickStartQuestsBox(isEmbedded: true),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('All setup tasks complete! Workspace is ready.'), findsOneWidget);
      expect(find.text('Dismiss'), findsOneWidget);

      // Tap Dismiss
      await tester.tap(find.text('Dismiss'));
      await tester.pumpAndSettle();

      // Should be dismissed
      expect(find.text('GETTING STARTED'), findsNothing);
    });
  });
}
