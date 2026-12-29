import '../core/mvvm/base_view_model.dart';
import '../data/repositories/repositories.dart';
import '../domain/models/models.dart';

/// MVVM ViewModel for `ClientFormScreen` (Create & Edit client records).
///
/// Isolates saving state, duplicate/repository error mapping, and persistence
/// commands from the form widget tree.
class ClientFormViewModel extends BaseViewModel {
  ClientFormViewModel({
    ClientRepository? repository,
    required this.userId,
    this.existingClient,
  }) : repository = repository ?? ClientFirestoreRepository.instance;

  final ClientRepository repository;
  final String userId;
  final FirestoreClient? existingClient;

  bool get isEditing => existingClient != null;

  /// Saves (creates or updates) [record] through [repository].
  /// Returns `true` on success and populates [errorMessage] on failure.
  Future<bool> saveClient(FirestoreClient record) async {
    setBusy(true);
    setError(null);
    try {
      if (isEditing) {
        await repository.updateClient(userId, record);
      } else {
        await repository.createClient(userId, record);
      }
      return true;
    } on ClientRepositoryException catch (e) {
      setError(e.message);
      return false;
    } catch (_) {
      setError('Unexpected error while saving. Please try again.');
      return false;
    } finally {
      setBusy(false);
    }
  }
}
