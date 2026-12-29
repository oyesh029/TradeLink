import '../core/mvvm/base_view_model.dart';
import '../core/security/session_manager.dart';
import '../data/services/services.dart';
import '../domain/models/models.dart';

/// Outcome returned by [RegistrationViewModel.register].
class RegistrationResult {
  const RegistrationResult({
    required this.success,
    this.profile,
    this.errorMessage,
  });

  final bool success;
  final UserProfile? profile;
  final String? errorMessage;
}

/// MVVM ViewModel for `RegistrationScreen`.
///
/// Coordinates Firebase Auth account creation (when online), local DB
/// persistence with PBKDF2 hashing, role saving, and session initialization.
class RegistrationViewModel extends BaseViewModel {
  RegistrationViewModel({
    FirebaseAuthService? authService,
    LocalDatabaseService? localDb,
    SessionManager? sessionManager,
  })  : _authService = authService ?? FirebaseAuthService.instance,
        _localDb = localDb ?? LocalDatabaseService.instance,
        _sessionManager = sessionManager ?? SessionManager.instance;

  final FirebaseAuthService _authService;
  final LocalDatabaseService _localDb;
  final SessionManager _sessionManager;

  Future<RegistrationResult> register({
    required String fullName,
    required String companyName,
    required String phone,
    required String email,
    required String password,
    required UserRole role,
    required bool enableBiometrics,
  }) async {
    setBusy(true);
    setError(null);
    try {
      var uid = 'usr-${DateTime.now().millisecondsSinceEpoch}';

      if (_authService.isFirebaseReady) {
        final fbUser = await _authService.registerWithEmailAndPassword(
          email: email,
          password: password,
          fullName: fullName,
          phone: phone,
          companyName: companyName,
          role: role,
        );
        uid = fbUser.uid;
      }

      final newUser = UserProfile(
        userId: uid,
        fullName: fullName,
        email: email,
        companyName: companyName,
        phone: phone,
        role: role,
        accountTier:
            role == UserRole.admin ? 'Superadmin' : 'Verified Firebase Account',
        faceIdLogin: enableBiometrics,
      );

      await _localDb.registerUser(newUser, password);
      await _localDb.saveLastSelectedRole(role);
      _sessionManager.startSession();
      return RegistrationResult(success: true, profile: newUser);
    } on AuthServiceException catch (e) {
      setError(e.message);
      return RegistrationResult(success: false, errorMessage: e.message);
    } catch (_) {
      const msg = 'Unable to create your account right now. Please try again.';
      setError(msg);
      return const RegistrationResult(success: false, errorMessage: msg);
    } finally {
      setBusy(false);
    }
  }
}
