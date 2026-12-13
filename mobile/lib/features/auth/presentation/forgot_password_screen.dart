import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/premium_section_card.dart';
import '../application/auth_controller.dart';
import '../domain/auth_models.dart';

/// Forgot Password screen with email validation and status feedback.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    await ref
        .read(authControllerProvider.notifier)
        .resetPassword(email: _emailController.text);
  }

  String _resolveErrorMessage(AuthState authState, AppLocalizations l10n) {
    switch (authState.failureReason) {
      case AuthFailureReason.supabaseNotConfigured:
        return l10n.authSupabaseNotConnectedBanner;
      case AuthFailureReason.invalidEmail:
        return l10n.authErrorEmailRequired;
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
        title: Text(l10n.authForgotTitle),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              PremiumSectionCard(
                leadingIcon: Icons.mark_email_read_outlined,
                title: l10n.authForgotTitle,
                subtitle: l10n.authForgotSubtitle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const Key('forgot_email_field'),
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
                    if (authState.passwordResetRequested) ...[
                      const SizedBox(height: 12),
                      Container(
                        key: const Key('forgot_success_banner'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          l10n.authResetSuccessBanner,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    if (authState.failureReason != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        key: const Key('forgot_error_banner'),
                        _resolveErrorMessage(authState, l10n),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      key: const Key('forgot_submit_button'),
                      onPressed: authState.isLoading ? null : _submit,
                      child: Text(l10n.authForgotSubmit),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                key: const Key('forgot_back_to_login_button'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.authBackToLogin),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
