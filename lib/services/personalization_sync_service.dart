import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/personalization_profile.dart';
import 'database_service.dart';

/// Called only after SyncService verifies the active-device lease.
class PersonalizationSyncService {
  static const _lastRecomputeKey = 'modulix_personalization_last_recompute_ms';
  static const _recomputeDebounceMs = 6 * 60 * 60 * 1000; // 6 hours

  const PersonalizationSyncService._();

  static Future<
      ({
        PersonalizationProfile? remoteProfile,
        PersonalizationSnapshot? remoteSnapshot,
      })> synchronize(
    SupabaseClient client,
    String userId, {
    bool forceRecompute = false,
  }) async {
    PersonalizationProfile? mergedProfile;
    PersonalizationSnapshot? remoteSnapshot;

    final local = await DatabaseService.instance.loadPersonalizationState();
    final localProfile = local != null
        ? PersonalizationProfile.fromJson(local.payload)
        : null;

    // 1. Fetch bundle in 1 round-trip
    Map<String, dynamic>? bundle;
    try {
      final raw = await client.rpc('get_personalization_bundle');
      if (raw is Map) {
        bundle = Map<String, dynamic>.from(raw);
      }
    } catch (e) {
      debugPrint('[PersonalizationSync] Bundle fetch skipped: $e');
      return (remoteProfile: null, remoteSnapshot: null);
    }

    final remoteJson = bundle?['personalization'];
    final remoteProfile = remoteJson is Map
        ? PersonalizationProfile.fromJson(Map<String, dynamic>.from(remoteJson))
        : null;

    // 2. Last-write-wins sync with field safety
    if (localProfile != null &&
        local!.dirty &&
        (remoteProfile == null ||
            !localProfile.updatedAt.isBefore(remoteProfile.updatedAt))) {
      try {
        await client.from('user_personalization').upsert({
          'user_id': userId,
          ...localProfile.toDbPayload(),
        });
        await DatabaseService.instance.savePersonalizationState(
          payload: localProfile.toDbPayload(),
          updatedAt: localProfile.updatedAt,
          dirty: false,
        );
        mergedProfile = localProfile;
      } catch (e) {
        debugPrint('[PersonalizationSync] Push failed: $e');
      }
    } else if (remoteProfile != null &&
        (localProfile == null ||
            remoteProfile.updatedAt.isAfter(localProfile.updatedAt))) {
      await DatabaseService.instance.savePersonalizationState(
        payload: remoteProfile.toDbPayload(),
        updatedAt: remoteProfile.updatedAt,
        dirty: false,
      );
      mergedProfile = remoteProfile;
    }

    // 3. Parse existing snapshot or recompute if debounced window passed
    final rawSnap = bundle?['snapshot'];
    if (rawSnap is Map) {
      remoteSnapshot = PersonalizationSnapshot.fromJson(
        Map<String, dynamic>.from(rawSnap),
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final lastMs = prefs.getInt(_lastRecomputeKey) ?? 0;
    final shouldRecompute = forceRecompute ||
        remoteSnapshot == null ||
        (nowMs - lastMs) >= _recomputeDebounceMs;

    if (shouldRecompute) {
      try {
        final recomputed = await client.rpc(
          'recompute_personalization_snapshot',
          params: const {'p_window_days': 28},
        );
        if (recomputed is Map) {
          remoteSnapshot = PersonalizationSnapshot.fromJson(
            Map<String, dynamic>.from(recomputed),
          );
          await prefs.setInt(_lastRecomputeKey, nowMs);
        }
      } catch (e) {
        debugPrint('[PersonalizationSync] Snapshot recompute skipped: $e');
      }
    }

    if (remoteSnapshot != null) {
      await DatabaseService.instance.savePersonalizationSnapshot(
        payload: remoteSnapshot.toJson(),
        computedAt: remoteSnapshot.computedAt,
      );
    }

    return (remoteProfile: mergedProfile, remoteSnapshot: remoteSnapshot);
  }

  static Future<void> logEvent(
    SupabaseClient? client,
    String? userId, {
    required String eventType,
    Map<String, dynamic> payload = const {},
  }) async {
    if (client == null || userId == null || userId.isEmpty) return;
    try {
      await client.from('user_style_events').insert({
        'user_id': userId,
        'event_type': eventType,
        'payload': payload,
      });
    } catch (e) {
      debugPrint('[PersonalizationSync] Event log skipped: $e');
    }
  }
}
