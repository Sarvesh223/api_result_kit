import 'package:flutter/material.dart';

import '../models/api_exception.dart';
import '../models/error_type.dart';
import '../models/snackbar_style.dart';
import 'snackbar/rich_snackbar.dart';

/// Centralizes the "what do we *do* about this error" decision so every
/// screen in the app reacts the same way to the same error category.
///
/// ```dart
/// final result = await dio.safeRequest(...);
/// result.when(
///   success: (data) => ...,
///   failure: (error) => ApiErrorHandler.handle(context, error, onRetry: _reload),
/// );
/// ```
///
/// Configure [onAuthFailure] once at app startup (e.g. in `main.dart`) to
/// point at your actual auth/login route — by default it pops back to the
/// named route `/login`.
class ApiErrorHandler {
  ApiErrorHandler._();

  /// Override this to customize what happens on an [ApiErrorType.auth]
  /// failure (e.g. clear a token store before navigating).
  static void Function(BuildContext context) onAuthFailure =
      (context) => Navigator.of(context).pushNamedAndRemoveUntil(
            '/login',
            (route) => false,
          );

  /// When true (default), errors are shown with the rich, animated
  /// [RichSnackbar]. Set to false to fall back to the plain Material
  /// [SnackBar] via [ScaffoldMessenger] (e.g. for a screen with no
  /// [Overlay] of its own, which is extremely rare).
  static bool useRichSnackbar = true;

  /// Where rich error/retry snackbars appear by default.
  static SnackbarPosition snackbarPosition = SnackbarPosition.bottom;

  /// The default rich layout for error/retry snackbars.
  static SnackbarLayout snackbarLayout = SnackbarLayout.floatingSmall;

  /// Reacts to [error] using its [ApiException.suggestedDisplay], showing a
  /// snackbar, redirecting to auth, or doing nothing (for inline/silent
  /// cases, which the caller is expected to render itself, e.g. via
  /// [ApiResultBuilder]).
  static void handle(
    BuildContext context,
    ApiException error, {
    VoidCallback? onRetry,
  }) {
    switch (error.suggestedDisplay) {
      case ErrorDisplayMode.retrySnackbar:
        _showError(context, error.message, onRetry: onRetry);
      case ErrorDisplayMode.snackbar:
        _showError(context, error.message);
      case ErrorDisplayMode.fullScreenRedirect:
        onAuthFailure(context);
      case ErrorDisplayMode.inline:
      case ErrorDisplayMode.silent:
        break; // Caller renders inline UI itself, or nothing for cancellations.
    }
  }

  static void _showError(
    BuildContext context,
    String message, {
    VoidCallback? onRetry,
  }) {
    if (useRichSnackbar) {
      RichSnackbar.error(
        context,
        title: message,
        position: snackbarPosition,
        layout: snackbarLayout,
        actionLabel: onRetry != null ? 'Retry' : null,
        onAction: onRetry,
      );
      return;
    }

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: onRetry != null
              ? SnackBarAction(label: 'Retry', onPressed: onRetry)
              : null,
        ),
      );
  }
}
