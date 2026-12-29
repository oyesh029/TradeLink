import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../models/trade_models.dart';

/// Holds an in-progress Firebase Phone OTP verification session.
class PhoneVerificationSession {
  const PhoneVerificationSession({
    this.verificationId,
    this.confirmationResult,
    this.autoVerifiedUser,
  });

  final String? verificationId;
  final ConfirmationResult? confirmationResult;
  final User? autoVerifiedUser;
}

/// User-friendly exception thrown by [FirebaseAuthService].
class AuthServiceException implements Exception {
  final String message;
  final String code;

  const AuthServiceException(this.message, {this.code = 'unknown'});

  @override
  String toString() => message;
}

/// Centralized Firebase Authentication service for TradeLink.
/// Screens must call this service instead of accessing [FirebaseAuth] directly.
class FirebaseAuthService {
  FirebaseAuthService._internal();
  static final FirebaseAuthService instance = FirebaseAuthService._internal();

  bool get isFirebaseReady => Firebase.apps.isNotEmpty;

  FirebaseAuth get _auth {
    if (!isFirebaseReady) {
      throw const AuthServiceException(
        'Cloud connection is not initialized yet. Please restart the app or check your internet connection.',
        code: 'firebase-not-initialized',
      );
    }
    return FirebaseAuth.instance;
  }

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  /// Currently signed-in Firebase Auth user, or `null` if signed out or uninitialized.
  User? get currentUser {
    if (!isFirebaseReady) return null;
    return FirebaseAuth.instance.currentUser;
  }

  /// Active Firebase UID if logged in.
  String? get currentUid => currentUser?.uid;

  /// Reactive stream of Firebase Auth state changes.
  Stream<User?> authStateChanges() {
    if (!isFirebaseReady) return Stream<User?>.value(null);
    return FirebaseAuth.instance.authStateChanges();
  }

  /// Signs in an existing user using Firebase Email & Password authentication.
  Future<User> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthServiceException(
          'Sign-in failed. Please try again.',
          code: 'null-user',
        );
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw AuthServiceException(mapAuthError(e), code: e.code);
    } on AuthServiceException {
      rethrow;
    } catch (_) {
      throw const AuthServiceException(
        'Unable to reach Firebase Authentication. Please check your internet connection and try again.',
        code: 'network-error',
      );
    }
  }

  /// Registers a new user in Firebase Auth and creates their owner-scoped
  /// profile document at `users/{uid}` in Cloud Firestore.
  Future<User> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required String companyName,
    required UserRole role,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthServiceException(
          'Registration failed. Please try again.',
          code: 'null-user',
        );
      }

      try {
        await user.updateDisplayName(fullName.trim());
      } catch (_) {
        // Non-fatal: profile doc stores fullName as well.
      }

      // Save user profile metadata under users/{uid} (non-fatal if offline briefly).
      try {
        await _firestore.collection('users').doc(user.uid).set({
          'fullName': fullName.trim(),
          'email': email.trim(),
          'phone': phone.trim(),
          'companyName': companyName.trim(),
          'role': role.name,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {
        // Profile doc can be synced later; Auth account is already created.
      }

      return user;
    } on FirebaseAuthException catch (e) {
      throw AuthServiceException(mapAuthError(e), code: e.code);
    } on AuthServiceException {
      rethrow;
    } catch (_) {
      throw const AuthServiceException(
        'Registration could not be completed. Please check your internet connection.',
        code: 'network-error',
      );
    }
  }

  /// Signs in (or registers) a user via Google using Firebase Auth.
  /// Uses popup on Web and native provider flow on Android/iOS/Desktop.
  Future<User> signInWithGoogle({UserRole defaultRole = UserRole.agent}) async {
    try {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..addScope('profile');
      final credential = kIsWeb
          ? await _auth.signInWithPopup(provider)
          : await _auth.signInWithProvider(provider);
      final user = credential.user;
      if (user == null) {
        throw const AuthServiceException(
          'Google sign-in failed. Please try again.',
          code: 'null-user',
        );
      }
      await _ensureProfileDoc(user, role: defaultRole);
      return user;
    } on FirebaseAuthException catch (e) {
      throw AuthServiceException(mapAuthError(e), code: e.code);
    } on AuthServiceException {
      rethrow;
    } catch (_) {
      throw const AuthServiceException(
        'Google sign-in could not be completed. Check your connection and try again.',
        code: 'google-signin-error',
      );
    }
  }

  /// Starts Firebase Phone Auth OTP verification for an E.164 number (e.g. `+923001234567`).
  Future<PhoneVerificationSession> startPhoneVerification({
    required String phoneNumber,
  }) async {
    final normalized = phoneNumber.trim().replaceAll(RegExp(r'[\s\-()]'), '');
    try {
      if (kIsWeb) {
        final confirmation = await _auth.signInWithPhoneNumber(normalized);
        return PhoneVerificationSession(confirmationResult: confirmation);
      }

      final completer = Completer<PhoneVerificationSession>();
      await _auth.verifyPhoneNumber(
        phoneNumber: normalized,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          try {
            final res = await _auth.signInWithCredential(credential);
            if (!completer.isCompleted && res.user != null) {
              completer.complete(
                PhoneVerificationSession(autoVerifiedUser: res.user),
              );
            }
          } catch (e) {
            if (!completer.isCompleted) completer.completeError(e);
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          if (!completer.isCompleted) {
            completer.completeError(
              AuthServiceException(mapAuthError(e), code: e.code),
            );
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          if (!completer.isCompleted) {
            completer.complete(
              PhoneVerificationSession(verificationId: verificationId),
            );
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          if (!completer.isCompleted) {
            completer.complete(
              PhoneVerificationSession(verificationId: verificationId),
            );
          }
        },
      );
      return await completer.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw const AuthServiceException(
          'Phone verification timed out. Please try again.',
          code: 'timeout',
        ),
      );
    } on FirebaseAuthException catch (e) {
      throw AuthServiceException(mapAuthError(e), code: e.code);
    } on AuthServiceException {
      rethrow;
    } catch (_) {
      throw const AuthServiceException(
        'Could not send verification code. Check your internet connection and Firebase Phone Auth setup.',
        code: 'phone-auth-error',
      );
    }
  }

  /// Completes Phone Auth using the 6-digit OTP code from SMS.
  Future<User> confirmPhoneOtp({
    required PhoneVerificationSession session,
    required String smsCode,
    UserRole defaultRole = UserRole.agent,
  }) async {
    try {
      if (session.autoVerifiedUser != null) {
        return session.autoVerifiedUser!;
      }
      final UserCredential credential;
      if (session.confirmationResult != null) {
        credential = await session.confirmationResult!.confirm(smsCode.trim());
      } else if (session.verificationId != null) {
        final phoneCred = PhoneAuthProvider.credential(
          verificationId: session.verificationId!,
          smsCode: smsCode.trim(),
        );
        credential = await _auth.signInWithCredential(phoneCred);
      } else {
        throw const AuthServiceException(
          'Verification session expired. Please request a new code.',
          code: 'session-expired',
        );
      }
      final user = credential.user;
      if (user == null) {
        throw const AuthServiceException(
          'Phone sign-in failed. Please try again.',
          code: 'null-user',
        );
      }
      await _ensureProfileDoc(user, role: defaultRole);
      return user;
    } on FirebaseAuthException catch (e) {
      throw AuthServiceException(mapAuthError(e), code: e.code);
    } on AuthServiceException {
      rethrow;
    } catch (_) {
      throw const AuthServiceException(
        'Invalid or expired code. Please try again.',
        code: 'otp-verify-error',
      );
    }
  }

  /// Creates `users/{uid}` if missing (for Google/email-bearing accounts).
  Future<void> _ensureProfileDoc(User user, {required UserRole role}) async {
    final email = user.email?.trim() ?? '';
    if (email.length < 5 || !email.contains('@')) return;
    try {
      final ref = _firestore.collection('users').doc(user.uid);
      final existing = await ref.get();
      if (existing.exists) return;
      final rawName = (user.displayName?.trim().isNotEmpty == true)
          ? user.displayName!.trim()
          : email.split('@').first;
      final safeName = rawName.length < 2
          ? 'TradeLink User'
          : (rawName.length > 60 ? rawName.substring(0, 60) : rawName);
      await ref.set({
        'fullName': safeName,
        'email': email,
        'phone': (user.phoneNumber ?? '').trim(),
        'companyName': 'TradeLink International',
        'role': role.name,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Non-fatal: Auth session already succeeded.
    }
  }

  /// Loads profile metadata from `users/{uid}` if available.
  Future<UserProfile?> fetchUserProfile(
    User firebaseUser, {
    UserRole fallbackRole = UserRole.agent,
  }) async {
    try {
      final doc = await _firestore.collection('users').doc(firebaseUser.uid).get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final roleName = (data['role'] as String? ?? fallbackRole.name);
        final parsedRole = UserRole.values.firstWhere(
          (r) => r.name == roleName,
          orElse: () => fallbackRole,
        );
        return UserProfile(
          userId: firebaseUser.uid,
          fullName: (data['fullName'] as String?)?.isNotEmpty == true
              ? data['fullName'] as String
              : (firebaseUser.displayName ?? 'TradeLink User'),
          email: (data['email'] as String?) ?? (firebaseUser.email ?? ''),
          companyName: (data['companyName'] as String?)?.isNotEmpty == true
              ? data['companyName'] as String
              : 'TradeLink International',
          phone: (data['phone'] as String?) ?? '',
          role: parsedRole,
          accountTier: parsedRole == UserRole.admin
              ? 'Superadmin'
              : 'Verified Firebase Account',
        );
      }
    } catch (_) {
      // Fall back to FirebaseAuth basic user fields if Firestore read fails.
    }

    return UserProfile(
      userId: firebaseUser.uid,
      fullName: (firebaseUser.displayName?.trim().isNotEmpty == true)
          ? firebaseUser.displayName!.trim()
          : (firebaseUser.email?.split('@').first ?? 'TradeLink User'),
      email: firebaseUser.email ?? '',
      companyName: 'TradeLink International',
      phone: '',
      role: fallbackRole,
      accountTier: 'Verified Firebase Account',
    );
  }

  /// Updates the signed-in Firebase user's password.
  /// Throws [AuthServiceException] with `requires-recent-login` if re-auth is needed.
  Future<void> updateCurrentUserPassword(String newPassword) async {
    final user = currentUser;
    if (user == null) {
      throw const AuthServiceException(
        'Please sign in again before updating your password.',
        code: 'unauthenticated',
      );
    }
    try {
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw AuthServiceException(mapAuthError(e), code: e.code);
    } catch (_) {
      throw const AuthServiceException(
        'Could not update password. Please check your connection and try again.',
        code: 'network-error',
      );
    }
  }

  /// Sends a password reset email via Firebase Auth.
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthServiceException(mapAuthError(e), code: e.code);
    } catch (_) {
      throw const AuthServiceException(
        'Could not send password reset email. Check your internet connection.',
        code: 'network-error',
      );
    }
  }

  /// Signs out the current Firebase Auth user.
  Future<void> signOut() async {
    if (!isFirebaseReady) return;
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      // Never crash on logout.
    }
  }

  /// Translates Firebase Authentication error codes into clear user messages.
  /// Unifies credential errors to prevent account enumeration (CWE-204).
  static String mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password. If you are new, please register first.';
      case 'requires-recent-login':
        return 'For your security, please sign out and sign in again before changing your password.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Please sign in instead.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'user-disabled':
        return 'This account has been disabled. Contact support.';
      case 'too-many-requests':
        return 'Too many failed attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'No internet connection. Please connect to the internet and try again.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled in Firebase Console yet.';
      case 'unauthorized-domain':
        return 'This domain is not authorized in Firebase Console (add it under Authentication → Settings → Authorized domains).';
      case 'popup-closed-by-user':
      case 'canceled-popup-request':
        return 'Google sign-in popup was closed before completing.';
      case 'popup-blocked':
        return 'Sign-in popup was blocked by the browser. Please allow popups and try again.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with this email using a different sign-in method.';
      case 'invalid-phone-number':
        return 'Enter a valid international phone number (e.g. +923001234567).';
      case 'invalid-verification-code':
        return 'The 6-digit verification code is incorrect.';
      case 'session-expired':
        return 'The verification code has expired. Please request a new one.';
      case 'missing-client-identifier':
        return 'Phone Auth requires SHA-1/reCAPTCHA configuration in Firebase Console.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }
}
