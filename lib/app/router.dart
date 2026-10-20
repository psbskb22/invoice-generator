import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/session/session_controller.dart';
import '../features/auth/presentation/controller/auth_controller.dart';
import '../features/auth/presentation/controller/auth_state.dart';
import '../features/auth/presentation/pages/login_page.dart';
import '../features/auth/presentation/pages/reset_password_page.dart';
import '../features/auth/presentation/pages/sign_up_page.dart';
import '../features/business/presentation/pages/business_setup_page.dart';
import '../features/business/presentation/pages/session_offline_page.dart';
import 'shell/app_destination.dart';
import 'shell/app_shell.dart';
import 'shell/section_placeholder.dart';

abstract final class AppRoutes {
  static const splash = '/splash';
  static const signIn = '/sign-in';
  static const signUp = '/sign-up';
  static const resetPassword = '/reset-password';
  static const setup = '/setup';
  static const offline = '/offline';
  static const home = '/dashboard';

  static const public = {signIn, signUp, resetPassword};

  /// Screens for a signed-in user whose session is not ready yet.
  static const sessionGates = {splash, setup, offline};
}

/// Where the router should go for [uri], given the auth and session state;
/// `null` keeps the current location.
///
/// [resolved] is false until the first sign-in check finishes. Until then
/// every location waits on the splash screen, remembering where it was going.
String? appRedirect({
  required AuthState auth,
  required SessionState session,
  required bool resolved,
  required Uri uri,
}) {
  final path = uri.path;
  final from = _safeFrom(uri.queryParameters['from']);

  if (!resolved) {
    if (path == AppRoutes.splash) return null;
    return _withFrom(AppRoutes.splash, _target(uri));
  }

  final onPublicPage = AppRoutes.public.contains(path);
  if (auth is! Authenticated) {
    // Includes AuthLoading while signing in: stay on the form.
    if (onPublicPage) return null;
    final target = path == AppRoutes.splash ? from : _target(uri);
    return _withFrom(AppRoutes.signIn, target);
  }

  // Signed in: the session decides.
  final gate = switch (session) {
    SessionReady() => null,
    SessionNeedsBusiness() => AppRoutes.setup,
    SessionNeedsNetwork() || SessionFailed() => AppRoutes.offline,
    SessionOpening() || SessionClosed() => AppRoutes.splash,
  };
  if (gate != null) {
    if (path == gate) return null;
    final target = onPublicPage || AppRoutes.sessionGates.contains(path)
        ? from
        : _target(uri);
    return _withFrom(gate, target);
  }

  if (onPublicPage || AppRoutes.sessionGates.contains(path)) {
    return from ?? AppRoutes.home;
  }
  return null;
}

/// The location to return to after signing in, or `null` for the default.
String? _target(Uri uri) {
  if (uri.path == '/' || uri.path == AppRoutes.splash) return null;
  return uri.toString();
}

String _withFrom(String path, String? from) => from == null
    ? path
    : Uri(path: path, queryParameters: {'from': from}).toString();

/// Only same-app paths, so `from` cannot send the user to another site.
String? _safeFrom(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return null;
  }
  return from;
}

GoRouter createRouter(AuthController auth, SessionController session) {
  var resolved = false;

  return GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: Listenable.merge([auth.state, session.state]),
    redirect: (context, state) {
      final current = auth.state.value;
      if (current is Authenticated ||
          current is Unauthenticated ||
          current is AuthError) {
        resolved = true;
      }
      return appRedirect(
        auth: current,
        session: session.state.value,
        resolved: resolved,
        uri: state.uri,
      );
    },
    routes: [
      GoRoute(path: '/', redirect: (_, _) => AppRoutes.home),
      GoRoute(
        path: AppRoutes.splash,
        builder: (_, _) => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      ),
      GoRoute(path: AppRoutes.signIn, builder: (_, _) => const LoginPage()),
      GoRoute(path: AppRoutes.signUp, builder: (_, _) => const SignUpPage()),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (_, _) => const ResetPasswordPage(),
      ),
      GoRoute(
        path: AppRoutes.setup,
        builder: (_, _) => const BusinessSetupPage(),
      ),
      GoRoute(
        path: AppRoutes.offline,
        builder: (_, _) => const SessionOfflinePage(),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.uri.path, child: child),
        routes: [
          for (final destination in AppDestination.values)
            GoRoute(
              path: destination.path,
              pageBuilder: (_, _) => NoTransitionPage(
                child: SectionPlaceholder(destination: destination),
              ),
              routes: [
                GoRoute(
                  path: ':id',
                  pageBuilder: (_, state) => NoTransitionPage(
                    child: SectionPlaceholder(
                      destination: destination,
                      detail: state.pathParameters['id'] == 'new'
                          ? 'New ${destination.label.toLowerCase()}'
                          : 'Record ${state.pathParameters['id']}',
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    ],
  );
}
