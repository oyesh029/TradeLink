/// Circuit breaker states following the standard resilience pattern.
enum CircuitState { closed, open, halfOpen }

/// Raised when a call is rejected immediately because the circuit is open.
class CircuitBreakerOpenException implements Exception {
  CircuitBreakerOpenException(this.name, this.retryAfter);

  final String name;
  final Duration retryAfter;

  @override
  String toString() =>
      'CircuitBreaker "$name" is OPEN. Retry after ${retryAfter.inSeconds}s.';
}

/// Prevents cascading failures by tripping open after consecutive errors and
/// probing recovery in `halfOpen` state after [resetTimeout].
class CircuitBreaker {
  CircuitBreaker({
    required this.name,
    this.failureThreshold = 5,
    this.successThreshold = 2,
    this.resetTimeout = const Duration(seconds: 30),
    DateTime Function()? clock,
    this.onStateChange,
  }) : _clock = clock ?? DateTime.now;

  final String name;
  final int failureThreshold;
  final int successThreshold;
  final Duration resetTimeout;
  final DateTime Function() _clock;
  final void Function(CircuitState from, CircuitState to)? onStateChange;

  CircuitState _state = CircuitState.closed;
  int _consecutiveFailures = 0;
  int _halfOpenSuccesses = 0;
  DateTime? _openedAt;

  CircuitState get state {
    if (_state == CircuitState.open && _openedAt != null) {
      if (_clock().difference(_openedAt!) >= resetTimeout) {
        _transitionTo(CircuitState.halfOpen);
      }
    }
    return _state;
  }

  int get consecutiveFailures => _consecutiveFailures;

  Duration get remainingOpenDuration {
    if (_state != CircuitState.open || _openedAt == null) return Duration.zero;
    final elapsed = _clock().difference(_openedAt!);
    final left = resetTimeout - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  void _transitionTo(CircuitState next) {
    if (_state == next) return;
    final prev = _state;
    _state = next;
    if (next == CircuitState.open) {
      _openedAt = _clock();
      _halfOpenSuccesses = 0;
    } else if (next == CircuitState.closed) {
      _openedAt = null;
      _consecutiveFailures = 0;
      _halfOpenSuccesses = 0;
    }
    onStateChange?.call(prev, next);
  }

  /// Executes [operation] guarded by this circuit breaker.
  Future<T> execute<T>(Future<T> Function() operation) async {
    final current = state;
    if (current == CircuitState.open) {
      throw CircuitBreakerOpenException(name, remainingOpenDuration);
    }

    try {
      final result = await operation();
      recordSuccess();
      return result;
    } catch (_) {
      recordFailure();
      rethrow;
    }
  }

  void recordSuccess() {
    if (_state == CircuitState.halfOpen) {
      _halfOpenSuccesses++;
      if (_halfOpenSuccesses >= successThreshold) {
        _transitionTo(CircuitState.closed);
      }
    } else {
      _consecutiveFailures = 0;
    }
  }

  void recordFailure() {
    _consecutiveFailures++;
    if (_state == CircuitState.halfOpen ||
        _consecutiveFailures >= failureThreshold) {
      _transitionTo(CircuitState.open);
    }
  }

  void reset() => _transitionTo(CircuitState.closed);
}
