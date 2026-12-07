import 'dart:math';

import 'package:http/http.dart' as http;

import 'desktop_google_sign_in.dart';

/// Desktop Google sign-in needs a local server, which the web does not
/// have; the web signs in with Firebase's popup instead.
class DesktopGoogleSignIn {
  DesktopGoogleSignIn({
    required this.clientId,
    this.clientSecret,
    required this.openBrowser,
    this.appName = 'the app',
    this.timeout = const Duration(minutes: 5),
    http.Client? httpClient,
    Random? random,
  });

  final String clientId;
  final String? clientSecret;
  final OpenBrowser openBrowser;
  final String appName;
  final Duration timeout;

  Future<GoogleDesktopTokens> signIn({String? loginHint}) =>
      throw UnsupportedError('Desktop Google sign-in is not available here.');
}
