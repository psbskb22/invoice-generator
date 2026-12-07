import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import 'desktop_google_sign_in.dart';

/// Signs in with Google in the system browser, for desktop platforms that
/// google_sign_in does not cover (Windows and Linux).
///
/// Follows OAuth 2.0 for native apps (RFC 8252): the browser returns to a
/// one-off server on 127.0.0.1, and PKCE (RFC 7636) ties the returned code
/// to this sign-in. Google treats a desktop client's secret as public, so
/// it is sent with the code but nothing relies on it staying secret.
class DesktopGoogleSignIn {
  DesktopGoogleSignIn({
    required this.clientId,
    this.clientSecret,
    required this.openBrowser,
    this.appName = 'the app',
    this.timeout = const Duration(minutes: 5),
    http.Client? httpClient,
    Random? random,
  }) : _http = httpClient ?? http.Client(),
       _random = random ?? Random.secure();

  /// OAuth client ID of type "Desktop app" from Google Cloud Console.
  final String clientId;
  final String? clientSecret;
  final OpenBrowser openBrowser;

  /// Named on the page the browser shows once signed in.
  final String appName;

  /// How long to wait for the user to finish in the browser.
  final Duration timeout;
  final http.Client _http;
  final Random _random;

  /// Opens the browser, waits for the user to choose an account, and
  /// returns Google's tokens. Throws [DesktopSignInException].
  Future<GoogleDesktopTokens> signIn({String? loginHint}) async {
    final verifier = GoogleOAuth.randomString(_random);
    final state = GoogleOAuth.randomString(_random, 32);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    try {
      final redirectUri = 'http://127.0.0.1:${server.port}';
      final code = _awaitRedirect(server, state);
      // If sign-in stops early, closing the server fails this wait too;
      // that error is not the one to report.
      code.ignore();
      final opened = await openBrowser(
        GoogleOAuth.authorizationUrl(
          clientId: clientId,
          redirectUri: redirectUri,
          codeChallenge: GoogleOAuth.codeChallenge(verifier),
          state: state,
          loginHint: loginHint,
        ),
      );
      if (!opened) {
        throw const DesktopSignInException(
          'browser-unavailable',
          'Could not open a web browser to sign in.',
        );
      }
      return await _exchange(
        await code.timeout(
          timeout,
          onTimeout: () => throw const DesktopSignInException(
            'timeout',
            'Sign-in took too long. Please try again.',
          ),
        ),
        verifier: verifier,
        redirectUri: redirectUri,
      );
    } finally {
      await server.close(force: true);
    }
  }

  /// The authorization code from the browser's redirect back to [server].
  Future<String> _awaitRedirect(HttpServer server, String state) async {
    await for (final request in server) {
      final params = request.uri.queryParameters;
      final error = params['error'];
      final code = params['code'];
      if (error == null && code == null) {
        // Browsers also ask for /favicon.ico.
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        continue;
      }
      final matches = params['state'] == state;
      final ok = error == null && matches;
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.html
        ..write(_page(ok));
      await request.response.close();
      if (error != null) {
        throw DesktopSignInException(
          error == 'access_denied' ? 'cancelled' : error,
          error == 'access_denied'
              ? 'Sign-in was cancelled.'
              : params['error_description'] ?? 'Google sign-in failed.',
        );
      }
      if (!matches) {
        throw const DesktopSignInException(
          'state-mismatch',
          'The sign-in response did not match this request.',
        );
      }
      return code!;
    }
    throw const DesktopSignInException('cancelled', 'Sign-in was cancelled.');
  }

  Future<GoogleDesktopTokens> _exchange(
    String code, {
    required String verifier,
    required String redirectUri,
  }) async {
    final response = await _http.post(
      GoogleOAuth.tokenEndpoint,
      body: {
        'client_id': clientId,
        'client_secret': ?clientSecret,
        'code': code,
        'code_verifier': verifier,
        'grant_type': 'authorization_code',
        'redirect_uri': redirectUri,
      },
    );
    Map<String, dynamic> json;
    try {
      json = jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      json = const {};
    }
    final idToken = json['id_token'] as String?;
    if (response.statusCode != HttpStatus.ok || idToken == null) {
      throw DesktopSignInException(
        json['error'] as String? ?? 'token-exchange-failed',
        json['error_description'] as String? ??
            'Google did not confirm the sign-in.',
      );
    }
    return GoogleDesktopTokens(
      idToken: idToken,
      accessToken: json['access_token'] as String?,
    );
  }

  String _page(bool ok) {
    final title = ok ? 'Signed in' : 'Sign-in did not finish';
    final text = ok
        ? 'You can close this tab and return to ${_escape(appName)}.'
        : 'Close this tab and try again in ${_escape(appName)}.';
    return '<!doctype html><html lang="en"><head><meta charset="utf-8">'
        '<title>$title</title><style>body{font-family:system-ui,sans-serif;'
        'display:grid;place-items:center;height:100vh;margin:0;'
        'color:#111827}</style></head><body><main><h1>$title</h1>'
        '<p>$text</p></main></body></html>';
  }

  static String _escape(String text) => text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
}
