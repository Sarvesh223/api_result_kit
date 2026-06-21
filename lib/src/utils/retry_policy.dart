import '../models/api_exception.dart';

/// Configures automatic retry behavior for [SafeDioCall.safeRequestWithRetry].
class RetryPolicy {
  const RetryPolicy({
    this.maxAttempts = 3,
    this.initialDelay = const Duration(milliseconds: 500),
    this.backoffFactor = 2.0,
    this.retryIf,
  });

  /// Total number of attempts including the first one. `3` means: try once,
  /// then retry up to 2 more times.
  final int maxAttempts;

  /// Delay before the first retry. Subsequent retries multiply this by
  /// [backoffFactor] each time.
  final Duration initialDelay;

  /// Multiplier applied to the delay after every failed attempt.
  final double backoffFactor;

  /// Predicate to decide whether a given error should trigger a retry.
  /// Defaults to [ApiException.retryable] when not provided.
  final bool Function(ApiException error)? retryIf;

  bool shouldRetry(ApiException error) => retryIf?.call(error) ?? error.retryable;

  Duration delayForAttempt(int attemptIndex) {
    final multiplier = backoffFactor == 0 ? 1.0 : _pow(backoffFactor, attemptIndex - 1);
    final ms = (initialDelay.inMilliseconds * multiplier).round();
    return Duration(milliseconds: ms);
  }

  static double _pow(double base, int exponent) {
    if (exponent <= 0) return 1.0;
    var result = 1.0;
    for (var i = 0; i < exponent; i++) {
      result *= base;
    }
    return result;
  }

  /// No retries — a single attempt only. Useful as an explicit opt-out.
  static const RetryPolicy none = RetryPolicy(maxAttempts: 1);
}
