import 'package:flutter/foundation.dart';

/// Local debug counters only. No identifiers, content or network telemetry.
class BackendMetrics {
  static final Map<String, int> _values = {};
  static Map<String, int> get snapshot => Map.unmodifiable(_values);
  static void add(String name, [int value = 1]) {
    if (kDebugMode) {
      _values.update(name, (old) => old + value, ifAbsent: () => value);
    }
  }

  static void reset() => _values.clear();
}
