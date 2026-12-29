import 'dart:async';

/// Debounces rapid user input (such as search typing) so expensive filtering,
/// database queries, or API calls only run after a quiet window.
class Debouncer {
  Debouncer({this.delay = const Duration(milliseconds: 280)});

  final Duration delay;
  Timer? _timer;

  bool get isPending => _timer?.isActive ?? false;

  /// Schedules [action] to run after [delay], cancelling any previous call.
  void run(void Function() action) {
    _timer?.cancel();
    _timer = Timer(delay, action);
  }

  /// Cancels any queued callback without invoking it.
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() => cancel();
}
