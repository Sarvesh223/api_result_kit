import 'package:flutter/material.dart';

/// Holds a single global [GlobalKey] for your app's [Navigator], so
/// purely-Dart code with no widget access — like [SafeDioInterceptor] —
/// can still reach a [BuildContext] to show UI (snackbars, dialogs,
/// force-logout redirects) when an API call fails.
///
/// Wire it up **once**, in your root [MaterialApp]:
///
/// ```dart
/// MaterialApp(
///   navigatorKey: ApiResultKitNavigator.key, // <-- add this line
///   home: const HomeScreen(),
/// );
/// ```
///
/// That's it. Nothing else in your app needs to change — every screen
/// keeps using its own local `context` as normal. This key exists purely
/// so background/global code (interceptors, push-notification handlers,
/// background isolates reporting to the UI, etc.) has *a* context to use
/// when no local one is available.
abstract final class ApiResultKitNavigator {
  /// Pass this directly to `MaterialApp(navigatorKey: ...)`.
  static final GlobalKey<NavigatorState> key = GlobalKey<NavigatorState>();

  /// The current top-level [BuildContext], or null if the app hasn't
  /// mounted yet (e.g. an API call fired before the first frame) or the
  /// navigator key was never attached to a [MaterialApp].
  static BuildContext? get context => key.currentContext;
}
