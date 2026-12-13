import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/widgets/premium_section_card.dart';
import '../application/auth_controller.dart';
import '../domain/auth_models.dart';

/// Login screen with email/password validation, visibility toggle, loading/error states,
/// and navigation to Forgot Password and Sign Up.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final result = await ref.read(authControllerProvider.notifier).signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
    if (!mounted) return;
    if (result.isSuccess) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRouter.initialRoute,
        (route) => false,
      );
    }
  }

  String _resolveErrorMessage(AuthState authState, AppLocalizations l10n) {
    switch (authState.failureReason) {
      case AuthFailureReason.supabaseNotConfigured:
        return l10n.authSupabaseNotConnectedBanner;
      case AuthFailureReason.invalidCredentials:
        return l10n.authErrorInvalidCredentials;
      case AuthFailureReason.networkError:
        return l10n.authErrorNetwork;
      case AuthFailureReason.rateLimitExceeded:
        return l10n.authErrorRateLimit;
      case AuthFailureReason.invalidEmail:
        return l10n.authErrorEmailRequired;
      case AuthFailureReason.weakPassword:
        return l10n.authErrorPasswordLength;
      case AuthFailureReason.emailConfirmationRequired:
        return l10n.authErrorEmailConfirmationRequired;
      default:
        return authState.errorMessage ?? l10n.authErrorGeneric;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.authLoginTitle),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              PremiumSectionCard(
                leadingIcon: Icons.login_rounded,
                title: l10n.authLoginTitle,
                subtitle: l10n.authLoginSubtitle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const Key('login_email_field'),
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: l10n.authEmailLabel,
                        hintText: l10n.authEmailHint,
                        prefixIcon: const Icon(Icons.email_outlined),
                      ),
                      validator: (value) {
                        if (!AuthFormValidator.isValidEmail(value)) {
                          return l10n.authErrorEmailRequired;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('login_password_field'),
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: l10n.authPasswordLabel,
                        hintText: l10n.authPasswordHint,
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          key: const Key('login_password_visibility_toggle'),
                          tooltip: _obscurePassword
                              ? l10n.authShowPasswordTooltip
                              : l10n.authHidePasswordTooltip,
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (!AuthFormValidator.isValidPassword(value)) {
                          return l10n.authErrorPasswordLength;
                        }
                        return null;
                      },
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        key: const Key('login_forgot_password_button'),
                        onPressed: () {
                          Navigator.of(context)
                              .pushNamed(AppRouter.forgotPasswordRoute);
                        },
                        child: Text(l10n.authForgotPasswordLink),
                      ),
                    ),
                    if (authState.failureReason != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        key: const Key('login_error_banner'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _resolveErrorMessage(authState, l10n),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (ref.watch(caloriDevelopmentModeProvider) &&
                                authState.failureReason ==
                                    AuthFailureReason.supabaseNotConfigured) ...[
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                key: const Key('login_dev_mock_continue_button'),
                                onPressed: () {
                                  ref
                                      .read(authControllerProvider.notifier)
                                      .enterExplicitDevelopmentMockSession(
                                        email: _emailController.text,
                                      );
                                  Navigator.of(context).pushNamedAndRemoveUntil(
                                    AppRouter.initialRoute,
                                    (route) => false,
                                  );
                                },
                                icon: const Icon(Icons.science_outlined, size: 16),
                                label: Text(l10n.authDevSignInAction),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton(
                      key: const Key('login_submit_button'),
                      onPressed: authState.isLoading ? null : _submit,
                      child: authState.isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.authLoginSubmit),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                key: const Key('login_to_signup_button'),
                onPressed: () {
                  Navigator.of(context)
                      .pushReplacementNamed(AppRouter.signUpRoute);
                },
                child: Text(l10n.authNeedAccountPrompt),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
