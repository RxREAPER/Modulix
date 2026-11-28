import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/syllabus.dart';
import 'package:modulix/providers/syllabus_provider.dart';
import 'package:modulix/widgets/tasks/project_setup_catalogue_sheet.dart';

void main() {
  testWidgets('Project setup searches subjects and units without losing choices', (tester) async {
    const subjects = [
      Subject(
        id: 'pathology',
        name: 'Pathology',
        displayName: 'Pathology',
        accent: Colors.red,
        chapters: [
          Chapter(name: 'Cardiovascular', videos: []),
          Chapter(name: 'Respiratory', videos: []),
        ],
      ),
      Subject(
        id: 'anatomy',
        name: 'Anatomy',
        displayName: 'Anatomy',
        accent: Colors.blue,
        chapters: [],
      ),
    ];

    await tester.pumpWidget(ProviderScope(
      overrides: [activeSyllabusProvider.overrideWith((ref) => const AsyncData(subjects))],
      child: MaterialApp(home: Builder(builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => ProjectSetupCatalogueSheet.show(context),
          child: const Text('Open'),
        ),
      ))),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My own plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a subject'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Search subjects'), 'path');
    await tester.pumpAndSettle();
    expect(find.text('Pathology'), findsOneWidget);
    expect(find.text('Anatomy'), findsNothing);
    await tester.tap(find.text('Pathology'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Choose a unit'));
    await tester.tap(find.text('Choose a unit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Search units'), 'resp');
    await tester.pumpAndSettle();
    expect(find.text('Respiratory'), findsOneWidget);
    expect(find.text('Cardiovascular'), findsNothing);
    await tester.tap(find.text('Respiratory'));
    await tester.pumpAndSettle();
    expect(find.text('Respiratory'), findsOneWidget);
    await tester.ensureVisible(find.text('My own plan'));
    await tester.tap(find.text('Change').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('My own plan'));
    await tester.pumpAndSettle();
    expect(find.text('Pathology'), findsOneWidget);
    expect(find.text('Respiratory'), findsOneWidget);
  });
}
