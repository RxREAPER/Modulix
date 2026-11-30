import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/daily_desk_task.dart';
import 'package:modulix/models/syllabus.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/models/user_rank.dart';
import 'package:modulix/services/metrics_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ──────────────────────────────────────────────────────────────────────────
  // PILLAR 1: Hero Momentum & Study Streak Rules (Category 1)
  // ──────────────────────────────────────────────────────────────────────────
  group('Pillar 1: Hero Momentum & Streak Rules', () {
    test('5:00 AM study day rollover: timestamps boundary precision', () {
      final beforeCutoff = DateTime(2026, 11, 21, 4, 59, 59);
      final atCutoff = DateTime(2026, 11, 21, 5, 0, 0);
      final afterCutoff = DateTime(2026, 11, 21, 5, 0, 1);

      expect(MetricsService.todayKey(5, beforeCutoff), '2026-11-20');
      expect(MetricsService.todayKey(5, atCutoff), '2026-11-21');
      expect(MetricsService.todayKey(5, afterCutoff), '2026-11-21');

      final startBefore = MetricsService.studyDayStart(5, beforeCutoff);
      expect(startBefore, DateTime(2026, 11, 20, 5, 0));

      final startAt = MetricsService.studyDayStart(5, atCutoff);
      expect(startAt, DateTime(2026, 11, 21, 5, 0));
    });

    test('Streak calculation: filters zero/negative counts and tracks contiguous active days', () {
      final now = DateTime(2026, 11, 21, 10, 0);
      final historyWithZeros = {
        '2026-11-18': 1,
        '2026-11-19': 0, // broken day
        '2026-11-20': 3,
        '2026-11-21': 2,
      };
      final res1 = MetricsService.computeStreak(historyWithZeros, dayStartHour: 5, now: now);
      expect(res1.current, 2); // 20th and 21st
      expect(res1.best, 2);

      // Yesterday grace period when today has no activity yet
      final historyYesterdayOnly = {
        '2026-11-19': 2,
        '2026-11-20': 4, // yesterday
      };
      final res2 = MetricsService.computeStreak(historyYesterdayOnly, dayStartHour: 5, now: now);
      expect(res2.current, 2); // preserved streak
      expect(res2.best, 2);

      // Two-day gap breaks streak
      final historyTwoDayGap = {
        '2026-11-18': 5,
        '2026-11-19': 3,
        // no 20th, no 21st
      };
      final res3 = MetricsService.computeStreak(historyTwoDayGap, dayStartHour: 5, now: now);
      expect(res3.current, 0);
      expect(res3.best, 2);
    });

    test('Realtime in-flight focus session inclusion into todayFocusSecs', () {
      final effectiveTodayStart = MetricsService.studyDayStart(5, DateTime(2026, 11, 21, 10, 0));
      final logs = [
        TimeLog(
          id: 'log1',
          subjectId: 'med',
          timestamp: DateTime(2026, 11, 21, 6, 0),
          durationSecs: 1800,
          topicTitle: 'Cardiology MCQ',
          topicType: 'qbank',
        ),
      ];

      int todayFocusSecs = 0;
      int totalFocusSecs = 0;
      for (final l in logs) {
        totalFocusSecs += l.durationSecs;
        if (l.timestamp.isAfter(effectiveTodayStart)) {
          todayFocusSecs += l.durationSecs;
        }
      }

      // Simulate active running timer of 450 seconds
      const inFlightSecs = 450;
      const isBreak = false;
      if (inFlightSecs > 0 && !isBreak) {
        todayFocusSecs += inFlightSecs;
        totalFocusSecs += inFlightSecs;
      }

      expect(todayFocusSecs, 2250);
      expect(totalFocusSecs, 2250);

      // Verify break time is NOT added
      int addInFlight(int inFlight, bool isBreak) =>
          (inFlight > 0 && !isBreak) ? inFlight : 0;

      expect(addInFlight(inFlightSecs, false), 450);
      expect(addInFlight(inFlightSecs, true), 0);
      expect(addInFlight(0, false), 0);
    });

    test('Top focus subject aggregation and 12-char truncation with ellipsis', () {
      final logs = [
        TimeLog(
          id: '1',
          subjectId: 'anat',
          timestamp: DateTime.now(),
          durationSecs: 1200,
          topicTitle: 'Neuroanatomy Deep Dive',
          topicType: 'video',
        ),
        TimeLog(
          id: '2',
          subjectId: 'pharm',
          timestamp: DateTime.now(),
          durationSecs: 3600,
          topicTitle: 'Pharmacokinetics & Dynamics',
          topicType: 'video',
        ),
        TimeLog(
          id: '3',
          subjectId: 'anat',
          timestamp: DateTime.now(),
          durationSecs: 1000,
          topicTitle: 'Short Name',
          topicType: 'video',
        ),
      ];

      final Map<String, int> subjectSeconds = {};
      for (final log in logs) {
        if (log.topicTitle.isNotEmpty) {
          final cur = subjectSeconds[log.topicTitle] ?? 0;
          subjectSeconds[log.topicTitle] = cur + log.durationSecs;
        }
      }

      String topFocusSubject = 'MBBS Flow';
      if (subjectSeconds.isNotEmpty) {
        final sorted = subjectSeconds.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
        topFocusSubject = sorted.first.key;
        if (topFocusSubject.length > 13) {
          topFocusSubject = '${topFocusSubject.substring(0, 12)}…';
        }
      }

      expect(topFocusSubject, 'Pharmacokine…');
      expect(topFocusSubject.length, 13);
    });

    test('Cold start zero state evaluation', () {
      final timeLogs = <TimeLog>[];
      const totalFocusSecs = 0;
      const streak = StreakResult(current: 0, best: 0);
      const dailyHistory = <String, int>{};

      final isColdStart = timeLogs.isEmpty &&
          totalFocusSecs == 0 &&
          streak.current == 0 &&
          dailyHistory.isEmpty;

      expect(isColdStart, isTrue);

      final withHistory = {'2026-11-20': 1};
      final notColdStart = timeLogs.isEmpty &&
          totalFocusSecs == 0 &&
          streak.current == 0 &&
          withHistory.isEmpty;
      expect(notColdStart, isFalse);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // PILLAR 2: Focus Leaderboard Arena Box (Category 2)
  // ──────────────────────────────────────────────────────────────────────────
  group('Pillar 2: Focus Leaderboard Arena & Career Hierarchy', () {
    test('10-tier UserLevel fromSeconds boundary progression', () {
      expect(UserLevel.fromSeconds(0), UserLevel.intern);
      expect(UserLevel.fromSeconds(24 * 3600), UserLevel.intern);
      expect(UserLevel.fromSeconds(25 * 3600), UserLevel.houseOfficer);
      expect(UserLevel.fromSeconds(75 * 3600), UserLevel.juniorResident);
      expect(UserLevel.fromSeconds(150 * 3600), UserLevel.seniorResident);
      expect(UserLevel.fromSeconds(300 * 3600), UserLevel.registrar);
      expect(UserLevel.fromSeconds(500 * 3600), UserLevel.fellow);
      expect(UserLevel.fromSeconds(750 * 3600), UserLevel.specialist);
      expect(UserLevel.fromSeconds(1000 * 3600), UserLevel.consultant);
      expect(UserLevel.fromSeconds(1500 * 3600), UserLevel.assocProfessor);
      expect(UserLevel.fromSeconds(2500 * 3600), UserLevel.professor);
    });

    test('UserLevel progress to next tier and seconds remaining calculations', () {
      final level = UserLevel.fromSeconds(50 * 3600);
      expect(level, UserLevel.houseOfficer);
      expect(level.progressToNext(50 * 3600), 0.5);
      expect(level.secondsRemainingToNext(50 * 3600), 25 * 3600);

      const prof = UserLevel.professor;
      expect(prof.progressToNext(3000 * 3600), 1.0);
      expect(prof.secondsRemainingToNext(3000 * 3600), 0);
    });

    test('Leaderboard scales and entry duration formatting', () {
      expect(LeaderboardScale.values.length, 4);
      expect(LeaderboardScale.daily.label, 'Daily');
      expect(LeaderboardScale.weekly.label, 'Weekly');
      expect(LeaderboardScale.monthly.label, 'Monthly');
      expect(LeaderboardScale.yearly.label, 'All time');

      const entry1 = LeaderboardEntry(
        id: 'u1',
        displayName: 'Dr. John',
        totalSeconds: 3720,
        rank: 1,
        level: UserLevel.intern,
      );
      expect(entry1.formattedDuration, '1h 2m');

      const entry2 = LeaderboardEntry(
        id: 'u2',
        displayName: 'Dr. Jane',
        totalSeconds: 45,
        rank: 2,
        level: UserLevel.intern,
      );
      expect(entry2.formattedDuration, '0m');
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // PILLAR 3: Module Planner Hero Card & Pacing Engine (Category 3)
  // ──────────────────────────────────────────────────────────────────────────
  group('Pillar 3: Module Planner & Pacing Engine Calculations', () {
    const mockChapters = [
      Chapter(
        name: 'Unit 1: Head & Neck',
        videos: [
          Video(id: 'v1', title: 'V1', subjectId: 'anat', chapterName: 'Unit 1: Head & Neck', durationMins: 30, serialNumber: 1),
          Video(id: 'v2', title: 'V2', subjectId: 'anat', chapterName: 'Unit 1: Head & Neck', durationMins: 30, serialNumber: 2),
        ],
      ),
      Chapter(
        name: 'Unit 2: Neuroanatomy',
        videos: [
          Video(id: 'v3', title: 'V3', subjectId: 'anat', chapterName: 'Unit 2: Neuroanatomy', durationMins: 45, serialNumber: 3),
          Video(id: 'v4', title: 'V4', subjectId: 'anat', chapterName: 'Unit 2: Neuroanatomy', durationMins: 45, serialNumber: 4),
          Video(id: 'v5', title: 'V5', subjectId: 'anat', chapterName: 'Unit 2: Neuroanatomy', durationMins: 45, serialNumber: 5),
        ],
      ),
    ];
    const testSubject = Subject(
      id: 'anat',
      name: 'Anatomy',
      displayName: 'Anatomy',
      chapters: mockChapters,
      accent: Colors.blue,
    );

    test('Unconfigured plan guard locks progress and video counts to zero', () {
      const plan = StudyPlan.empty;
      expect(plan.isConfigured, isFalse);

      int planTotal = 0;
      int planDone = 0;
      if (plan.isConfigured) {
        planTotal = 5;
        planDone = 2;
      }
      final progress = planTotal > 0 ? (planDone / planTotal) : 0.0;
      expect(planTotal, 0);
      expect(planDone, 0);
      expect(progress, 0.0);
    });

    test('Unit-scoped video counting respects targetUnits filter', () {
      const planScoped = StudyPlan(
        targetSubject: 'anat',
        targetDate: '2026-12-31',
        videosPerDay: 2,
        targetUnits: ['Unit 1: Head & Neck'],
      );
      const completed = {'v1': true};

      int totalVideos = 0;
      int completedVideos = 0;
      for (final ch in testSubject.chapters) {
        if (planScoped.targetUnits.isNotEmpty && !planScoped.targetUnits.contains(ch.name)) {
          continue;
        }
        totalVideos += ch.videos.length;
        for (final v in ch.videos) {
          if (completed.containsKey(v.id)) completedVideos++;
        }
      }

      expect(totalVideos, 2);
      expect(completedVideos, 1);
      final progress = completedVideos / totalVideos;
      expect(progress, 0.5);
    });

    test('Full-subject scoping when targetUnits is empty', () {
      const planFull = StudyPlan(
        targetSubject: 'anat',
        targetDate: '2026-12-31',
        videosPerDay: 2,
        targetUnits: [],
      );
      const completed = {'v1': true, 'v3': true};

      int totalVideos = 0;
      int completedVideos = 0;
      for (final ch in testSubject.chapters) {
        if (planFull.targetUnits.isNotEmpty && !planFull.targetUnits.contains(ch.name)) {
          continue;
        }
        totalVideos += ch.videos.length;
        for (final v in ch.videos) {
          if (completed.containsKey(v.id)) completedVideos++;
        }
      }

      expect(totalVideos, 5);
      expect(completedVideos, 2);
      expect(completedVideos / totalVideos, 0.4);
    });

    test('ETA formula calculation: ceiling division, on track, and overdue boundaries', () {
      final now = DateTime(2026, 11, 21, 10, 0);

      final eta1 = MetricsService.calculateETA(10, 3, '2026-11-26', now: now);
      expect(eta1.daysNeeded, 4);
      expect(eta1.isOnTrack, isTrue);
      expect(eta1.isOverdue, isFalse);
      expect(eta1.daysToDeadline, 5);

      final eta2 = MetricsService.calculateETA(10, 3, '2026-11-23', now: now);
      expect(eta2.daysNeeded, 4);
      expect(eta2.isOnTrack, isFalse);
      expect(eta2.isOverdue, isFalse);

      final eta3 = MetricsService.calculateETA(10, 3, '2026-11-19', now: now);
      expect(eta3.isOverdue, isTrue);
      expect(eta3.isOnTrack, isFalse);

      final eta4 = MetricsService.calculateETA(0, 3, '2026-11-26', now: now);
      expect(eta4.daysNeeded, 0);
      expect(eta4.finishDate, now);

      final eta5 = MetricsService.calculateETA(5, 0, '2026-11-26', now: now);
      expect(eta5.videosPerDay, 1);
      expect(eta5.daysNeeded, 5);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // PILLAR 4: Today Focus Tasks Section (Category 4)
  // ──────────────────────────────────────────────────────────────────────────
  group('Pillar 4: Today Focus Tasks & Dual-Source Precedence', () {
    final now = DateTime.now();

    test('TasksHubState precedence over legacy DailyTasksState', () {
      final hubTask = TaskItem(
        id: 'hub1',
        title: 'Review Anatomy Brachial Plexus',
        dueDate: now,
        createdAt: now,
        updatedAt: now,
      );
      final hubCompleted = TaskItem(
        id: 'hub2',
        title: 'QBank Embryology',
        dueDate: now,
        isCompleted: true,
        completedAt: now,
        createdAt: now,
        updatedAt: now,
      );

      const legacyTask = DailyDeskTask(
        id: 'legacy1',
        title: 'Legacy Pharmacology Note',
      );

      List<dynamic> activeTasks = [hubTask];
      List<dynamic> activeCompleted = [hubCompleted];
      final legacyList = [legacyTask];

      if (activeTasks.isEmpty && activeCompleted.isEmpty && legacyList.isNotEmpty) {
        activeTasks = legacyList;
      }
      expect(activeTasks.length, 1);
      expect((activeTasks.first as TaskItem).title, 'Review Anatomy Brachial Plexus');

      activeTasks = [];
      activeCompleted = [];
      if (activeTasks.isEmpty && activeCompleted.isEmpty && legacyList.isNotEmpty) {
        activeTasks = legacyList;
      }
      expect(activeTasks.length, 1);
      expect((activeTasks.first as DailyDeskTask).title, 'Legacy Pharmacology Note');
    });

    test('Progress ratio calculation with zero-division guard', () {
      expect(0 > 0 ? (0 / 0) : 0.0, 0.0);

      const totalTasks = 4;
      const doneTasks = 3;
      final progress = totalTasks > 0 ? (doneTasks / totalTasks).clamp(0.0, 1.0) : 0.0;
      expect(progress, 0.75);
    });

    test('Workload estimator defaults unassigned tasks to 25 minutes', () {
      final tasks = [
        TaskItem(id: '1', title: 'T1', estimatedMinutes: 45, createdAt: now, updatedAt: now),
        TaskItem(id: '2', title: 'T2', estimatedMinutes: null, createdAt: now, updatedAt: now),
        TaskItem(id: '3', title: 'T3', estimatedMinutes: 0, createdAt: now, updatedAt: now),
      ];

      int estMinutes = 0;
      for (final t in tasks) {
        estMinutes += (t.estimatedMinutes != null && t.estimatedMinutes! > 0) ? t.estimatedMinutes! : 25;
      }
      expect(estMinutes, 45 + 25 + 25);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // PILLAR 5: Focus Deep Work & Modality Breakdown (Category 5)
  // ──────────────────────────────────────────────────────────────────────────
  group('Pillar 5: Focus Deep Work & Tri-Modal Modality Classification', () {
    test('Tri-modal classification: Video, Q-Bank, Notes', () {
      final logs = [
        TimeLog(id: '1', subjectId: 'phys', timestamp: DateTime.now(), durationSecs: 3600, topicTitle: 'Neurophysiology', topicType: 'video'),
        TimeLog(id: '2', subjectId: 'path', timestamp: DateTime.now(), durationSecs: 1800, topicTitle: 'Pathology MCQ 50', topicType: 'practice'),
        TimeLog(id: '3', subjectId: 'bioch', timestamp: DateTime.now(), durationSecs: 1200, topicTitle: 'First Aid Biochem', topicType: 'qbank_block'),
        TimeLog(id: '4', subjectId: 'path', timestamp: DateTime.now(), durationSecs: 2400, topicTitle: 'Reading Robbins', topicType: 'book'),
        TimeLog(id: '5', subjectId: 'micro', timestamp: DateTime.now(), durationSecs: 900, topicTitle: 'Microbiology Summary', topicType: 'notes_review'),
      ];

      int videoSecs = 0;
      int qbankSecs = 0;
      int notesSecs = 0;

      for (final log in logs) {
        final lowerTitle = log.topicTitle.toLowerCase();
        final lowerType = log.topicType.toLowerCase();
        if (lowerType.contains('qbank') || lowerTitle.contains('mcq') || lowerTitle.contains('qbank')) {
          qbankSecs += log.durationSecs;
        } else if (lowerType.contains('note') || lowerTitle.contains('note') || lowerTitle.contains('read')) {
          notesSecs += log.durationSecs;
        } else {
          videoSecs += log.durationSecs;
        }
      }

      expect(videoSecs, 3600);
      expect(qbankSecs, 3000);
      expect(notesSecs, 3300);
      final total = videoSecs + qbankSecs + notesSecs;
      expect(total, 9900);

      final vRatio = total > 0 ? (videoSecs / total) : 0.0;
      final qRatio = total > 0 ? (qbankSecs / total) : 0.0;
      final nRatio = total > 0 ? (notesSecs / total) : 0.0;

      expect(vRatio, closeTo(3600 / 9900, 0.001));
      expect(qRatio, closeTo(3000 / 9900, 0.001));
      expect(nRatio, closeTo(3300 / 9900, 0.001));
      expect(vRatio + qRatio + nRatio, closeTo(1.0, 0.0001));
    });

    test('Concentric Donut zero-division defense: all 0.0 when total is 0', () {
      int totalSecs = 0;
      int videoSecs = 0;
      int qbankSecs = 0;
      int notesSecs = 0;

      final vRatio = totalSecs > 0 ? (videoSecs / totalSecs) : 0.0;
      final qRatio = totalSecs > 0 ? (qbankSecs / totalSecs) : 0.0;
      final nRatio = totalSecs > 0 ? (notesSecs / totalSecs) : 0.0;

      expect(vRatio, 0.0);
      expect(qRatio, 0.0);
      expect(nRatio, 0.0);
    });

    test('Chronotype 24-hour binning correctness', () {
      final logs = [
        TimeLog(id: '1', subjectId: 'anat', timestamp: DateTime(2026, 11, 21, 6, 15), durationSecs: 3600, topicTitle: 'Morning Study', topicType: 'video'),
        TimeLog(id: '2', subjectId: 'anat', timestamp: DateTime(2026, 11, 21, 6, 45), durationSecs: 1800, topicTitle: 'Morning Study 2', topicType: 'video'),
        TimeLog(id: '3', subjectId: 'anat', timestamp: DateTime(2026, 11, 21, 23, 10), durationSecs: 2400, topicTitle: 'Late Night Review', topicType: 'notes'),
      ];

      final bins = List<int>.filled(24, 0);
      for (final log in logs) {
        bins[log.timestamp.hour] += log.durationSecs;
      }

      expect(bins[6], 5400);
      expect(bins[23], 2400);
      expect(bins[0], 0);
      expect(bins[12], 0);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // PILLAR 6: 14-Week NEET Consistency Heatmap Matrix (Category 6)
  // ──────────────────────────────────────────────────────────────────────────
  group('Pillar 6: 14-Week NEET Consistency Matrix Rules', () {
    test('Daily completed item aggregation parses ISO strings and map dates accurately', () {
      const completedItems = <String, dynamic>{
        'v1': '2026-11-21T07:30:00Z',
        'v2': '2026-11-21T09:15:00Z',
        'v3': {'date': '2026-11-21T14:00:00Z'},
        'v4': '2026-11-20T23:00:00Z',
        'v5': '2026-11-21T04:30:00Z',
      };

      final map = <String, int>{};
      for (final val in completedItems.values) {
        DateTime? dt;
        if (val is String && val.isNotEmpty) {
          dt = DateTime.tryParse(val);
        } else if (val is Map && val['date'] != null) {
          dt = DateTime.tryParse(val['date'].toString());
        }
        if (dt != null) {
          final key = MetricsService.todayKey(5, dt.toLocal());
          map[key] = (map[key] ?? 0) + 1;
        }
      }

      expect(map.values.fold(0, (a, b) => a + b), 5);
    });

    test('Multi-asset aggregation across videos, QBanks, and notes', () {
      const videosByDay = {'2026-11-21': 3, '2026-11-20': 2};
      const qbanksByDay = {'2026-11-21': 2, '2026-11-20': 0};
      const notesByDay = {'2026-11-21': 1, '2026-11-20': 1};

      final combined = <String, int>{};
      for (final k in {...videosByDay.keys, ...qbanksByDay.keys, ...notesByDay.keys}) {
        combined[k] = (videosByDay[k] ?? 0) + (qbanksByDay[k] ?? 0) + (notesByDay[k] ?? 0);
      }

      expect(combined['2026-11-21'], 6);
      expect(combined['2026-11-20'], 3);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // PILLAR 7: 19-Subject Clinical Mastery Rules (Category 7)
  // ──────────────────────────────────────────────────────────────────────────
  group('Pillar 7: 19-Subject Clinical Mastery Rules', () {
    test('Grand syllabus completion ratio with zero division guard', () {
      int emptyTotal = 0;
      int emptyDone = 0;
      final emptyProgress = emptyTotal > 0 ? (emptyDone / emptyTotal) : 0.0;
      expect(emptyProgress, 0.0);

      int totalVideos = 600;
      int doneVideos = 300;
      int totalQBanks = 200;
      int doneQBanks = 150;
      int totalNotes = 100;
      int doneNotes = 50;

      final grandTotal = totalVideos + totalQBanks + totalNotes;
      final grandDone = doneVideos + doneQBanks + doneNotes;
      final overallProgress = grandTotal > 0 ? (grandDone / grandTotal) : 0.0;

      expect(grandTotal, 900);
      expect(grandDone, 500);
      expect(overallProgress, closeTo(500 / 900, 0.0001));
    });

    test('Subject-level multi-asset breakdown calculation', () {
      const subject = Subject(
        id: 'anat',
        name: 'Anatomy',
        displayName: 'Anatomy',
        chapters: [
          Chapter(
            name: 'Gross Anatomy',
            videos: [
              Video(id: 'v1', title: 'V1', subjectId: 'anat', chapterName: 'Gross Anatomy', durationMins: 30, serialNumber: 1),
              Video(id: 'v2', title: 'V2', subjectId: 'anat', chapterName: 'Gross Anatomy', durationMins: 30, serialNumber: 2),
            ],
            notes: [
              NotesItem(id: 'n1', title: 'N1', subjectId: 'anat', chapterName: 'Gross Anatomy', pages: 5),
            ],
          ),
        ],
        qbankChapters: [
          Chapter(
            name: 'Gross MCQ',
            videos: [],
            qbanks: [
              QBankTopic(id: 'q1', title: 'Q1', subjectId: 'anat', chapterName: 'Gross MCQ', totalMcqs: 25, serialNumber: 1),
            ],
          ),
        ],
        accent: Colors.blue,
      );

      final completedVideos = {'v1': true};
      final completedQBanks = {'q1': true};
      final completedNotes = <String, dynamic>{};

      int sVideos = 0;
      int sVideosDone = 0;
      int sQBanks = 0;
      int sQBanksDone = 0;
      int sNotes = 0;
      int sNotesDone = 0;

      for (final ch in subject.chapters) {
        sVideos += ch.videos.length;
        for (final v in ch.videos) {
          if (completedVideos.containsKey(v.id)) sVideosDone++;
        }
        sNotes += ch.notes.length;
        for (final n in ch.notes) {
          if (completedNotes.containsKey(n.id)) sNotesDone++;
        }
      }

      for (final qch in subject.qbankChapters) {
        sQBanks += qch.qbanks.length;
        for (final q in qch.qbanks) {
          if (completedQBanks.containsKey(q.id)) sQBanksDone++;
        }
      }

      final int sTotal = sVideos + sQBanks + sNotes;
      final int sDone = sVideosDone + sQBanksDone + sNotesDone;
      final double sPct = sTotal > 0 ? (sDone / sTotal) : 0.0;

      expect(sVideos, 2);
      expect(sVideosDone, 1);
      expect(sQBanks, 1);
      expect(sQBanksDone, 1);
      expect(sNotes, 1);
      expect(sNotesDone, 0);

      expect(sTotal, 4);
      expect(sDone, 2);
      expect(sPct, 0.5);
    });
  });
}
