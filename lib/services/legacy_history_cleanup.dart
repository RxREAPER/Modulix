/// The retired Daily Tasks history through this date was removed at the user's
/// request. Current Tasks Hub data, focus logs and curriculum progress are
/// separate and must never be filtered by this rule.
class LegacyHistoryCleanup {
  const LegacyHistoryCleanup._();

  static const cutoff = '2026-12-05';
  static final _dateKey = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static Map<String, T> keepAfterCutoff<T>(Map<String, T> history) => {
        for (final entry in history.entries)
          if (_dateKey.hasMatch(entry.key) && entry.key.compareTo(cutoff) > 0)
            entry.key: entry.value,
      };
}
