import 'package:dio/dio.dart';

import '../models/api_exception.dart';
import '../models/api_result.dart';
import '../models/error_type.dart';
import '../parser/api_error_parser.dart';
import '../utils/retry_policy.dart';

/// Adds `.safeRequest` / `.safeRequestWithRetry` to any [Dio] instance,
/// turning try/catch boilerplate into a single typed call.
extension SafeDioCall on Dio {
  /// Executes [request] and maps the response through [mapper], returning
  /// an [ApiResult] instead of throwing.
  ///
  /// ```dart
  /// final result = await dio.safeRequest(
  ///   () => dio.post('/login', data: {'email': email, 'password': pass}),
  ///   (data) => UserModel.fromJson(data as Map<String, dynamic>),
  /// );
  /// ```
  Future<ApiResult<T>> safeRequest<T>(
    Future<Response<dynamic>> Function() request,
    T Function(dynamic data) mapper,
  ) async {
    try {
      final response = await request();
      return ApiResult.success(mapper(response.data));
    } catch (error) {
      return ApiResult.failure(ApiErrorParser.parse(error));
    }
  }

  /// Like [safeRequest], but automatically retries on retryable failures
  /// (network/server errors by default) according to [policy].
  Future<ApiResult<T>> safeRequestWithRetry<T>(
    Future<Response<dynamic>> Function() request,
    T Function(dynamic data) mapper, {
    RetryPolicy policy = const RetryPolicy(),
  }) async {
    ApiException? lastError;

    for (var attempt = 0; attempt < policy.maxAttempts; attempt++) {
      try {
        final response = await request();
        return ApiResult.success(mapper(response.data));
      } catch (error) {
        final apiError = ApiErrorParser.parse(error);
        lastError = apiError;

        final isLastAttempt = attempt == policy.maxAttempts - 1;
        if (isLastAttempt || !policy.shouldRetry(apiError)) {
          return ApiResult.failure(apiError);
        }

        await Future<void>.delayed(policy.delayForAttempt(attempt + 1));
      }
    }

    // Unreachable in practice — the loop above always returns — but kept
    // for type-soundness since the analyzer can't prove that statically.
    return ApiResult.failure(
      lastError ??
          const ApiException(
            type: ApiErrorType.unknown,
            message: 'Unexpected error occurred.',
          ),
    );
  }
}
