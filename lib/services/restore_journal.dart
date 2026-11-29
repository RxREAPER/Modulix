import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'database_service.dart';
import 'storage_service.dart';

/// A durable pre-restore snapshot. Startup rolls back an interrupted restore
/// before providers and cloud authentication can observe partially restored data.
class RestoreJournal {
  static const _key = 'modulix_restore_recovery_v1';
  static const _tables = [
    'task_projects',
    'task_items',
    'time_logs',
    'sync_outbox',
    'task_sync_dirty'
  ];
  static bool _ownedKey(String key) =>
      key != _key && (key.startsWith('modulix_') || key.startsWith('flowmd_'));

  static Future<void> begin() async {
    await StorageService.instance.flush();
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_key)) {
      throw StateError('Restore recovery is pending');
    }
    final db = await DatabaseService.instance.database;
    final tables = await db.transaction((txn) async => {
          for (final table in _tables) table: await txn.query(table),
        });
    final snapshot = {
      'tables': tables,
      'preferences': {
        for (final key in prefs.getKeys().where(_ownedKey)) key: prefs.get(key)
      },
    };
    if (!await prefs.setString(_key, jsonEncode(snapshot))) {
      throw StateError('Could not save restore recovery snapshot');
    }
  }

  static Future<void> commit() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(_key)) throw StateError('Could not finish restore');
  }

  static Future<bool> get hasPending async =>
      (await SharedPreferences.getInstance()).containsKey(_key);

  static Future<bool> recoverIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return false;
    final snapshot = jsonDecode(raw) as Map<String, dynamic>;
    final tables = snapshot['tables'] as Map<String, dynamic>;
    final db = await DatabaseService.instance.database;
    await db.transaction((txn) async {
      await txn.rawInsert(
          "INSERT OR REPLACE INTO metadata(key,value) VALUES('task_sync_applying','1')");
      for (final table in _tables.reversed) {
        await txn.delete(table);
      }
      for (final table in _tables) {
        for (final row in tables[table] as List) {
          await txn.insert(table, Map<String, dynamic>.from(row as Map));
        }
      }
      await txn.rawUpdate(
          "UPDATE sync_outbox SET status = 'pending' WHERE status = 'in_flight'");
      await txn.delete('metadata',
          where: 'key = ?', whereArgs: ['task_sync_applying']);
    });
    final values = snapshot['preferences'] as Map<String, dynamic>;
    for (final key in prefs.getKeys().where(_ownedKey).toList()) {
      if (!values.containsKey(key)) await prefs.remove(key);
    }
    for (final entry in values.entries) {
      final value = entry.value;
      final bool saved;
      if (value is String) {
        saved = await prefs.setString(entry.key, value);
      } else if (value is bool) {
        saved = await prefs.setBool(entry.key, value);
      } else if (value is int) {
        saved = await prefs.setInt(entry.key, value);
      } else if (value is double) {
        saved = await prefs.setDouble(entry.key, value);
      } else if (value is List) {
        saved = await prefs.setStringList(entry.key, value.cast<String>());
      } else {
        throw FormatException('Invalid recovery preference: ${entry.key}');
      }
      if (!saved) throw StateError('Could not recover ${entry.key}');
    }
    await commit();
    return true;
  }
}
