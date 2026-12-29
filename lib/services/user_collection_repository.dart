import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/api/pagination.dart';
import '../database/local_database_service.dart';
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

  FirestoreUserCollection({required this.collection, required this.fromFirestore, FirebaseFirestore? firestore})
    : _override = firestore;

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
      return _ref(uid)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((snapshot) {
            final items = snapshot.docs.map((d) => fromFirestore(d.id, d.data())).toList();
            // Pending server timestamps (null) stay pinned to the top.
            items.sort((a, b) {
              if (a.createdAt == null) return b.createdAt == null ? 0 : -1;
              if (b.createdAt == null) return 1;
              return b.createdAt!.compareTo(a.createdAt!);
            });
            return items;
          })
          .transform(
            StreamTransformer<List<T>, List<T>>.fromHandlers(
              handleData: (data, sink) => sink.add(data),
              handleError: (error, stackTrace, sink) => sink.addError(_wrap(error)),
            ),
          );
    } catch (e) {
      return Stream<List<T>>.error(_wrap(e));
    }
  }

  /// Cursor-paginated read avoiding unbounded collection scans.
  Future<PageResult<T>> fetchPage(
    String uid, {
    PageRequest request = const PageRequest(pageSize: 25),
  }) async {
    try {
      var query = _ref(uid)
          .orderBy('createdAt', descending: true)
          .limit(request.pageSize);
      final cursor = request.cursor;
      if (cursor is DocumentSnapshot<Map<String, dynamic>>) {
        query = query.startAfterDocument(cursor);
      }
      final snap = await query.get().timeout(cloudWriteTimeout);
      final items = snap.docs.map((d) => fromFirestore(d.id, d.data())).toList();
      final hasMore = snap.docs.length == request.pageSize;
      return PageResult<T>(
        items: items,
        hasMore: hasMore,
        nextCursor: hasMore ? snap.docs.last : null,
        offset: request.offset,
        pageSize: request.pageSize,
      );
    } catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<String> create(String uid, T item) async {
    try {
      final doc = _ref(uid).doc();
      await settleCloudWrite(
        doc.set({
          ...item.toFirestore(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }),
      );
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
      await settleCloudWrite(
        _ref(uid).doc(item.id).update({...item.toFirestore(), 'updatedAt': FieldValue.serverTimestamp()}),
      );
    } catch (e) {
      throw _wrap(e);
    }
  }

  @override
  Future<void> delete(String uid, String id) async {
    try {
      await settleCloudWrite(_ref(uid).doc(id).delete());
    } catch (e) {
      throw _wrap(e);
    }
  }
}

/// On-device implementation used offline (no Firebase), as the cloud
/// fallback, and in tests. Behaves like Firestore: per-user isolation, newest
/// first, live stream. With a [storageKey] the records are also saved in the
/// local database, so they survive an app restart.
class LocalUserCollection<T extends UserRecord> implements UserCollectionRepository<T> {
  final RecordFactory<T> fromFirestore;
  final String? storageKey;
  final Map<String, List<T>> _store = {};
  final Map<String, StreamController<List<T>>> _controllers = {};
  final Map<String, Future<void>> _loading = {};
  int _counter = 0;

  LocalUserCollection({required this.fromFirestore, this.storageKey, Map<String, List<T>> seed = const {}}) {
    seed.forEach((uid, items) => _store[uid] = List.of(items));
  }

  List<T> _items(String uid) => _store.putIfAbsent(uid, () => []);

  void _emit(String uid) => _controllers[uid]?.add(List.unmodifiable(_items(uid)));

  T _withId(T item, String id, DateTime createdAt) => fromFirestore(id, {
        ...item.toFirestore(),
        'createdAt': Timestamp.fromDate(createdAt),
      });

  String _prefKey(String uid) => 'records:$storageKey:$uid';

  /// Loads saved records once per user. Saved data (even an empty list)
  /// replaces the starter data.
  Future<void> _ensureLoaded(String uid) {
    if (storageKey == null) return Future<void>.value();
    return _loading[uid] ??= () async {
      final raw = await LocalDatabaseService.instance.getPreference(_prefKey(uid));
      if (raw == null) return;
      try {
        final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
        _store[uid] = [
          for (final m in list)
            fromFirestore(m['id'] as String, {
              ...m,
              'createdAt': m['createdAtMs'] is int ? Timestamp.fromMillisecondsSinceEpoch(m['createdAtMs'] as int) : null,
            }),
        ];
        _emit(uid);
      } catch (e) {
        debugPrint('LocalUserCollection: could not read saved $storageKey: $e');
      }
    }();
  }

  Future<void> _persist(String uid) async {
    if (storageKey == null) return;
    final data = [
      for (final item in _items(uid))
        {...item.toFirestore(), 'id': item.id, 'createdAtMs': item.createdAt?.millisecondsSinceEpoch},
    ];
    await LocalDatabaseService.instance.savePreference(_prefKey(uid), jsonEncode(data));
  }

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
    unawaited(_ensureLoaded(uid));
    return Stream<List<T>>.multi((listener) {
      listener.add(List.unmodifiable(_items(uid)));
      final sub = controller.stream.listen(listener.add, onError: listener.addError);
      listener.onCancel = sub.cancel;
    });
  }

  @override
  Future<String> create(String uid, T item) async {
    await _ensureLoaded(uid);
    final id = 'local-${DateTime.now().microsecondsSinceEpoch}-${++_counter}';
    _items(uid).insert(0, _withId(item, id, DateTime.now()));
    _emit(uid);
    await _persist(uid);
    return id;
  }

  @override
  Future<void> update(String uid, T item) async {
    await _ensureLoaded(uid);
    final list = _items(uid);
    final index = list.indexWhere((e) => e.id == item.id);
    if (index < 0) {
      throw const RepositoryException('This record no longer exists.', code: 'not-found');
    }
    list[index] = _withId(item, item.id, list[index].createdAt ?? DateTime.now());
    _emit(uid);
    await _persist(uid);
  }

  @override
  Future<void> delete(String uid, String id) async {
    await _ensureLoaded(uid);
    _items(uid).removeWhere((e) => e.id == id);
    _emit(uid);
    await _persist(uid);
  }
}

/// Uid used for data kept only on this device (no cloud account).
const localUserId = 'local-user';

/// Resolves which uid to use: the signed-in Firebase user, or the local
/// sandbox id when there is no cloud session. Never empty, so every module
/// stays usable.
String activeUserId() {
  final auth = FirebaseAuthService.instance;
  if (auth.isFirebaseReady) {
    final uid = auth.currentUid;
    if (uid != null && uid.isNotEmpty) return uid;
  }
  return localUserId;
}

/// How long a cloud write may wait for the server. Firestore keeps the write
/// in its local cache and syncs it later, so a slow or offline network must
/// not freeze the screen.
const cloudWriteTimeout = Duration(seconds: 8);

/// Waits for a Firestore write, but at most [cloudWriteTimeout]. After that
/// the write stays queued in Firestore's offline cache.
Future<void> settleCloudWrite(Future<void> write) => write.timeout(cloudWriteTimeout, onTimeout: () => write.ignore());

/// Error codes meaning "the cloud will not serve this request right now"
/// (as opposed to a real validation problem such as a duplicate).
const cloudUnavailableCodes = {
  'permission-denied',
  'unavailable',
  'unauthenticated',
  'failed-precondition',
  'not-initialized',
  'deadline-exceeded',
  'resource-exhausted',
  'internal',
  'stream-error',
};

/// Cloud first, device second: reads and writes go to [primary] (Firestore)
/// and switch to [fallback] (on this device) as soon as the cloud refuses or
/// cannot be reached, so the module keeps working. [offlineReason] tells the
/// screen why; [retryCloud] tries the cloud again.
class FallbackUserCollection<T extends UserRecord> implements UserCollectionRepository<T> {
  final UserCollectionRepository<T> primary;
  final LocalUserCollection<T> fallback;
  final ValueNotifier<String?> offlineReason = ValueNotifier<String?>(null);

  FallbackUserCollection({required this.primary, required this.fallback});

  bool get isOffline => offlineReason.value != null;

  /// The account the device switch applies to: signing in to another
  /// account (or out of the device mode) tries the cloud again.
  String? _offlineFor;

  void _goOffline(String uid, String reason) {
    if (_offlineFor != uid) {
      _offlineFor = uid;
      offlineReason.value = reason;
    } else {
      offlineReason.value ??= reason;
    }
  }

  void retryCloud() {
    _offlineFor = null;
    offlineReason.value = null;
  }

  static String _reasonOf(Object error) =>
      error is RepositoryException ? error.message : ClientFirestoreRepository.mapFirestoreError(error);

  bool _useDevice(String uid) {
    if (uid == localUserId) {
      _goOffline(uid, 'You are not signed in to a cloud account.');
      return true;
    }
    if (_offlineFor != null && _offlineFor != uid) retryCloud();
    return isOffline;
  }

  @override
  Stream<List<T>> watch(String uid) {
    if (_useDevice(uid)) return fallback.watch(uid);
    return Stream<List<T>>.multi((listener) {
      StreamSubscription<List<T>>? sub;
      var cancelled = false;
      sub = primary.watch(uid).listen(
        (data) {
          if (!cancelled) listener.add(data);
        },
        onError: (Object e) {
          if (cancelled) return;
          sub?.cancel();
          _goOffline(uid, _reasonOf(e));
          sub = fallback.watch(uid).listen(
            (data) {
              if (!cancelled) listener.add(data);
            },
            onError: (Object err) {
              if (!cancelled) listener.addError(err);
            },
          );
        },
      );
      listener.onCancel = () {
        cancelled = true;
        sub?.cancel();
      };
    });
  }

  Future<R> _write<R>(String uid, Future<R> Function(UserCollectionRepository<T> repo) op) async {
    if (_useDevice(uid)) return op(fallback);
    try {
      return await op(primary);
    } on RepositoryException catch (e) {
      if (!cloudUnavailableCodes.contains(e.code)) rethrow;
      _goOffline(uid, e.message);
      return op(fallback);
    }
  }

  @override
  Future<String> create(String uid, T item) => _write(uid, (r) => r.create(uid, item));

  @override
  Future<void> update(String uid, T item) => _write(uid, (r) => r.update(uid, item));

  @override
  Future<void> delete(String uid, String id) => _write(uid, (r) => r.delete(uid, id));
}

/// Reads a Firestore timestamp-ish value.
DateTime? readTimestamp(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}
