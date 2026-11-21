import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/syllabus.dart';

void main() {
  group('Curriculum Edition Isolation (Edition 8 vs Edition 6.5)', () {
    test('mutations to Edition 8 never bleed into Edition 6.5', () {
      final initial = AppState(
        activeEdition: 'marrow_8',
        editions: {
          'marrow_8': const EditionState(),
          'marrow_6_5': const EditionState(),
        },
      );

      // Complete video in Edition 8
      final updatedE8 = initial.updateCurrentEdition((e) {
        final videos = Map<String, dynamic>.from(e.completedVideos);
        videos['e8_vid_1'] = DateTime.now().toIso8601String();
        return e.copyWith(completedVideos: videos);
      });

      expect(updatedE8.editions['marrow_8']!.completedVideos.containsKey('e8_vid_1'), isTrue);
      expect(updatedE8.editions['marrow_6_5']!.completedVideos.containsKey('e8_vid_1'), isFalse);
      expect(updatedE8.currentEdition.completedVideos.containsKey('e8_vid_1'), isTrue);

      // Switch active edition to Edition 6.5
      final switchedToE65 = updatedE8.copyWith(activeEdition: 'marrow_6_5');
      expect(switchedToE65.currentEdition.completedVideos.containsKey('e8_vid_1'), isFalse);
      expect(switchedToE65.currentEdition.completedVideos, isEmpty);

      // Complete video in Edition 6.5
      final updatedE65 = switchedToE65.updateCurrentEdition((e) {
        final videos = Map<String, dynamic>.from(e.completedVideos);
        videos['e65_vid_99'] = DateTime.now().toIso8601String();
        return e.copyWith(completedVideos: videos);
      });

      expect(updatedE65.editions['marrow_6_5']!.completedVideos.containsKey('e65_vid_99'), isTrue);
      expect(updatedE65.editions['marrow_8']!.completedVideos.containsKey('e65_vid_99'), isFalse);
      // Edition 8 still has e8_vid_1
      expect(updatedE65.editions['marrow_8']!.completedVideos.containsKey('e8_vid_1'), isTrue);
    });

    test('bulk completion and undo restoration operate safely on partition', () {
      final initial = AppState(
        activeEdition: 'marrow_8',
        editions: {
          'marrow_8': const EditionState(),
        },
      );

      final videoIds = ['v1', 'v2', 'v3', 'v4'];
      const chapterName = 'Renal Pathology';

      // Bulk complete chapter
      final bulkCompleted = initial.updateCurrentEdition((e) {
        final updated = Map<String, dynamic>.from(e.completedVideos);
        for (final id in videoIds) {
          updated[id] = DateTime.now().toIso8601String();
        }
        final chapters = List<String>.from(e.bulkCompletedChapters);
        chapters.add(chapterName);
        return e.copyWith(completedVideos: updated, bulkCompletedChapters: chapters);
      });

      expect(bulkCompleted.currentEdition.completedVideos.length, equals(4));
      expect(bulkCompleted.currentEdition.bulkCompletedChapters, contains('Renal Pathology'));

      // Undo bulk completion
      final undone = bulkCompleted.updateCurrentEdition((e) {
        final updated = Map<String, dynamic>.from(e.completedVideos);
        for (final id in videoIds) {
          updated.remove(id);
        }
        final chapters = List<String>.from(e.bulkCompletedChapters);
        chapters.remove(chapterName);
        return e.copyWith(completedVideos: updated, bulkCompletedChapters: chapters);
      });

      expect(undone.currentEdition.completedVideos, isEmpty);
      expect(undone.currentEdition.bulkCompletedChapters, isEmpty);
    });

    test('StudyPlan is partitioned per edition', () {
      final initial = AppState(
        activeEdition: 'marrow_8',
        editions: {
          'marrow_8': const EditionState(),
          'marrow_6_5': const EditionState(),
        },
      );

      final planE8 = const StudyPlan(
        targetSubject: 'pathology',
        targetDate: '2026-12-31',
        videosPerDay: 5,
        dailyHours: 4.5,
      );

      final withPlan = initial.updateCurrentEdition((e) => e.copyWith(plan: planE8));
      expect(withPlan.editions['marrow_8']!.plan.targetSubject, equals('pathology'));
      expect(withPlan.editions['marrow_6_5']!.plan.isConfigured, isFalse);

      final switched = withPlan.copyWith(activeEdition: 'marrow_6_5');
      expect(switched.currentEdition.plan.isConfigured, isFalse);
    });
  });

  group('Curriculum Video & Chapter Metrics Calculation', () {
    test('calculates chapter progress percentage correctly', () {
      final videos = List.generate(
        10,
        (i) => Video(
          id: 'vid_$i',
          title: 'Lecture $i',
          subjectId: 'anatomy',
          chapterName: 'Upper Limb',
          serialNumber: i + 1,
          durationMins: 30,
        ),
      );

      final chapter = Chapter(
        name: 'Upper Limb',
        videos: videos,
      );

      expect(chapter.totalVideos, equals(10));

      final completedMap = {'vid_0': true, 'vid_1': true, 'vid_2': true};
      final doneCount = chapter.videos.where((v) => completedMap.containsKey(v.id)).length;
      final progress = doneCount / chapter.totalVideos;

      expect(progress, equals(0.3));
      expect((progress * 100).toInt(), equals(30));
    });

    test('handles empty chapter and 0 items defensively', () {
      final emptyChapter = const Chapter(
        name: 'Empty Unit',
        videos: [],
        qbanks: [],
        notes: [],
      );

      expect(emptyChapter.totalVideos, equals(0));
      expect(emptyChapter.totalItems, equals(0));

      final progress = emptyChapter.totalItems > 0 ? 1.0 : 0.0;
      expect(progress, equals(0.0));
    });

    test('Video totalMinutes and durationLabel formats properly', () {
      const v1 = Video(
        id: 'v1',
        title: 'Introduction',
        subjectId: 'medicine',
        chapterName: 'Cardiology',
        serialNumber: 1,
        durationMins: 45,
        durationSecs: 30,
      );

      expect(v1.totalMinutes, equals(45.5));
      expect(v1.durationLabel, equals('45m 30s'));

      const v2 = Video(
        id: 'v2',
        title: 'ECG Basics',
        subjectId: 'medicine',
        chapterName: 'Cardiology',
        serialNumber: 2,
        durationMins: 20,
        durationSecs: 0,
      );

      expect(v2.durationLabel, equals('20m'));

      const v3 = Video(
        id: 'v3',
        title: 'Zero Length',
        subjectId: 'medicine',
        chapterName: 'Cardiology',
        serialNumber: 3,
        durationMins: 0,
        durationSecs: 0,
      );

      expect(v3.durationLabel, isEmpty);
    });
  });
}
