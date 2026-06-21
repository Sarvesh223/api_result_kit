import 'package:flutter/material.dart';

import '../models/api_exception.dart';
import '../models/error_type.dart';

/// A sensible, theme-aware default error view shown by [ApiResultBuilder]
/// when no custom `onError` builder is supplied.
///
/// Renders differently depending on [ApiException.type] — a compact icon +
/// message for most errors, a slightly more prominent treatment for
/// validation/auth.
class DefaultErrorWidget extends StatelessWidget {
  const DefaultErrorWidget({
    required this.error,
    this.onRetry,
    super.key,
  });

  final ApiException error;

  /// Called when the user taps the retry button. Only shown when
  /// [ApiException.retryable] is true and [onRetry] is provided.
  final VoidCallback? onRetry;

  IconData get _icon => switch (error.type) {
        ApiErrorType.network => Icons.wifi_off_rounded,
        ApiErrorType.auth => Icons.lock_outline_rounded,
        ApiErrorType.validation => Icons.error_outline_rounded,
        ApiErrorType.notFound => Icons.search_off_rounded,
        ApiErrorType.server => Icons.cloud_off_rounded,
        ApiErrorType.cancelled => Icons.cancel_outlined,
        ApiErrorType.unknown => Icons.warning_amber_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon, size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text(
              error.message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            if (error.hasFieldErrors) ...[
              const SizedBox(height: 8),
              Text(
                error.flattenedFieldErrors ?? '',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.error),
              ),
            ],
            if (onRetry != null && error.retryable) ...[
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: onRetry,
                child: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
