import 'dart:async';
import 'dart:io';

import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/supabase_auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeGoTrueClient extends Fake implements GoTrueClient {
  User? mockCurrentUser;
  Session? mockCurrentSession;
  String? lastEmailRedirectTo;
  final StreamController<AuthState> _authStateController =
      StreamController<AuthState>.broadcast();

  // Handlers for testing various scenarios
  Future<AuthResponse> Function({required String email, required String password})?
      signUpHandler;
  Future<AuthResponse> Function({required String email, required String password})?
      signInHandler;
  Future<void> Function(String email)? resetPasswordHandler;
  Future<AuthResponse> Function()? refreshSessionHandler;
  Future<void> Function()? signOutHandler;

  @override
  User? get currentUser => mockCurrentUser ?? mockCurrentSession?.user;

  @override
  Session? get currentSession => mockCurrentSession;

  @override
  Stream<AuthState> get onAuthStateChange => _authStateController.stream;

  void emitAuthState(AuthChangeEvent event, Session? session) {
    _authStateController.add(AuthState(event, session));
  }

  @override
  Future<AuthResponse> signUp({
    String? email,
    String? phone,
    required String password,
    String? emailRedirectTo,
    Map<String, dynamic>? data,
    dynamic captchaToken,
    OtpChannel? channel,
  }) async {
    lastEmailRedirectTo = emailRedirectTo;
    if (signUpHandler != null) {
      return signUpHandler!(email: email!, password: password);
    }
    final user = User(
      id: 'test-user-001',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01',
      email: email,
    );
    final session = Session(
      accessToken: 'test-jwt-access-token',
      tokenType: 'bearer',
      user: user,
    );
    mockCurrentUser = user;
    mockCurrentSession = session;
    return AuthResponse(session: session, user: user);
  }

  @override
  Future<AuthResponse> signInWithPassword({
    String? email,
    String? phone,
    required String password,
    dynamic captchaToken,
  }) async {
    if (signInHandler != null) {
      return signInHandler!(email: email!, password: password);
    }
    final user = User(
      id: 'test-user-001',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01',
      email: email,
    );
    final session = Session(
      accessToken: 'test-jwt-access-token',
      tokenType: 'bearer',
      user: user,
    );
    mockCurrentUser = user;
    mockCurrentSession = session;
    return AuthResponse(session: session, user: user);
  }

  @override
  Future<void> signOut({SignOutScope scope = SignOutScope.global}) async {
    if (signOutHandler != null) {
      await signOutHandler!();
      return;
    }
    mockCurrentUser = null;
    mockCurrentSession = null;
    emitAuthState(AuthChangeEvent.signedOut, null);
  }

  @override
  Future<void> resetPasswordForEmail(
    String email, {
    String? redirectTo,
    dynamic captchaToken,
  }) async {
    if (resetPasswordHandler != null) {
      await resetPasswordHandler!(email);
      return;
    }
  }

  @override
  Future<AuthResponse> refreshSession([String? refreshToken]) async {
    if (refreshSessionHandler != null) {
      return refreshSessionHandler!();
    }
    return AuthResponse(session: mockCurrentSession, user: mockCurrentUser);
  }

  @override
  void dispose() {
    _authStateController.close();
  }
}

void main() {
  late FakeGoTrueClient fakeAuthClient;
  late SupabaseAuthRepository repository;

  setUp(() {
    fakeAuthClient = FakeGoTrueClient();
    repository = SupabaseAuthRepository(
      authClient: fakeAuthClient,
      redirectUrl: 'com.calori.app://auth-callback',
    );
  });

  tearDown(() {
    fakeAuthClient.dispose();
  });

  group('SupabaseAuthRepository Tests', () {
    test('Successful sign-up with immediate session returns authenticated AuthResult', () async {
      final result = await repository.signUp(
        email: 'newuser@calori.app',
        password: 'Password123',
      );

      expect(result.isSuccess, isTrue);
      expect(result.user, isNotNull);
      expect(result.user!.id, 'test-user-001');
      expect(result.user!.email, 'newuser@calori.app');
      expect(result.user!.isDevelopmentMockUser, isFalse);
      expect(result.emailConfirmationRequired, isFalse);
    });

    test('Sign-up with email confirmation required returns emailConfirmationRequired AuthResult', () async {
      fakeAuthClient.signUpHandler = ({required email, required password}) async {
        final user = User(
          id: 'unconfirmed-user-002',
          appMetadata: {},
          userMetadata: {},
          aud: 'authenticated',
          createdAt: '2026-01-01',
          email: email,
        );
        // Supabase returns user but session is null when email confirmation is enabled
        return AuthResponse(session: null, user: user);
      };

      final result = await repository.signUp(
        email: 'unconfirmed@calori.app',
        password: 'Password123',
      );

      expect(result.isSuccess, isTrue);
      expect(result.emailConfirmationRequired, isTrue);
      expect(result.user?.id, 'unconfirmed-user-002');
    });

    test('Sign-up with duplicate email maps to emailAlreadyInUse failure', () async {
      fakeAuthClient.signUpHandler = ({required email, required password}) async {
        throw const AuthException(
          'User already registered',
          statusCode: '400',
        );
      };

      final result = await repository.signUp(
        email: 'existing@calori.app',
        password: 'Password123',
      );

      expect(result.isSuccess, isFalse);
      expect(result.failureReason, AuthFailureReason.emailAlreadyInUse);
    });

    test('Sign-in with valid credentials returns authenticated user', () async {
      final result = await repository.signIn(
        email: 'existing@calori.app',
        password: 'Password123',
      );

      expect(result.isSuccess, isTrue);
      expect(result.user?.id, 'test-user-001');
      expect(result.user?.email, 'existing@calori.app');
    });

    test('Sign-in with invalid credentials maps to invalidCredentials failure', () async {
      fakeAuthClient.signInHandler = ({required email, required password}) async {
        throw const AuthException(
          'Invalid login credentials',
          statusCode: '400',
        );
      };

      final result = await repository.signIn(
        email: 'wrong@calori.app',
        password: 'WrongPassword123',
      );

      expect(result.isSuccess, isFalse);
      expect(result.failureReason, AuthFailureReason.invalidCredentials);
    });

    test('Network failure maps to networkError failure', () async {
      fakeAuthClient.signInHandler = ({required email, required password}) async {
        throw const SocketException('Failed host lookup');
      };

      final result = await repository.signIn(
        email: 'offline@calori.app',
        password: 'Password123',
      );

      expect(result.isSuccess, isFalse);
      expect(result.failureReason, AuthFailureReason.networkError);
    });

    test('Rate limit maps to rateLimitExceeded failure', () async {
      fakeAuthClient.signInHandler = ({required email, required password}) async {
        throw const AuthException(
          'Rate limit exceeded. Try again in 60s.',
          statusCode: '429',
        );
      };

      final result = await repository.signIn(
        email: 'spam@calori.app',
        password: 'Password123',
      );

      expect(result.isSuccess, isFalse);
      expect(result.failureReason, AuthFailureReason.rateLimitExceeded);
    });

    test('Sign-out terminates session and clears user', () async {
      // First sign in
      await repository.signIn(
        email: 'test@calori.app',
        password: 'Password123',
      );
      expect(repository.currentUser, isNotNull);

      // Sign out
      await repository.signOut();
      expect(repository.currentUser, isNull);
    });

    test('Password reset request returns passwordResetSent', () async {
      final result = await repository.resetPassword(email: 'forgot@calori.app');

      expect(result.isSuccess, isTrue);
      expect(result.passwordResetRequested, isTrue);
    });

    test('Session restoration returns authenticated user if valid session exists', () async {
      final user = const User(
        id: 'restored-user-777',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01',
        email: 'restored@calori.app',
      );
      fakeAuthClient.mockCurrentSession = Session(
        accessToken: 'saved-access-token',
        tokenType: 'bearer',
        expiresIn: 3600,
        user: user,
      );

      final restoredUser = await repository.restoreSession();

      expect(restoredUser, isNotNull);
      expect(restoredUser!.id, 'restored-user-777');
      expect(restoredUser.email, 'restored@calori.app');
      expect(restoredUser.isDevelopmentMockUser, isFalse);
    });

    test('Session restoration returns null when no session exists', () async {
      fakeAuthClient.mockCurrentSession = null;
      fakeAuthClient.mockCurrentUser = null;

      final restoredUser = await repository.restoreSession();

      expect(restoredUser, isNull);
    });

    test('getAccessToken returns access token from current session', () async {
      final user = const User(
        id: 'user-token-test',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01',
        email: 'token@calori.app',
      );
      fakeAuthClient.mockCurrentSession = Session(
        accessToken: 'valid-jwt-token-xyz',
        tokenType: 'bearer',
        expiresIn: 3600,
        user: user,
      );

      final token = await repository.getAccessToken();
      expect(token, 'valid-jwt-token-xyz');
    });

    test('authStateChanges stream emits user changes reactively', () async {
      final emittedUsers = <AuthSessionUser?>[];
      final sub = repository.authStateChanges.listen((user) {
        emittedUsers.add(user);
      });

      final user = const User(
        id: 'stream-user-999',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01',
        email: 'stream@calori.app',
      );
      final session = Session(
        accessToken: 'stream-token',
        tokenType: 'bearer',
        user: user,
      );

      fakeAuthClient.emitAuthState(AuthChangeEvent.signedIn, session);
      await pumpEventQueue();

      fakeAuthClient.emitAuthState(AuthChangeEvent.signedOut, null);
      await pumpEventQueue();

      expect(emittedUsers.length, 2);
      expect(emittedUsers[0]?.id, 'stream-user-999');
      expect(emittedUsers[1], isNull);

      await sub.cancel();
    });

    test('SupabaseAuthRepository propagates configured redirectUrl to _authClient.signUp', () async {
      await repository.signUp(
        email: 'redirect_test@calori.app',
        password: 'Password123',
      );

      expect(
        fakeAuthClient.lastEmailRedirectTo,
        'com.calori.app://auth-callback',
      );
    });

    test('SupabaseAuthRepository passes null emailRedirectTo when not configured', () async {
      final unconfiguredRepo = SupabaseAuthRepository(
        authClient: fakeAuthClient,
      );

      await unconfiguredRepo.signUp(
        email: 'no_redirect@calori.app',
        password: 'Password123',
      );

      expect(fakeAuthClient.lastEmailRedirectTo, isNull);
    });
  });
}
