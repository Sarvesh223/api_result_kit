import '../../models/api_exception.dart';
import '../../models/error_type.dart';
import '../../models/snackbar_style.dart';
import '../../utils/api_result_kit_navigator.dart';
import 'rich_snackbar.dart';

/// The "just make it work" default: turns a normalized [ApiException] into
/// the right [RichSnackbar] automatically — no `context`, no per-screen
/// wiring, no manual variant/message mapping.
///
/// Pass this straight into [SafeDioInterceptor]:
///
/// ```dart
/// dio.interceptors.add(
///   SafeDioInterceptor(
///     dio: dio,
///     onApiError: showDefaultErrorSnackbar, // <-- one line, done
///   ),
/// );
/// ```
///
/// Every failed request anywhere in the app now surfaces a themed
/// snackbar automatically, using [ApiException.suggestedDisplay] to pick
/// variant/layout, and [ApiResultKitNavigator.context] to find a place to
/// show it. Validation errors and cancelled requests are intentionally
/// skipped here (see below), since those are normally handled inline by
/// the screen that triggered them, not as a global popup.
///
/// Want different copy, styling, or behavior? Don't edit this function —
/// write your own `void Function(ApiException)` with the same signature
/// and pass that to `onApiError` instead. This function is just a
/// reasonable default, not a required path.
void showDefaultErrorSnackbar(ApiException error) {
  // Cancelled requests are deliberate (e.g. a superseded search query) —
  // never worth interrupting the user about.
  if (error.type == ApiErrorType.cancelled) return;

  // Validation errors are almost always tied to a specific form/field —
  // a global toast with no visible field context isn't useful. Let the
  // screen that made the call handle these via ApiResult.errorOrNull /
  // ApiResultBuilder instead.
  if (error.type == ApiErrorType.validation) return;

  final context = ApiResultKitNavigator.context;
  if (context == null) return; // app not mounted yet — nothing to show on

  switch (error.suggestedDisplay) {
    case ErrorDisplayMode.retrySnackbar:
      RichSnackbar.error(
        context,
        title: _titleFor(error.type),
        message: error.message,
        position: SnackbarPosition.top,
      );
    case ErrorDisplayMode.snackbar:
      RichSnackbar.warning(
        context,
        title: _titleFor(error.type),
        message: error.message,
        position: SnackbarPosition.top,
      );
    case ErrorDisplayMode.fullScreenRedirect:
      // This package doesn't know your app's login route, so it can't
      // navigate for you — but it *can* tell the user what's happening
      // while you wire up the actual redirect (e.g. in this same
      // onApiError callback, alongside calling this function).
      RichSnackbar.error(
        context,
        title: _titleFor(error.type),
        message: error.message,
        position: SnackbarPosition.top,
        duration: const Duration(seconds: 6),
      );
    case ErrorDisplayMode.inline:
    case ErrorDisplayMode.silent:
      // Nothing to do globally — these are intentionally handled by the
      // calling screen, not as a popup.
      break;
  }
}

String _titleFor(ApiErrorType type) => switch (type) {
      ApiErrorType.network => 'No connection',
      ApiErrorType.server => 'Something went wrong',
      ApiErrorType.auth => 'Session expired',
      ApiErrorType.notFound => 'Not found',
      ApiErrorType.unknown => 'Unexpected error',
      ApiErrorType.validation => 'Check your input',
      ApiErrorType.cancelled => 'Cancelled',
    };

/// Combines [showDefaultErrorSnackbar] with your own callback, so you
/// don't have to lose the automatic snackbar just to add app-specific
/// behavior (most commonly: redirecting to a login screen on
/// [ApiErrorType.auth]).
///
/// ```dart
/// SafeDioInterceptor(
///   dio: dio,
///   onApiError: withDefaultErrorSnackbar((error) {
///     if (error.type == ApiErrorType.auth) {
///       ApiResultKitNavigator.key.currentState
///           ?.pushNamedAndRemoveUntil('/login', (route) => false);
///     }
///   }),
/// );
/// ```
void Function(ApiException) withDefaultErrorSnackbar(
  void Function(ApiException error) andThen,
) {
  return (error) {
    showDefaultErrorSnackbar(error);
    andThen(error);
  };
}
