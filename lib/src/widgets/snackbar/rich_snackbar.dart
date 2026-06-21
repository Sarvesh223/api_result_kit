import 'package:flutter/material.dart';

import '../../models/snackbar_image.dart';
import '../../models/snackbar_style.dart';
import 'rich_snackbar_controller.dart';
import 'rich_snackbar_spec.dart';

/// Rich, themeable, animated snackbars that can appear at the top *or*
/// bottom of the screen, in a floating-pill or edge-to-edge banner shape,
/// at a small (single-line) or large (title + subtitle) size — with an
/// icon, a bundled image, a network image, or an SVG (local or network)
/// as the leading visual.
///
/// Built on an [Overlay] entry (not [ScaffoldMessenger]), so it works
/// above a [Navigator] with no [Scaffold] required, and top placement
/// actually works (the stock Material [SnackBar] is bottom-only).
///
/// ```dart
/// RichSnackbar.success(context, title: 'Saved!');
///
/// RichSnackbar.error(
///   context,
///   title: 'Upload failed',
///   message: 'Check your connection and try again.',
///   layout: SnackbarLayout.floatingLarge,
///   position: SnackbarPosition.top,
///   actionLabel: 'Retry',
///   onAction: _retry,
/// );
///
/// RichSnackbar.show(
///   context,
///   title: 'Friend request',
///   message: 'Aanya wants to connect.',
///   image: SnackbarImage.network('https://example.com/avatar.png'),
///   layout: SnackbarLayout.floatingLarge,
///   position: SnackbarPosition.top,
/// );
/// ```
class RichSnackbar {
  RichSnackbar._();

  /// The fully general entry point — every other constructor on this class
  /// just forwards to this with a different [variant]/icon default.
  static RichSnackbarHandle show(
    BuildContext context, {
    required String title,
    String? message,
    SnackbarVariant variant = SnackbarVariant.neutral,
    SnackbarImage? image,
    SnackbarPosition position = SnackbarPosition.bottom,
    SnackbarLayout layout = SnackbarLayout.floatingSmall,
    SnackbarAnimation animation = SnackbarAnimation.slideFade,
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
    VoidCallback? onDismissed,
    bool dismissible = true,
    bool showProgress = true,
    Color? backgroundColor,
    Color? foregroundColor,
  }) {
    final spec = RichSnackbarSpec(
      title: title,
      message: message,
      variant: variant,
      image: image,
      position: position,
      layout: layout,
      animation: animation,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction,
      onDismissed: onDismissed,
      dismissible: dismissible,
      showProgress: showProgress,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
    );
    return RichSnackbarController.instance.show(context, spec);
  }

  static RichSnackbarHandle success(
    BuildContext context, {
    required String title,
    String? message,
    SnackbarImage? image,
    SnackbarPosition position = SnackbarPosition.bottom,
    SnackbarLayout layout = SnackbarLayout.floatingSmall,
    SnackbarAnimation animation = SnackbarAnimation.slideFade,
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
    VoidCallback? onDismissed,
    bool dismissible = true,
    bool showProgress = true,
    Color? backgroundColor,
    Color? foregroundColor,
  }) =>
      show(
        context,
        title: title,
        message: message,
        variant: SnackbarVariant.success,
        image: image,
        position: position,
        layout: layout,
        animation: animation,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
        onDismissed: onDismissed,
        dismissible: dismissible,
        showProgress: showProgress,
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
      );

  static RichSnackbarHandle error(
    BuildContext context, {
    required String title,
    String? message,
    SnackbarImage? image,
    SnackbarPosition position = SnackbarPosition.bottom,
    SnackbarLayout layout = SnackbarLayout.floatingSmall,
    SnackbarAnimation animation = SnackbarAnimation.slideFade,
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
    VoidCallback? onDismissed,
    bool dismissible = true,
    bool showProgress = true,
    Color? backgroundColor,
    Color? foregroundColor,
  }) =>
      show(
        context,
        title: title,
        message: message,
        variant: SnackbarVariant.error,
        image: image,
        position: position,
        layout: layout,
        animation: animation,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
        onDismissed: onDismissed,
        dismissible: dismissible,
        showProgress: showProgress,
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
      );

  static RichSnackbarHandle warning(
    BuildContext context, {
    required String title,
    String? message,
    SnackbarImage? image,
    SnackbarPosition position = SnackbarPosition.bottom,
    SnackbarLayout layout = SnackbarLayout.floatingSmall,
    SnackbarAnimation animation = SnackbarAnimation.slideFade,
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
    VoidCallback? onDismissed,
    bool dismissible = true,
    bool showProgress = true,
    Color? backgroundColor,
    Color? foregroundColor,
  }) =>
      show(
        context,
        title: title,
        message: message,
        variant: SnackbarVariant.warning,
        image: image,
        position: position,
        layout: layout,
        animation: animation,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
        onDismissed: onDismissed,
        dismissible: dismissible,
        showProgress: showProgress,
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
      );

  static RichSnackbarHandle info(
    BuildContext context, {
    required String title,
    String? message,
    SnackbarImage? image,
    SnackbarPosition position = SnackbarPosition.bottom,
    SnackbarLayout layout = SnackbarLayout.floatingSmall,
    SnackbarAnimation animation = SnackbarAnimation.slideFade,
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
    VoidCallback? onDismissed,
    bool dismissible = true,
    bool showProgress = true,
    Color? backgroundColor,
    Color? foregroundColor,
  }) =>
      show(
        context,
        title: title,
        message: message,
        variant: SnackbarVariant.info,
        image: image,
        position: position,
        layout: layout,
        animation: animation,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction,
        onDismissed: onDismissed,
        dismissible: dismissible,
        showProgress: showProgress,
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
      );

  /// Clears pending + visible snackbars. Pass [position] to clear only one
  /// edge of the screen.
  static void clear({SnackbarPosition? position}) =>
      RichSnackbarController.instance.clear(position: position);
}
