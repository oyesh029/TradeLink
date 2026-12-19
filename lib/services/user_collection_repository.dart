import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import 'client_firestore_repository.dart';
import 'firebase_auth_service.dart';

/// A record that can live in a per-user collection.
abstract class UserRecord {
  /// Firestore document id ('' until created).
  String get id;

  /// Server creation time (null while a write is pending).
  DateTime? get createdAt;

  /// Field map written to Firestore (timestamps are added by the repository).
  Map<String, dynamic> toFirestore();
}

/// User-friendly error surfaced by every [UserCollectionRepository].
class RepositoryException implements Exception {
  final String message;
  final String code;

  const RepositoryException(this.message, {this.code = 'unknown'});

  @override
  String toString() => message;
}

/// CRUD contract for one owner-scoped collection: `users/{uid}/{collection}`.
/// Screens depend on this interface only, never on Firestore directly.
abstract class UserCollectionRepository<T extends UserRecord> {
  Stream<List<T>> watch(String uid);
  Future<String> create(String uid, T item);
  Future<void> update(String uid, T item);
  Future<void> delete(String uid, String id);
}

typedef RecordFactory<T> = T Function(String id, Map<String, dynamic> data);

/// Cloud Firestore implementation (newest first, server timestamps).
class FirestoreUserCollection<T extends UserRecord> implements UserCollectionRepository<T> {
  final String collection;
  final RecordFactory<T> fromFirestore;
  final FirebaseFirestore? _override;

  FirestoreUserCollection({
    required this.collection,
    required this.fromFirestore,
    FirebaseFirestore? firestore,
  }) : _override = firestore;

  FirebaseFirestore get _db {
    if (_override != null) return _override;
    if (Firebase.apps.isEmpty) {
      throw const RepositoryException(
        'Cloud Firestore is not initialized. Please check your Firebase configuration.',
        code: 'not-initialized',
      );
    }
    return FirebaseFirestore.instance;
  }

  CollectionReference<Map<String, dynamic>> _ref(String uid) {
    if (uid.trim().isEmpty) {
      throw const RepositoryException('Please sign in to continue.', code: 'unauthenticated');
    }
    return _db.collection('users').doc(uid).collection(collection);
  }

  static RepositoryException _wrap(Object error) => error is RepositoryException
      ? error
      : RepositoryException(
          ClientFirestoreRepository.mapFirestoreError(error),
          code: error is FirebaseException ? error.code : 'unknown',
        );

  @override
  Stream<List<T>> watch(String uid) {
    try {
      return _ref(uid).orderBy('createdAt', descending: true).snapshots().map((snapshot) {
        final items = snapshot.docs.map((d) => fromFirestore(d.id, d.data())).toList();
        // Pending server timestamps (null) stay pinned to the top.
        items.sort((a, b) {
          if (a.createdAt == null) return b.createdAt == null ? 0 : -1;
          if (b.createdAt == null) return 1;
          return b.createdAt!.compareTo(a.createdAt!);
        });
        return items;
      }).handleError((Object e) => throw _wrap(e));
    } catch (e) {
      return Stream<List<T>>.error(_wrap(e));
    }
  }

  @override
  Future<String> create(String uid, T item) async {
    try {
      final doc = await _ref(uid).add({
        ...item.toFirestore(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return doc.id;
    } catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<void> update(String uid, T item) async {
    if (item.id.isEmpty) {
      throw const RepositoryException('This record has not been saved yet.', code: 'not-found');
    }
    try {
      await _ref(uid).doc(item.id).update({
        ...item.toFirestore(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<void> delete(String uid, String id) async {
    try {
      await _ref(uid).doc(id).delete();
    } catch (e) {
      throw _wrap(e);
    }
  }
}

/// In-memory implementation used offline (no Firebase) and in tests.
/// Behaves like Firestore: per-user isolation, newest first, live stream.
class LocalUserCollection<T extends UserRecord> implements UserCollectionRepository<T> {
  final RecordFactory<T> fromFirestore;
  final Map<String, List<T>> _store = {};
  final Map<String, StreamController<List<T>>> _controllers = {};
  int _counter = 0;

  LocalUserCollection({required this.fromFirestore, Map<String, List<T>> seed = const {}}) {
    seed.forEach((uid, items) => _store[uid] = List.of(items));
  }

  List<T> _items(String uid) => _store.putIfAbsent(uid, () => []);

  void _emit(String uid) => _controllers[uid]?.add(List.unmodifiable(_items(uid)));

  T _withId(T item, String id, DateTime createdAt) => fromFirestore(id, {
        ...item.toFirestore(),
        'createdAt': Timestamp.fromDate(createdAt),
      });

  /// Fills an empty local collection with starter data (offline mode only).
  void seedIfEmpty(String uid, Iterable<T> items) {
    final list = _items(uid);
    if (list.isNotEmpty) return;
    final now = DateTime.now();
    var i = 0;
    for (final item in items) {
      list.add(_withId(item, 'seed-${i++}', now.subtract(Duration(minutes: i))));
    }
  }

  @override
  Stream<List<T>> watch(String uid) {
    final controller = _controllers.putIfAbsent(uid, () => StreamController<List<T>>.broadcast());
    return Stream<List<T>>.multi((listener) {
      listener.add(List.unmodifiable(_items(uid)));
      final sub = controller.stream.listen(listener.add, onError: listener.addError);
      listener.onCancel = sub.cancel;
    });
  }

  @override
  Future<String> create(String uid, T item) async {
    final id = 'local-${++_counter}';
    _items(uid).insert(0, _withId(item, id, DateTime.now()));
    _emit(uid);
    return id;
  }

  @override
  Future<void> update(String uid, T item) async {
    final list = _items(uid);
    final index = list.indexWhere((e) => e.id == item.id);
    if (index < 0) {
      throw const RepositoryException('This record no longer exists.', code: 'not-found');
    }
    list[index] = _withId(item, item.id, list[index].createdAt ?? DateTime.now());
    _emit(uid);
  }

  @override
  Future<void> delete(String uid, String id) async {
    _items(uid).removeWhere((e) => e.id == id);
    _emit(uid);
  }
}

/// Resolves which uid to use: the signed-in Firebase user, or a local
/// sandbox id when running offline.
String activeUserId() {
  final auth = FirebaseAuthService.instance;
  if (auth.isFirebaseReady) return auth.currentUid ?? '';
  return 'local-user';
}

/// Reads a Firestore timestamp-ish value.
DateTime? readTimestamp(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}
