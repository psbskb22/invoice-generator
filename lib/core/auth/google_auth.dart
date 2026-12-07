import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:url_launcher/url_launcher.dart';

import '../error/exceptions.dart';
import 'desktop_google_sign_in.dart';

/// Google sign-in for Firebase Auth on every platform the app runs on:
/// Firebase's popup on the web, the system browser on Windows and Linux,
/// and google_sign_in on Android, iOS and macOS.
class GoogleAuth {
  GoogleAuth({
    required this._auth,
    String? desktopClientId,
    String? desktopClientSecret,
    this.appName = 'the app',
    OpenBrowser? openBrowser,
  }) : _desktopClientId = _nonEmpty(desktopClientId),
       _desktopClientSecret = _nonEmpty(desktopClientSecret),
       _openBrowser = openBrowser ?? _launchBrowser;

  final fb.FirebaseAuth _auth;

  /// OAuth client of type "Desktop app", for Windows and Linux. Empty counts
  /// as unset, so it can come from `String.fromEnvironment`.
  final String? _desktopClientId;
  final String? _desktopClientSecret;

  /// Named on the page the browser shows after a desktop sign-in.
  final String appName;

  final OpenBrowser _openBrowser;

  // google_sign_in 7 must be initialized exactly once, before any other
  // call. Done lazily, so platforms that never use it need no client IDs.
  Future<void>? _googleSignInInit;

  static Future<bool> _launchBrowser(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  static String? _nonEmpty(String? value) =>
      value == null || value.isEmpty ? null : value;

  /// Whether [signIn] works here. On Windows and Linux only once a desktop
  /// OAuth client is configured.
  bool get isSupported =>
      kIsWeb ||
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.macOS => true,
        TargetPlatform.windows || TargetPlatform.linux => _usesDesktopSignIn,
        _ => false,
      };

  bool get _usesDesktopSignIn =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux) &&
      _desktopClientId != null;

  /// Signs in to Firebase with a Google account.
  ///
  /// Throws [AuthException] when Google sign-in fails or is cancelled, and
  /// [fb.FirebaseAuthException] when Firebase refuses the credential.
  Future<fb.UserCredential> signIn() async {
    if (!isSupported) {
      throw AuthException('Google sign-in is not available on this device.');
    }
    if (kIsWeb) {
      // google_sign_in's authenticate() is unsupported on the web.
      return _auth.signInWithPopup(fb.GoogleAuthProvider());
    }
    if (_usesDesktopSignIn) {
      final GoogleDesktopTokens tokens;
      try {
        tokens = await DesktopGoogleSignIn(
          clientId: _desktopClientId!,
          clientSecret: _desktopClientSecret,
          openBrowser: _openBrowser,
          appName: appName,
        ).signIn();
      } on DesktopSignInException catch (e) {
        throw AuthException(
          e.code == 'cancelled' ? 'Google sign-in was cancelled.' : e.message,
        );
      }
      return _auth.signInWithCredential(
        fb.GoogleAuthProvider.credential(
          idToken: tokens.idToken,
          accessToken: tokens.accessToken,
        ),
      );
    }

    final String? idToken;
    try {
      await _ensureGoogleSignIn();
      final account = await GoogleSignIn.instance.authenticate();
      idToken = account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      throw AuthException(_googleSignInMessage(e));
    }
    if (idToken == null) {
      throw AuthException('Google sign-in failed. Please try again.');
    }
    return _auth.signInWithCredential(
      fb.GoogleAuthProvider.credential(idToken: idToken),
    );
  }

  /// Signs out of google_sign_in, if it was used, so the next sign-in asks
  /// for an account again.
  Future<void> signOut() async {
    if (_googleSignInInit == null) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      debugPrint('GoogleAuth: sign-out failed ($e)');
    }
  }

  Future<void> _ensureGoogleSignIn() async {
    final pending = _googleSignInInit ??= GoogleSignIn.instance.initialize();
    try {
      await pending;
    } catch (_) {
      // Allow a retry once the configuration problem is fixed.
      _googleSignInInit = null;
      rethrow;
    }
  }

  static String _googleSignInMessage(GoogleSignInException e) =>
      switch (e.code) {
        GoogleSignInExceptionCode.canceled => 'Sign-in was cancelled.',
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError =>
          'Google sign-in is not configured for this app.',
        _ => 'Google sign-in failed. Please try again.',
      };
}
