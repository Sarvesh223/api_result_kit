/// The normalized category of an API error.
///
/// Regardless of whether the backend is FastAPI, Express, or anything else
/// speaking REST/JSON, every failure gets bucketed into one of these so the
/// UI layer can react consistently across the whole app.
enum ApiErrorType {
  /// No connectivity, DNS failure, connect/receive timeout.
  network,

  /// 401 / 403 — the session is invalid or the user lacks permission.
  auth,

  /// 422 / 400 with field-level validation errors attached.
  validation,

  /// 404 — the requested resource does not exist.
  notFound,

  /// 5xx — the backend itself failed.
  server,

  /// Anything that doesn't cleanly map to the above.
  unknown,

  /// The client cancelled the request itself (e.g. a previous search query
  /// was superseded). Almost never something you want to show the user.
  cancelled,
}

/// Suggested *shape* of UI feedback for a given [ApiErrorType].
///
/// This is a recommendation, not a mandate — every field on [ApiException]
/// is still available if a screen needs custom handling for a specific
/// error. See [ApiException.suggestedDisplay].
enum ErrorDisplayMode {
  /// Plain, dismissible snackbar. Good for "unknown" / minor failures.
  snackbar,

  /// Snackbar with a "Retry" action. Good for transient network/server errors.
  retrySnackbar,

  /// Rendered inline near the relevant widget/form field (e.g. validation).
  inline,

  /// The session is gone — kick the user back to a login/auth screen.
  fullScreenRedirect,

  /// Suppress UI feedback entirely (used for [ApiErrorType.cancelled]).
  silent,
}
