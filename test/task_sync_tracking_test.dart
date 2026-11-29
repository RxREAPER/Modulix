import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:modulix/services/database_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  test('project mutations track revisions, deletions and remote suppression',
      () async {
    final service = DatabaseService.instance;
    final db = await service.database;
    await service.resetAllDatabases();
    await db.insert('task_projects', {
      'id': 'p',
      'name': 'Test',
      'created_at': DateTime.now().toIso8601String()
    });
    expect((await db.query('task_sync_dirty')).single['revision'], 1);
    await db.update('task_projects', {'is_archived': 1},
        where: 'id = ?', whereArgs: ['p']);
    expect((await db.query('task_sync_dirty')).single['revision'], 2);
    // An acknowledgement of revision 1 cannot erase revision 2.
    await db.delete('task_sync_dirty', where: 'revision = ?', whereArgs: [1]);
    expect(await db.query('task_sync_dirty'), hasLength(1));
    await db.delete('task_projects', where: 'id = ?', whereArgs: ['p']);
    expect((await db.query('task_sync_dirty')).single['deleted'], 1);
    await db.transaction((txn) async {
      await txn.insert('metadata', {'key': 'task_sync_applying', 'value': '1'});
      await txn.insert('task_projects', {
        'id': 'remote',
        'name': 'Remote',
        'created_at': DateTime.now().toIso8601String()
      });
      await txn.delete('metadata',
          where: 'key = ?', whereArgs: ['task_sync_applying']);
    });
    expect(await db.query('task_sync_dirty'), hasLength(1));
    await service.resetAllDatabases();
    expect(await db.query('task_sync_dirty'), isEmpty);
  });
}
