import '../core/mvvm/base_view_model.dart';
import '../data/services/services.dart';

/// MVVM ViewModel for `AiAssistantScreen` custom document persistence.
class AiAssistantViewModel extends BaseViewModel {
  AiAssistantViewModel({LocalDatabaseService? localDb})
      : _localDb = localDb ?? LocalDatabaseService.instance;

  final LocalDatabaseService _localDb;

  Future<String?> loadCustomDocs(String prefKey) async {
    try {
      return await _localDb.getPreference(prefKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCustomDocs(String prefKey, String jsonPayload) async {
    try {
      await _localDb.savePreference(prefKey, jsonPayload);
    } catch (_) {
      // Non-fatal persistence error; keep assistant usable in memory.
    }
  }
}
