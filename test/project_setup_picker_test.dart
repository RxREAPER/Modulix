import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/syllabus.dart';
import 'package:modulix/providers/syllabus_provider.dart';
import 'package:modulix/widgets/tasks/project_setup_catalogue_sheet.dart';
import 'package:modulix/widgets/tasks/project_setup_icon.dart';

class _MissingProjectAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => throw FlutterError('Missing $key');
}

void main() {
  testWidgets('Project icon falls back when the installed asset bundle is old', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: DefaultAssetBundle(
        bundle: _MissingProjectAssets(),
        child: const ProjectSetupIcon(name: 'custom', size: 24, color: Colors.blue),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((widget) => widget is Image && widget.image is MemoryImage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Project creation fits a small screen with the keyboard open', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(ProviderScope(
      overrides: [activeSyllabusProvider.overrideWith((ref) => const AsyncData([]))],
      child: MaterialApp(home: Builder(builder: (context) => Scaffold(
        body: TextButton(onPressed: () => ProjectSetupCatalogueSheet.show(context), child: const Text('Open')),
      ))),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My own plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('General study'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(TextField).first);
    await tester.tap(find.byType(TextField).first);
    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    await tester.pumpAndSettle();
  });

  testWidgets('Project setup searches subjects and units without losing choices', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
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
    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Search subjects'), 'path');
    await tester.pumpAndSettle();
    expect(find.text('Pathology'), findsOneWidget);
    expect(find.text('Anatomy'), findsNothing);
    await tester.tap(find.text('Pathology'));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Choose a unit'));
    await tester.tap(find.text('Choose a unit'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Search units'), 'resp');
    await tester.pumpAndSettle();
    expect(find.text('Respiratory'), findsOneWidget);
    expect(find.text('Cardiovascular'), findsNothing);
    await tester.tap(find.text('Respiratory'));
    tester.view.resetViewInsets();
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
