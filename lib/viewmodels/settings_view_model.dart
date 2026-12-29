import '../core/mvvm/base_view_model.dart';
import '../core/security/security_service.dart';
import '../core/security/session_manager.dart';
import '../data/services/services.dart';
import '../utils/client_validators.dart';

/// MVVM ViewModel for `SettingsProfileScreen`.
///
/// Owns biometric preference loading/toggling, validated credential rotation
/// (syncing Firebase Auth when signed in), and clean sign-out lifecycle.
class SettingsViewModel extends BaseViewModel {
  SettingsViewModel({
    FirebaseAuthService? authService,
    LocalDatabaseService? localDb,
    BiometricAuthService? biometricService,
    SessionManager? sessionManager,
  })  : _authService = authService ?? FirebaseAuthService.instance,
        _localDb = localDb ?? LocalDatabaseService.instance,
        _biometricService = biometricService ?? BiometricAuthService.instance,
        _sessionManager = sessionManager ?? SessionManager.instance;

  final FirebaseAuthService _authService;
  final LocalDatabaseService _localDb;
  final BiometricAuthService _biometricService;
  final SessionManager _sessionManager;

  Future<bool> getBiometricPreference(String email) =>
      _localDb.getBiometricPreference(email);

  Future<BiometricAuthResult> enrollBiometrics(String email) =>
      _biometricService.enrollBiometricsForUser(email);

  Future<void> disableBiometrics(String email) =>
      _biometricService.setBiometricEnabledForUser(email, false);

  /// Validates updated credentials and pushes the new password to Firebase Auth
  /// if a cloud session is active. Returns `null` on success or an error string.
  Future<String?> validateAndSyncPasswordUpdate({
    required String newPhone,
    required String newEmail,
    required String newPassword,
  }) async {
    final phoneErr =
        newPhone.length < 7 ? 'Enter a valid phone number.' : null;
    final emailErr = ClientValidators.validateEmail(newEmail);
    final passErr = SecurityService.checkStrongPassword(newPassword);
    final err = phoneErr ?? emailErr ?? passErr;
    if (err != null) {
      setError(err);
      return err;
    }

    setBusy(true);
    setError(null);
    try {
      if (_authService.isFirebaseReady && _authService.currentUser != null) {
        await _authService.updateCurrentUserPassword(newPassword);
      }
      return null;
    } on AuthServiceException catch (e) {
      setError(e.message);
      return e.message;
    } finally {
      setBusy(false);
    }
  }

  Future<void> signOut() async {
    setBusy(true);
    try {
      await _authService.signOut();
      _sessionManager.endSession();
    } finally {
      setBusy(false);
    }
  }
}
