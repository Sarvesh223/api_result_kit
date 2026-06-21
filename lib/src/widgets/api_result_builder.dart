import 'package:flutter/material.dart';

import '../models/api_exception.dart';
import '../models/api_result.dart';
import 'default_error_widget.dart';

/// Declaratively renders an [ApiResult] without manual `if/else` branching.
///
/// ```dart
/// ApiResultBuilder<UserModel>(
///   result: state.userResult,
///   onSuccess: (user) => UserProfileView(user: user),
///   onRetry: () => viewModel.reload(),
/// )
/// ```
///
/// For loading states, wrap this together with your own loading flag/enum —
/// this widget only concerns itself with the success/failure outcome,
/// matching how most state-management solutions (Bloc, Riverpod, plain
/// ValueNotifier) already model "loading" separately from the result.
class ApiResultBuilder<T> extends StatelessWidget {
  const ApiResultBuilder({
    required this.result,
    required this.onSuccess,
    this.onError,
    this.onRetry,
    super.key,
  });

  /// The result to render.
  final ApiResult<T> result;

  /// Builder invoked with the unwrapped success value.
  final Widget Function(BuildContext context, T data) onSuccess;

  /// Optional custom error builder. Falls back to [DefaultErrorWidget] when
  /// omitted.
  final Widget Function(BuildContext context, ApiException error)? onError;

  /// Passed through to [DefaultErrorWidget] when [onError] is not provided.
  /// Ignored if [onError] is supplied — handle retry yourself there.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return result.when(
      success: (data) => onSuccess(context, data),
      failure: (error) =>
          onError?.call(context, error) ??
          DefaultErrorWidget(error: error, onRetry: onRetry),
    );
  }
}
