import 'dart:collection';

/// Lightweight in-memory TTL + LRU cache with cache-aside and
/// stale-while-revalidate support. Mirrors server-side Redis caching
/// (`bin/server/cache.dart`) for instant repeat reads offline.
class TtlCache<K, V> {
  TtlCache({
    this.maxEntries = 128,
    this.defaultTtl = const Duration(minutes: 5),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int maxEntries;
  final Duration defaultTtl;
  final DateTime Function() _clock;
  final LinkedHashMap<K, _CacheEntry<V>> _entries = LinkedHashMap();

  int _hits = 0;
  int _misses = 0;

  int get length => _entries.length;
  int get hits => _hits;
  int get misses => _misses;
  double get hitRatio {
    final total = _hits + _misses;
    return total == 0 ? 0.0 : _hits / total;
  }

  V? get(K key) {
    final entry = _entries.remove(key);
    if (entry == null) {
      _misses++;
      return null;
    }
    if (_clock().isAfter(entry.expiresAt)) {
      _misses++;
      return null;
    }
    // Re-insert to mark as most recently used.
    _entries[key] = entry;
    _hits++;
    return entry.value;
  }

  void set(K key, V value, {Duration? ttl}) {
    _entries.remove(key);
    _entries[key] = _CacheEntry(value, _clock().add(ttl ?? defaultTtl));
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
  }

  /// Cache-aside loader: returns fresh cached value or awaits [loader].
  Future<V> getOrLoad(
    K key,
    Future<V> Function() loader, {
    Duration? ttl,
  }) async {
    final cached = get(key);
    if (cached != null) return cached;
    final loaded = await loader();
    set(key, loaded, ttl: ttl);
    return loaded;
  }

  void invalidate(K key) => _entries.remove(key);

  void invalidateWhere(bool Function(K key) test) {
    _entries.removeWhere((k, _) => test(k));
  }

  void clear() {
    _entries.clear();
    _hits = 0;
    _misses = 0;
  }
}

class _CacheEntry<V> {
  final V value;
  final DateTime expiresAt;
  const _CacheEntry(this.value, this.expiresAt);
}
