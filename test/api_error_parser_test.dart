import 'package:api_result_kit/api_result_kit.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _dioError({
  required int? statusCode,
  dynamic data,
  DioExceptionType type = DioExceptionType.badResponse,
}) {
  final requestOptions = RequestOptions(path: '/test');
  return DioException(
    requestOptions: requestOptions,
    type: type,
    response: statusCode == null
        ? null
        : Response(
            requestOptions: requestOptions,
            statusCode: statusCode,
            data: data,
          ),
  );
}

void main() {
  // NOTE on test ordering: ApiErrorParser.addMessageParser /
  // addFieldErrorParser register onto static lists that are never
  // cleared between tests (the source has no `reset()`/`clear()`). Tests
  // in the "no recognizable body shape" cases below assume no custom
  // parser has been registered yet, so they're placed before the
  // "custom parser hooks" group, which is the only group that registers
  // any. If you add more tests that register custom parsers, either add
  // them after this point too, or be aware they'll affect every test
  // that runs after them in the same process.
  group('ApiErrorParser — network-level errors', () {
    test('connectionTimeout maps to ApiErrorType.network and is retryable', () {
      final error = ApiErrorParser.parse(
        _dioError(statusCode: null, type: DioExceptionType.connectionTimeout),
      );
      expect(error.type, ApiErrorType.network);
      expect(error.retryable, isTrue);
    });

    test('sendTimeout maps to ApiErrorType.network and is retryable', () {
      final error = ApiErrorParser.parse(
        _dioError(statusCode: null, type: DioExceptionType.sendTimeout),
      );
      expect(error.type, ApiErrorType.network);
      expect(error.retryable, isTrue);
    });

    test('receiveTimeout maps to ApiErrorType.network and is retryable', () {
      final error = ApiErrorParser.parse(
        _dioError(statusCode: null, type: DioExceptionType.receiveTimeout),
      );
      expect(error.type, ApiErrorType.network);
      expect(error.retryable, isTrue);
    });

    test('connectionError maps to ApiErrorType.network and is retryable', () {
      final error = ApiErrorParser.parse(
        _dioError(statusCode: null, type: DioExceptionType.connectionError),
      );
      expect(error.type, ApiErrorType.network);
      expect(error.retryable, isTrue);
    });

    test('badCertificate maps to ApiErrorType.network but is NOT retryable', () {
      // Different branch than the timeout/connectionError group above —
      // a bad cert is a trust problem, not a transient blip, so retrying
      // automatically would just fail again.
      final error = ApiErrorParser.parse(
        _dioError(statusCode: null, type: DioExceptionType.badCertificate),
      );
      expect(error.type, ApiErrorType.network);
      expect(error.retryable, isFalse);
    });

    test('cancel maps to ApiErrorType.cancelled', () {
      final error = ApiErrorParser.parse(
        _dioError(statusCode: null, type: DioExceptionType.cancel),
      );
      expect(error.type, ApiErrorType.cancelled);
      expect(error.suggestedDisplay, ErrorDisplayMode.silent);
    });
  });

  group('ApiErrorParser — FastAPI shapes', () {
    test('401 with {"detail": "..."} maps to auth with humanized message', () {
      final error = ApiErrorParser.parse(
        _dioError(statusCode: 401, data: {'detail': 'Could not validate credentials'}),
      );
      expect(error.type, ApiErrorType.auth);
      expect(error.statusCode, 401);
      expect(error.message, 'Your session has expired. Please log in again.');
    });

    test('403 maps to auth with a distinct "permission" message from 401', () {
      // Same ApiErrorType as 401, but the parser branches on the exact
      // status code to pick a different human-readable message — worth
      // pinning down explicitly so the two don't silently collapse.
      final error = ApiErrorParser.parse(
        _dioError(statusCode: 403, data: {'detail': 'Forbidden'}),
      );
      expect(error.type, ApiErrorType.auth);
      expect(error.statusCode, 403);
      expect(error.message, "You don't have permission to do that.");
    });

    test('401 with a null response body does not throw and still maps to auth', () {
      final error = ApiErrorParser.parse(_dioError(statusCode: 401, data: null));
      expect(error.type, ApiErrorType.auth);
      expect(error.message, 'Your session has expired. Please log in again.');
    });

    test('422 with FastAPI validation list populates fieldErrors', () {
      final error = ApiErrorParser.parse(
        _dioError(
          statusCode: 422,
          data: {
            'detail': [
              {'loc': ['body', 'email'], 'msg': 'invalid email format'},
              {'loc': ['body', 'password'], 'msg': 'too short'},
            ],
          },
        ),
      );

      expect(error.type, ApiErrorType.validation);
      expect(error.fieldErrors, {
        'email': ['invalid email format'],
        'password': ['too short'],
      });
    });

    test('422 FastAPI detail list skips malformed items instead of throwing', () {
      // One well-formed item, one missing "loc", one missing "msg", one
      // that isn't a Map at all — only the well-formed item should
      // survive into fieldErrors, and parsing must not crash on the rest.
      final error = ApiErrorParser.parse(
        _dioError(
          statusCode: 422,
          data: {
            'detail': [
              {'loc': ['body', 'email'], 'msg': 'invalid email format'},
              {'msg': 'missing loc entirely'},
              {'loc': ['body', 'password']},
              'not a map',
            ],
          },
        ),
      );

      expect(error.type, ApiErrorType.validation);
      expect(error.fieldErrors, {
        'email': ['invalid email format'],
      });
    });

    test('422 with an empty FastAPI detail list falls back to a plain message', () {
      final error = ApiErrorParser.parse(
        _dioError(statusCode: 422, data: {'detail': <Map<String, dynamic>>[]}),
      );

      expect(error.type, ApiErrorType.validation);
      expect(error.fieldErrors, isNull);
      expect(error.message, 'Invalid request.');
    });
  });

  group('ApiErrorParser — Express shapes', () {
    test('400 with {"message": "..."} surfaces the message', () {
      final error = ApiErrorParser.parse(
        _dioError(statusCode: 400, data: {'message': 'Email already registered'}),
      );
      expect(error.type, ApiErrorType.validation);
      expect(error.message, 'Email already registered');
    });

    test('422 with {"errors": {"field": "msg"}} populates fieldErrors', () {
      final error = ApiErrorParser.parse(
        _dioError(
          statusCode: 422,
          data: {
            'errors': {
              'email': 'must be a valid email',
              'age': ['must be a number', 'must be positive'],
            },
          },
        ),
      );

      expect(error.fieldErrors, {
        'email': ['must be a valid email'],
        'age': ['must be a number', 'must be positive'],
      });
    });

    test('blank/whitespace-only "detail" is skipped in favor of "message"', () {
      // _extractMessage should treat an empty or whitespace-only string
      // the same as "not present" and keep falling through the chain.
      final error = ApiErrorParser.parse(
        _dioError(
          statusCode: 400,
          data: {'detail': '   ', 'message': 'Real message here'},
        ),
      );
      expect(error.message, 'Real message here');
    });

    test('falls back to "error" key when neither detail nor message is present', () {
      final error = ApiErrorParser.parse(
        _dioError(statusCode: 400, data: {'error': 'Something went sideways'}),
      );
      expect(error.message, 'Something went sideways');
    });

    test('400 with an unrecognized body shape falls back to the generic message', () {
      final error = ApiErrorParser.parse(
        _dioError(statusCode: 400, data: {'totally_unrelated_key': 123}),
      );
      expect(error.type, ApiErrorType.validation);
      expect(error.fieldErrors, isNull);
      expect(error.message, 'Invalid request.');
    });

    test('400 with a null body does not throw and falls back to the generic message', () {
      final error = ApiErrorParser.parse(_dioError(statusCode: 400, data: null));
      expect(error.type, ApiErrorType.validation);
      expect(error.message, 'Invalid request.');
    });
  });

  group('ApiErrorParser — generic status codes', () {
    test('404 maps to notFound', () {
      final error = ApiErrorParser.parse(_dioError(statusCode: 404, data: {}));
      expect(error.type, ApiErrorType.notFound);
    });

    test('500 maps to server and is retryable', () {
      final error = ApiErrorParser.parse(_dioError(statusCode: 500, data: {}));
      expect(error.type, ApiErrorType.server);
      expect(error.retryable, isTrue);
    });

    test('408 maps to network (timeout) and is retryable, distinct from 5xx', () {
      final error = ApiErrorParser.parse(_dioError(statusCode: 408, data: {}));
      expect(error.type, ApiErrorType.network);
      expect(error.statusCode, 408);
      expect(error.retryable, isTrue);
    });

    test('429 maps to server (rate limited) and is retryable', () {
      final error = ApiErrorParser.parse(_dioError(statusCode: 429, data: {}));
      expect(error.type, ApiErrorType.server);
      expect(error.statusCode, 429);
      expect(error.retryable, isTrue);
    });

    test('an unrecognized status code (e.g. 418) falls back to unknown and retryable', () {
      final error = ApiErrorParser.parse(_dioError(statusCode: 418, data: {}));
      expect(error.type, ApiErrorType.unknown);
      expect(error.statusCode, 418);
      expect(error.retryable, isTrue);
    });

    test('502/503 also map to server, not just 500', () {
      for (final code in [502, 503]) {
        final error = ApiErrorParser.parse(_dioError(statusCode: code, data: {}));
        expect(error.type, ApiErrorType.server, reason: 'status $code');
        expect(error.retryable, isTrue, reason: 'status $code');
      }
    });

    test('unrecognized error type falls back to unknown without throwing', () {
      final error = ApiErrorParser.parse(Exception('something weird'));
      expect(error.type, ApiErrorType.unknown);
    });

    test('parsing a plain String error does not throw and falls back to unknown', () {
      final error = ApiErrorParser.parse('just a raw string, not an Exception');
      expect(error.type, ApiErrorType.unknown);
      expect(error.retryable, isTrue);
    });

    test('parsing an already-normalized ApiException returns it unchanged', () {
      // ApiErrorParser.parse is meant to be safe to call on its own
      // output (e.g. when chained through multiple layers) — it should
      // short-circuit and return the same instance, not re-wrap it.
      const original = ApiException(
        type: ApiErrorType.validation,
        message: 'Already normalized',
        fieldErrors: {'email': ['bad']},
      );
      final result = ApiErrorParser.parse(original);
      expect(result, same(original));
    });
  });

  group('ApiErrorParser — custom parser hooks', () {
    test('addMessageParser is consulted for unrecognized body shapes', () {
      ApiErrorParser.addMessageParser((body) {
        if (body is Map && body['custom_msg'] is String) {
          return body['custom_msg'] as String;
        }
        return null;
      });

      final error = ApiErrorParser.parse(
        _dioError(statusCode: 400, data: {'custom_msg': 'Custom backend message'}),
      );

      expect(error.message, 'Custom backend message');
    });

    test('addFieldErrorParser is consulted when no built-in shape matches', () {
      ApiErrorParser.addFieldErrorParser((body) {
        if (body is Map && body['violations'] is Map) {
          final violations = body['violations'] as Map;
          return violations.map(
            (key, value) => MapEntry(key.toString(), [value.toString()]),
          );
        }
        return null;
      });

      final error = ApiErrorParser.parse(
        _dioError(
          statusCode: 422,
          data: {
            'violations': {'username': 'already taken'},
          },
        ),
      );

      expect(error.type, ApiErrorType.validation);
      expect(error.fieldErrors, {'username': ['already taken']});
    });

    test('built-in FastAPI/Express shapes take priority over a registered custom parser', () {
      // A custom message parser should only ever be a fallback — when
      // the body already matches a known shape (here: FastAPI "detail"),
      // the built-in extraction wins and the custom parser is never
      // reached for the message.
      var customParserWasCalled = false;
      ApiErrorParser.addMessageParser((body) {
        customParserWasCalled = true;
        return 'should not be used';
      });

      final error = ApiErrorParser.parse(
        _dioError(statusCode: 400, data: {'detail': 'Native FastAPI message'}),
      );

      expect(error.message, 'Native FastAPI message');
      expect(customParserWasCalled, isFalse);
    });
  });
}