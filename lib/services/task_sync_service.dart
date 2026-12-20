import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'database_service.dart';
import 'backend_metrics.dart';

/// Called only after the existing sync service verifies the active-device lease.
class TaskSyncService {
  static String _tableForKind(String kind) => switch (kind) {
        'project' => 'task_projects',
        'goal' => 'study_goals',
        _ => 'task_items',
      };

  static Future<void> synchronize(SupabaseClient client, String userId) async {
    final db = await DatabaseService.instance.database;
    final dirty = await db.query('task_sync_dirty', orderBy: 'kind, id');
    for (final mutation in dirty) {
      final kind = mutation['kind'] as String;
      final id = mutation['id'] as String;
      final table = _tableForKind(kind);
      final rows = await db.query(table, where: 'id = ?', whereArgs: [id]);
      final deleted = mutation['deleted'] == 1 || rows.isEmpty;
      if (!deleted) BackendMetrics.add('task_sync_requests');
      final remote = !deleted
          ? await client
              .from('task_records')
              .select('deleted')
              .eq('user_id', userId)
              .eq('kind', kind)
              .eq('id', id)
              .maybeSingle()
          : null;
      // IDs are immutable: a stale offline edit must not resurrect a deletion.
      if (remote?['deleted'] != true || mutation['allow_restore'] == 1) {
        BackendMetrics.add('task_sync_requests');
        await client.from('task_records').upsert({
          'user_id': userId,
          'kind': kind,
          'id': id,
          'payload': deleted ? <String, dynamic>{} : rows.first,
          'deleted': deleted,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
      // A concurrent edit increments revision and must survive this acknowledgement.
      await db.delete('task_sync_dirty',
          where: 'kind = ? AND id = ? AND revision = ?',
          whereArgs: [kind, id, mutation['revision']]);
    }
    // Page by the stable primary key; pull parents before tasks.
    final records = <Map<String, dynamic>>[];
    for (final kind in ['project', 'task', 'goal']) {
      String? lastId;
      while (true) {
        var query = client
            .from('task_records')
            .select()
            .eq('user_id', userId)
            .eq('kind', kind);
        if (lastId != null) query = query.gt('id', lastId);
        final page = await query.order('id').limit(500);
        BackendMetrics.add('task_sync_requests');
        records.addAll(page);
        if (page.length < 500) break;
        lastId = page.last['id'] as String;
      }
    }
    await db.transaction((txn) async {
      final columnsByTable = <String, Set<Object?>>{};
      await txn.insert('metadata', {'key': 'task_sync_applying', 'value': '1'},
          conflictAlgorithm: ConflictAlgorithm.replace);
      for (final record in records) {
        final kind = record['kind'] as String;
        final id = record['id'] as String;
        if ((await txn.query('task_sync_dirty',
                where: 'kind = ? AND id = ?', whereArgs: [kind, id]))
            .isNotEmpty) {
          continue;
        }
        final table = _tableForKind(kind);
        if (record['deleted'] == true) {
          await txn.delete(table, where: 'id = ?', whereArgs: [id]);
        } else {
          final payload = Map<String, dynamic>.from(record['payload'] as Map);
          // Only accept columns known to this client; newer fields stay on the server.
          final columns = columnsByTable[table] ??=
              (await txn.rawQuery('PRAGMA table_info($table)'))
                  .map((c) => c['name'])
                  .toSet();
          payload.removeWhere((key, _) => !columns.contains(key));
          payload['id'] = id;
          if (kind == 'task' &&
              payload['project_id'] != null &&
              (await txn.query('task_projects',
                      where: 'id = ?', whereArgs: [payload['project_id']]))
                  .isEmpty) {
            continue;
          }
          final localRows =
              await txn.query(table, where: 'id = ?', whereArgs: [id]);
          if (localRows.isNotEmpty) {
            if (payload.entries
                .every((entry) => localRows.single[entry.key] == entry.value)) {
              continue;
            }
            await txn.update(table, payload, where: 'id = ?', whereArgs: [id]);
          } else {
            await txn.insert(table, payload);
          }
        }
      }
      await txn.delete('metadata',
          where: 'key = ?', whereArgs: ['task_sync_applying']);
    });
  }
}
