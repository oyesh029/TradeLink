import 'package:flutter/foundation.dart';

/// Base class for all ViewModels in TradeLink's MVVM architecture.
///
/// Provides safe notification after disposal, shared loading (`isBusy`) and
/// error (`errorMessage`) state, and [runGuarded] to wrap async commands.
abstract class BaseViewModel extends ChangeNotifier {
  bool _disposed = false;
  bool _isBusy = false;
  String? _errorMessage;

  bool get isDisposed => _disposed;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;

  @protected
  void setBusy(bool value) {
    if (_isBusy == value) return;
    _isBusy = value;
    notifySafely();
  }

  @protected
  void setError(String? message) {
    if (_errorMessage == message) return;
    _errorMessage = message;
    notifySafely();
  }

  void clearError() => setError(null);

  /// Calls [notifyListeners] only while the ViewModel is still mounted.
  @protected
  void notifySafely() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Runs an async ViewModel command with automatic busy/error tracking.
  @protected
  Future<T?> runGuarded<T>(
    Future<T> Function() action, {
    String Function(Object error)? mapError,
  }) async {
    setBusy(true);
    setError(null);
    try {
      return await action();
    } catch (e) {
      setError(mapError != null ? mapError(e) : e.toString());
      return null;
    } finally {
      setBusy(false);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
