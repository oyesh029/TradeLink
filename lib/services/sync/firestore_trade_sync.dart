import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../models/trade_codecs.dart';
import '../../state/trade_state.dart';
import 'trade_sync.dart';

/// Live, per-user cloud workspace on Cloud Firestore.
///
/// Every trade module (RFQs, quotations, negotiation chat, orders, shipments,
/// documents, ledger, invoices, alerts, disputes, sanctions screenings, LCs,
/// inspections) is stored as documents under `users/{uid}/{collection}` and
/// streamed back in real time, so a change on one device shows up on every
/// device signed in to the same account. Firestore's offline cache keeps the
/// app usable without a connection and syncs once it returns.
class FirestoreTradeSync implements TradeSyncSink {
  final FirebaseFirestore db;
  final String uid;
  final List<StreamSubscription<dynamic>> _subs = [];

  FirestoreTradeSync({required this.db, required this.uid});

  DocumentReference<Map<String, dynamic>> get _user => db.collection('users').doc(uid);

  /// Starts streaming every collection into [state].
  void start(TradeState state) {
    for (final name in TradeCollections.all) {
      _subs.add(_user.collection(name).snapshots().listen(
        (snap) {
          // Local echoes are already reflected in state; wait for the server.
          if (snap.metadata.hasPendingWrites) return;
          state.applyRemote(name, {for (final d in snap.docs) d.id: d.data()});
        },
        onError: (Object e) => debugPrint('TradeLink: stream $name failed: $e'),
      ));
    }
    _subs.add(_user
        .collection(TradeCollections.workspace)
        .doc(TradeCollections.workspaceStateDoc)
        .snapshots()
        .listen(
      (doc) {
        if (doc.exists && !doc.metadata.hasPendingWrites) state.applyWorkspace(doc.data()!);
      },
      onError: (Object e) => debugPrint('TradeLink: workspace stream failed: $e'),
    ));
  }

  Future<void> stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
  }

  Map<String, dynamic> _stamp(Json data) => {
        ...data,
        'ownerUid': uid,
        'syncedAt': FieldValue.serverTimestamp(),
      };

  @override
  Future<void> upsert(String collection, String id, Json data, {int? sortKey}) {
    return _user.collection(collection).doc(id).set(
          _stamp({...data, 'sortKey': ?sortKey}),
          SetOptions(merge: true),
        );
  }

  @override
  Future<void> remove(String collection, String id) => _user.collection(collection).doc(id).delete();

  @override
  Future<void> saveWorkspace(Json data) => _user
      .collection(TradeCollections.workspace)
      .doc(TradeCollections.workspaceStateDoc)
      .set(_stamp(data), SetOptions(merge: true));

  /// Writes a complete sample workspace (used for onboarding and demos).
  Future<void> seed(Map<String, Map<String, Json>> collections, Json workspace) async {
    final writes = <(DocumentReference<Map<String, dynamic>>, Json)>[
      for (final c in collections.entries)
        for (final d in c.value.entries) (_user.collection(c.key).doc(d.key), _stamp(d.value)),
      (
        _user.collection(TradeCollections.workspace).doc(TradeCollections.workspaceStateDoc),
        _stamp(workspace),
      ),
    ];
    await _commitInChunks(writes.map((w) => (WriteBatch b) => b.set(w.$1, w.$2)).toList());
  }

  /// Deletes every workspace document of this user.
  Future<void> clearWorkspace({List<String> extraCollections = const []}) async {
    final ops = <void Function(WriteBatch)>[];
    for (final name in [...TradeCollections.all, TradeCollections.workspace, ...extraCollections]) {
      final snap = await _user.collection(name).get();
      for (final d in snap.docs) {
        ops.add((b) => b.delete(d.reference));
      }
    }
    await _commitInChunks(ops);
  }

  /// Firestore batches hold at most 500 operations.
  Future<void> _commitInChunks(List<void Function(WriteBatch)> ops) async {
    for (var i = 0; i < ops.length; i += 450) {
      final batch = db.batch();
      for (final op in ops.skip(i).take(450)) {
        op(batch);
      }
      await batch.commit();
    }
  }

  /// Removes the user's profile document (after [clearWorkspace]).
  Future<void> deleteProfile() => _user.delete();
}
