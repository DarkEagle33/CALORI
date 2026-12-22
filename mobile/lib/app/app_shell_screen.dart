import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/app_config.dart';
import '../core/localization/app_localizations.dart';
import '../features/analytics/analytics_screen.dart';
import '../features/analytics/application/analytics_controller.dart';
import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/companion/application/companion_controller.dart';
import '../features/companion/domain/companion_models.dart';
import '../features/companion/presentation/kibo_chat_screen.dart';
import '../features/home/home_screen.dart';
import '../features/nutrition/application/image_acquisition_controller.dart';
import '../features/nutrition/application/nutrition_controller.dart';
import '../features/nutrition/domain/image_acquisition_models.dart';
import '../features/nutrition/domain/nutrition_models.dart';
import '../features/nutrition/nutrition_screen.dart';
import '../features/nutrition/presentation/ai_photo_analysis_sheet.dart';
import '../features/nutrition/presentation/food_search_sheet.dart';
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
class AppShellScreen extends ConsumerStatefulWidget {
  const AppShellScreen({super.key});

  @override
  ConsumerState<AppShellScreen> createState() => _AppShellScreenState();
}

class _AppShellScreenState extends ConsumerState<AppShellScreen>
    with WidgetsBindingObserver {
  static const List<Widget> _destinations = [
    HomeScreen(),
    NutritionScreen(),
    WorkoutScreen(),
    AnalyticsScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(nutritionControllerProvider.notifier).syncToTodayIfDayChanged();
      ref
          .read(analyticsControllerProvider.notifier)
          .syncReferenceDateToTodayIfChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDevMode = ref.watch(caloriDevelopmentModeProvider) && !kReleaseMode;
    final authState = ref.watch(authControllerProvider);
    if (!isDevMode && !authState.isAuthenticated) {
      return const WelcomeScreen();
    }

    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final isTr = languageCode == 'tr';
    final activeDestination = ref.watch(selectedShellDestinationProvider);
    final showQuickAddFab = activeDestination == AppShellDestination.home ||
        activeDestination == AppShellDestination.nutrition;

    Future<void> triggerPhotoFromShell(ImageAcquisitionSource source) async {
      final controller = ref.read(nutritionControllerProvider.notifier);
      final imageController =
          ref.read(imageAcquisitionControllerProvider.notifier);
      final sourceType =
          source == ImageAcquisitionSource.camera ? 'Camera' : 'Gallery';
      controller.discardAiEstimate();
      final acquisitionFuture = imageController.acquireImage(source);
      Future<void>? analysisFuture;
      if (isDevMode) {
        analysisFuture = controller.startAiPhotoAnalysis(
          sourceType: sourceType,
          targetCategory: MealCategory.dinner,
        );
      } else {
        analysisFuture = acquisitionFuture.then((acquiredOk) async {
          if (!acquiredOk) return;
          final acquired =
              ref.read(imageAcquisitionControllerProvider).acquiredImage;
          if (acquired == null) return;
          await controller.startAiPhotoAnalysis(
            sourceType: sourceType,
            targetCategory: MealCategory.dinner,
            acquiredImage: acquired,
          );
        });
      }
      if (!context.mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const AiPhotoAnalysisSheet(),
      );
      await acquisitionFuture;
      await analysisFuture;
    }

    Future<void> openQuickActionMenu() async {
      await showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetCtx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  isTr ? 'Hızlı Öğün Ekle' : 'Quick Log Meal',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('shell_quick_camera_button'),
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          triggerPhotoFromShell(ImageAcquisitionSource.camera);
                        },
                        icon: const Icon(Icons.photo_camera_rounded, size: 18),
                        label: Text(isTr ? 'Fotoğraf Çek' : 'Take Photo'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('shell_quick_gallery_button'),
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          triggerPhotoFromShell(ImageAcquisitionSource.gallery);
                        },
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: Text(isTr ? 'Galeriden' : 'Gallery'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        key: const ValueKey('shell_quick_kcal_button'),
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            useSafeArea: true,
                            builder: (_) => const FoodSearchSheet(
                              initialCategory: MealCategory.dinner,
                              initialQuickCalorieMode: true,
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.local_fire_department_outlined,
                          size: 18,
                        ),
                        label: Text(isTr ? 'Hızlı Kalori' : 'Quick kcal'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('shell_quick_search_button'),
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            useSafeArea: true,
                            builder: (_) => const FoodSearchSheet(
                              initialCategory: MealCategory.dinner,
                            ),
                          );
                        },
                        icon: const Icon(Icons.search_rounded, size: 18),
                        label: Text(isTr ? 'Besin Ara' : 'Search Food'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(right: 9),
              decoration: BoxDecoration(
                color: colorScheme.primary,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.primary.withValues(alpha: 0.45),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
            Text(l10n.appTitle),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('app_bar_ai_assistant_button'),
            tooltip: l10n.aiAssistantTitle,
            onPressed: () => KiboChatScreen.open(context),
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.28),
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 19,
                color: colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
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
      floatingActionButton: showQuickAddFab
          ? FloatingActionButton.extended(
              key: const ValueKey('shell_quick_add_fab'),
              onPressed: openQuickActionMenu,
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              elevation: 4,
              shape: const StadiumBorder(),
              icon: const Icon(Icons.photo_camera_outlined, size: 20),
              label: Text(
                isTr ? 'Öğün Ekle' : 'Log Meal',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            )
          : null,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: theme.dividerColor, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: theme.brightness == Brightness.dark ? 0.42 : 0.07,
                ),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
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
      ),
    );
  }
}
