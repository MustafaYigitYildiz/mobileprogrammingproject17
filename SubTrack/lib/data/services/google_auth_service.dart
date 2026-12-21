import 'dart:async';

import 'package:google_sign_in/google_sign_in.dart';

import '../../core/secrets.dart';

/// Thrown when Google Sign-In is not set up for this build (see SETUP.md).
class AuthConfigException implements Exception {
  final String message;
  const AuthConfigException(this.message);
  @override
  String toString() => message;
}

/// Thrown when the user closes the Google dialog.
class AuthCancelledException implements Exception {
  const AuthCancelledException();
}

abstract class AuthService {
  Future<String?> restoreSession();
  Future<String> signIn();
  Future<String?> getAccessToken({bool interactive = false});
  Future<void> signOut();
}

/// OAuth 2.0 sign-in with the user's own Google account.
/// Only the read-only Gmail scope is requested.
class GoogleAuthService implements AuthService {
  static const gmailScope = 'https://www.googleapis.com/auth/gmail.readonly';
  static const scopes = <String>[gmailScope];

  GoogleSignInAccount? _account;
  bool _initialized = false;

  Future<void> _init() async {
    if (_initialized) return;
    if (!Secrets.hasGoogleConfig) {
      throw const AuthConfigException('Google Sign-In is not configured for this build.');
    }
    await GoogleSignIn.instance.initialize(serverClientId: Secrets.googleServerClientId);
    _initialized = true;
  }

  /// Silently signs the previous user back in. Returns their email or null.
  @override
  Future<String?> restoreSession() async {
    try {
      await _init();
      final future = GoogleSignIn.instance.attemptLightweightAuthentication();
      _account = future == null ? null : await future.timeout(const Duration(seconds: 15));
      return _account?.email;
    } catch (_) {
      return null;
    }
  }

  /// Interactive sign-in followed by the Gmail permission dialog.
  /// Returns the signed-in email address.
  @override
  Future<String> signIn() async {
    await _init();
    try {
      _account = await GoogleSignIn.instance.authenticate(scopeHint: scopes);
      await _account!.authorizationClient.authorizeScopes(scopes);
      return _account!.email;
    } on GoogleSignInException catch (e) {
      switch (e.code) {
        case GoogleSignInExceptionCode.canceled:
        case GoogleSignInExceptionCode.interrupted:
          throw const AuthCancelledException();
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          throw AuthConfigException(e.description ?? 'Google Sign-In configuration error.');
        default:
          rethrow;
      }
    }
  }

  @override
  Future<String?> getAccessToken({bool interactive = false}) async {
    await _init();
    if (_account == null) {
      try {
        _account = await GoogleSignIn.instance.attemptLightweightAuthentication()?.timeout(const Duration(seconds: 15));
      } catch (_) {
        _account = null;
      }
    }
    final client = _account?.authorizationClient ?? GoogleSignIn.instance.authorizationClient;
    final auth = await client.authorizationForScopes(scopes);
    if (auth != null) return auth.accessToken;
    if (!interactive) return null;
    final granted = await client.authorizeScopes(scopes);
    return granted.accessToken;
  }

  /// Signs out and revokes Gmail access.
  @override
  Future<void> signOut() async {
    if (!_initialized) return;
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (_) {
      await GoogleSignIn.instance.signOut();
    }
    _account = null;
  }
}
