import 'package:flutter/foundation.dart';

/// Authenticated session user representation (never contains passwords or secrets).
@immutable
class AuthSessionUser {
  const AuthSessionUser({
    required this.id,
    required this.email,
    required this.isDevelopmentMockUser,
  });

  final String id;
  final String email;

  /// Explicitly identifies whether this session was created by the local
  /// development/mock repository for UI testing rather than live Supabase Auth.
  final bool isDevelopmentMockUser;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthSessionUser &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          email == other.email &&
          isDevelopmentMockUser == other.isDevelopmentMockUser;

  @override
  int get hashCode => Object.hash(id, email, isDevelopmentMockUser);

  @override
  String toString() =>
      'AuthSessionUser(id: $id, email: $email, isDevMock: $isDevelopmentMockUser)';
}

/// Structured reasons why an authentication operation did not complete.
enum AuthFailureReason {
  invalidEmail,
  weakPassword,
  supabaseNotConfigured,
  invalidCredentials,
  emailAlreadyInUse,
  emailConfirmationRequired,
  networkError,
  rateLimitExceeded,
  unknown,
}

/// Result returned by [AuthRepository] operations.
@immutable
class AuthResult {
  const AuthResult._({
    required this.isSuccess,
    this.user,
    this.failureReason,
    this.passwordResetRequested = false,
    this.emailConfirmationRequired = false,
    this.errorMessage,
  });

  factory AuthResult.authenticated(AuthSessionUser user) {
    return AuthResult._(
      isSuccess: true,
      user: user,
    );
  }

  factory AuthResult.emailConfirmationRequired({
    AuthSessionUser? user,
    String? message,
  }) {
    return AuthResult._(
      isSuccess: true,
      user: user,
      emailConfirmationRequired: true,
      errorMessage: message,
    );
  }

  factory AuthResult.passwordResetSent() {
    return const AuthResult._(
      isSuccess: true,
      passwordResetRequested: true,
    );
  }

  factory AuthResult.failure(
    AuthFailureReason reason, {
    String? errorMessage,
  }) {
    return AuthResult._(
      isSuccess: false,
      failureReason: reason,
      errorMessage: errorMessage,
    );
  }

  final bool isSuccess;
  final AuthSessionUser? user;
  final AuthFailureReason? failureReason;
  final bool passwordResetRequested;
  final bool emailConfirmationRequired;
  final String? errorMessage;
}

/// Stateless input validators for authentication forms.
abstract final class AuthFormValidator {
  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );
  static final RegExp _letterRegex = RegExp(r'[A-Za-z]');
  static final RegExp _digitRegex = RegExp(r'\d');

  static bool isValidEmail(String? raw) {
    if (raw == null) {
      return false;
    }
    final trimmed = raw.trim();
    return trimmed.isNotEmpty &&
        trimmed.length <= 254 &&
        _emailRegex.hasMatch(trimmed);
  }

  static bool isValidPassword(String? raw) {
    if (raw == null || raw.length < 8) {
      return false;
    }
    return _letterRegex.hasMatch(raw) && _digitRegex.hasMatch(raw);
  }
}
