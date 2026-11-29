import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:modulix/services/restore_journal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('interrupted restore recovers database, dirty queue and preferences',
      () async {
    SharedPreferences.setMockInitialValues({'modulix_test': 'before'});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await StorageService.init();
    final db = await DatabaseService.instance.database;
    await db.insert('task_projects', {
      'id': 'before',
      'name': 'Original',
      'created_at': DateTime.now().toIso8601String()
    });
    final dirtyBefore = await db.query('task_sync_dirty');
    await RestoreJournal.begin();
    await db.delete('task_projects');
    await db.insert('task_projects', {
      'id': 'after',
      'name': 'Partial restore',
      'created_at': DateTime.now().toIso8601String()
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('modulix_test', 'after');
    await prefs.setString('modulix_new', 'partial');
    expect(await RestoreJournal.recoverIfNeeded(), isTrue);
    expect((await db.query('task_projects')).single['id'], 'before');
    expect(await db.query('task_sync_dirty'), dirtyBefore);
    expect(prefs.getString('modulix_test'), 'before');
    expect(prefs.containsKey('modulix_new'), isFalse);
    expect(await RestoreJournal.recoverIfNeeded(), isFalse);
  });
}
