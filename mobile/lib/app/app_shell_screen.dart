import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../core/localization/app_localizations.dart';
import '../features/analytics/analytics_screen.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/companion/application/companion_controller.dart';
import '../features/companion/domain/companion_models.dart';
import '../features/companion/presentation/kibo_chat_screen.dart';
import '../features/home/home_screen.dart';
import '../features/nutrition/nutrition_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/workout/workout_screen.dart';

/// Five primary navigation destinations in the CALORI application shell.
enum AppShellDestination {
  home(KiboCompanionContext.home),
  nutrition(KiboCompanionContext.nutrition),
  workout(KiboCompanionContext.workout),
  analytics(KiboCompanionContext.analytics),
  profile(KiboCompanionContext.profile);

  const AppShellDestination(this.companionContext);

  final KiboCompanionContext companionContext;
}

/// Riverpod state provider holding the active bottom navigation destination.
final selectedShellDestinationProvider =
    StateProvider<AppShellDestination>((ref) => AppShellDestination.home);

/// Primary application shell with a 5-destination bottom navigation bar,
/// state preservation via [IndexedStack], and a top-bar AI Assistant entry point.
class AppShellScreen extends ConsumerWidget {
  const AppShellScreen({super.key});

  static const List<Widget> _destinations = [
    HomeScreen(),
    NutritionScreen(),
    WorkoutScreen(),
    AnalyticsScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDevMode = ref.watch(caloriDevelopmentModeProvider) && !kReleaseMode;
    final authState = ref.watch(authControllerProvider);
    if (!isDevMode && !authState.isAuthenticated) {
      return const WelcomeScreen();
    }

    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final activeDestination = ref.watch(selectedShellDestinationProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          IconButton(
            key: const Key('app_bar_ai_assistant_button'),
            tooltip: l10n.aiAssistantTitle,
            onPressed: () => KiboChatScreen.open(context),
            icon: Icon(
              Icons.auto_awesome_rounded,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: IndexedStack(
            index: activeDestination.index,
            children: _destinations,
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: theme.dividerColor, width: 1),
          ),
        ),
        child: NavigationBar(
          key: const Key('calori_bottom_navigation'),
          selectedIndex: activeDestination.index,
          onDestinationSelected: (index) {
            final nextDestination = AppShellDestination.values[index];
            ref.read(selectedShellDestinationProvider.notifier).state =
                nextDestination;
            ref
                .read(kiboCompanionProvider.notifier)
                .syncWithContext(nextDestination.companionContext);
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: l10n.navHome,
            ),
            NavigationDestination(
              icon: const Icon(Icons.restaurant_menu_outlined),
              selectedIcon: const Icon(Icons.restaurant_menu_rounded),
              label: l10n.navNutrition,
            ),
            NavigationDestination(
              icon: const Icon(Icons.fitness_center_outlined),
              selectedIcon: const Icon(Icons.fitness_center_rounded),
              label: l10n.navWorkout,
            ),
            NavigationDestination(
              icon: const Icon(Icons.insights_outlined),
              selectedIcon: const Icon(Icons.insights_rounded),
              label: l10n.navAnalytics,
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: l10n.navProfile,
            ),
          ],
        ),
      ),
    );
  }
}
