import 'dart:async';

/// Outcome metadata for an optimistic UI update.
class OptimisticResult<T> {
  const OptimisticResult._({
    required this.succeeded,
    this.value,
    this.error,
    this.rolledBack = false,
  });

  const OptimisticResult.success(T? value)
      : this._(succeeded: true, value: value);

  const OptimisticResult.failure(Object error, {bool rolledBack = true})
      : this._(succeeded: false, error: error, rolledBack: rolledBack);

  final bool succeeded;
  final T? value;
  final Object? error;
  final bool rolledBack;
}

/// Runs an optimistic UI mutation:
/// 1. Immediately executes [applyLocal] so the user sees instant feedback.
/// 2. Awaits [remoteCall].
/// 3. If [remoteCall] fails, runs [rollbackLocal] to restore previous state.
Future<OptimisticResult<T>> runOptimisticMutation<T>({
  required void Function() applyLocal,
  required Future<T> Function() remoteCall,
  required void Function() rollbackLocal,
}) async {
  applyLocal();
  try {
    final result = await remoteCall();
    return OptimisticResult.success(result);
  } catch (e) {
    rollbackLocal();
    return OptimisticResult.failure(e, rolledBack: true);
  }
}
