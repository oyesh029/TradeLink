import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/firestore_client_model.dart';

/// User-friendly exception surfaced by [ClientRepository] operations.
class ClientRepositoryException implements Exception {
  final String message;
  final String code;

  const ClientRepositoryException(this.message, {this.code = 'unknown'});

  @override
  String toString() => message;
}

/// Abstract contract for Clients & Partners CRUD operations.
/// Keeps UI screens completely decoupled from Cloud Firestore implementation details.
abstract class ClientRepository {
  Stream<List<FirestoreClient>> watchClients(String uid);
  Future<FirestoreClient> createClient(String uid, FirestoreClient client);
  Future<void> updateClient(String uid, FirestoreClient client);
  Future<void> deleteClient(String uid, String clientId);
}

/// Production Cloud Firestore repository storing each user's clients at:
/// `users/{uid}/clients/{clientId}`
///
/// Screens must NEVER import or call `FirebaseFirestore` directly; all reads,
/// duplicate checks, creates, updates, deletes, and error mapping happen here.
class ClientFirestoreRepository implements ClientRepository {
  ClientFirestoreRepository._internal({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  static final ClientFirestoreRepository instance =
      ClientFirestoreRepository._internal();

  /// Constructor for injecting a custom/mock [FirebaseFirestore] in tests.
  factory ClientFirestoreRepository.withInstance(FirebaseFirestore firestore) {
    return ClientFirestoreRepository._internal(firestore: firestore);
  }

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore {
    if (_firestoreOverride != null) return _firestoreOverride;
    if (Firebase.apps.isEmpty) {
      throw const ClientRepositoryException(
        'Cloud Firestore is not initialized. Please check your Firebase configuration.',
        code: 'not-initialized',
      );
    }
    return FirebaseFirestore.instance;
  }

  CollectionReference<Map<String, dynamic>> _clientsRef(String uid) {
    if (uid.trim().isEmpty) {
      throw const ClientRepositoryException(
        'You must be signed in to access your clients.',
        code: 'unauthenticated',
      );
    }
    return _firestore.collection('users').doc(uid).collection('clients');
  }

  /// Real-time stream of the signed-in user's clients, ordered newest first.
  @override
  Stream<List<FirestoreClient>> watchClients(String uid) {
    if (uid.trim().isEmpty) {
      return Stream<List<FirestoreClient>>.error(
        const ClientRepositoryException(
          'Please sign in with your Firebase account to view your clients.',
          code: 'unauthenticated',
        ),
      );
    }

    try {
      return _clientsRef(uid)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((snapshot) {
        final records = snapshot.docs
            .map((doc) => FirestoreClient.fromFirestore(doc))
            .toList();

        // Keep freshly created documents (whose serverTimestamp is pending
        // locally and temporarily null) pinned at the very top (newest first).
        records.sort((a, b) {
          if (a.createdAt == null && b.createdAt == null) return 0;
          if (a.createdAt == null) return -1;
          if (b.createdAt == null) return 1;
          return b.createdAt!.compareTo(a.createdAt!);
        });
        return records;
      }).transform(
        StreamTransformer<List<FirestoreClient>, List<FirestoreClient>>.fromHandlers(
          handleData: (data, sink) => sink.add(data),
          handleError: (error, stackTrace, sink) {
            sink.addError(
              ClientRepositoryException(
                mapFirestoreError(error),
                code: error is FirebaseException ? error.code : 'stream-error',
              ),
            );
          },
        ),
      );
    } catch (e) {
      return Stream<List<FirestoreClient>>.error(
        ClientRepositoryException(mapFirestoreError(e)),
      );
    }
  }

  /// Checks whether another document in `users/{uid}/clients` already uses
  /// the same company name (case-insensitive) or phone number (digits-only).
  Future<void> _ensureNoDuplicate({
    required String uid,
    required FirestoreClient client,
    String? excludeClientId,
  }) async {
    final collection = _clientsRef(uid);

    final sameNameSnap = await collection
        .where('companyNameLower', isEqualTo: client.companyNameLower)
        .get();
    final hasDuplicateName = sameNameSnap.docs.any(
      (doc) => excludeClientId == null || doc.id != excludeClientId,
    );
    if (hasDuplicateName) {
      throw const ClientRepositoryException(
        'A client with this company name already exists. Duplicate company names are not allowed.',
        code: 'duplicate-company',
      );
    }

    final samePhoneSnap = await collection
        .where('phoneNormalized', isEqualTo: client.phoneNormalized)
        .get();
    final hasDuplicatePhone = samePhoneSnap.docs.any(
      (doc) => excludeClientId == null || doc.id != excludeClientId,
    );
    if (hasDuplicatePhone) {
      throw const ClientRepositoryException(
        'A client with this phone number already exists. Duplicate phone numbers are not allowed.',
        code: 'duplicate-phone',
      );
    }
  }

  /// Creates a new client under `users/{uid}/clients` with server timestamps.
  @override
  Future<FirestoreClient> createClient(
    String uid,
    FirestoreClient client,
  ) async {
    try {
      await _ensureNoDuplicate(uid: uid, client: client);
      final docRef = await _clientsRef(uid).add(
        client.toMap(isCreate: true, useServerTimestamps: true),
      );
      return client.copyWith(
        id: docRef.id,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    } on ClientRepositoryException {
      rethrow;
    } catch (e) {
      throw ClientRepositoryException(
        mapFirestoreError(e),
        code: e is FirebaseException ? e.code : 'create-failed',
      );
    }
  }

  /// Updates ONLY the specified document under `users/{uid}/clients/{id}`
  /// and refreshes `updatedAt` with a server timestamp.
  @override
  Future<void> updateClient(String uid, FirestoreClient client) async {
    if (client.id.trim().isEmpty) {
      throw const ClientRepositoryException(
        'Cannot update a client without a valid document ID.',
        code: 'invalid-id',
      );
    }

    try {
      await _ensureNoDuplicate(
        uid: uid,
        client: client,
        excludeClientId: client.id,
      );
      await _clientsRef(uid).doc(client.id).update(client.toUpdateMap());
    } on ClientRepositoryException {
      rethrow;
    } catch (e) {
      throw ClientRepositoryException(
        mapFirestoreError(e),
        code: e is FirebaseException ? e.code : 'update-failed',
      );
    }
  }

  /// Deletes the specified document under `users/{uid}/clients/{clientId}`.
  @override
  Future<void> deleteClient(String uid, String clientId) async {
    if (clientId.trim().isEmpty) {
      throw const ClientRepositoryException(
        'Cannot delete a client without a valid document ID.',
        code: 'invalid-id',
      );
    }

    try {
      await _clientsRef(uid).doc(clientId).delete();
    } on ClientRepositoryException {
      rethrow;
    } catch (e) {
      throw ClientRepositoryException(
        mapFirestoreError(e),
        code: e is FirebaseException ? e.code : 'delete-failed',
      );
    }
  }

  /// Maps Firestore and network exceptions to clear, user-friendly messages.
  static String mapFirestoreError(Object error) {
    if (error is ClientRepositoryException) return error.message;

    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Permission denied. You can only access your own records. Please make sure you are signed in and Firestore Security Rules are published.';
        case 'unavailable':
          return 'No internet connection or Firestore is temporarily unreachable. Please check your connection and try again.';
        case 'unauthenticated':
          return 'Your session has expired. Please sign in again to continue.';
        case 'not-found':
          return 'This client record no longer exists. It may have been deleted.';
        case 'deadline-exceeded':
          return 'The request timed out. Please check your internet connection and try again.';
        case 'failed-precondition':
          return 'Cloud Firestore is not enabled yet in your Firebase project, or an index is required.';
        case 'resource-exhausted':
          return 'Too many requests to Cloud Firestore. Please wait a moment and try again.';
        case 'aborted':
          return 'Operation was interrupted by a concurrent update. Please try again.';
        default:
          return error.message ?? 'A Cloud Firestore error occurred. Please try again.';
      }
    }

    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('network') ||
        text.contains('offline') ||
        text.contains('failed host lookup')) {
      return 'No internet connection. Please check your network and try again.';
    }

    return 'Something went wrong while communicating with Cloud Firestore. Please try again.';
  }
}
