import 'dart:async';
import 'dart:math';

/// Status of an asynchronous background job.
enum JobStatus { pending, running, succeeded, deadLetter }

/// One queued background task (e.g. cloud sync, export, webhook retry).
class SyncJob {
  SyncJob({
    required this.id,
    required this.type,
    required this.payload,
    required this.idempotencyKey,
    this.maxAttempts = 4,
    this.attempts = 0,
    this.status = JobStatus.pending,
    this.lastError,
    DateTime? nextRunAt,
  }) : nextRunAt = nextRunAt ?? DateTime.now();

  final String id;
  final String type;
  final Map<String, dynamic> payload;
  final String idempotencyKey;
  final int maxAttempts;
  int attempts;
  JobStatus status;
  String? lastError;
  DateTime nextRunAt;
}

/// In-memory / pluggable job queue with exponential backoff, jitter,
/// idempotent deduplication, and dead-letter queue (DLQ) retention.
class SyncJobQueue {
  SyncJobQueue({
    this.baseBackoff = const Duration(seconds: 2),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Duration baseBackoff;
  final DateTime Function() _clock;
  final List<SyncJob> _jobs = [];
  final Map<String, Future<void> Function(SyncJob job)> _handlers = {};
  final Set<String> _seenIdempotencyKeys = {};

  List<SyncJob> get pendingJobs =>
      _jobs.where((j) => j.status == JobStatus.pending).toList(growable: false);

  List<SyncJob> get deadLetterJobs =>
      _jobs.where((j) => j.status == JobStatus.deadLetter).toList(growable: false);

  int get completedCount =>
      _jobs.where((j) => j.status == JobStatus.succeeded).length;

  void registerHandler(String type, Future<void> Function(SyncJob job) handler) {
    _handlers[type] = handler;
  }

  /// Enqueues a job if its [idempotencyKey] has not already been accepted.
  bool enqueue(SyncJob job) {
    if (_seenIdempotencyKeys.contains(job.idempotencyKey)) return false;
    _seenIdempotencyKeys.add(job.idempotencyKey);
    _jobs.add(job);
    return true;
  }

  /// Processes all pending jobs whose [SyncJob.nextRunAt] has arrived.
  Future<int> processDue() async {
    var processed = 0;
    final now = _clock();
    final due = _jobs
        .where((j) => j.status == JobStatus.pending && !j.nextRunAt.isAfter(now))
        .toList();

    for (final job in due) {
      final handler = _handlers[job.type];
      if (handler == null) {
        job.status = JobStatus.deadLetter;
        job.lastError = 'No handler registered for job type "${job.type}"';
        continue;
      }

      job.status = JobStatus.running;
      job.attempts++;
      try {
        await handler(job);
        job.status = JobStatus.succeeded;
        job.lastError = null;
        processed++;
      } catch (e) {
        job.lastError = '$e';
        if (job.attempts >= job.maxAttempts) {
          job.status = JobStatus.deadLetter;
        } else {
          final delayMs = baseBackoff.inMilliseconds * pow(2, job.attempts - 1).toInt();
          job.nextRunAt = _clock().add(Duration(milliseconds: delayMs));
          job.status = JobStatus.pending;
        }
      }
    }
    return processed;
  }

  /// Moves a dead-letter job back to pending for manual/operator retry.
  bool retryDeadLetter(String jobId) {
    final idx = _jobs.indexWhere((j) => j.id == jobId && j.status == JobStatus.deadLetter);
    if (idx < 0) return false;
    _jobs[idx]
      ..status = JobStatus.pending
      ..attempts = 0
      ..nextRunAt = _clock();
    return true;
  }
}
