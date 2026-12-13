import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:modulix/app.dart';
import 'package:modulix/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  testWidgets('ModulixApp boots into onboarding on fresh launch',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: ModulixApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // The cover reveals the actual edition picker.
    expect(find.text('Set up your study desk'), findsOneWidget);
    await tester.tap(find.text('Open my atlas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marrow Edition 6.5'));
    await tester.enterText(find.byType(TextField), 'Sam');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Explore curriculum'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('modulix_study_desk_draft'), contains('marrow_6_5'));
    await tester.ensureVisible(find.text('Plan a task'));
    await tester.tap(find.text('Plan a task'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    expect(StorageService.instance.load().activeEdition, 'marrow_6_5');
    expect(prefs.containsKey('modulix_study_desk_draft'), isFalse);
  });
  testWidgets('interrupted setup restores the open leaf and profile draft',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('modulix_study_desk_draft', jsonEncode({
      'scene': 1,
      'name': 'Ari',
      'edition': 'marrow_6_5',
    }));
    await tester.pumpWidget(const ProviderScope(child: ModulixApp()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Make it yours'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Ari');
    expect(StorageService.instance.load().onboardingDone, isFalse);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Open my atlas'), findsOneWidget);
  });

}
