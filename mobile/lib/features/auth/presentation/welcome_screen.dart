import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/routing/app_router.dart';
import '../../../core/widgets/premium_section_card.dart';
import '../../companion/domain/companion_models.dart';
import '../../companion/presentation/kibo_character_avatar.dart';
import '../application/auth_controller.dart';

/// Welcome / Introduction screen in the CALORI authentication & onboarding flow.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            // Restrained Kibo greeting card
            PremiumSectionCard(
              title: l10n.welcomeTitle,
              subtitle: l10n.welcomeSubtitle,
              child: Row(
                children: [
                  const KiboCharacterSlot(
                    animationState: KiboAnimationState.happy,
                    expression: KiboFacialExpression.cheerful,
                    size: 62,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        l10n.kiboOnboardingWelcome,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Personalization & non-medical notice
            PremiumSectionCard(
              leadingIcon: Icons.verified_user_outlined,
              title: l10n.onboardingAppBarTitle,
              subtitle: l10n.welcomePersonalizationNotice,
            ),
            const SizedBox(height: 20),

            FilledButton.icon(
              key: const Key('welcome_signup_button'),
              onPressed: () {
                Navigator.of(context).pushNamed(AppRouter.signUpRoute);
              },
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: Text(l10n.welcomeGetStartedAction),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('welcome_login_button'),
              onPressed: () {
                Navigator.of(context).pushNamed(AppRouter.loginRoute);
              },
              icon: const Icon(Icons.login_rounded, size: 18),
              label: Text(l10n.welcomeLoginAction),
            ),
            if (ref.watch(caloriDevelopmentModeProvider) && !kReleaseMode) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                key: const Key('welcome_dev_preview_onboarding_button'),
                onPressed: () {
                  ref
                      .read(authControllerProvider.notifier)
                      .enterExplicitDevelopmentMockSession();
                  Navigator.of(context).pushNamed(AppRouter.onboardingRoute);
                },
                icon: const Icon(Icons.science_outlined, size: 18),
                label: Text(l10n.welcomeDevPreviewOnboardingAction),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
