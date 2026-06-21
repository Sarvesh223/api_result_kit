import 'package:dio/dio.dart';

import '../models/api_exception.dart';
import '../parser/api_error_parser.dart';
import '../utils/retry_policy.dart';

/// Attach this **once** to a [Dio] instance and every request made through
/// it gets automatic retry + normalized errors — no `try/catch`, no
/// `.safeRequest()` wrapper, no per-call-site boilerplate.
///
/// ```dart
/// // 1) In your root widget — one-time setup:
/// MaterialApp(
///   navigatorKey: ApiResultKitNavigator.key,
///   home: const HomeScreen(),
/// );
///
/// // 2) Wherever you build your Dio instance — also one-time:
/// final dio = Dio();
/// dio.interceptors.add(
///   SafeDioInterceptor(
///     dio: dio, // pass the same instance so retries reuse its config
///     onApiError: showDefaultErrorSnackbar, // auto-shows a RichSnackbar
///   ),
/// );
///
/// // 3) From here on, every call site in the app stays plain Dio:
/// final response = await dio.get('/profile');
/// // Retry, error normalization, and the error snackbar all happen
/// // automatically — nothing to add at the call site, ever.
/// ```
///
/// What changes from plain Dio:
/// - Transient failures (network/server, per [RetryPolicy.shouldRetry])
///   are retried automatically with backoff, *before* the error ever
///   reaches your calling code.
/// - If every retry is exhausted (or the error isn't retryable), Dio's
///   raw [DioException] is replaced with a normalized [ApiException] —
///   via the same [ApiErrorParser] used elsewhere in this package — so
///   `catch (e)` at the call site always sees the same typed shape,
///   regardless of which endpoint or backend produced it.
/// - [onApiError] (if provided) fires exactly once per *final* failure (i.e.
///   after retries are exhausted), so you can hook global side effects —
///   snackbars, logout-on-401, analytics — in one place instead of in
///   every screen.
///
/// This does not change Dio's return type: success responses still flow
/// through untouched. If you want a non-throwing `ApiResult<T>` instead,
/// pair this with `SafeDioCall.safeRequest` from `safe_dio_extension.dart`
/// — the two compose fine, since `ApiErrorParser.parse` is idempotent on
/// an already-normalized [ApiException].
class SafeDioInterceptor extends Interceptor {
  SafeDioInterceptor({
    required this.dio,
    this.retryPolicy = const RetryPolicy(),
    this.onApiError,
    this.onRetry,
  });

  /// The same [Dio] instance this interceptor is attached to. Required so
  /// retries are re-issued through it directly — preserving its other
  /// interceptors (auth headers, logging, etc.), base options, and
  /// connection settings — instead of through a bare throwaway client.
  final Dio dio;

  /// Controls whether/how many times/with what backoff a failed request
  /// is retried before giving up. Reuses the same policy type as
  /// [SafeDioCall.safeRequestWithRetry].
  final RetryPolicy retryPolicy;

  /// Called once per request, with the normalized [ApiException], only
  /// after retries (if any) are exhausted. Good place to centralize
  /// snackbars / logout redirects / logging. Never thrown from here —
  /// exceptions inside [onApiError] are swallowed so a bad logging call
  /// can't break the request pipeline.
  final void Function(ApiException error)? onApiError;

  /// Called before each retry attempt (not on the first attempt). Useful
  /// for logging/telemetry ("retrying GET /profile, attempt 2/3").
  final void Function(RequestOptions options, int attempt, int maxAttempts)?
      onRetry;

  // Tracks retry attempts per-request using a request-scoped extra flag,
  // since Dio gives every retried call back through onError again.
  static const _attemptKey = '_safe_dio_attempt';

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final apiError = ApiErrorParser.parse(err);

    final attempt = (err.requestOptions.extra[_attemptKey] as int?) ?? 0;
    final isRetryable = retryPolicy.shouldRetry(apiError);
    final hasAttemptsLeft = attempt + 1 < retryPolicy.maxAttempts;

    if (isRetryable && hasAttemptsLeft) {
      final nextAttempt = attempt + 1;
      onRetry?.call(err.requestOptions, nextAttempt + 1, retryPolicy.maxAttempts);

      await Future<void>.delayed(retryPolicy.delayForAttempt(nextAttempt));

      try {
        // Re-issue the *same* request through the *same* Dio instance, so
        // it goes through this app's real interceptors/headers/base URL —
        // not a throwaway client. Tag it with the attempt count so a
        // subsequent failure knows how many tries are left.
        final retryOptions = err.requestOptions
          ..extra[_attemptKey] = nextAttempt;

        final response = await dio.fetch<dynamic>(retryOptions);
        return handler.resolve(response);
      } on DioException catch (retryError) {
        // Funnel the retry's failure back through the *same* logic by
        // calling this method again directly (not via Dio's pipeline) —
        // it will either retry again or fall through to the final-failure
        // branch below once attempts are exhausted.
        return onError(retryError, handler);
      }
    }

    // Out of retries (or not retryable at all) — this is the final word.
    try {
      onApiError?.call(apiError);
    } catch (_) {
      // Never let a misbehaving global hook break the request pipeline.
    }

    return handler.reject(
      DioException(
        requestOptions: err.requestOptions,
        response: err.response,
        type: err.type,
        error: apiError, // <-- the normalized ApiException lives here
        stackTrace: err.stackTrace,
      ),
    );
  }
}
