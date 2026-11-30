import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/daily_desk_task.dart';
import 'package:modulix/services/sync_payload_comparison.dart';

void main() {
  test('unchanged owned fields ignore timestamp and unrelated lease changes',
      () {
    expect(
        syncFieldsDiffer({
          'daily_study_secs': 0,
          'total_study_secs': 82
        }, {
          'total_study_secs': 82,
          'daily_study_secs': 0,
          'updated_at': '2026-11-30',
          'active_device_id': 'another-device',
        }),
        isFalse);
    expect(syncFieldsDiffer({'daily_study_secs': 0}, {'daily_study_secs': 82}),
        isTrue); // A new study day must still reset its aggregate.
    expect(syncFieldsDiffer({'display_name': 'New'}, {'display_name': 'Old'}),
        isTrue);
  });

  const a = DailyDeskTask(id: 'a', title: 'Read', category: TaskCategory.video);
  const b =
      DailyDeskTask(id: 'b', title: 'Recall', category: TaskCategory.qbank);
  Map<String, dynamic> remote() => {
        'tasks_json': [a.toMap(), b.toMap()],
        'completed_ids': ['a', 'b'],
        'deleted_ids': ['old-a', 'old-b'],
        'date_history': {'2026-11-29': 2},
      };
  bool differs(Map<String, dynamic> server,
          {List<DailyDeskTask> tasks = const [a, b],
          Set<String> completed = const {'a', 'b'},
          Set<String> deleted = const {'old-a', 'old-b'},
          Map<String, int> history = const {'2026-11-29': 2}}) =>
      dailyTasksNeedUpload(
          tasks: tasks,
          completedIds: completed,
          deletedIds: deleted,
          history: history,
          remote: server);

  test('JSON object key and ID set order do not produce daily task echoes', () {
    final server = remote();
    server['tasks_json'] = [
      Map.fromEntries(a.toMap().entries.toList().reversed),
      Map.fromEntries(b.toMap().entries.toList().reversed),
    ];
    server['completed_ids'] = ['b', 'a'];
    server['deleted_ids'] = ['old-b', 'old-a'];
    expect(differs(server), isFalse);
  });

  test('remote adoption and omitted legacy defaults do not echo back', () {
    final server = remote();
    server['tasks_json'] = [
      {'id': 'a', 'title': 'Read', 'category': 'video'},
      {'id': 'b', 'title': 'Recall', 'category': 'qbank'},
    ];
    expect(differs(server), isFalse);
    expect(
        dailyTasksNeedUpload(
            tasks: [],
            completedIds: {},
            deletedIds: {},
            history: {},
            remote: {}),
        isFalse);
  });

  test('same-size edits, uncompletion, tombstones and history still upload',
      () {
    expect(differs(remote(), tasks: [a.copyWith(title: 'Edited'), b]), isTrue);
    expect(
        differs(remote(), tasks: [b, a]), isTrue); // Task order is meaningful.
    expect(differs(remote(), completed: {'a'}), isTrue);
    expect(differs(remote(), deleted: {'old-a', 'new-id'}), isTrue);
    expect(differs(remote(), history: {'2026-11-29': 3}), isTrue);
    expect(differs(remote(), tasks: [a]), isTrue);
  });
}
