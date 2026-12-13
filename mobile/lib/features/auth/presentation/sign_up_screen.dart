import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/widgets/premium_section_card.dart';
import '../application/auth_controller.dart';
import '../domain/auth_models.dart';

/// Sign Up screen with email/password validation, password visibility toggles,
/// loading/error handling, and explicit development mock fallback.
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final result = await ref.read(authControllerProvider.notifier).signUp(
          email: _emailController.text,
          password: _passwordController.text,
        );
    if (!mounted) return;
    if (result.isSuccess && !result.emailConfirmationRequired) {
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
      case AuthFailureReason.emailAlreadyInUse:
        return l10n.authErrorEmailInUse;
      case AuthFailureReason.invalidEmail:
        return l10n.authErrorEmailRequired;
      case AuthFailureReason.weakPassword:
        return l10n.authErrorPasswordLength;
      case AuthFailureReason.networkError:
        return l10n.authErrorNetwork;
      case AuthFailureReason.rateLimitExceeded:
        return l10n.authErrorRateLimit;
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
        title: Text(l10n.authSignUpTitle),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              PremiumSectionCard(
                leadingIcon: Icons.person_add_alt_1_rounded,
                title: l10n.authSignUpTitle,
                subtitle: l10n.authSignUpSubtitle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const Key('signup_email_field'),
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
                      key: const Key('signup_password_field'),
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: l10n.authPasswordLabel,
                        hintText: l10n.authPasswordHint,
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          key: const Key('signup_password_visibility_toggle'),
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
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('signup_confirm_password_field'),
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirmPassword,
                      decoration: InputDecoration(
                        labelText: l10n.authConfirmPasswordLabel,
                        prefixIcon: const Icon(Icons.lock_reset_rounded),
                        suffixIcon: IconButton(
                          key: const Key(
                              'signup_confirm_password_visibility_toggle'),
                          onPressed: () {
                            setState(() {
                              _obscureConfirmPassword =
                                  !_obscureConfirmPassword;
                            });
                          },
                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null ||
                            value != _passwordController.text) {
                          return l10n.authErrorPasswordMismatch;
                        }
                        return null;
                      },
                    ),
                    if (authState.emailConfirmationRequired) ...[
                      const SizedBox(height: 14),
                      Container(
                        key: const Key('signup_email_confirmation_banner'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.authEmailConfirmationBanner,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              key: const Key('signup_confirmation_to_login_button'),
                              onPressed: () {
                                Navigator.of(context)
                                    .pushReplacementNamed(AppRouter.loginRoute);
                              },
                              icon: const Icon(Icons.login_rounded, size: 16),
                              label: Text(l10n.authBackToLogin),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (authState.failureReason != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        key: const Key('signup_error_banner'),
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
                                key: const Key('signup_dev_mock_continue_button'),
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
                    const SizedBox(height: 18),
                    FilledButton(
                      key: const Key('signup_submit_button'),
                      onPressed: authState.isLoading ? null : _submit,
                      child: authState.isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.authSignUpSubmit),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                key: const Key('signup_to_login_button'),
                onPressed: () {
                  Navigator.of(context)
                      .pushReplacementNamed(AppRouter.loginRoute);
                },
                child: Text(l10n.authHaveAccountPrompt),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
