import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

export 'desktop_google_sign_in_stub.dart'
    if (dart.library.io) 'desktop_google_sign_in_io.dart';

/// Opens [url] in the system browser; `false` if it could not.
typedef OpenBrowser = Future<bool> Function(Uri url);

/// The Google tokens a desktop sign-in ends with.
class GoogleDesktopTokens {
  const GoogleDesktopTokens({required this.idToken, this.accessToken});

  final String idToken;
  final String? accessToken;
}

/// Why a desktop Google sign-in did not finish.
class DesktopSignInException implements Exception {
  const DesktopSignInException(this.code, this.message);

  /// `cancelled`, `timeout`, `browser-unavailable`, `state-mismatch`,
  /// `token-exchange-failed`, or an OAuth error code.
  final String code;
  final String message;

  @override
  String toString() => 'DesktopSignInException($code): $message';
}

/// The OAuth 2.0 pieces of a desktop sign-in that do not need a network or
/// a browser: PKCE (RFC 7636) and the authorization URL.
abstract final class GoogleOAuth {
  static final authorizationEndpoint = Uri.https(
    'accounts.google.com',
    '/o/oauth2/v2/auth',
  );
  static final tokenEndpoint = Uri.https('oauth2.googleapis.com', '/token');

  static const _unreserved =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';

  /// [length] random characters allowed in a PKCE verifier or `state`.
  static String randomString(Random random, [int length = 64]) =>
      String.fromCharCodes([
        for (var i = 0; i < length; i++)
          _unreserved.codeUnitAt(random.nextInt(_unreserved.length)),
      ]);

  /// The S256 challenge for [verifier]: base64url of its SHA-256, without
  /// padding.
  static String codeChallenge(String verifier) => base64Url
      .encode(sha256.convert(ascii.encode(verifier)).bytes)
      .replaceAll('=', '');

  /// Where the browser goes to choose a Google account.
  static Uri authorizationUrl({
    required String clientId,
    required String redirectUri,
    required String codeChallenge,
    required String state,
    String? loginHint,
  }) => authorizationEndpoint.replace(
    queryParameters: {
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'scope': 'openid email profile',
      'code_challenge': codeChallenge,
      'code_challenge_method': 'S256',
      'state': state,
      'prompt': 'select_account',
      'login_hint': ?loginHint,
    },
  );
}
