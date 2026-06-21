import 'error_type.dart';

/// A normalized, UI-friendly representation of an API failure.
///
/// Whatever the backend originally sent — a FastAPI `{"detail": ...}` blob,
/// an Express `{"message": ...}` payload, a raw socket timeout — by the time
/// it reaches your widgets it should look like this.
class ApiException implements Exception {
  const ApiException({
    required this.type,
    required this.message,
    this.statusCode,
    this.fieldErrors,
    this.raw,
    this.retryable = false,
  });

  /// The normalized error category.
  final ApiErrorType type;

  /// A short, human-readable, already-localizable-ready message safe to
  /// show directly in the UI. Never the raw backend string unless that
  /// string was already deemed user-safe by [ApiErrorParser].
  final String message;

  /// The original HTTP status code, if one exists (absent for pure network
  /// failures like a DNS error or timeout).
  final int? statusCode;

  /// Field name -> list of error messages, populated only when
  /// [type] is [ApiErrorType.validation].
  ///
  /// Example: `{"email": ["Enter a valid email address"]}`
  final Map<String, List<String>>? fieldErrors;

  /// The original, un-normalized error/exception/response body. Kept around
  /// for logging and crash reporting — never shown to the user directly.
  final Object? raw;

  /// Whether retrying the same request again is a reasonable thing to
  /// suggest to the user (true for network/server errors, false for
  /// validation/auth/not-found).
  final bool retryable;

  /// The recommended way to surface this error in the UI. Screens are free
  /// to ignore this and roll their own handling.
  ErrorDisplayMode get suggestedDisplay => switch (type) {
        ApiErrorType.network => ErrorDisplayMode.retrySnackbar,
        ApiErrorType.server => ErrorDisplayMode.retrySnackbar,
        ApiErrorType.auth => ErrorDisplayMode.fullScreenRedirect,
        ApiErrorType.validation => ErrorDisplayMode.inline,
        ApiErrorType.notFound => ErrorDisplayMode.inline,
        ApiErrorType.cancelled => ErrorDisplayMode.silent,
        ApiErrorType.unknown => ErrorDisplayMode.snackbar,
      };

  /// Convenience getter — true only when [type] is [ApiErrorType.validation]
  /// and there is at least one field error.
  bool get hasFieldErrors => fieldErrors != null && fieldErrors!.isNotEmpty;

  /// Flattens [fieldErrors] into a single display string, e.g. for a
  /// top-of-form summary banner. Returns null if there are no field errors.
  String? get flattenedFieldErrors {
    if (!hasFieldErrors) return null;
    return fieldErrors!.entries
        .map((e) => '${e.key}: ${e.value.join(', ')}')
        .join('\n');
  }

  ApiException copyWith({
    ApiErrorType? type,
    String? message,
    int? statusCode,
    Map<String, List<String>>? fieldErrors,
    Object? raw,
    bool? retryable,
  }) {
    return ApiException(
      type: type ?? this.type,
      message: message ?? this.message,
      statusCode: statusCode ?? this.statusCode,
      fieldErrors: fieldErrors ?? this.fieldErrors,
      raw: raw ?? this.raw,
      retryable: retryable ?? this.retryable,
    );
  }

  @override
  String toString() =>
      'ApiException(type: $type, statusCode: $statusCode, message: $message)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApiException &&
          runtimeType == other.runtimeType &&
          type == other.type &&
          message == other.message &&
          statusCode == other.statusCode;

  @override
  int get hashCode => Object.hash(type, message, statusCode);
}
