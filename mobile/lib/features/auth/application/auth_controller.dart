import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/app_environment_config.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/config/supabase_client_manager.dart';
import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';
import '../domain/supabase_auth_repository.dart';

/// Explicit application authentication status.
enum AuthStatus {
  /// Session restoration or initial authentication check is running.
  initializing,

  /// Successfully authenticated with a verified session user.
  authenticated,

  /// No authenticated session exists.
  unauthenticated,

  /// Client configuration error (e.g. invalid or missing Supabase keys).
  configurationError,

  /// Authentication failure (e.g. invalid credentials, network error).
  authenticationError,
}

/// Immutable authentication UI state.
@immutable
class AuthState {
  const AuthState({
    this.status = AuthStatus.unauthenticated,
    this.currentUser,
    this.isLoading = false,
    this.failureReason,
    this.passwordResetRequested = false,
    this.emailConfirmationRequired = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final AuthSessionUser? currentUser;
  final bool isLoading;
  final AuthFailureReason? failureReason;
  final bool passwordResetRequested;
  final bool emailConfirmationRequired;
  final String? errorMessage;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && currentUser != null;

  bool get isInitializing => status == AuthStatus.initializing;

  AuthState copyWith({
    AuthStatus? status,
    AuthSessionUser? currentUser,
    bool clearUser = false,
    bool? isLoading,
    AuthFailureReason? failureReason,
    bool clearFailure = false,
    bool? passwordResetRequested,
    bool? emailConfirmationRequired,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      currentUser: clearUser ? null : (currentUser ?? this.currentUser),
      isLoading: isLoading ?? this.isLoading,
      failureReason: clearFailure ? null : (failureReason ?? this.failureReason),
      passwordResetRequested:
          passwordResetRequested ?? this.passwordResetRequested,
      emailConfirmationRequired:
          emailConfirmationRequired ?? this.emailConfirmationRequired,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthState &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          currentUser == other.currentUser &&
          isLoading == other.isLoading &&
          failureReason == other.failureReason &&
          passwordResetRequested == other.passwordResetRequested &&
          emailConfirmationRequired == other.emailConfirmationRequired &&
          errorMessage == other.errorMessage;

  @override
  int get hashCode => Object.hash(
        status,
        currentUser,
        isLoading,
        failureReason,
        passwordResetRequested,
        emailConfirmationRequired,
        errorMessage,
      );
}

/// Provider for the active [AuthRepository].
///
/// Matrix:
/// - Debug + Development Mode Enabled: [DevelopmentMockAuthRepository] with stable mock user.
/// - Debug + Development Mode Disabled: [SupabaseAuthRepository] if configured, else [UnconnectedSupabaseAuthRepository].
/// - Release (Development Mode always disabled): [SupabaseAuthRepository] if configured, else [UnconnectedSupabaseAuthRepository].
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final isDevelopmentMode = ref.watch(caloriDevelopmentModeProvider);
  if (isDevelopmentMode) {
    return DevelopmentMockAuthRepository(
      initialUser: CaloriAppConfig.defaultDevelopmentUser,
    );
  }

  final client = SupabaseClientManager.client;
  if (client != null) {
    final envConfig = AppEnvironmentConfig.current();
    final redirectUrl = envConfig.supabase.authRedirectUrl ??
        SupabaseConfig.defaultAuthRedirectUrl;
    return SupabaseAuthRepository(
      client: client,
      redirectUrl: redirectUrl,
    );
  }
  return UnconnectedSupabaseAuthRepository();
});

/// Riverpod controller coordinating authentication operations and session state.
class AuthController extends StateNotifier<AuthState> {
  AuthController(
    this._repository, {
    bool autoRestoreSession = false,
  }) : super(
          autoRestoreSession
              ? const AuthState(
                  status: AuthStatus.initializing,
                  isLoading: true,
                )
              : (_repository.currentUser != null
                  ? AuthState(
                      status: AuthStatus.authenticated,
                      currentUser: _repository.currentUser,
                    )
                  : const AuthState(status: AuthStatus.unauthenticated)),
        ) {
    _subscribeToAuthChanges();
    if (autoRestoreSession) {
      unawaited(restoreSession());
    }
  }

  final AuthRepository _repository;
  StreamSubscription<AuthSessionUser?>? _authSubscription;

  void _subscribeToAuthChanges() {
    _authSubscription = _repository.authStateChanges.listen(
      (user) {
        if (user != null) {
          state = state.copyWith(
            status: AuthStatus.authenticated,
            currentUser: user,
            isLoading: false,
            clearFailure: true,
            clearErrorMessage: true,
          );
        } else {
          if (state.currentUser != null) {
            state = const AuthState(
              status: AuthStatus.unauthenticated,
              currentUser: null,
            );
          }
        }
      },
      onError: (Object error) {
        state = state.copyWith(
          status: AuthStatus.authenticationError,
          isLoading: false,
          failureReason: AuthFailureReason.unknown,
          errorMessage: error.toString(),
        );
      },
    );
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  /// Restores any persisted session on startup.
  Future<void> restoreSession() async {
    state = state.copyWith(
      status: AuthStatus.initializing,
      isLoading: true,
      clearFailure: true,
      clearErrorMessage: true,
    );

    try {
      final user = await _repository.restoreSession();
      if (user != null) {
        state = AuthState(
          status: AuthStatus.authenticated,
          currentUser: user,
        );
      } else {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    } catch (e) {
      state = AuthState(
        status: AuthStatus.authenticationError,
        failureReason: AuthFailureReason.unknown,
        errorMessage: e.toString(),
      );
    }
  }

  void clearFeedback() {
    state = state.copyWith(
      clearFailure: true,
      clearErrorMessage: true,
      passwordResetRequested: false,
      emailConfirmationRequired: false,
    );
  }

  Future<AuthResult> signUp({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(
      isLoading: true,
      clearFailure: true,
      clearErrorMessage: true,
      passwordResetRequested: false,
      emailConfirmationRequired: false,
    );

    final result = await _repository.signUp(email: email, password: password);
    if (result.emailConfirmationRequired) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        isLoading: false,
        emailConfirmationRequired: true,
      );
    } else if (result.isSuccess && result.user != null) {
      state = AuthState(
        status: AuthStatus.authenticated,
        currentUser: result.user,
      );
    } else {
      state = state.copyWith(
        status: AuthStatus.authenticationError,
        isLoading: false,
        failureReason: result.failureReason,
        errorMessage: result.errorMessage,
      );
    }
    return result;
  }

  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(
      isLoading: true,
      clearFailure: true,
      clearErrorMessage: true,
      passwordResetRequested: false,
      emailConfirmationRequired: false,
    );

    final result = await _repository.signIn(email: email, password: password);
    if (result.isSuccess && result.user != null) {
      state = AuthState(
        status: AuthStatus.authenticated,
        currentUser: result.user,
      );
    } else {
      state = state.copyWith(
        status: AuthStatus.authenticationError,
        isLoading: false,
        failureReason: result.failureReason,
        errorMessage: result.errorMessage,
      );
    }
    return result;
  }

  Future<AuthResult> resetPassword({required String email}) async {
    state = state.copyWith(
      isLoading: true,
      clearFailure: true,
      clearErrorMessage: true,
      passwordResetRequested: false,
      emailConfirmationRequired: false,
    );

    final result = await _repository.resetPassword(email: email);
    state = state.copyWith(
      status: result.isSuccess
          ? AuthStatus.unauthenticated
          : AuthStatus.authenticationError,
      isLoading: false,
      failureReason: result.failureReason,
      passwordResetRequested: result.passwordResetRequested,
      errorMessage: result.errorMessage,
    );
    return result;
  }

  /// Explicitly enters a clearly marked Development Mock session for UI testing
  /// when live Supabase Auth is not connected.
  void enterExplicitDevelopmentMockSession({
    String email = 'dev.preview@calori.local',
  }) {
    state = AuthState(
      status: AuthStatus.authenticated,
      currentUser: AuthSessionUser(
        id: 'dev-mock-user-001',
        email: email.trim().isEmpty ? 'dev.preview@calori.local' : email.trim(),
        isDevelopmentMockUser: true,
      ),
    );
  }

  Future<void> signOut() async {
    state = state.copyWith(isLoading: true);
    await _repository.signOut();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  final shouldAutoRestore = repository is SupabaseAuthRepository;
  return AuthController(
    repository,
    autoRestoreSession: shouldAutoRestore,
  );
});
