import 'package:flutter/foundation.dart';

/// Inactivity session timeout controller (OWASP M3 / CWE-613).
///
/// Tracks when the user last interacted with the app (or when the app went to
/// the background). If more than [idleTimeout] elapses while a session is
/// active, [isLocked] flips to `true` so the app can require re-authentication.
class SessionManager extends ChangeNotifier {
  static final SessionManager instance = SessionManager();

  SessionManager({
    this.idleTimeout = const Duration(minutes: 15),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Duration idleTimeout;
  final DateTime Function() _clock;

  DateTime? _lastActivity;
  bool _isSessionActive = false;
  bool _isLocked = false;

  bool get isSessionActive => _isSessionActive;
  bool get isLocked => _isLocked;
  DateTime? get lastActivity => _lastActivity;

  /// Call right after a user successfully authenticates.
  void startSession() {
    _isSessionActive = true;
    _isLocked = false;
    _lastActivity = _clock();
    notifyListeners();
  }

  /// Records pointer/keyboard activity. Does not unlock a locked session.
  void recordActivity() {
    if (!_isSessionActive || _isLocked) return;
    _lastActivity = _clock();
  }

  /// Checks whether the active session has exceeded [idleTimeout].
  /// Returns `true` if the session is now locked.
  bool checkTimeout() {
    if (!_isSessionActive || _isLocked || _lastActivity == null) return _isLocked;
    if (_clock().difference(_lastActivity!) >= idleTimeout) {
      _isLocked = true;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Immediately locks the active session (e.g. manual lock action).
  void lock() {
    if (!_isSessionActive || _isLocked) return;
    _isLocked = true;
    notifyListeners();
  }

  /// Unlocks a locked session after successful re-authentication.
  void unlock() {
    if (!_isSessionActive) return;
    _isLocked = false;
    _lastActivity = _clock();
    notifyListeners();
  }

  /// Clears session state on explicit sign-out.
  void endSession() {
    _isSessionActive = false;
    _isLocked = false;
    _lastActivity = null;
    notifyListeners();
  }
}
