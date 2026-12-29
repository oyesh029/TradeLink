import '../core/api/pagination.dart';
import '../core/mvvm/base_view_model.dart';
import '../data/services/services.dart';
import '../domain/models/models.dart';

/// Snapshot returned by [StorageInspectorViewModel.loadSnapshot].
class StorageInspectorSnapshot {
  const StorageInspectorSnapshot({
    required this.users,
    required this.clients,
    required this.documents,
    required this.loginLogs,
  });

  final List<Map<String, dynamic>> users;
  final List<ClientModel> clients;
  final List<TradeDocumentModel> documents;
  final List<Map<String, dynamic>> loginLogs;
}

/// MVVM ViewModel for `StorageInspectorScreen`.
class StorageInspectorViewModel extends BaseViewModel {
  StorageInspectorViewModel({LocalDatabaseService? localDb})
      : _localDb = localDb ?? LocalDatabaseService.instance;

  final LocalDatabaseService _localDb;

  Future<StorageInspectorSnapshot?> loadSnapshot() async {
    setBusy(true);
    setError(null);
    try {
      final results = await Future.wait([
        _localDb.getAllUsers(),
        _localDb.getAllClients(),
        _localDb.getAllDocuments(),
        _localDb.getLoginLogsPage(const PageRequest(pageSize: 15)),
      ]);
      final logPage = results[3] as PageResult<Map<String, dynamic>>;
      return StorageInspectorSnapshot(
        users: results[0] as List<Map<String, dynamic>>,
        clients: results[1] as List<ClientModel>,
        documents: results[2] as List<TradeDocumentModel>,
        loginLogs: logPage.items,
      );
    } catch (_) {
      setError('Unable to load storage diagnostics.');
      return null;
    } finally {
      setBusy(false);
    }
  }
}
