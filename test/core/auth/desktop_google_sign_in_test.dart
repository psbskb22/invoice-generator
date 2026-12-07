import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:invoice_generator/core/auth/desktop_google_sign_in.dart';

/// Plays the browser: follows the sign-in URL's redirect back to the app
/// with [query], after asking for a favicon like real browsers do.
OpenBrowser browserReturning(
  Map<String, String> Function(Uri url) query, {
  void Function(Uri url)? seen,
}) => (url) async {
  seen?.call(url);
  final redirect = Uri.parse(url.queryParameters['redirect_uri']!);
  final client = HttpClient();
  try {
    final favicon = await client.getUrl(redirect.replace(path: '/favicon.ico'));
    await (await favicon.close()).drain<void>();
    final request = await client.getUrl(
      redirect.replace(queryParameters: query(url)),
    );
    final response = await request.close();
    await response.drain<void>();
  } finally {
    client.close();
  }
  return true;
};

void main() {
  test('PKCE challenges match RFC 7636', () {
    expect(
      GoogleOAuth.codeChallenge('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'),
      'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
    );
  });

  test('the authorization URL asks for an ID token with PKCE', () {
    final url = GoogleOAuth.authorizationUrl(
      clientId: 'client.apps.googleusercontent.com',
      redirectUri: 'http://127.0.0.1:5000',
      codeChallenge: 'challenge',
      state: 'xyz',
    );
    expect(url.host, 'accounts.google.com');
    expect(url.queryParameters, {
      'client_id': 'client.apps.googleusercontent.com',
      'redirect_uri': 'http://127.0.0.1:5000',
      'response_type': 'code',
      'scope': 'openid email profile',
      'code_challenge': 'challenge',
      'code_challenge_method': 'S256',
      'state': 'xyz',
      'prompt': 'select_account',
    });
  });

  test('exchanges the returned code, proving it with the verifier', () async {
    late Uri opened;
    final sent = <String, String>{};
    final signIn = DesktopGoogleSignIn(
      clientId: 'client-id',
      clientSecret: 'client-secret',
      openBrowser: browserReturning(
        (url) => {'code': 'auth-code', 'state': url.queryParameters['state']!},
        seen: (url) => opened = url,
      ),
      httpClient: MockClient((request) async {
        sent.addAll(Uri.splitQueryString(request.body));
        expect(request.url, GoogleOAuth.tokenEndpoint);
        return http.Response(
          jsonEncode({'id_token': 'id-token', 'access_token': 'access'}),
          200,
        );
      }),
    );

    final tokens = await signIn.signIn();

    expect(tokens.idToken, 'id-token');
    expect(tokens.accessToken, 'access');
    expect(sent['code'], 'auth-code');
    expect(sent['grant_type'], 'authorization_code');
    expect(sent['client_secret'], 'client-secret');
    expect(sent['redirect_uri'], opened.queryParameters['redirect_uri']);
    expect(
      GoogleOAuth.codeChallenge(sent['code_verifier']!),
      opened.queryParameters['code_challenge'],
    );
    expect(
      opened.queryParameters['redirect_uri'],
      startsWith('http://127.0.0.1:'),
    );
  });

  Future<DesktopSignInException> failure(
    OpenBrowser browser, {
    http.Client? httpClient,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    try {
      await DesktopGoogleSignIn(
        clientId: 'client-id',
        openBrowser: browser,
        timeout: timeout,
        httpClient:
            httpClient ??
            MockClient((_) async => fail('no token exchange expected')),
      ).signIn();
    } on DesktopSignInException catch (e) {
      return e;
    }
    fail('sign-in should have failed');
  }

  test('closing the consent screen cancels', () async {
    final error = await failure(
      browserReturning(
        (url) => {
          'error': 'access_denied',
          'state': url.queryParameters['state']!,
        },
      ),
    );
    expect(error.code, 'cancelled');
  });

  test('a redirect for another sign-in is refused', () async {
    final error = await failure(
      browserReturning((_) => {'code': 'stolen', 'state': 'not-ours'}),
    );
    expect(error.code, 'state-mismatch');
  });

  test('Google refusing the code is reported', () async {
    final error = await failure(
      browserReturning(
        (url) => {'code': 'old', 'state': url.queryParameters['state']!},
      ),
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': 'invalid_grant',
            'error_description': 'Bad Request',
          }),
          400,
        ),
      ),
    );
    expect(error.code, 'invalid_grant');
  });

  test('no browser, or no answer in time, stops the sign-in', () async {
    expect((await failure((_) async => false)).code, 'browser-unavailable');
    expect(
      (await failure(
        (_) async => true,
        timeout: const Duration(milliseconds: 100),
      )).code,
      'timeout',
    );
  });
}
