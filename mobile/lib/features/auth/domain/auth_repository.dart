import 'dart:async';

import 'auth_models.dart';

/// Clean authentication abstraction ready for live Supabase Auth integration.
///
/// Implementations must never persist or log plaintext passwords.
abstract interface class AuthRepository {
  /// The currently active authenticated session user, or null if unauthenticated.
  AuthSessionUser? get currentUser;

  /// Stream of authentication state changes (sign-in, sign-out, session restoration).
  Stream<AuthSessionUser?> get authStateChanges;

  /// Retrieves the active JWT access token for API authorization.
  ///
  /// Returns null if unauthenticated or if the session is expired and cannot be refreshed.
  Future<String?> getAccessToken();

  /// Restores any persisted session on startup.
  Future<AuthSessionUser?> restoreSession();

  Future<AuthResult> signUp({
    required String email,
    required String password,
  });

  Future<AuthResult> signIn({
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<AuthResult> resetPassword({
    required String email,
  });
}

/// Default production-safe repository used while Supabase is not yet connected.
///
/// Never pretends live authentication succeeded and never fabricates fake
/// production sessions.
class UnconnectedSupabaseAuthRepository implements AuthRepository {
  @override
  AuthSessionUser? get currentUser => null;

  @override
  Stream<AuthSessionUser?> get authStateChanges =>
      Stream<AuthSessionUser?>.value(null);

  @override
  Future<String?> getAccessToken() async => null;

  @override
  Future<AuthSessionUser?> restoreSession() async => null;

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
    return AuthResult.failure(AuthFailureReason.supabaseNotConfigured);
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
    return AuthResult.failure(AuthFailureReason.supabaseNotConfigured);
  }

  @override
  Future<void> signOut() async {}

  @override
  Future<AuthResult> resetPassword({
    required String email,
  }) async {
    if (!AuthFormValidator.isValidEmail(email)) {
      return AuthResult.failure(AuthFailureReason.invalidEmail);
    }
    return AuthResult.failure(AuthFailureReason.supabaseNotConfigured);
  }
}

/// Explicitly identified development/mock [AuthRepository] for UI testing and
/// local navigation flow verification (`Welcome -> Auth -> Onboarding -> Shell`).
///
/// Never stores plaintext passwords; the `password` parameter is validated for
/// format only and immediately discarded.
class DevelopmentMockAuthRepository implements AuthRepository {
  DevelopmentMockAuthRepository({AuthSessionUser? initialUser})
      : _currentUser = initialUser;

  AuthSessionUser? _currentUser;
  final StreamController<AuthSessionUser?> _authStateController =
      StreamController<AuthSessionUser?>.broadcast();

  @override
  AuthSessionUser? get currentUser => _currentUser;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _authStateController.stream;

  @override
  Future<String?> getAccessToken() async => _currentUser?.id;

  @override
  Future<AuthSessionUser?> restoreSession() async => _currentUser;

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
    final user = AuthSessionUser(
      id: 'dev-mock-user-001',
      email: email.trim().toLowerCase(),
      isDevelopmentMockUser: true,
    );
    _currentUser = user;
    _authStateController.add(user);
    return AuthResult.authenticated(user);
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
    final user = AuthSessionUser(
      id: 'dev-mock-user-001',
      email: email.trim().toLowerCase(),
      isDevelopmentMockUser: true,
    );
    _currentUser = user;
    _authStateController.add(user);
    return AuthResult.authenticated(user);
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _authStateController.add(null);
  }

  @override
  Future<AuthResult> resetPassword({
    required String email,
  }) async {
    if (!AuthFormValidator.isValidEmail(email)) {
      return AuthResult.failure(AuthFailureReason.invalidEmail);
    }
    return AuthResult.passwordResetSent();
  }

  void dispose() {
    _authStateController.close();
  }
}
