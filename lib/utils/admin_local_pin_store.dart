import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores admin-pinned item IDs locally per list scope without syncing.
class AdminLocalPinStore extends ChangeNotifier {
  AdminLocalPinStore._();

  static final AdminLocalPinStore instance = AdminLocalPinStore._();

  static const String _storageKey = 'admin_local_pins_v1';

  final Map<String, List<String>> _pinsByScope = {};
  bool _loaded = false;
  Future<void>? _loadingFuture;

  bool get isLoaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    _pinsByScope.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final scope = entry.key.toString().trim();
            if (scope.isEmpty) continue;
            final value = entry.value;
            if (value is List) {
              final seen = <String>{};
              final ids = <String>[];
              for (final item in value) {
                final id = item?.toString().trim() ?? '';
                if (id.isNotEmpty && seen.add(id)) {
                  ids.add(id);
                }
              }
              if (ids.isNotEmpty) {
                _pinsByScope[scope] = ids;
              }
            }
          }
        }
      } catch (_) {
        // Ignore malformed local preference payloads.
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loadingFuture ??= load().whenComplete(() {
      _loadingFuture = null;
    });
  }

  bool isPinned(String scope, Object id) {
    final normalized = id.toString().trim();
    if (normalized.isEmpty) return false;
    final list = _pinsByScope[scope];
    return list != null && list.contains(normalized);
  }

  List<String> pinnedIds(String scope) {
    final list = _pinsByScope[scope];
    if (list == null || list.isEmpty) return const [];
    return List<String>.unmodifiable(list);
  }

  int pinnedCount(String scope) => _pinsByScope[scope]?.length ?? 0;

  Future<void> togglePin(String scope, Object id) {
    final normalized = id.toString().trim();
    if (normalized.isEmpty) return Future<void>.value();
    return setPinned(scope, normalized, !isPinned(scope, normalized));
  }

  Future<void> setPinned(String scope, Object id, bool pinned) async {
    final normalized = id.toString().trim();
    if (normalized.isEmpty) return;

    final list = _pinsByScope.putIfAbsent(scope, () => <String>[]);
    final exists = list.contains(normalized);
    if (pinned) {
      if (exists) return;
      list.insert(0, normalized);
    } else {
      if (!exists) return;
      list.remove(normalized);
      if (list.isEmpty) {
        _pinsByScope.remove(scope);
      }
    }
    _loaded = true;
    notifyListeners();
    await _persist();
  }

  Future<void> clearScope(String scope) async {
    if (!_pinsByScope.containsKey(scope)) return;
    _pinsByScope.remove(scope);
    notifyListeners();
    await _persist();
  }

  /// Returns [items] with locally pinned items ordered first (by pin order),
  /// followed by unpinned items in their original order.
  List<T> sortWithPinned<T>(
    String scope,
    Iterable<T> items,
    Object Function(T item) idOf,
  ) {
    final list = items is List<T> ? items : items.toList();
    final pins = _pinsByScope[scope];
    if (pins == null || pins.isEmpty || list.length <= 1) {
      return List<T>.from(list);
    }

    final pinRank = <String, int>{};
    for (var i = 0; i < pins.length; i++) {
      pinRank[pins[i]] = i;
    }

    final pinnedItems = <(int, int, T)>[];
    final unpinnedItems = <T>[];
    for (var i = 0; i < list.length; i++) {
      final item = list[i];
      final rank = pinRank[idOf(item).toString().trim()];
      if (rank != null) {
        pinnedItems.add((rank, i, item));
      } else {
        unpinnedItems.add(item);
      }
    }
    if (pinnedItems.isEmpty) {
      return List<T>.from(list);
    }
    pinnedItems.sort((a, b) {
      final cmp = a.$1.compareTo(b.$1);
      return cmp != 0 ? cmp : a.$2.compareTo(b.$2);
    });
    return <T>[...pinnedItems.map((entry) => entry.$3), ...unpinnedItems];
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    if (_pinsByScope.isEmpty) {
      await prefs.remove(_storageKey);
    } else {
      await prefs.setString(_storageKey, jsonEncode(_pinsByScope));
    }
  }

  @visibleForTesting
  void resetForTesting() {
    _pinsByScope.clear();
    _loaded = false;
    _loadingFuture = null;
    notifyListeners();
  }
}
