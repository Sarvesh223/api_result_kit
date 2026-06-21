import 'package:flutter/material.dart';

/// What kind of visual to render in a [RichSnackbar] (icon, raster image,
/// or SVG — local asset or network).
enum SnackbarImageKind { icon, asset, network, svgAsset, svgNetwork }

/// A small, immutable description of the leading visual for a snackbar.
///
/// Use one of the named constructors instead of the default one — they
/// guarantee the right fields are set for [kind].
class SnackbarImage {
  const SnackbarImage._({
    required this.kind,
    this.icon,
    this.path,
    this.color,
  });

  /// A plain Material [IconData] — no extra package needed, used by every
  /// built-in variant ([RichSnackbar.success] etc) by default.
  const SnackbarImage.icon(IconData icon, {Color? color})
      : this._(kind: SnackbarImageKind.icon, icon: icon, color: color);

  /// A raster image bundled with the app, e.g. `assets/icons/coin.png`.
  const SnackbarImage.asset(String assetPath)
      : this._(kind: SnackbarImageKind.asset, path: assetPath);

  /// A raster image fetched from the network.
  const SnackbarImage.network(String url)
      : this._(kind: SnackbarImageKind.network, path: url);

  /// A bundled `.svg` asset. Tinted with [color] when provided.
  const SnackbarImage.svgAsset(String assetPath, {Color? color})
      : this._(kind: SnackbarImageKind.svgAsset, path: assetPath, color: color);

  /// A `.svg` fetched from the network. Tinted with [color] when provided.
  const SnackbarImage.svgNetwork(String url, {Color? color})
      : this._(kind: SnackbarImageKind.svgNetwork, path: url, color: color);

  final SnackbarImageKind kind;
  final IconData? icon;
  final String? path;
  final Color? color;
}
