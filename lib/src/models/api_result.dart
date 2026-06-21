import 'api_exception.dart';

/// A typed result of an API call: either a [ApiSuccess] carrying data of
/// type [T], or an [ApiFailure] carrying a normalized [ApiException].
///
/// This is intentionally a plain sealed class (no code generation, no
/// `freezed` dependency) so the package stays lightweight and build_runner
/// free. Dart 3's exhaustive `switch` makes this just as safe.
sealed class ApiResult<T> {
  const ApiResult();

  /// Creates a successful result wrapping [data].
  factory ApiResult.success(T data) = ApiSuccess<T>;

  /// Creates a failed result wrapping [error].
  factory ApiResult.failure(ApiException error) = ApiFailure<T>;

  bool get isSuccess => this is ApiSuccess<T>;
  bool get isFailure => this is ApiFailure<T>;

  /// Exhaustive pattern-match. The Dart analyzer will flag a missing case
  /// at compile time if a new result variant is ever added.
  R when<R>({
    required R Function(T data) success,
    required R Function(ApiException error) failure,
  }) {
    return switch (this) {
      ApiSuccess<T>(data: final d) => success(d),
      ApiFailure<T>(error: final e) => failure(e),
    };
  }

  /// Like [when], but lets you omit either branch and fall back to
  /// [orElse]. Handy in widgets that only care about one outcome.
  R maybeWhen<R>({
    R Function(T data)? success,
    R Function(ApiException error)? failure,
    required R Function() orElse,
  }) {
    return switch (this) {
      ApiSuccess<T>(data: final d) => success?.call(d) ?? orElse(),
      ApiFailure<T>(error: final e) => failure?.call(e) ?? orElse(),
    };
  }

  /// Transforms the success value, leaving a failure untouched.
  ApiResult<R> map<R>(R Function(T data) transform) {
    return switch (this) {
      ApiSuccess<T>(data: final d) => ApiResult.success(transform(d)),
      ApiFailure<T>(error: final e) => ApiResult.failure(e),
    };
  }

  /// Chains another [ApiResult]-returning operation onto a success value.
  /// If this is already a failure, it's passed through unchanged.
  Future<ApiResult<R>> flatMap<R>(
    Future<ApiResult<R>> Function(T data) transform,
  ) async {
    return switch (this) {
      ApiSuccess<T>(data: final d) => await transform(d),
      ApiFailure<T>(error: final e) => ApiResult.failure(e),
    };
  }

  /// Returns the success value, or null if this is a failure.
  T? get dataOrNull => switch (this) {
        ApiSuccess<T>(data: final d) => d,
        ApiFailure<T>() => null,
      };

  /// Returns the error, or null if this is a success.
  ApiException? get errorOrNull => switch (this) {
        ApiSuccess<T>() => null,
        ApiFailure<T>(error: final e) => e,
      };

  /// Runs [onSuccess] or [onFailure] purely as a side effect, then returns
  /// this same result unchanged — useful for logging/analytics in a chain.
  ApiResult<T> tap({
    void Function(T data)? onSuccess,
    void Function(ApiException error)? onFailure,
  }) {
    switch (this) {
      case ApiSuccess<T>(data: final d):
        onSuccess?.call(d);
      case ApiFailure<T>(error: final e):
        onFailure?.call(e);
    }
    return this;
  }
}

/// The success variant of [ApiResult].
final class ApiSuccess<T> extends ApiResult<T> {
  const ApiSuccess(this.data);

  final T data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApiSuccess<T> && runtimeType == other.runtimeType && data == other.data;

  @override
  int get hashCode => data.hashCode;

  @override
  String toString() => 'ApiSuccess($data)';
}

/// The failure variant of [ApiResult].
final class ApiFailure<T> extends ApiResult<T> {
  const ApiFailure(this.error);

  final ApiException error;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApiFailure<T> && runtimeType == other.runtimeType && error == other.error;

  @override
  int get hashCode => error.hashCode;

  @override
  String toString() => 'ApiFailure($error)';
}
