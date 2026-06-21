import 'package:flutter/material.dart';

import '../../models/snackbar_image.dart';
import '../../models/snackbar_style.dart';

/// Everything needed to render and animate one snackbar. Built by the
/// [RichSnackbar] static helpers — you normally won't construct this
/// directly.
@immutable
class RichSnackbarSpec {
  const RichSnackbarSpec({
    required this.title,
    this.message,
    this.variant = SnackbarVariant.neutral,
    this.image,
    this.position = SnackbarPosition.bottom,
    this.layout = SnackbarLayout.floatingSmall,
    this.animation = SnackbarAnimation.slideFade,
    this.duration = const Duration(seconds: 4),
    this.actionLabel,
    this.onAction,
    this.onDismissed,
    this.dismissible = true,
    this.showProgress = true,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String title;
  final String? message;
  final SnackbarVariant variant;

  /// Leading visual. Falls back to a themed icon for [variant] when null.
  final SnackbarImage? image;

  final SnackbarPosition position;
  final SnackbarLayout layout;
  final SnackbarAnimation animation;

  /// How long the snackbar stays before auto-dismissing. Use
  /// [Duration.zero] to require manual/swipe dismissal.
  final Duration duration;

  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismissed;

  /// Whether the user can swipe it away early.
  final bool dismissible;

  /// Whether to render the thin countdown bar along the bottom edge.
  final bool showProgress;

  final Color? backgroundColor;
  final Color? foregroundColor;

  bool get isBig => layout == SnackbarLayout.floatingLarge || layout == SnackbarLayout.bannerLarge;
  bool get isBanner => layout == SnackbarLayout.bannerSmall || layout == SnackbarLayout.bannerLarge;
}
