import 'dart:async';
import 'dart:typed_data';

import 'package:api_result_kit/api_result_kit.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// A scripted [HttpClientAdapter] for deterministic interceptor tests —
/// no real network calls, no extra test-only package dependency.
///
/// Each call to [fetch] pulls the next [_ScriptedResponse] off a queue you
/// configure per-test, so you can simulate "fails twice, then succeeds",
/// "always 404", etc. without touching the network.
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this._script);

  final List<_ScriptedResponse> _script;

  /// Every [RequestOptions] this adapter was asked to fetch, in order —
  /// lets a test assert how many times Dio actually retried.
  final List<RequestOptions> requestLog = [];

  int _callIndex = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestLog.add(options);

    if (_callIndex >= _script.length) {
      throw StateError(
        'ScriptedAdapter ran out of scripted responses '
        '(call #${_callIndex + 1}, only ${_script.length} scripted). '
        'Add more entries to the script for this test.',
      );
    }

    final scripted = _script[_callIndex];
    _callIndex++;
    return scripted.respond(options);
  }

  @override
  void close({bool force = false}) {}
}

/// One scripted outcome for [_ScriptedAdapter.fetch]: either a successful
/// response body, or a thrown [DioException].
class _ScriptedResponse {
  _ScriptedResponse.success({this.statusCode = 200, this.body = '{}'})
      : throwsError = null;

  _ScriptedResponse.failure(this.throwsError)
      : statusCode = null,
        body = null;

  final int? statusCode;
  final String? body;
  final DioExceptionType? throwsError;

  ResponseBody respond(RequestOptions options) {
    if (throwsError != null) {
      throw DioException(requestOptions: options, type: throwsError!);
    }
    return ResponseBody.fromString(body!, statusCode!, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }
}

/// Builds a [Dio] wired to a [_ScriptedAdapter] and a [SafeDioInterceptor]
/// under test, returning both so a test can assert on adapter call counts
/// alongside the interceptor's behavior.
({Dio dio, _ScriptedAdapter adapter}) _buildHarness({
  required List<_ScriptedResponse> script,
  RetryPolicy retryPolicy = const RetryPolicy(initialDelay: Duration.zero),
  void Function(ApiException error)? onApiError,
  void Function(RequestOptions options, int attempt, int maxAttempts)?
      onRetry,
}) {
  final adapter = _ScriptedAdapter(script);
  final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
  dio.httpClientAdapter = adapter;
  dio.interceptors.add(
    SafeDioInterceptor(
      dio: dio,
      retryPolicy: retryPolicy,
      onApiError: onApiError,
      onRetry: onRetry,
    ),
  );
  return (dio: dio, adapter: adapter);
}

void main() {
  group('SafeDioInterceptor — success path', () {
    test('a request that succeeds on the first try is untouched', () async {
      final harness = _buildHarness(
        script: [_ScriptedResponse.success(statusCode: 200, body: '{"ok":true}')],
      );

      final response = await harness.dio.get<dynamic>('/ping');

      expect(response.statusCode, 200);
      expect(harness.adapter.requestLog, hasLength(1));
    });
  });

  group('SafeDioInterceptor — retry succeeds eventually', () {
    test('retries a 500 and resolves with the retry\'s response', () async {
      final retryCalls = <(int attempt, int maxAttempts)>[];

      final harness = _buildHarness(
        script: [
          _ScriptedResponse.success(statusCode: 500, body: '{}'),
          _ScriptedResponse.success(statusCode: 200, body: '{"ok":true}'),
        ],
        onRetry: (options, attempt, maxAttempts) =>
            retryCalls.add((attempt, maxAttempts)),
      );

      final response = await harness.dio.get<dynamic>('/flaky');

      expect(response.statusCode, 200);
      expect(response.data, {'ok': true});
      // First call failed, second (the retry) succeeded — exactly 2 calls
      // reached the adapter.
      expect(harness.adapter.requestLog, hasLength(2));
      // onRetry fires once, announcing it's about to make attempt 2 of 3
      // (the default RetryPolicy has maxAttempts: 3).
      expect(retryCalls, [(2, 3)]);
    });

    test('a network timeout is retried and can still succeed', () async {
      final harness = _buildHarness(
        script: [
          _ScriptedResponse.failure(DioExceptionType.connectionTimeout),
          _ScriptedResponse.success(statusCode: 200, body: '{"ok":true}'),
        ],
      );

      final response = await harness.dio.get<dynamic>('/slow');

      expect(response.statusCode, 200);
      expect(harness.adapter.requestLog, hasLength(2));
    });

    test('onApiError is NOT called when a retry ultimately succeeds', () async {
      var onApiErrorCallCount = 0;

      final harness = _buildHarness(
        script: [
          _ScriptedResponse.success(statusCode: 500, body: '{}'),
          _ScriptedResponse.success(statusCode: 200, body: '{"ok":true}'),
        ],
        onApiError: (_) => onApiErrorCallCount++,
      );

      await harness.dio.get<dynamic>('/flaky');

      expect(onApiErrorCallCount, 0);
    });
  });

  group('SafeDioInterceptor — retries exhausted', () {
    test('a persistently failing retryable error is retried exactly '
        'maxAttempts - 1 times, then surfaces a normalized ApiException', () async {
      final retryCalls = <(int attempt, int maxAttempts)>[];
      ApiException? capturedError;

      // maxAttempts: 3 means: 1 initial try + 2 retries, all failing.
      final harness = _buildHarness(
        script: List.generate(
          3,
          (_) => _ScriptedResponse.success(statusCode: 500, body: '{}'),
        ),
        retryPolicy: const RetryPolicy(maxAttempts: 3, initialDelay: Duration.zero),
        onRetry: (options, attempt, maxAttempts) =>
            retryCalls.add((attempt, maxAttempts)),
        onApiError: (error) => capturedError = error,
      );

      await expectLater(
        harness.dio.get<dynamic>('/always-down'),
        throwsA(isA<DioException>()),
      );

      // 1 initial attempt + 2 retries = 3 calls total reached the adapter.
      expect(harness.adapter.requestLog, hasLength(3));
      // onRetry fires before retry #2 and retry #3 — exactly 2 times.
      expect(retryCalls, [(2, 3), (3, 3)]);
      // onApiError fires exactly once, with the final normalized error.
      expect(capturedError, isNotNull);
      expect(capturedError!.type, ApiErrorType.server);
    });

    test('the exception thrown to the caller carries a normalized '
        'ApiException, not the raw DioException details', () async {
      final harness = _buildHarness(
        script: List.generate(
          3,
          (_) => _ScriptedResponse.success(statusCode: 500, body: '{}'),
        ),
      );

      try {
        await harness.dio.get<dynamic>('/always-down');
        fail('Expected a DioException to be thrown');
      } on DioException catch (e) {
        // SafeDioInterceptor stores the normalized ApiException in the
        // DioException's `error` field — this is the contract call sites
        // rely on to get typed, parsed errors instead of raw Dio details.
        expect(e.error, isA<ApiException>());
        expect((e.error as ApiException).type, ApiErrorType.server);
        expect((e.error as ApiException).retryable, isTrue);
      }
    });

    test('RetryPolicy.none means a retryable error is never retried', () async {
      var retryCallCount = 0;

      final harness = _buildHarness(
        script: [_ScriptedResponse.success(statusCode: 500, body: '{}')],
        retryPolicy: RetryPolicy.none,
        onRetry: (_, _, _) => retryCallCount++,
      );

      await expectLater(
        harness.dio.get<dynamic>('/down'),
        throwsA(isA<DioException>()),
      );

      expect(harness.adapter.requestLog, hasLength(1));
      expect(retryCallCount, 0);
    });
  });

  group('SafeDioInterceptor — non-retryable errors skip retry entirely', () {
    test('a 404 is never retried, even with a generous RetryPolicy', () async {
      var retryCallCount = 0;
      ApiException? capturedError;

      final harness = _buildHarness(
        script: [_ScriptedResponse.success(statusCode: 404, body: '{}')],
        retryPolicy: const RetryPolicy(maxAttempts: 5, initialDelay: Duration.zero),
        onRetry: (_, _, _) => retryCallCount++,
        onApiError: (error) => capturedError = error,
      );

      await expectLater(
        harness.dio.get<dynamic>('/missing'),
        throwsA(isA<DioException>()),
      );

      expect(harness.adapter.requestLog, hasLength(1));
      expect(retryCallCount, 0);
      expect(capturedError?.type, ApiErrorType.notFound);
    });

    test('a 401 is never retried and onApiError fires once with type auth', () async {
      ApiException? capturedError;

      final harness = _buildHarness(
        script: [_ScriptedResponse.success(statusCode: 401, body: '{}')],
        onApiError: (error) => capturedError = error,
      );

      await expectLater(
        harness.dio.get<dynamic>('/secure'),
        throwsA(isA<DioException>()),
      );

      expect(harness.adapter.requestLog, hasLength(1));
      expect(capturedError?.type, ApiErrorType.auth);
    });

    test('a custom retryIf policy is honored over the default retryable flag', () async {
      // Force retrying on 404s specifically (atypical, but proves the
      // interceptor defers to RetryPolicy.shouldRetry rather than
      // hardcoding which types retry).
      var retryCallCount = 0;

      final harness = _buildHarness(
        script: [
          _ScriptedResponse.success(statusCode: 404, body: '{}'),
          _ScriptedResponse.success(statusCode: 200, body: '{"ok":true}'),
        ],
        retryPolicy: RetryPolicy(
          maxAttempts: 2,
          initialDelay: Duration.zero,
          retryIf: (error) => error.type == ApiErrorType.notFound,
        ),
        onRetry: (_, _, _) => retryCallCount++,
      );

      final response = await harness.dio.get<dynamic>('/custom-retry');

      expect(response.statusCode, 200);
      expect(retryCallCount, 1);
    });
  });

  group('SafeDioInterceptor — onApiError isolation', () {
    test('an exception thrown inside onApiError does not break the pipeline', () async {
      final harness = _buildHarness(
        script: [_ScriptedResponse.success(statusCode: 404, body: '{}')],
        onApiError: (_) => throw StateError('boom — a misbehaving logger'),
      );

      // The request should still fail with the normalized DioException —
      // the onApiError crash must be swallowed, not propagate and replace
      // the real failure (or hang the future).
      await expectLater(
        harness.dio.get<dynamic>('/missing'),
        throwsA(isA<DioException>()),
      );
    });
  });

  group('SafeDioInterceptor — request fidelity through retries', () {
    test('the retried request reuses the same path/method as the original', () async {
      final harness = _buildHarness(
        script: [
          _ScriptedResponse.success(statusCode: 500, body: '{}'),
          _ScriptedResponse.success(statusCode: 200, body: '{"ok":true}'),
        ],
      );

      await harness.dio.get<dynamic>('/profile', queryParameters: {'id': '42'});

      expect(harness.adapter.requestLog, hasLength(2));
      for (final req in harness.adapter.requestLog) {
        expect(req.path, '/profile');
        expect(req.method, 'GET');
        expect(req.queryParameters, {'id': '42'});
      }
    });
  });
}