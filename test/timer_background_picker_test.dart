import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/timer_theme.dart';
import 'package:modulix/widgets/timer/timer_background_picker.dart';

void main() {
  testWidgets(
      'preview, dismiss and apply on a small screen with reduced motion',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 580));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final applied = <String>[];
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!),
      home: Builder(
          builder: (context) => Scaffold(
                  body: TextButton(
                onPressed: () => TimerBackgroundPicker.show(context,
                    activeTheme: kTimerThemes.first,
                    onSelectTheme: (theme) => applied.add(theme.id)),
                child: const Text('Open'),
              ))),
    ));
    for (final apply in [false, true]) {
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final target = find.text(kTimerThemes.last.name);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(find.text(kTimerThemes.last.description), findsOneWidget);
      expect(applied, isEmpty);
      if (!apply) {
        await tester.drag(find.byType(ListView).last, const Offset(0, 2000));
        await tester.pumpAndSettle();
      }
      final action =
          apply ? find.text('Apply background') : find.byType(CloseButton);
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(applied, [kTimerThemes.last.id]);
  });
}
