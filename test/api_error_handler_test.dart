import 'package:api_result_kit/api_result_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // ApiErrorHandler's configuration knobs (onAuthFailure, useRichSnackbar,
  // snackbarPosition, snackbarLayout) are static mutable fields — they
  // persist for the lifetime of the test process, not per-test. Any test
  // that changes one MUST restore it, or every later test in the suite
  // silently inherits that change. Capture and restore around each test.
  late void Function(BuildContext) originalOnAuthFailure;
  late bool originalUseRichSnackbar;
  late SnackbarPosition originalSnackbarPosition;
  late SnackbarLayout originalSnackbarLayout;

  setUp(() {
    originalOnAuthFailure = ApiErrorHandler.onAuthFailure;
    originalUseRichSnackbar = ApiErrorHandler.useRichSnackbar;
    originalSnackbarPosition = ApiErrorHandler.snackbarPosition;
    originalSnackbarLayout = ApiErrorHandler.snackbarLayout;
    RichSnackbar.clear();
  });

  tearDown(() {
    ApiErrorHandler.onAuthFailure = originalOnAuthFailure;
    ApiErrorHandler.useRichSnackbar = originalUseRichSnackbar;
    ApiErrorHandler.snackbarPosition = originalSnackbarPosition;
    ApiErrorHandler.snackbarLayout = originalSnackbarLayout;
    RichSnackbar.clear();
  });

  /// A minimal app with two named routes, so onAuthFailure's default
  /// pushNamedAndRemoveUntil('/login', ...) has somewhere real to go.
  Widget hostApp({required Widget home}) {
    return MaterialApp(
      initialRoute: '/',
      routes: {
        '/': (context) => Scaffold(body: home),
        '/login': (context) => const Scaffold(body: Text('Login screen')),
      },
    );
  }

  group('ApiErrorHandler.handle — routing by suggestedDisplay', () {
    testWidgets('a retrySnackbar-type error (network) shows a RichSnackbar with the message', (tester) async {
      await tester.pumpWidget(hostApp(home: const SizedBox.shrink()));
      final context = tester.element(find.byType(Scaffold).first);

      ApiErrorHandler.handle(
        context,
        const ApiException(type: ApiErrorType.network, message: 'No connection'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('No connection'), findsOneWidget);
    });

    testWidgets('passing onRetry on a retryable error shows a Retry action', (tester) async {
      await tester.pumpWidget(hostApp(home: const SizedBox.shrink()));
      final context = tester.element(find.byType(Scaffold).first);
      var retried = false;

      ApiErrorHandler.handle(
        context,
        const ApiException(type: ApiErrorType.server, message: 'down', retryable: true),
        onRetry: () => retried = true,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(retried, isTrue);
    });

    testWidgets('a plain snackbar-type error (unknown) shows a RichSnackbar with no retry action', (tester) async {
      await tester.pumpWidget(hostApp(home: const SizedBox.shrink()));
      final context = tester.element(find.byType(Scaffold).first);

      ApiErrorHandler.handle(
        context,
        const ApiException(type: ApiErrorType.unknown, message: 'Something odd happened'),
        onRetry: () {}, // unknown -> ErrorDisplayMode.snackbar, which never shows Retry
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Something odd happened'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('an inline-type error (validation) shows no snackbar at all', (tester) async {
      await tester.pumpWidget(hostApp(home: const SizedBox.shrink()));
      final context = tester.element(find.byType(Scaffold).first);

      ApiErrorHandler.handle(
        context,
        const ApiException(type: ApiErrorType.validation, message: 'Check the form'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Check the form'), findsNothing);
    });

    testWidgets('a silent-type error (cancelled) shows no snackbar at all', (tester) async {
      await tester.pumpWidget(hostApp(home: const SizedBox.shrink()));
      final context = tester.element(find.byType(Scaffold).first);

      ApiErrorHandler.handle(
        context,
        const ApiException(type: ApiErrorType.cancelled, message: 'Request cancelled.'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Request cancelled.'), findsNothing);
    });
  });

  group('ApiErrorHandler.handle — auth redirect', () {
    testWidgets('a fullScreenRedirect-type error (auth) navigates using the default onAuthFailure', (tester) async {
      await tester.pumpWidget(hostApp(home: const SizedBox.shrink()));
      final context = tester.element(find.byType(Scaffold).first);

      ApiErrorHandler.handle(
        context,
        const ApiException(type: ApiErrorType.auth, message: 'Session expired'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Login screen'), findsOneWidget);
    });

    testWidgets('a custom onAuthFailure is used instead of the default route push', (tester) async {
      var customCalled = false;
      ApiErrorHandler.onAuthFailure = (context) => customCalled = true;

      await tester.pumpWidget(hostApp(home: const SizedBox.shrink()));
      final context = tester.element(find.byType(Scaffold).first);

      ApiErrorHandler.handle(
        context,
        const ApiException(type: ApiErrorType.auth, message: 'Session expired'),
      );
      await tester.pump();

      expect(customCalled, isTrue);
      expect(find.text('Login screen'), findsNothing);
    });

    testWidgets('an auth error does not show a snackbar in addition to redirecting', (tester) async {
      await tester.pumpWidget(hostApp(home: const SizedBox.shrink()));
      final context = tester.element(find.byType(Scaffold).first);

      ApiErrorHandler.handle(
        context,
        const ApiException(type: ApiErrorType.auth, message: 'Session expired'),
      );
      await tester.pumpAndSettle();

      // The auth message itself should never appear in a snackbar — only
      // the destination screen, since handle() redirects rather than
      // toasts for this display mode.
      expect(find.text('Session expired'), findsNothing);
    });
  });

  group('ApiErrorHandler — useRichSnackbar fallback', () {
    testWidgets('useRichSnackbar = false falls back to a plain Material SnackBar', (tester) async {
      ApiErrorHandler.useRichSnackbar = false;

      await tester.pumpWidget(hostApp(home: const SizedBox.shrink()));
      final context = tester.element(find.byType(Scaffold).first);

      ApiErrorHandler.handle(
        context,
        const ApiException(type: ApiErrorType.network, message: 'No connection'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('No connection'), findsOneWidget);
    });

    testWidgets('useRichSnackbar = true (the default) uses RichSnackbar, not a Material SnackBar', (tester) async {
      await tester.pumpWidget(hostApp(home: const SizedBox.shrink()));
      final context = tester.element(find.byType(Scaffold).first);

      ApiErrorHandler.handle(
        context,
        const ApiException(type: ApiErrorType.network, message: 'No connection'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('No connection'), findsOneWidget);
    });
  });

  group('ApiErrorHandler — static configuration isolation', () {
    testWidgets('changing onAuthFailure in one test does not leak into a fresh test', (tester) async {
      // This test runs after the "custom onAuthFailure" test above. If
      // tearDown failed to restore the static field, this assertion
      // would catch it: the default behavior (a real navigation) should
      // be active here, not the previous test's custom callback.
      await tester.pumpWidget(hostApp(home: const SizedBox.shrink()));
      final context = tester.element(find.byType(Scaffold).first);

      ApiErrorHandler.handle(
        context,
        const ApiException(type: ApiErrorType.auth, message: 'Session expired'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Login screen'), findsOneWidget);
    });
  });
}