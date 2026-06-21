import 'package:api_result_kit/api_result_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiResult', () {
    test('success wraps data and isSuccess is true', () {
      final result = ApiResult<int>.success(42);

      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
      expect(result.dataOrNull, 42);
      expect(result.errorOrNull, isNull);
    });

    test('failure wraps error and isFailure is true', () {
      const error = ApiException(
        type: ApiErrorType.network,
        message: 'No connection',
      );
      final result = ApiResult<int>.failure(error);

      expect(result.isFailure, isTrue);
      expect(result.isSuccess, isFalse);
      expect(result.dataOrNull, isNull);
      expect(result.errorOrNull, error);
    });

    test('when() dispatches to the correct branch', () {
      final success = ApiResult<int>.success(1);
      final failure = ApiResult<int>.failure(
        const ApiException(type: ApiErrorType.unknown, message: 'oops'),
      );

      expect(
        success.when(success: (d) => 'got $d', failure: (e) => 'err'),
        'got 1',
      );
      expect(
        failure.when(success: (d) => 'got $d', failure: (e) => 'err: ${e.message}'),
        'err: oops',
      );
    });

    test('map() transforms success value and leaves failure untouched', () {
      final success = ApiResult<int>.success(2).map((d) => d * 10);
      expect(success.dataOrNull, 20);

      const error = ApiException(type: ApiErrorType.server, message: 'down');
      final failure = ApiResult<int>.failure(error).map((d) => d * 10);
      expect(failure.errorOrNull, error);
    });

    test('flatMap() chains success and short-circuits on failure', () async {
      final success = await ApiResult<int>.success(3)
          .flatMap((d) async => ApiResult.success(d + 1));
      expect(success.dataOrNull, 4);

      const error = ApiException(type: ApiErrorType.auth, message: 'expired');
      final failure = await ApiResult<int>.failure(error)
          .flatMap((d) async => ApiResult.success(d + 1));
      expect(failure.errorOrNull, error);
    });

    test('tap() runs side effects without altering the result', () {
      var sideEffect = 0;
      final result = ApiResult<int>.success(5)
        ..tap(onSuccess: (d) => sideEffect = d);

      expect(sideEffect, 5);
      expect(result.dataOrNull, 5);
    });

    test('tap() runs onFailure for a failure and leaves it untouched', () {
      ApiException? captured;
      const error = ApiException(type: ApiErrorType.notFound, message: 'gone');
      final result = ApiResult<int>.failure(error)
        ..tap(onFailure: (e) => captured = e);

      expect(captured, error);
      expect(result.errorOrNull, error);
    });

    test('tap() returns the same result instance for chaining', () {
      final original = ApiResult<int>.success(7);
      final returned = original.tap(onSuccess: (_) {});
      expect(returned, same(original));
    });

    test('tap() ignores a null onSuccess/onFailure for the branch that does not match', () {
      // Calling tap() on a success with only onFailure set (or vice
      // versa) should be a no-op for that branch, not a crash.
      expect(
        () => ApiResult<int>.success(1).tap(onFailure: (_) {}),
        returnsNormally,
      );
      expect(
        () => ApiResult<int>.failure(
          const ApiException(type: ApiErrorType.unknown, message: 'x'),
        ).tap(onSuccess: (_) {}),
        returnsNormally,
      );
    });

    test('maybeWhen() uses the matching branch when provided', () {
      final success = ApiResult<int>.success(10);
      expect(
        success.maybeWhen(success: (d) => 'value: $d', orElse: () => 'fallback'),
        'value: 10',
      );

      final failure = ApiResult<int>.failure(
        const ApiException(type: ApiErrorType.server, message: 'down'),
      );
      expect(
        failure.maybeWhen(failure: (e) => 'failed: ${e.message}', orElse: () => 'fallback'),
        'failed: down',
      );
    });

    test('maybeWhen() falls back to orElse when the matching branch is omitted', () {
      final success = ApiResult<int>.success(10);
      expect(
        success.maybeWhen(failure: (e) => 'failed', orElse: () => 'fallback'),
        'fallback',
      );

      final failure = ApiResult<int>.failure(
        const ApiException(type: ApiErrorType.server, message: 'down'),
      );
      expect(
        failure.maybeWhen(success: (d) => 'got $d', orElse: () => 'fallback'),
        'fallback',
      );
    });

    test('map() can change the generic type, not just transform within it', () {
      final result = ApiResult<int>.success(99).map((d) => 'value-$d');
      expect(result.dataOrNull, 'value-99');
      expect(result, isA<ApiResult<String>>());
    });

    test('flatMap() short-circuits even when the transform itself returns a failure', () async {
      // Confirms flatMap doesn't assume the chained call always
      // succeeds — a success can still end up as a failure after
      // flatMap if the transform itself produces one.
      const chainedError = ApiException(type: ApiErrorType.server, message: 'chained failure');
      final result = await ApiResult<int>.success(1).flatMap(
        (d) async => ApiResult<String>.failure(chainedError),
      );
      expect(result.isFailure, isTrue);
      expect(result.errorOrNull, chainedError);
    });

    test('ApiResult.success equality and hashCode are value-based', () {
      expect(ApiResult<int>.success(1), ApiResult<int>.success(1));
      expect(ApiResult<int>.success(1).hashCode, ApiResult<int>.success(1).hashCode);
      expect(ApiResult<int>.success(1) == ApiResult<int>.success(2), isFalse);
    });

    test('ApiResult.failure equality and hashCode are value-based', () {
      const error = ApiException(type: ApiErrorType.network, message: 'x');
      expect(ApiResult<int>.failure(error), ApiResult<int>.failure(error));
      expect(
        ApiResult<int>.failure(error).hashCode,
        ApiResult<int>.failure(error).hashCode,
      );

      const otherError = ApiException(type: ApiErrorType.server, message: 'y');
      expect(
        ApiResult<int>.failure(error) == ApiResult<int>.failure(otherError),
        isFalse,
      );
    });

    test('a success and a failure of the same generic type are never equal', () {
      const error = ApiException(type: ApiErrorType.unknown, message: 'x');
      expect(ApiResult<int>.success(1) == ApiResult<int>.failure(error), isFalse);
    });

    test('toString() is informative for both success and failure', () {
      expect(ApiResult<int>.success(3).toString(), contains('3'));
      const error = ApiException(type: ApiErrorType.notFound, message: 'missing');
      expect(ApiResult<int>.failure(error).toString(), contains('missing'));
    });
  });

  group('ApiException', () {
    test('suggestedDisplay maps types correctly', () {
      expect(
        const ApiException(type: ApiErrorType.network, message: '')
            .suggestedDisplay,
        ErrorDisplayMode.retrySnackbar,
      );
      expect(
        const ApiException(type: ApiErrorType.server, message: '')
            .suggestedDisplay,
        ErrorDisplayMode.retrySnackbar,
      );
      expect(
        const ApiException(type: ApiErrorType.auth, message: '')
            .suggestedDisplay,
        ErrorDisplayMode.fullScreenRedirect,
      );
      expect(
        const ApiException(type: ApiErrorType.validation, message: '')
            .suggestedDisplay,
        ErrorDisplayMode.inline,
      );
      expect(
        const ApiException(type: ApiErrorType.notFound, message: '')
            .suggestedDisplay,
        ErrorDisplayMode.inline,
      );
      expect(
        const ApiException(type: ApiErrorType.cancelled, message: '')
            .suggestedDisplay,
        ErrorDisplayMode.silent,
      );
      expect(
        const ApiException(type: ApiErrorType.unknown, message: '')
            .suggestedDisplay,
        ErrorDisplayMode.snackbar,
      );
    });

    test('flattenedFieldErrors formats multi-field errors', () {
      const error = ApiException(
        type: ApiErrorType.validation,
        message: 'invalid',
        fieldErrors: {
          'email': ['Invalid email address'],
          'password': ['Too short', 'Must contain a number'],
        },
      );

      expect(error.hasFieldErrors, isTrue);
      expect(
        error.flattenedFieldErrors,
        'email: Invalid email address\npassword: Too short, Must contain a number',
      );
    });

    test('hasFieldErrors and flattenedFieldErrors are false/null when there are none', () {
      const noFieldErrorsAtAll = ApiException(type: ApiErrorType.network, message: 'x');
      expect(noFieldErrorsAtAll.hasFieldErrors, isFalse);
      expect(noFieldErrorsAtAll.flattenedFieldErrors, isNull);

      const emptyMap = ApiException(
        type: ApiErrorType.validation,
        message: 'x',
        fieldErrors: {},
      );
      expect(emptyMap.hasFieldErrors, isFalse);
      expect(emptyMap.flattenedFieldErrors, isNull);
    });

    test('copyWith() overrides only the specified fields', () {
      const original = ApiException(
        type: ApiErrorType.network,
        message: 'original',
        statusCode: 500,
        retryable: true,
      );

      final copy = original.copyWith(message: 'updated');

      expect(copy.message, 'updated');
      expect(copy.type, ApiErrorType.network); // unchanged
      expect(copy.statusCode, 500); // unchanged
      expect(copy.retryable, isTrue); // unchanged
    });

    test('copyWith() with no arguments returns an equivalent (but new) instance', () {
      const original = ApiException(type: ApiErrorType.server, message: 'x', statusCode: 503);
      final copy = original.copyWith();

      expect(copy, original); // equal by value...
      expect(copy, isNot(same(original))); // ...but a distinct instance
    });

    test('== compares only type, message, and statusCode — not fieldErrors/raw/retryable', () {
      // This is a real, slightly surprising property of the current ==
      // implementation: two exceptions that differ only in fieldErrors,
      // raw, or retryable still compare equal. Pinning this down so a
      // future change to == is a deliberate decision, not an accident.
      const a = ApiException(
        type: ApiErrorType.validation,
        message: 'same message',
        fieldErrors: {'email': ['required']},
        retryable: false,
      );
      const b = ApiException(
        type: ApiErrorType.validation,
        message: 'same message',
        fieldErrors: {'password': ['too short']},
        retryable: true,
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('== returns false when type, message, or statusCode differ', () {
      const base = ApiException(type: ApiErrorType.network, message: 'm', statusCode: 1);
      expect(base == base.copyWith(type: ApiErrorType.server), isFalse);
      expect(base == base.copyWith(message: 'different'), isFalse);
      expect(base == base.copyWith(statusCode: 2), isFalse);
    });

    test('toString() includes type, statusCode, and message', () {
      const error = ApiException(
        type: ApiErrorType.auth,
        message: 'Session expired',
        statusCode: 401,
      );
      final text = error.toString();
      expect(text, contains('ApiErrorType.auth'));
      expect(text, contains('401'));
      expect(text, contains('Session expired'));
    });
  });
}