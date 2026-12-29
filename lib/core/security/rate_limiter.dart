/// Raised when an outbound API request exceeds the configured rate limit.
class RateLimitExceededException implements Exception {
  const RateLimitExceededException(this.key, this.retryAfter);

  final String key;
  final Duration retryAfter;

  @override
  String toString() =>
      'Rate limit exceeded for "$key". Retry after ${retryAfter.inMilliseconds}ms.';
}

/// Client-side token-bucket rate limiter complementing server-side Redis
/// sliding-window throttling.
class TokenBucketRateLimiter {
  TokenBucketRateLimiter({
    this.capacity = 30,
    this.refillRatePerSecond = 10,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int capacity;
  final double refillRatePerSecond;
  final DateTime Function() _clock;
  final Map<String, _Bucket> _buckets = {};

  bool tryAcquire(String key, {int cost = 1}) {
    final now = _clock();
    final bucket = _buckets.putIfAbsent(
      key,
      () => _Bucket(capacity.toDouble(), now),
    );
    _refill(bucket, now);
    if (bucket.tokens < cost) return false;
    bucket.tokens -= cost;
    return true;
  }

  Duration retryAfter(String key, {int cost = 1}) {
    final bucket = _buckets[key];
    if (bucket == null) return Duration.zero;
    final missing = cost - bucket.tokens;
    if (missing <= 0) return Duration.zero;
    final ms = (missing / refillRatePerSecond * 1000).ceil();
    return Duration(milliseconds: ms);
  }

  void _refill(_Bucket bucket, DateTime now) {
    final elapsedSec = now.difference(bucket.lastRefill).inMilliseconds / 1000.0;
    if (elapsedSec <= 0) return;
    bucket.tokens = (bucket.tokens + elapsedSec * refillRatePerSecond)
        .clamp(0.0, capacity.toDouble());
    bucket.lastRefill = now;
  }
}

class _Bucket {
  double tokens;
  DateTime lastRefill;
  _Bucket(this.tokens, this.lastRefill);
}
