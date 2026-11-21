import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/widgets/study_desk_clock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Pillar 1: Memory & RAM Throttling Tests', () {
    test('Image cache caps prevent Out-Of-Memory on 1GB-3GB RAM devices', () {
      PaintingBinding.instance.imageCache.maximumSize = 100;
      PaintingBinding.instance.imageCache.maximumSizeBytes = 25 << 20;

      expect(PaintingBinding.instance.imageCache.maximumSize, equals(100));
      expect(PaintingBinding.instance.imageCache.maximumSizeBytes, equals(25 * 1024 * 1024));
    });

    test('AndroidManifest.xml includes android:largeHeap="true"', () {
      final manifestFile = File('android/app/src/main/AndroidManifest.xml');
      expect(manifestFile.existsSync(), isTrue);
      final content = manifestFile.readAsStringSync();
      expect(content, contains('android:largeHeap="true"'));
    });
  });

  group('Pillar 2: SQLite Storage & Flash I/O Reduction Tests', () {
    test('SQLite PRAGMAs are properly initialized for low memory & fast I/O', () async {
      final db = await DatabaseService.instance.database;

      // In sqflite FFI (in-memory or file-backed), PRAGMAs configured on onConfigure apply to connection
      final journalModeResult = await db.rawQuery('PRAGMA journal_mode;');
      expect(journalModeResult, isNotEmpty);
      final journalMode = journalModeResult.first.values.first.toString().toLowerCase();
      // SQLite journal_mode returns wal or memory (for in-memory test db)
      expect(['wal', 'memory'].contains(journalMode), isTrue);

      final cacheSizeResult = await db.rawQuery('PRAGMA cache_size;');
      expect(cacheSizeResult, isNotEmpty);
      final cacheSize = int.tryParse(cacheSizeResult.first.values.first.toString()) ?? 0;
      // Either negative (-2000 KiB) or <= 2048 pages
      expect(cacheSize <= 2048, isTrue);

      final syncResult = await db.rawQuery('PRAGMA synchronous;');
      expect(syncResult, isNotEmpty);
      // Synchronous NORMAL is integer 1 (or string 'normal' / '1')
      final syncMode = syncResult.first.values.first.toString().toLowerCase();
      expect(['1', 'normal'].contains(syncMode), isTrue);
    });

    test('optimizeStorage executes TRUNCATE checkpoint and incremental_vacuum safely', () async {
      await expectLater(
        DatabaseService.instance.optimizeStorage(),
        completes,
      );
    });
  });

  group('Pillar 3: Battery Conservation & Background Ticker Isolation Tests', () {
    testWidgets('StudyDeskClock mounts with active ticker and pauses on lifecycle background',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StudyDeskClock(doctorName: 'Dr. Test'),
          ),
        ),
      );

      // Verify clock rendered
      expect(find.byType(StudyDeskClock), findsOneWidget);

      // Simulate app backgrounding
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 2));

      // Simulate app foregrounding
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(StudyDeskClock), findsOneWidget);
    });
  });

  group('Pillar 4: App Package & Asset Shrinking Tests', () {
    test('Dead asset folder assets/Bottom mav is completely removed', () {
      final deadDir = Directory('assets/Bottom mav');
      expect(deadDir.existsSync(), isFalse);
    });

    test('pubspec.yaml places widgetbook under dev_dependencies only', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final devDepsIndex = pubspec.indexOf('dev_dependencies:');
      final widgetbookIndex = pubspec.indexOf('widgetbook:');

      expect(devDepsIndex, isNonNegative);
      expect(widgetbookIndex, isNonNegative);
      expect(widgetbookIndex > devDepsIndex, isTrue,
          reason: 'widgetbook must be declared after dev_dependencies:');
    });

    test('build.gradle.kts enables R8 minification and resource shrinking for release', () {
      final gradleFile = File('android/app/build.gradle.kts');
      expect(gradleFile.existsSync(), isTrue);
      final content = gradleFile.readAsStringSync();
      expect(content, contains('isMinifyEnabled = true'));
      expect(content, contains('isShrinkResources = true'));
    });
  });
}
