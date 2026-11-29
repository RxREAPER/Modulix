import 'dart:convert';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_state.dart';
import 'backend_metrics.dart';

const _kAppStateKey = 'modulix_app_state';
const _kLegacyAppStateKey = 'flowmd_flutter_app_state';
const _kRecentSubjectsKey = 'modulix_recent_subject_timestamps';
const _kLegacyRecentSubjectsKey = 'flowmd_recent_subject_timestamps';
const _kSortModeKey = 'modulix_curriculum_sort_mode';
const _kLegacySortModeKey = 'flowmd_curriculum_sort_mode';

class StorageService {
  static StorageService? _instance;
  static StorageService get instance => _instance ??= StorageService._(null);

  final SharedPreferences? _prefs;
  final Map<String, dynamic> _fallbackMemory = {};
  Future<void> _saveQueue = Future.value();
  String? _pendingJson;
  final List<Completer<void>> _waiters = [];
  bool _saving = false;

  StorageService._(this._prefs);

  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    _instance = StorageService._(prefs);
    return _instance!;
  }

  AppState load() {
    final raw = _prefs?.getString(_kAppStateKey) ??
        _prefs?.getString(_kLegacyAppStateKey) ??
        _fallbackMemory[_kAppStateKey]?.toString() ??
        _fallbackMemory[_kLegacyAppStateKey]?.toString();
    if (raw == null) return AppState.empty;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return AppState.fromJson(json);
    } catch (_) {
      return AppState.empty;
    }
  }

  Future<void> save(AppState state) {
    _pendingJson = jsonEncode(state.toJson());
    final waiter = Completer<void>();
    _waiters.add(waiter);
    if (!_saving) {
      _saving = true;
      _saveQueue = _drainSaves();
    }
    return waiter.future;
  }

  Future<void> _drainSaves() async {
    try {
      while (_pendingJson != null) {
        final json = _pendingJson!;
        _pendingJson = null;
        final waiters = List<Completer<void>>.of(_waiters);
        _waiters.clear();
        try {
          await _writeState(json);
          for (final waiter in waiters) {
            waiter.complete();
          }
        } catch (error, stack) {
          for (final waiter in waiters) {
            waiter.completeError(error, stack);
          }
        }
      }
    } finally {
      _saving = false;
    }
  }

  Future<void> _writeState(String json) async {
    final watch = Stopwatch()..start();
    BackendMetrics.add('state_write_count');
    BackendMetrics.add('state_write_bytes', utf8.encode(json).length);
    final prefs = _prefs;
    if (prefs != null) {
      if (!await prefs.setString(_kAppStateKey, json)) {
        throw StateError('Could not persist app state');
      }
    } else {
      _fallbackMemory[_kAppStateKey] = json;
    }
    BackendMetrics.add('state_write_microseconds', watch.elapsedMicroseconds);
  }

  Future<void> clear() async {
    await _saveQueue;
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.remove(_kAppStateKey);
      await prefs.remove(_kLegacyAppStateKey);
    }
    _fallbackMemory.remove(_kAppStateKey);
    _fallbackMemory.remove(_kLegacyAppStateKey);
  }

  Future<void> flush() => _saveQueue;

  Map<String, int> getRecentSubjectTimestamps() {
    final raw = _prefs?.getString(_kRecentSubjectsKey) ??
        _prefs?.getString(_kLegacyRecentSubjectsKey) ??
        _fallbackMemory[_kRecentSubjectsKey]?.toString() ??
        _fallbackMemory[_kLegacyRecentSubjectsKey]?.toString();
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <String, int>{};
      for (final entry in decoded.entries) {
        final val = (entry.value as num?)?.toInt();
        if (val != null) {
          result[entry.key.toString()] = val;
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<void> recordSubjectVisit(String subjectId) async {
    final map = getRecentSubjectTimestamps();
    map[subjectId] = DateTime.now().millisecondsSinceEpoch;
    final encoded = jsonEncode(map);
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.setString(_kRecentSubjectsKey, encoded);
    } else {
      _fallbackMemory[_kRecentSubjectsKey] = encoded;
    }
  }

  String getCurriculumSortMode() {
    return _prefs?.getString(_kSortModeKey) ??
        _prefs?.getString(_kLegacySortModeKey) ??
        _fallbackMemory[_kSortModeKey]?.toString() ??
        _fallbackMemory[_kLegacySortModeKey]?.toString() ??
        'default';
  }

  Future<void> setCurriculumSortMode(String mode) async {
    final prefs = _prefs;
    if (prefs != null) {
      await prefs.setString(_kSortModeKey, mode);
    } else {
      _fallbackMemory[_kSortModeKey] = mode;
    }
  }

  /// Export full state as JSON string
  String export(AppState state) => jsonEncode(state.toJson());

  /// Import from JSON string — returns null if invalid
  AppState? import(String raw) {
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return AppState.fromJson(json);
    } catch (_) {
      return null;
    }
  }
}
