import 'package:flutter/material.dart';

import 'snackbar_image.dart';

/// Where on screen the snackbar appears.
enum SnackbarPosition { top, bottom }

/// The overall shape/size of the snackbar.
///
/// * [floatingSmall] — compact pill, margin on all sides, single line.
/// * [floatingLarge] — bigger floating card, room for title + subtitle.
/// * [bannerSmall] — edge-to-edge strip, no horizontal margin, single line.
/// * [bannerLarge] — edge-to-edge, room for title + subtitle.
enum SnackbarLayout { floatingSmall, floatingLarge, bannerSmall, bannerLarge }

/// The entrance/exit animation used when showing or dismissing the
/// snackbar. All are implemented with `flutter_animate` and are cheap
/// (translate/fade/scale only — no physics simulations).
enum SnackbarAnimation { slide, fade, scaleFade, slideFade }

/// Semantic intent — drives the default color, icon, and haptic feedback
/// when no explicit [SnackbarImage] / colors are supplied.
enum SnackbarVariant { success, error, warning, info, neutral }

@immutable
class _VariantLook {
  const _VariantLook(this.icon, this.background, this.foreground);
  final IconData icon;
  final Color Function(ColorScheme scheme) background;
  final Color Function(ColorScheme scheme) foreground;
}

const Map<SnackbarVariant, _VariantLook> _kVariantLooks = {
  SnackbarVariant.success: _VariantLook(
    Icons.check_circle_rounded,
    _green,
    _white,
  ),
  SnackbarVariant.error: _VariantLook(
    Icons.error_rounded,
    _red,
    _white,
  ),
  SnackbarVariant.warning: _VariantLook(
    Icons.warning_rounded,
    _amber,
    _black,
  ),
  SnackbarVariant.info: _VariantLook(
    Icons.info_rounded,
    _blue,
    _white,
  ),
  SnackbarVariant.neutral: _VariantLook(
    Icons.notifications_rounded,
    _surface,
    _onSurface,
  ),
};

Color _green(ColorScheme s) => const Color(0xFF2E7D32);
Color _red(ColorScheme s) => const Color(0xFFD32F2F);
Color _amber(ColorScheme s) => const Color(0xFFF9A825);
Color _blue(ColorScheme s) => const Color(0xFF1565C0);
Color _surface(ColorScheme s) => s.inverseSurface;
Color _white(ColorScheme s) => const Color(0xFFFFFFFF);
Color _black(ColorScheme s) => const Color(0xFF1A1A1A);
Color _onSurface(ColorScheme s) => s.onInverseSurface;

/// Resolved colors + default icon for a [SnackbarVariant], computed lazily
/// against the current [ColorScheme] so it respects light/dark theme.
class SnackbarLook {
  const SnackbarLook({
    required this.icon,
    required this.background,
    required this.foreground,
  });

  factory SnackbarLook.of(SnackbarVariant variant, ColorScheme scheme) {
    final look = _kVariantLooks[variant]!;
    return SnackbarLook(
      icon: look.icon,
      background: look.background(scheme),
      foreground: look.foreground(scheme),
    );
  }

  final IconData icon;
  final Color background;
  final Color foreground;
}

/// Default leading [SnackbarImage] for a variant (a plain Material icon —
/// callers can always override with [RichSnackbar.image]).
SnackbarImage defaultImageFor(SnackbarVariant variant, Color tint) {
  return SnackbarImage.icon(_kVariantLooks[variant]!.icon, color: tint);
}
