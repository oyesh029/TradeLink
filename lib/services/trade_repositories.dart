import '../models/firestore_records.dart';
import 'firebase_auth_service.dart';
import 'user_collection_repository.dart';

/// Central access point for the per-user collections. Uses Cloud Firestore
/// when Firebase is initialised, otherwise an in-memory store so the app
/// keeps working offline. Tests can swap either repository.
class TradeRepositories {
  TradeRepositories._();

  static UserCollectionRepository<SupplierRecord>? _suppliers;
  static UserCollectionRepository<TaskRecord>? _tasks;

  static bool get _cloud => FirebaseAuthService.instance.isFirebaseReady;

  static UserCollectionRepository<SupplierRecord> get suppliers => _suppliers ??= _cloud
      ? FirestoreUserCollection<SupplierRecord>(
          collection: 'suppliers',
          fromFirestore: SupplierRecord.fromFirestore,
        )
      : LocalUserCollection<SupplierRecord>(fromFirestore: SupplierRecord.fromFirestore);

  static set suppliers(UserCollectionRepository<SupplierRecord> repo) => _suppliers = repo;

  static UserCollectionRepository<TaskRecord> get tasks => _tasks ??= _cloud
      ? FirestoreUserCollection<TaskRecord>(
          collection: 'tasks',
          fromFirestore: TaskRecord.fromFirestore,
        )
      : LocalUserCollection<TaskRecord>(fromFirestore: TaskRecord.fromFirestore);

  static set tasks(UserCollectionRepository<TaskRecord> repo) => _tasks = repo;

  /// Forget cached repositories (e.g. after sign-out or in tests).
  static void reset() {
    _suppliers = null;
    _tasks = null;
  }
}
