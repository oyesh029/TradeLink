import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/trade_models.dart';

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

      await user.updateDisplayName(fullName.trim());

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
  static String mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No account found with this email. Please register as a new user.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-credential':
        return 'Invalid email or password. If you are new, please register first.';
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
        return 'Email/Password sign-in is not enabled in Firebase Console yet.';
      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }
}
