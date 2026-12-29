import '../core/mvvm/base_view_model.dart';
import '../core/mvvm/optimistic_mutation.dart';
import '../core/performance/debouncer.dart';
import '../data/repositories/repositories.dart';
import '../data/services/services.dart';
import '../domain/models/models.dart';
import '../state/trade_state.dart';

/// MVVM ViewModel for Module 05 (`ClientManagementScreen`).
///
/// Owns debounced search/filter state, optimistic deletes with rollback,
/// real-time client stream selection, cloud retry, and delete commands.
class ClientListViewModel extends BaseViewModel {
  ClientListViewModel({
    required this.repository,
    required this.userId,
    Duration searchDebounce = const Duration(milliseconds: 220),
  }) : _searchDebouncer = Debouncer(delay: searchDebounce);

  /// Builds the default cloud-with-local-fallback repository for a screen
  /// so Views never import Firebase or Firestore repositories directly.
  static ClientRepository createDefaultRepository(TradeState state) {
    final local = LocalClientRepository(state);
    if (!FirebaseAuthService.instance.isFirebaseReady) return local;
    return FallbackClientRepository(
      primary: ClientFirestoreRepository.instance,
      fallback: local,
    );
  }

  /// Maps repository/cloud errors into user-friendly strings for the View.
  static String mapRepositoryError(Object error) =>
      ClientFirestoreRepository.mapFirestoreError(error);

  final ClientRepository repository;
  final String userId;
  final Debouncer _searchDebouncer;

  String _roleFilter = 'All';
  String _statusFilter = 'All';
  String _searchQuery = '';
  int _streamRevision = 0;
  final Set<String> _pendingDeletedIds = {};

  String get roleFilter => _roleFilter;
  String get statusFilter => _statusFilter;
  String get searchQuery => _searchQuery;
  int get streamRevision => _streamRevision;
  Set<String> get pendingDeletedIds => Set.unmodifiable(_pendingDeletedIds);

  FallbackClientRepository? get fallbackRepository =>
      repository is FallbackClientRepository
          ? repository as FallbackClientRepository
          : null;

  Stream<List<FirestoreClient>> watchClients() =>
      repository.watchClients(userId);

  void setRoleFilter(String value) {
    if (_roleFilter == value) return;
    _roleFilter = value;
    notifySafely();
  }

  void setStatusFilter(String value) {
    if (_statusFilter == value) return;
    _statusFilter = value;
    notifySafely();
  }

  void setSearchQuery(String value) {
    if (_searchQuery == value) return;
    _searchDebouncer.cancel();
    _searchQuery = value;
    notifySafely();
  }

  /// Debounced search input handler to avoid rebuilding/filtering per keystroke.
  void setSearchQueryDebounced(String value) {
    if (value.isEmpty) {
      setSearchQuery('');
      return;
    }
    _searchDebouncer.run(() => setSearchQuery(value));
  }

  void clearFilters() {
    _searchDebouncer.cancel();
    _searchQuery = '';
    _roleFilter = 'All';
    _statusFilter = 'All';
    notifySafely();
  }

  @override
  void dispose() {
    _searchDebouncer.dispose();
    super.dispose();
  }

  void retryCloud() {
    fallbackRepository?.retryCloud();
    _streamRevision++;
    clearError();
    notifySafely();
  }

  List<FirestoreClient> applyFilters(List<FirestoreClient> allClients) {
    final q = _searchQuery.trim().toLowerCase();
    return allClients.where((client) {
      if (_pendingDeletedIds.contains(client.id)) return false;
      final matchesSearch = q.isEmpty ||
          client.companyName.toLowerCase().contains(q) ||
          client.contactPerson.toLowerCase().contains(q) ||
          client.country.toLowerCase().contains(q) ||
          client.email.toLowerCase().contains(q) ||
          client.phone.toLowerCase().contains(q);
      if (!matchesSearch) return false;

      if (_roleFilter == 'Importers' && client.role != ClientRole.importer) {
        return false;
      }
      if (_roleFilter == 'Exporters' && client.role != ClientRole.exporter) {
        return false;
      }
      if (_roleFilter == 'Verified' && !client.isVerified) {
        return false;
      }

      if (_statusFilter != 'All' && client.status.label != _statusFilter) {
        return false;
      }
      return true;
    }).toList();
  }

  /// Optimistically hides [clientId] immediately, then deletes via [repository].
  /// Automatically rolls back visibility if the remote call fails.
  /// Returns `null` on success, or a user-friendly error message on failure.
  Future<String?> deleteClient(String clientId) async {
    clearError();
    final outcome = await runOptimisticMutation<void>(
      applyLocal: () {
        _pendingDeletedIds.add(clientId);
        notifySafely();
      },
      remoteCall: () => repository.deleteClient(userId, clientId),
      rollbackLocal: () {
        _pendingDeletedIds.remove(clientId);
        notifySafely();
      },
    );

    if (outcome.succeeded) {
      _pendingDeletedIds.remove(clientId);
      notifySafely();
      return null;
    }

    final error = outcome.error;
    final msg = error is ClientRepositoryException
        ? error.message
        : 'Unable to delete record. Changes were restored.';
    setError(msg);
    return msg;
  }
}
