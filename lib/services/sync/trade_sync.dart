import '../../models/trade_codecs.dart';

/// Destination for every change made to the in-memory [TradeState].
///
/// Implementations: [FirestoreTradeSync] (live per-user cloud workspace),
/// the Supabase audit trail, and [MemorySyncSink] for tests. Calls are
/// fire-and-forget from the UI's point of view: the local state is updated
/// first, so the app stays responsive offline and the backend catches up.
abstract class TradeSyncSink {
  /// Creates or merges a record. [sortKey] is only sent when a record is
  /// created, so later updates keep the record's position in its list.
  Future<void> upsert(String collection, String id, Json data, {int? sortKey});

  Future<void> remove(String collection, String id);

  /// Persists scalar workspace settings (escrow, payment method, ...).
  Future<void> saveWorkspace(Json data);
}

/// Fans one change out to several backends (e.g. Firestore + Supabase audit).
class CompositeSyncSink implements TradeSyncSink {
  final List<TradeSyncSink> sinks;
  CompositeSyncSink(this.sinks);

  @override
  Future<void> upsert(String collection, String id, Json data, {int? sortKey}) async {
    await Future.wait(sinks.map((s) => s.upsert(collection, id, data, sortKey: sortKey)));
  }

  @override
  Future<void> remove(String collection, String id) async {
    await Future.wait(sinks.map((s) => s.remove(collection, id)));
  }

  @override
  Future<void> saveWorkspace(Json data) async {
    await Future.wait(sinks.map((s) => s.saveWorkspace(data)));
  }
}

/// In-memory sink used by tests and as a reference implementation.
class MemorySyncSink implements TradeSyncSink {
  final Map<String, Map<String, Json>> collections = {};
  Json workspace = {};
  final List<String> log = [];

  @override
  Future<void> upsert(String collection, String id, Json data, {int? sortKey}) async {
    final bucket = collections.putIfAbsent(collection, () => {});
    final merged = {...?bucket[id], ...data};
    if (sortKey != null) merged['sortKey'] = sortKey;
    bucket[id] = merged;
    log.add('upsert $collection/$id');
  }

  @override
  Future<void> remove(String collection, String id) async {
    collections[collection]?.remove(id);
    log.add('remove $collection/$id');
  }

  @override
  Future<void> saveWorkspace(Json data) async {
    workspace = {...workspace, ...data};
    log.add('workspace');
  }
}
