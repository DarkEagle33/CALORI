import 'dart:async';

import 'package:calori_mobile/features/auth/application/auth_controller.dart';
import 'package:calori_mobile/features/auth/domain/auth_models.dart';
import 'package:calori_mobile/features/auth/domain/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class MockAuthRepository implements AuthRepository {
  MockAuthRepository({this.initialUser});

  AuthSessionUser? initialUser;
  final StreamController<AuthSessionUser?> authStreamController =
      StreamController<AuthSessionUser?>.broadcast();

  Future<AuthSessionUser?> Function()? restoreSessionHandler;
  Future<AuthResult> Function(String email, String password)? signUpHandler;
  Future<AuthResult> Function(String email, String password)? signInHandler;
  Future<void> Function()? signOutHandler;
  Future<AuthResult> Function(String email)? resetPasswordHandler;
  Future<String?> Function()? getAccessTokenHandler;

  @override
  AuthSessionUser? get currentUser => initialUser;

  @override
  Stream<AuthSessionUser?> get authStateChanges => authStreamController.stream;

  @override
  Future<String?> getAccessToken() async {
    if (getAccessTokenHandler != null) return getAccessTokenHandler!();
    return initialUser?.id;
  }

  @override
  Future<AuthSessionUser?> restoreSession() async {
    if (restoreSessionHandler != null) return restoreSessionHandler!();
    return initialUser;
  }

  @override
  Future<AuthResult> signUp({required String email, required String password}) async {
    if (signUpHandler != null) return signUpHandler!(email, password);
    final user = AuthSessionUser(id: 'u1', email: email, isDevelopmentMockUser: false);
    initialUser = user;
    authStreamController.add(user);
    return AuthResult.authenticated(user);
  }

  @override
  Future<AuthResult> signIn({required String email, required String password}) async {
    if (signInHandler != null) return signInHandler!(email, password);
    final user = AuthSessionUser(id: 'u1', email: email, isDevelopmentMockUser: false);
    initialUser = user;
    authStreamController.add(user);
    return AuthResult.authenticated(user);
  }

  @override
  Future<void> signOut() async {
    if (signOutHandler != null) await signOutHandler!();
    initialUser = null;
    authStreamController.add(null);
  }

  @override
  Future<AuthResult> resetPassword({required String email}) async {
    if (resetPasswordHandler != null) return resetPasswordHandler!(email);
    return AuthResult.passwordResetSent();
  }

  void dispose() {
    authStreamController.close();
  }
}

void main() {
  late MockAuthRepository mockRepository;
  late AuthController controller;

  setUp(() {
    mockRepository = MockAuthRepository();
    controller = AuthController(mockRepository);
  });

  tearDown(() {
    if (controller.mounted) {
      controller.dispose();
    }
    mockRepository.dispose();
  });

  group('AuthController Session & State Lifecycle Tests', () {
    test('Initializes with unauthenticated status when no session exists', () {
      expect(controller.state.status, AuthStatus.unauthenticated);
      expect(controller.state.isAuthenticated, isFalse);
      expect(controller.state.currentUser, isNull);
    });

    test('Initializes with authenticated status when active session user is present', () {
      final repoWithUser = MockAuthRepository(
        initialUser: const AuthSessionUser(
          id: 'user-init',
          email: 'init@calori.app',
          isDevelopmentMockUser: false,
        ),
      );
      final activeController = AuthController(repoWithUser);

      expect(activeController.state.status, AuthStatus.authenticated);
      expect(activeController.state.isAuthenticated, isTrue);
      expect(activeController.state.currentUser?.id, 'user-init');

      activeController.dispose();
      repoWithUser.dispose();
    });

    test('restoreSession restores authenticated user and transitions to authenticated status', () async {
      mockRepository.restoreSessionHandler = () async {
        return const AuthSessionUser(
          id: 'restored-123',
          email: 'restored@calori.app',
          isDevelopmentMockUser: false,
        );
      };

      final future = controller.restoreSession();
      // Should briefly enter initializing status
      expect(controller.state.isInitializing, isTrue);

      await future;

      expect(controller.state.status, AuthStatus.authenticated);
      expect(controller.state.isAuthenticated, isTrue);
      expect(controller.state.currentUser?.id, 'restored-123');
    });

    test('restoreSession sets unauthenticated status when no session exists on startup', () async {
      mockRepository.restoreSessionHandler = () async => null;

      await controller.restoreSession();

      expect(controller.state.status, AuthStatus.unauthenticated);
      expect(controller.state.isAuthenticated, isFalse);
      expect(controller.state.currentUser, isNull);
    });

    test('restoreSession handles exceptions safely and sets authenticationError status', () async {
      mockRepository.restoreSessionHandler = () async {
        throw StateError('Corrupted session cache');
      };

      await controller.restoreSession();

      expect(controller.state.status, AuthStatus.authenticationError);
      expect(controller.state.failureReason, AuthFailureReason.unknown);
      expect(controller.state.errorMessage, contains('Corrupted session cache'));
    });

    test('Stream subscription updates state when sign-in event arrives', () async {
      const newUser = AuthSessionUser(
        id: 'stream-user',
        email: 'stream@calori.app',
        isDevelopmentMockUser: false,
      );

      mockRepository.authStreamController.add(newUser);
      await pumpEventQueue();

      expect(controller.state.status, AuthStatus.authenticated);
      expect(controller.state.currentUser?.id, 'stream-user');
    });

    test('Stream subscription clears state when sign-out event arrives', () async {
      // First make authenticated
      const user = AuthSessionUser(
        id: 'stream-user',
        email: 'stream@calori.app',
        isDevelopmentMockUser: false,
      );
      mockRepository.authStreamController.add(user);
      await pumpEventQueue();
      expect(controller.state.isAuthenticated, isTrue);

      // Now sign out
      mockRepository.authStreamController.add(null);
      await pumpEventQueue();

      expect(controller.state.status, AuthStatus.unauthenticated);
      expect(controller.state.isAuthenticated, isFalse);
      expect(controller.state.currentUser, isNull);
    });

    test('signUp with email confirmation sets emailConfirmationRequired flag', () async {
      mockRepository.signUpHandler = (email, password) async {
        return AuthResult.emailConfirmationRequired(
          user: AuthSessionUser(id: 'u-conf', email: email, isDevelopmentMockUser: false),
        );
      };

      final result = await controller.signUp(
        email: 'confirm@calori.app',
        password: 'Password123',
      );

      expect(result.emailConfirmationRequired, isTrue);
      expect(controller.state.emailConfirmationRequired, isTrue);
      expect(controller.state.status, AuthStatus.unauthenticated);
      expect(controller.state.isAuthenticated, isFalse);
    });

    test('signOut terminates session, clears user state, and resets to unauthenticated', () async {
      const user = AuthSessionUser(
        id: 'active-user',
        email: 'active@calori.app',
        isDevelopmentMockUser: false,
      );
      mockRepository.initialUser = user;
      final activeController = AuthController(mockRepository);

      await activeController.signOut();

      expect(activeController.state.status, AuthStatus.unauthenticated);
      expect(activeController.state.currentUser, isNull);
      expect(activeController.state.isAuthenticated, isFalse);

      activeController.dispose();
    });

    test('controller dispose cancels stream subscription and avoids memory leaks', () async {
      controller.dispose();

      // Emitting on stream after disposal should not throw or mutate closed controller
      mockRepository.authStreamController.add(const AuthSessionUser(
        id: 'after-dispose',
        email: 'after@calori.app',
        isDevelopmentMockUser: false,
      ));
      await pumpEventQueue();
      // No uncaught exception
    });
  });
}
