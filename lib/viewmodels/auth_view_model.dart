import '../core/mvvm/base_view_model.dart';
import '../core/security/security_service.dart';
import '../core/security/session_manager.dart';
import '../data/services/services.dart';
import '../domain/models/models.dart';
import '../utils/client_validators.dart';

export '../services/firebase_auth_service.dart' show PhoneVerificationSession;

/// Outcome returned by [AuthViewModel.signIn] to keep routing & UI feedback
/// strictly in the View layer while keeping auth logic in the ViewModel.
class AuthAttemptResult {
  const AuthAttemptResult({
    required this.success,
    this.profile,
    this.usedFirebase = false,
    this.message,
  });

  final bool success;
  final UserProfile? profile;
  final bool usedFirebase;
  final String? message;
}

/// MVVM ViewModel for `LoginScreen` and authentication commands.
class AuthViewModel extends BaseViewModel {
  AuthViewModel({
    FirebaseAuthService? authService,
    LocalDatabaseService? localDb,
    BiometricAuthService? biometricService,
    LoginRateLimiter? rateLimiter,
    SessionManager? sessionManager,
  })  : _authService = authService ?? FirebaseAuthService.instance,
        _localDb = localDb ?? LocalDatabaseService.instance,
        _biometricService = biometricService ?? BiometricAuthService.instance,
        _rateLimiter = rateLimiter ?? LoginRateLimiter(),
        _sessionManager = sessionManager ?? SessionManager.instance;

  final FirebaseAuthService _authService;
  final LocalDatabaseService _localDb;
  final BiometricAuthService _biometricService;
  final LoginRateLimiter _rateLimiter;
  final SessionManager _sessionManager;

  bool get isFirebaseReady => _authService.isFirebaseReady;
  String get databaseEngine => _localDb.databaseEngine;

  /// Validates an international E.164 phone number (e.g. `+923001234567`).
  static String? validateE164Phone(String? raw) {
    final cleaned = (raw ?? '').trim().replaceAll(RegExp(r'[\s\-()]'), '');
    if (cleaned.isEmpty) {
      return 'Enter your phone number with country code (e.g. +923001234567).';
    }
    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(cleaned)) {
      return 'Use international format starting with + (e.g. +923001234567).';
    }
    return null;
  }

  /// Validates a 6-digit numeric OTP code.
  static String? validateOtpCode(String? raw) {
    final cleaned = (raw ?? '').trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(cleaned)) {
      return 'Enter the 6-digit verification code.';
    }
    return null;
  }

  Future<AuthAttemptResult> signIn({
    required String identifier,
    required String password,
    required UserRole role,
  }) async {
    final cleanId = identifier.trim();
    final cleanPass = password.trim();

    final lockedSeconds = _rateLimiter.secondsLockedOut(cleanId);
    if (lockedSeconds > 0) {
      final lockMsg =
          'Too many failed attempts. Please wait ${lockedSeconds}s before trying again.';
      setError(lockMsg);
      return AuthAttemptResult(success: false, message: lockMsg);
    }

    if (isFirebaseReady) {
      final emailError = ClientValidators.validateEmail(cleanId);
      if (emailError != null) {
        setError(emailError);
        return AuthAttemptResult(success: false, message: emailError);
      }
      final passError = ClientValidators.validatePassword(cleanPass);
      if (passError != null) {
        setError(passError);
        return AuthAttemptResult(success: false, message: passError);
      }
    }

    setBusy(true);
    setError(null);
    try {
      if (isFirebaseReady) {
        final fbUser = await _authService.signInWithEmailAndPassword(
          email: cleanId,
          password: cleanPass,
        );
        final profile = await _authService.fetchUserProfile(
          fbUser,
          fallbackRole: role,
        );
        _rateLimiter.reset(cleanId);
        await _localDb.saveLastSelectedRole(role);
        _sessionManager.startSession();
        return AuthAttemptResult(
          success: true,
          profile: profile,
          usedFirebase: true,
          message:
              'Signed in via Firebase Auth as ${profile?.fullName ?? fbUser.email}',
        );
      }

      // Offline/test fallback via LocalDatabaseService
      final localUser = await _localDb.authenticateUser(
        email: cleanId,
        password: cleanPass,
        expectedRole: role,
      );
      if (localUser != null) {
        _rateLimiter.reset(cleanId);
        await _localDb.saveLastSelectedRole(role);
        _sessionManager.startSession();
        return AuthAttemptResult(
          success: true,
          profile: localUser,
          usedFirebase: false,
          message: 'Authenticated via Local DB as ${localUser.fullName}',
        );
      }

      final locked = _rateLimiter.recordFailure(cleanId);
      final notFoundMsg = locked > 0
          ? 'Too many failed attempts. Account temporarily locked for ${locked}s.'
          : 'No user exists with credentials "$cleanId". Please register as a new user.';
      setError(notFoundMsg);
      return AuthAttemptResult(
        success: false,
        usedFirebase: false,
        message: notFoundMsg,
      );
    } on AuthServiceException catch (e) {
      final locked = _rateLimiter.recordFailure(cleanId);
      final msg = locked > 0
          ? 'Too many failed attempts. Please wait ${locked}s before trying again.'
          : e.message;
      setError(msg);
      return AuthAttemptResult(
        success: false,
        usedFirebase: true,
        message: msg,
      );
    } finally {
      setBusy(false);
    }
  }

  Future<bool> isBiometricEnabled(String email) =>
      _biometricService.isBiometricEnabledForUser(email);

  Future<String?> getLastBiometricEmail() => _localDb.getLastBiometricEmail();

  Future<AuthAttemptResult> signInWithBiometrics(String email) async {
    setBusy(true);
    setError(null);
    try {
      final result = await _biometricService.authenticate(
        reason:
            'Scan fingerprint or Face ID to access TradeLink Enterprise Platform',
      );
      if (!result.success) {
        final msg =
            result.errorMessage ?? 'Biometric verification cancelled or failed.';
        setError(msg);
        return AuthAttemptResult(success: false, message: msg);
      }
      final user = await _localDb.authenticateViaBiometrics(email: email);
      if (user == null) {
        const msg = 'No matching account found for biometric login.';
        setError(msg);
        return const AuthAttemptResult(success: false, message: msg);
      }
      await _localDb.saveLastSelectedRole(user.role);
      _sessionManager.startSession();
      return AuthAttemptResult(
        success: true,
        profile: user,
        message: 'Biometric Verified! Welcome back, ${user.fullName}',
      );
    } finally {
      setBusy(false);
    }
  }

  /// Signs in via Google using Firebase Authentication.
  Future<AuthAttemptResult> signInWithGoogle({required UserRole role}) async {
    if (!isFirebaseReady) {
      const msg =
          'Google sign-in requires Firebase to be initialized with internet access.';
      setError(msg);
      return const AuthAttemptResult(success: false, message: msg);
    }

    setBusy(true);
    setError(null);
    try {
      final fbUser = await _authService.signInWithGoogle(defaultRole: role);
      final profile = await _authService.fetchUserProfile(
        fbUser,
        fallbackRole: role,
      );
      await _localDb.saveLastSelectedRole(role);
      _sessionManager.startSession();
      return AuthAttemptResult(
        success: true,
        profile: profile,
        usedFirebase: true,
        message: 'Signed in with Google as ${profile?.fullName ?? fbUser.email}',
      );
    } on AuthServiceException catch (e) {
      setError(e.message);
      return AuthAttemptResult(
        success: false,
        usedFirebase: true,
        message: e.message,
      );
    } finally {
      setBusy(false);
    }
  }

  /// Sends a 6-digit OTP via Firebase Phone Auth (SMS).
  Future<({PhoneVerificationSession? session, String? error})> sendPhoneOtp({
    required String phoneNumber,
  }) async {
    final phoneErr = validateE164Phone(phoneNumber);
    if (phoneErr != null) {
      setError(phoneErr);
      return (session: null, error: phoneErr);
    }
    final normalized = phoneNumber.trim().replaceAll(RegExp(r'[\s\-()]'), '');
    final lockedSeconds = _rateLimiter.secondsLockedOut(normalized);
    if (lockedSeconds > 0) {
      final msg =
          'Too many attempts. Please wait ${lockedSeconds}s before retrying.';
      setError(msg);
      return (session: null, error: msg);
    }
    if (!isFirebaseReady) {
      const msg =
          'Phone OTP requires Firebase to be initialized with internet access.';
      setError(msg);
      return (session: null, error: msg);
    }

    setBusy(true);
    setError(null);
    try {
      final session = await _authService.startPhoneVerification(
        phoneNumber: normalized,
      );
      return (session: session, error: null);
    } on AuthServiceException catch (e) {
      _rateLimiter.recordFailure(normalized);
      setError(e.message);
      return (session: null, error: e.message);
    } finally {
      setBusy(false);
    }
  }

  /// Verifies the 6-digit OTP code and finishes Firebase Phone Auth sign-in.
  Future<AuthAttemptResult> verifyPhoneOtp({
    required String phoneNumber,
    required PhoneVerificationSession session,
    required String smsCode,
    required UserRole role,
  }) async {
    final normalized = phoneNumber.trim().replaceAll(RegExp(r'[\s\-()]'), '');
    final lockedSeconds = _rateLimiter.secondsLockedOut(normalized);
    if (lockedSeconds > 0) {
      final msg =
          'Too many failed attempts. Please wait ${lockedSeconds}s before retrying.';
      setError(msg);
      return AuthAttemptResult(success: false, message: msg);
    }

    final codeErr = validateOtpCode(smsCode);
    if (codeErr != null && session.autoVerifiedUser == null) {
      setError(codeErr);
      return AuthAttemptResult(success: false, message: codeErr);
    }

    setBusy(true);
    setError(null);
    try {
      final fbUser = await _authService.confirmPhoneOtp(
        session: session,
        smsCode: smsCode.trim(),
        defaultRole: role,
      );
      _rateLimiter.reset(normalized);
      final profile = await _authService.fetchUserProfile(
        fbUser,
        fallbackRole: role,
      );
      await _localDb.saveLastSelectedRole(role);
      _sessionManager.startSession();
      return AuthAttemptResult(
        success: true,
        profile: profile,
        usedFirebase: true,
        message: 'Signed in via Phone OTP (${fbUser.phoneNumber ?? normalized})',
      );
    } on AuthServiceException catch (e) {
      final locked = _rateLimiter.recordFailure(normalized);
      final msg = locked > 0
          ? 'Too many failed attempts. Please wait ${locked}s before retrying.'
          : e.message;
      setError(msg);
      return AuthAttemptResult(
        success: false,
        usedFirebase: true,
        message: msg,
      );
    } finally {
      setBusy(false);
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    final cleanEmail = email.trim();
    final err = ClientValidators.validateEmail(cleanEmail);
    if (err != null) return err;
    try {
      if (isFirebaseReady) {
        await _authService.sendPasswordResetEmail(cleanEmail);
      }
      return null;
    } on AuthServiceException catch (e) {
      return e.message;
    }
  }
}
