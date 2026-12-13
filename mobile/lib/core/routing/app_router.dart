import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_shell_screen.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/sign_up_screen.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/companion/presentation/kibo_chat_screen.dart';
import '../../features/home/home_placeholder_screen.dart';
import '../../features/onboarding/application/onboarding_controller.dart';
import '../../features/onboarding/presentation/onboarding_flow_screen.dart';

/// Root entry gate routing users through the authentication and onboarding abstractions:
/// - Unauthenticated -> [WelcomeScreen]
/// - Authenticated & onboarding incomplete -> [OnboardingFlowScreen]
/// - Authenticated & onboarding complete -> [AppShellScreen]
class AuthEntryGateScreen extends ConsumerWidget {
  const AuthEntryGateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    if (authState.isInitializing) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (!authState.isAuthenticated) {
      return const WelcomeScreen();
    }

    // Only watch onboarding state after confirming authenticated status,
    // avoiding unauthorized repository access exceptions during sign-out.
    final onboardingState = ref.watch(onboardingControllerProvider);

    if (onboardingState.isCheckingStatus) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (onboardingState.statusCheckError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 56,
                  color: Colors.amber,
                ),
                const SizedBox(height: 16),
                Text(
                  'Bağlantı Hatası / Connection Error',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  onboardingState.statusCheckError!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => ref
                      .read(onboardingControllerProvider.notifier)
                      .checkOnboardingStatus(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Tekrar Dene / Retry'),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () =>
                      ref.read(authControllerProvider.notifier).signOut(),
                  child: const Text('Çıkış Yap / Sign Out'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!onboardingState.statusCheckCompleted) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (!onboardingState.isOnboardingComplete) {
      return const OnboardingFlowScreen();
    }
    return const AppShellScreen();
  }
}

/// Central route configuration for the CALORI application.
abstract final class AppRouter {
  static const String initialRoute = '/';
  static const String welcomeRoute = '/welcome';
  static const String signUpRoute = '/auth/signup';
  static const String loginRoute = '/auth/login';
  static const String forgotPasswordRoute = '/auth/forgot-password';
  static const String onboardingRoute = '/onboarding';
  static const String shellRoute = '/shell';
  static const String legacyPlaceholderRoute = '/placeholder';
  static const String aiAssistantRoute = '/ai-assistant';

  static Map<String, WidgetBuilder> get routes => {
        initialRoute: (context) => const AuthEntryGateScreen(),
        welcomeRoute: (context) => const WelcomeScreen(),
        signUpRoute: (context) => const SignUpScreen(),
        loginRoute: (context) => const LoginScreen(),
        forgotPasswordRoute: (context) => const ForgotPasswordScreen(),
        onboardingRoute: (context) => const OnboardingFlowScreen(),
        shellRoute: (context) => const AppShellScreen(),
        legacyPlaceholderRoute: (context) => const HomePlaceholderScreen(),
        aiAssistantRoute: (context) => const KiboChatScreen(),
      };
}
