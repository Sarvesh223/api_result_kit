import 'package:api_result_kit/api_result_kit.dart';
import 'package:dio/dio.dart';



/// Converts raw transport-layer errors (currently: [DioException]) into a
/// normalized [ApiException].
///
/// Out of the box this understands two common backend error shapes:
///
/// FastAPI:
/// ```json
/// { "detail": "Invalid credentials" }
/// { "detail": [ { "loc": ["body", "email"], "msg": "invalid email" } ] }
/// ```
///
/// Express (common conventions):
/// ```json
/// { "message": "Invalid credentials" }
/// { "errors": { "email": "must be a valid email" } }
/// { "errors": { "email": ["must be a valid email", "already taken"] } }
/// ```
///
/// If your backend uses a different shape, register a custom parser via
/// [ApiErrorParser.addBodyParser] — see the README for an example.
class ApiErrorParser {
  ApiErrorParser._();

  /// Custom body-shape parsers, tried in order before falling back to the
  /// built-in FastAPI/Express handling. Each parser should return null if
  /// it doesn't recognize the body shape, so the chain can continue.
  static final List<Map<String, List<String>>? Function(dynamic body)>
      _customFieldErrorParsers = [];

  static final List<String? Function(dynamic body)> _customMessageParsers =
      [];

  /// Registers an additional strategy for extracting a flat error message
  /// from a response body shape this package doesn't recognize natively.
  static void addMessageParser(String? Function(dynamic body) parser) {
    _customMessageParsers.add(parser);
  }

  /// Registers an additional strategy for extracting field-level validation
  /// errors from a response body shape this package doesn't recognize
  /// natively.
  static void addFieldErrorParser(
    Map<String, List<String>>? Function(dynamic body) parser,
  ) {
    _customFieldErrorParsers.add(parser);
  }

  /// Parses any caught error into a normalized [ApiException].
  ///
  /// Safe to call with anything — unrecognized error types fall back to
  /// [ApiErrorType.unknown] rather than throwing.
  static ApiException parse(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) return _fromDioException(error);
    return ApiException(
      type: ApiErrorType.unknown,
      message: 'Something went wrong. Please try again.',
      raw: error,
      retryable: true,
    );
  }

  static ApiException _fromDioException(DioException e) {
    if (e.type == DioExceptionType.cancel) {
      return ApiException(
        type: ApiErrorType.cancelled,
        message: 'Request cancelled.',
        raw: e,
      );
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return ApiException(
        type: ApiErrorType.network,
        message: 'No internet connection. Please check your network.',
        raw: e,
        retryable: true,
      );
    }

    if (e.type == DioExceptionType.badCertificate) {
      return ApiException(
        type: ApiErrorType.network,
        message: 'A secure connection could not be established.',
        raw: e,
      );
    }

    final int? statusCode = e.response?.statusCode;
    final dynamic body = e.response?.data;

    switch (statusCode) {
      case 401:
      case 403:
        return ApiException(
          type: ApiErrorType.auth,
          message: statusCode == 401
              ? 'Your session has expired. Please log in again.'
              : 'You don\'t have permission to do that.',
          statusCode: statusCode,
          raw: body,
        );

      case 400:
      case 422:
        final fieldErrors = _extractFieldErrors(body);
        if (fieldErrors != null && fieldErrors.isNotEmpty) {
          return ApiException(
            type: ApiErrorType.validation,
            message: 'Please check the highlighted fields.',
            statusCode: statusCode,
            fieldErrors: fieldErrors,
            raw: body,
          );
        }
        return ApiException(
          type: ApiErrorType.validation,
          message: _extractMessage(body) ?? 'Invalid request.',
          statusCode: statusCode,
          raw: body,
        );

      case 404:
        return ApiException(
          type: ApiErrorType.notFound,
          message: _extractMessage(body) ?? 'The requested item was not found.',
          statusCode: statusCode,
          raw: body,
        );

      case 408:
        return ApiException(
          type: ApiErrorType.network,
          message: 'The request timed out. Please try again.',
          statusCode: statusCode,
          raw: body,
          retryable: true,
        );

      case 429:
        return ApiException(
          type: ApiErrorType.server,
          message: 'Too many requests. Please slow down and try again.',
          statusCode: statusCode,
          raw: body,
          retryable: true,
        );
    }

    if (statusCode != null && statusCode >= 500) {
      return ApiException(
        type: ApiErrorType.server,
        message: 'Something went wrong on our end. Please try again shortly.',
        statusCode: statusCode,
        raw: body,
        retryable: true,
      );
    }

    return ApiException(
      type: ApiErrorType.unknown,
      message: _extractMessage(body) ?? 'Unexpected error occurred.',
      statusCode: statusCode,
      raw: body,
      retryable: true,
    );
  }

  /// Extracts a flat, user-displayable message from a response body,
  /// trying FastAPI's `detail`, Express's `message`, then any custom
  /// parsers registered via [addMessageParser].
  static String? _extractMessage(dynamic body) {
    if (body is Map) {
      final detail = body['detail'];
      if (detail is String && detail.trim().isNotEmpty) return detail;

      final message = body['message'];
      if (message is String && message.trim().isNotEmpty) return message;

      final error = body['error'];
      if (error is String && error.trim().isNotEmpty) return error;
    }

    for (final parser in _customMessageParsers) {
      final result = parser(body);
      if (result != null) return result;
    }
    return null;
  }

  /// Extracts field -> [messages] validation errors, trying FastAPI's
  /// `detail` list shape, Express's `errors` map shape, then any custom
  /// parsers registered via [addFieldErrorParser].
  static Map<String, List<String>>? _extractFieldErrors(dynamic body) {
    if (body is! Map) return null;

    // FastAPI: {"detail": [{"loc": ["body", "email"], "msg": "..."}]}
    final detail = body['detail'];
    if (detail is List) {
      final fieldErrors = <String, List<String>>{};
      for (final item in detail) {
        if (item is Map && item['loc'] is List && item['msg'] != null) {
          final loc = item['loc'] as List;
          final field = loc.isNotEmpty ? loc.last.toString() : 'general';
          fieldErrors.putIfAbsent(field, () => []).add(item['msg'].toString());
        }
      }
      if (fieldErrors.isNotEmpty) return fieldErrors;
    }

    // Express convention: {"errors": {"email": "msg"}} or {"email": ["a","b"]}
    final errors = body['errors'];
    if (errors is Map) {
      final fieldErrors = <String, List<String>>{};
      errors.forEach((key, value) {
        if (value is List) {
          fieldErrors[key.toString()] = value.map((v) => v.toString()).toList();
        } else if (value != null) {
          fieldErrors[key.toString()] = [value.toString()];
        }
      });
      if (fieldErrors.isNotEmpty) return fieldErrors;
    }

    for (final parser in _customFieldErrorParsers) {
      final result = parser(body);
      if (result != null && result.isNotEmpty) return result;
    }
    return null;
  }
}
