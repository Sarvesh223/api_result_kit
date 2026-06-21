import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../models/snackbar_image.dart';

/// Renders a [SnackbarImage] of any [SnackbarImageKind] inside a fixed-size
/// circular chip. Network variants get a tiny built-in loading/error state
/// so a slow or broken URL never breaks the snackbar layout.
class SnackbarVisual extends StatelessWidget {
  const SnackbarVisual({
    required this.image,
    required this.size,
    required this.fallbackColor,
    super.key,
  });

  final SnackbarImage image;
  final double size;
  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    final tint = image.color ?? fallbackColor;

    final Widget child = switch (image.kind) {
      SnackbarImageKind.icon => Icon(image.icon, color: tint, size: size * 0.62),
      SnackbarImageKind.asset => Image.asset(
          image.path!,
          width: size * 0.62,
          height: size * 0.62,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => Icon(Icons.image_not_supported_rounded, color: tint, size: size * 0.55),
        ),
      SnackbarImageKind.network => _NetworkRaster(url: image.path!, size: size * 0.62, tint: tint),
      SnackbarImageKind.svgAsset => SvgPicture.asset(
          image.path!,
          width: size * 0.62,
          height: size * 0.62,
          colorFilter: image.color != null ? ColorFilter.mode(image.color!, BlendMode.srcIn) : null,
        ),
      SnackbarImageKind.svgNetwork => _NetworkSvg(url: image.path!, size: size * 0.62, tint: image.color),
    };

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.16),
        shape: BoxShape.circle,
      ),
      child: child,
    );
  }
}

class _NetworkRaster extends StatelessWidget {
  const _NetworkRaster({required this.url, required this.size, required this.tint});
  final String url;
  final double size;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return SizedBox(
          width: size * 0.7,
          height: size * 0.7,
          child: CircularProgressIndicator(strokeWidth: 2, color: tint),
        );
      },
      errorBuilder: (_, _, _) => Icon(Icons.broken_image_rounded, color: tint, size: size * 0.9),
    );
  }
}

class _NetworkSvg extends StatelessWidget {
  const _NetworkSvg({required this.url, required this.size, this.tint});
  final String url;
  final double size;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.network(
      url,
      width: size,
      height: size,
      colorFilter: tint != null ? ColorFilter.mode(tint!, BlendMode.srcIn) : null,
      placeholderBuilder: (_) => SizedBox(
        width: size * 0.7,
        height: size * 0.7,
        child: CircularProgressIndicator(strokeWidth: 2, color: tint ?? Colors.grey),
      ),
    );
  }
}
