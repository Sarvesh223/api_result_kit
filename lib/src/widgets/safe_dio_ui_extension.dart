import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../models/api_result.dart';
import '../parser/api_error_parser.dart';
import 'api_error_handler.dart';

/// Adds `.safeRequestHandled` to any [Dio] instance — like
/// `SafeDioCall.safeRequest`, but it *also* shows the right error UI
/// automatically via [ApiErrorHandler.handle] when the call fails, so you
/// no longer have to write `result.maybeWhen(failure: ...)` after every
/// single API call.
///
/// Lives in a separate file from `safe_dio_extension.dart` (which stays
/// Flutter-free) because this one needs a [BuildContext] to know where to
/// show the snackbar / trigger the auth redirect.
///
/// ```dart
/// // Before (still works, full control):
/// final result = await dio.safeRequest(() => dio.get('/me'), UserModel.fromJson);
/// result.maybeWhen(
///   failure: (e) => ApiErrorHandler.handle(context, e, onRetry: _retry),
///   orElse: () {},
/// );
///
/// // After (one line, error UI is automatic):
/// final result = await dio.safeRequestHandled(
///   context,
///   () => dio.get('/me'),
///   UserModel.fromJson,
///   onRetry: _retry,
/// );
/// // result is still an ApiResult<T> — use it normally for the success case:
/// result.maybeWhen(success: (user) => setState(() => _user = user), orElse: () {});
/// ```
extension SafeDioCallWithUI on Dio {
  /// Same contract as `safeRequest`, except on failure it immediately
  /// calls [ApiErrorHandler.handle] for you (snackbar / retry-snackbar /
  /// auth-redirect, chosen the same way it always was). [ApiErrorType
  /// .inline] and [ApiErrorType.cancelled] still render nothing here —
  /// inline errors are still expected to be handled by the caller (e.g. by
  /// inspecting `result.errorOrNull` for form field errors), since there's
  /// no single right place to draw them automatically.
  ///
  /// Pass [onRetry] to get a "Retry" action on retryable errors
  /// (network/server) — it's typically just `() => _loadSomething(...)`.
  ///
  /// Pass [showErrorUi] to opt a single call out of the automatic UI (for
  /// example a background/silent prefetch) while still getting normalized
  /// parsing.
  Future<ApiResult<T>> safeRequestHandled<T>(
    BuildContext context,
    Future<Response<dynamic>> Function() request,
    T Function(dynamic data) mapper, {
    VoidCallback? onRetry,
    bool showErrorUi = true,
  }) async {
    try {
      final response = await request();
      return ApiResult.success(mapper(response.data));
    } catch (error) {
      final result = ApiResult<T>.failure(ApiErrorParser.parse(error));
      if (showErrorUi && context.mounted) {
        result.maybeWhen(
          failure: (e) => ApiErrorHandler.handle(context, e, onRetry: onRetry),
          orElse: () {},
        );
      }
      return result;
    }
  }
}
