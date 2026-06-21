import 'package:api_result_kit/api_result_kit.dart';
import 'package:flutter_test/flutter_test.dart';

ApiException _exception({bool retryable = false}) =>
    ApiException(type: ApiErrorType.unknown, message: 'x', retryable: retryable);

void main() {
  group('RetryPolicy — shouldRetry', () {
    test('defaults to the error\'s own retryable flag when retryIf is omitted', () {
      const policy = RetryPolicy();

      expect(policy.shouldRetry(_exception(retryable: true)), isTrue);
      expect(policy.shouldRetry(_exception(retryable: false)), isFalse);
    });

    test('retryIf, when provided, fully overrides error.retryable rather than ANDing with it', () {
      // A custom retryIf that always returns true should retry even an
      // error marked non-retryable — and one that always returns false
      // should refuse even an error marked retryable. This confirms the
      // predicate is a full override (`??`), not combined via `&&`.
      final alwaysRetry = RetryPolicy(retryIf: (_) => true);
      expect(alwaysRetry.shouldRetry(_exception(retryable: false)), isTrue);

      final neverRetry = RetryPolicy(retryIf: (_) => false);
      expect(neverRetry.shouldRetry(_exception(retryable: true)), isFalse);
    });

    test('retryIf can inspect the error to make a type-specific decision', () {
      final onlyServerErrors = RetryPolicy(
        retryIf: (error) => error.type == ApiErrorType.server,
      );

      expect(
        onlyServerErrors.shouldRetry(
          const ApiException(type: ApiErrorType.server, message: 'down', retryable: true),
        ),
        isTrue,
      );
      expect(
        onlyServerErrors.shouldRetry(
          const ApiException(type: ApiErrorType.network, message: 'offline', retryable: true),
        ),
        isFalse,
      );
    });
  });

  group('RetryPolicy — delayForAttempt backoff math', () {
    test('attempt 1 delay equals initialDelay exactly (no multiplier applied yet)', () {
      const policy = RetryPolicy(
        initialDelay: Duration(milliseconds: 500),
        backoffFactor: 2.0,
      );
      expect(policy.delayForAttempt(1), const Duration(milliseconds: 500));
    });

    test('attempt 2 delay is initialDelay * backoffFactor^1', () {
      const policy = RetryPolicy(
        initialDelay: Duration(milliseconds: 500),
        backoffFactor: 2.0,
      );
      expect(policy.delayForAttempt(2), const Duration(milliseconds: 1000));
    });

    test('attempt 3 delay is initialDelay * backoffFactor^2', () {
      const policy = RetryPolicy(
        initialDelay: Duration(milliseconds: 500),
        backoffFactor: 2.0,
      );
      expect(policy.delayForAttempt(3), const Duration(milliseconds: 2000));
    });

    test('attempt 4 continues compounding correctly', () {
      const policy = RetryPolicy(
        initialDelay: Duration(milliseconds: 500),
        backoffFactor: 2.0,
      );
      expect(policy.delayForAttempt(4), const Duration(milliseconds: 4000));
    });

    test('a backoffFactor of 1.0 produces a constant (non-growing) delay', () {
      const policy = RetryPolicy(
        initialDelay: Duration(milliseconds: 300),
        backoffFactor: 1.0,
      );
      expect(policy.delayForAttempt(1), const Duration(milliseconds: 300));
      expect(policy.delayForAttempt(2), const Duration(milliseconds: 300));
      expect(policy.delayForAttempt(5), const Duration(milliseconds: 300));
    });

    test('a backoffFactor of 0 is special-cased to a constant delay, '
        'NOT a zero delay — this is a real quirk of the implementation', () {
      // delayForAttempt treats backoffFactor == 0 as "multiplier = 1.0"
      // rather than "delay = 0". Pinning this down explicitly so it's a
      // documented behavior, not a silent surprise for anyone who sets
      // backoffFactor: 0 expecting instant retries.
      const policy = RetryPolicy(
        initialDelay: Duration(milliseconds: 400),
        backoffFactor: 0,
      );
      expect(policy.delayForAttempt(1), const Duration(milliseconds: 400));
      expect(policy.delayForAttempt(2), const Duration(milliseconds: 400));
      expect(policy.delayForAttempt(10), const Duration(milliseconds: 400));
    });

    test('a fractional backoffFactor shrinks the delay over successive attempts', () {
      const policy = RetryPolicy(
        initialDelay: Duration(milliseconds: 1000),
        backoffFactor: 0.5,
      );
      expect(policy.delayForAttempt(1), const Duration(milliseconds: 1000));
      expect(policy.delayForAttempt(2), const Duration(milliseconds: 500));
      expect(policy.delayForAttempt(3), const Duration(milliseconds: 250));
    });

    test('a zero initialDelay always produces a zero delay regardless of backoffFactor', () {
      const policy = RetryPolicy(initialDelay: Duration.zero, backoffFactor: 3.0);
      expect(policy.delayForAttempt(1), Duration.zero);
      expect(policy.delayForAttempt(5), Duration.zero);
    });

    test('fractional millisecond results are rounded, not truncated', () {
      // initialDelay 333ms * backoffFactor 1.5 at attempt 2 = 499.5ms,
      // which should round to 500ms (not truncate down to 499ms).
      const policy = RetryPolicy(
        initialDelay: Duration(milliseconds: 333),
        backoffFactor: 1.5,
      );
      expect(policy.delayForAttempt(2).inMilliseconds, 500);
    });
  });

  group('RetryPolicy — the none preset', () {
    test('RetryPolicy.none has maxAttempts of exactly 1 (no retries)', () {
      expect(RetryPolicy.none.maxAttempts, 1);
    });

    test('RetryPolicy.none still defers to error.retryable for shouldRetry '
        '(the "no retries" behavior comes from maxAttempts, not shouldRetry)', () {
      // shouldRetry() on its own doesn't know about maxAttempts — it's
      // the caller (e.g. SafeDioInterceptor / safeRequestWithRetry) that
      // combines "is this retryable" with "do we have attempts left".
      // RetryPolicy.none being effectively a no-retry policy comes
      // entirely from maxAttempts: 1, not from shouldRetry returning
      // false. Documenting that boundary explicitly here.
      expect(RetryPolicy.none.shouldRetry(_exception(retryable: true)), isTrue);
    });
  });

  group('RetryPolicy — defaults', () {
    test('default construction matches the documented defaults', () {
      const policy = RetryPolicy();
      expect(policy.maxAttempts, 3);
      expect(policy.initialDelay, const Duration(milliseconds: 500));
      expect(policy.backoffFactor, 2.0);
    });
  });
}