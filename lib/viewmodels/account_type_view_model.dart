import '../core/mvvm/base_view_model.dart';
import '../data/services/services.dart';
import '../domain/models/models.dart';

/// MVVM ViewModel for `AccountTypeScreen`.
///
/// Manages role selection and persistence of the last chosen role without
/// letting the screen touch [LocalDatabaseService] directly.
class AccountTypeViewModel extends BaseViewModel {
  AccountTypeViewModel({LocalDatabaseService? localDb})
      : _localDb = localDb ?? LocalDatabaseService.instance;

  final LocalDatabaseService _localDb;

  Future<UserRole?> loadLastSelectedRole() async {
    try {
      return await _localDb.getLastSelectedRole();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSelectedRole(UserRole role) async {
    try {
      await _localDb.saveLastSelectedRole(role);
    } catch (_) {
      // Non-fatal preference persistence error.
    }
  }
}
