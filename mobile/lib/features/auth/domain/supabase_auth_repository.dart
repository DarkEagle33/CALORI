import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_models.dart';
import 'auth_repository.dart';

/// Live Supabase Auth implementation of [AuthRepository].
///
/// Features:
/// - Authenticates directly against Supabase GoTrue Auth service.
/// - Never stores or logs plaintext passwords.
/// - Returns typed domain [AuthResult] and [AuthSessionUser] instances.
/// - Handles email confirmation requirements accurately.
/// - Exposes reactive session stream via [authStateChanges].
/// - Provides active JWT access token for API authorization.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({
    SupabaseClient? client,
    GoTrueClient? authClient,
    this.redirectUrl,
  }) : _authClient =
            authClient ?? client?.auth ?? Supabase.instance.client.auth;

  final GoTrueClient _authClient;
  final String? redirectUrl;

  @override
  AuthSessionUser? get currentUser {
    final session = _authClient.currentSession;
    if (session != null && session.isExpired) {
      return null;
    }
    final user = session?.user ?? _authClient.currentUser;
    if (user == null) return null;
    return _mapUser(user);
  }

  @override
  Stream<AuthSessionUser?> get authStateChanges {
    return _authClient.onAuthStateChange.map((authState) {
      if (authState.event == AuthChangeEvent.signedOut) {
        return null;
      }
      final user = authState.session?.user ?? _authClient.currentUser;
      if (user == null) return null;
      return _mapUser(user);
    });
  }

  @override
  Future<String?> getAccessToken() async {
    final session = _authClient.currentSession;
    if (session == null) {
      return null;
    }
    if (session.isExpired) {
      try {
        final res = await _authClient.refreshSession();
        return res.session?.accessToken;
      } catch (_) {
        return null;
      }
    }
    return session.accessToken;
  }

  @override
  Future<AuthSessionUser?> restoreSession() async {
    final session = _authClient.currentSession;
    if (session == null) {
      return null;
    }
    if (session.isExpired) {
      try {
        final res = await _authClient.refreshSession();
        final user = res.user ?? res.session?.user;
        if (user != null) {
          return _mapUser(user);
        }
        return null;
      } catch (_) {
        return null;
      }
    }
    final user = session.user;
    return _mapUser(user);
  }

  @override
  Future<AuthResult> signUp({
    required String email,
    required String password,
  }) async {
    if (!AuthFormValidator.isValidEmail(email)) {
      return AuthResult.failure(AuthFailureReason.invalidEmail);
    }
    if (!AuthFormValidator.isValidPassword(password)) {
      return AuthResult.failure(AuthFailureReason.weakPassword);
    }

    try {
      final res = await _authClient.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: redirectUrl,
      );

      final user = res.user;
      final session = res.session;

      if (session != null && user != null) {
        return AuthResult.authenticated(_mapUser(user));
      } else if (user != null) {
        // When email confirmation is enabled in Supabase, user exists but session is null
        return AuthResult.emailConfirmationRequired(user: _mapUser(user));
      }

      return AuthResult.failure(
        AuthFailureReason.unknown,
        errorMessage: 'Sign up completed without session or user record.',
      );
    } on AuthException catch (e) {
      return _mapAuthException(e);
    } catch (e) {
      if (e is SocketException || e is TimeoutException) {
        return AuthResult.failure(AuthFailureReason.networkError);
      }
      return AuthResult.failure(
        AuthFailureReason.unknown,
        errorMessage: e.toString(),
      );
    }
  }

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    if (!AuthFormValidator.isValidEmail(email)) {
      return AuthResult.failure(AuthFailureReason.invalidEmail);
    }
    if (!AuthFormValidator.isValidPassword(password)) {
      return AuthResult.failure(AuthFailureReason.weakPassword);
    }

    try {
      final res = await _authClient.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final user = res.user;
      if (user != null) {
        return AuthResult.authenticated(_mapUser(user));
      }

      return AuthResult.failure(AuthFailureReason.invalidCredentials);
    } on AuthException catch (e) {
      return _mapAuthException(e);
    } catch (e) {
      if (e is SocketException || e is TimeoutException) {
        return AuthResult.failure(AuthFailureReason.networkError);
      }
      return AuthResult.failure(
        AuthFailureReason.unknown,
        errorMessage: e.toString(),
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _authClient.signOut();
    } catch (e) {
      debugPrint('[SupabaseAuthRepository] Non-fatal error during sign out: $e');
    }
  }

  @override
  Future<AuthResult> resetPassword({
    required String email,
  }) async {
    if (!AuthFormValidator.isValidEmail(email)) {
      return AuthResult.failure(AuthFailureReason.invalidEmail);
    }

    try {
      await _authClient.resetPasswordForEmail(
        email.trim(),
        redirectTo: redirectUrl,
      );
      return AuthResult.passwordResetSent();
    } on AuthException catch (e) {
      return _mapAuthException(e);
    } catch (e) {
      if (e is SocketException || e is TimeoutException) {
        return AuthResult.failure(AuthFailureReason.networkError);
      }
      return AuthResult.failure(
        AuthFailureReason.unknown,
        errorMessage: e.toString(),
      );
    }
  }

  AuthSessionUser _mapUser(User user) {
    return AuthSessionUser(
      id: user.id,
      email: user.email ?? '',
      isDevelopmentMockUser: false,
    );
  }

  AuthResult _mapAuthException(AuthException e) {
    final msg = e.message.toLowerCase();
    final status = int.tryParse(e.statusCode ?? '');

    if (msg.contains('invalid login credentials') ||
        msg.contains('invalid credentials') ||
        (status == 400 && msg.contains('grant'))) {
      return AuthResult.failure(
        AuthFailureReason.invalidCredentials,
        errorMessage: e.message,
      );
    }
    if (msg.contains('user already registered') ||
        msg.contains('email already in use') ||
        msg.contains('already exists')) {
      return AuthResult.failure(
        AuthFailureReason.emailAlreadyInUse,
        errorMessage: e.message,
      );
    }
    if (msg.contains('email not confirmed')) {
      return AuthResult.failure(
        AuthFailureReason.emailConfirmationRequired,
        errorMessage: e.message,
      );
    }
    if (status == 429 || msg.contains('rate limit')) {
      return AuthResult.failure(
        AuthFailureReason.rateLimitExceeded,
        errorMessage: e.message,
      );
    }
    return AuthResult.failure(
      AuthFailureReason.unknown,
      errorMessage: e.message,
    );
  }
}
