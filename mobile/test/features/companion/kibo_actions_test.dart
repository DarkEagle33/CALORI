import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:calori_mobile/core/config/app_environment_config.dart';
import 'package:calori_mobile/core/localization/app_localizations.dart';
import 'package:calori_mobile/core/network/api_exceptions.dart';
import 'package:calori_mobile/core/network/calori_api_client.dart';
import 'package:calori_mobile/features/companion/application/kibo_chat_controller.dart';
import 'package:calori_mobile/features/companion/domain/kibo_action_models.dart';
import 'package:calori_mobile/features/companion/domain/kibo_chat_models.dart';
import 'package:calori_mobile/features/companion/domain/remote_kibo_conversation_engine.dart';
import 'package:calori_mobile/features/companion/presentation/kibo_chat_screen.dart';
import 'package:calori_mobile/features/nutrition/application/custom_daily_targets_controller.dart';
import 'package:calori_mobile/features/nutrition/application/hydration_settings_controller.dart';
import 'package:calori_mobile/features/nutrition/application/nutrition_controller.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_models.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_repository.dart';
import 'package:calori_mobile/features/workout/application/workout_controller.dart';
import 'package:calori_mobile/features/workout/domain/workout_repository.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('KiboActionParser (Natural-Language Actions)', () {
    test('parses dinner Kayseri pide piece count into logMeal action', () {
      final actions = KiboActionParser.parseUserMessage(
        rawMessage: 'Akşam yemeğinde 2 adet kıymalı pide yedim',
        availableFoods: LocalDevelopmentNutritionRepository.devCatalogFoods,
        availableExercises: LocalDevelopmentWorkoutRepository.devExerciseCatalog,
      );

      expect(actions, hasLength(1));
      expect(actions.first.type, KiboActionType.logMeal);
      expect(actions.first.food?.code, 'out_kayseri_kiymali_pide');
      expect(actions.first.portionGrams, 520.0);
      expect(actions.first.mealCategory, MealCategory.dinner);
    });

    test('parses multiple workout exercises with sets, reps, and weight', () {
      final actions = KiboActionParser.parseUserMessage(
        rawMessage: 'Bugün 4x10 60 kg bench press ve 3x12 alna triceps yaptım',
        availableFoods: LocalDevelopmentNutritionRepository.devCatalogFoods,
        availableExercises: LocalDevelopmentWorkoutRepository.devExerciseCatalog,
      );

      expect(actions, hasLength(2));
      expect(actions[0].type, KiboActionType.logWorkoutExercise);
      expect(actions[0].exercise?.id, 'ex_barbell_bench_press');
      expect(actions[0].setsCount, 4);
      expect(actions[0].reps, 10);
      expect(actions[0].weightKg, 60.0);
      expect(actions[0].markSetsCompleted, isTrue);

      expect(actions[1].type, KiboActionType.logWorkoutExercise);
      expect(actions[1].exercise?.id, 'ex_skull_crusher');
      expect(actions[1].setsCount, 3);
      expect(actions[1].reps, 12);
    });

    test('parses water intake, water target update, and active-day boost', () {
      final waterLog = KiboActionParser.parseUserMessage(
        rawMessage: '500 ml su içtim',
        availableFoods: const [],
        availableExercises: const [],
      );
      expect(waterLog, hasLength(1));
      expect(waterLog.first.type, KiboActionType.logWater);
      expect(waterLog.first.waterDeltaMl, 500);

      final waterTarget = KiboActionParser.parseUserMessage(
        rawMessage: 'Günlük su hedefimi 3000 ml yap',
        availableFoods: const [],
        availableExercises: const [],
      );
      expect(waterTarget, hasLength(1));
      expect(waterTarget.first.type, KiboActionType.updateHydrationTarget);
      expect(waterTarget.first.newWaterTargetMl, 3000);

      final boost = KiboActionParser.parseUserMessage(
        rawMessage: 'Bugün spor günüm +200 kcal aç',
        availableFoods: const [],
        availableExercises: const [],
      );
      expect(boost, hasLength(1));
      expect(boost.first.type, KiboActionType.toggleActiveDayBoost);
      expect(boost.first.activeDayBoostEnabled, isTrue);
    });
  });

  group('KiboChatController End-to-End Action Execution (Approach A)', () {
    testWidgets(
      'proposes confirmed action cards in KiboChatScreen and applies dinner + workout + target updates',
      (tester) async {
        final nutritionRepo =
            LocalDevelopmentNutritionRepository(seedInitialData: false);
        final workoutRepo = LocalDevelopmentWorkoutRepository();

        final container = ProviderContainer(
          overrides: [
            nutritionRepositoryProvider.overrideWithValue(nutritionRepo),
            workoutRepositoryProvider.overrideWithValue(workoutRepo),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('tr'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const KiboChatScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('kibo_daily_briefing_card')),
          findsOneWidget,
        );

        // 1. Tell Kibo about dinner
        final mealFuture = container
            .read(kiboChatControllerProvider.notifier)
            .sendMessage(
              'Akşam yemeğinde 2 adet kıymalı pide yedim',
              appLocaleCode: 'tr',
            );
        await tester.pumpAndSettle(const Duration(milliseconds: 400));
        await mealFuture;
        await tester.pumpAndSettle();

        final mealMsg = container.read(kiboChatControllerProvider).messages.last;
        expect(mealMsg.proposedActions, hasLength(1));
        final mealAction = mealMsg.proposedActions.first;

        // Tap Confirm button on action card
        final confirmBtn =
            find.byKey(ValueKey('kibo_action_confirm_${mealAction.id}'));
        await tester.ensureVisible(confirmBtn);
        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();

        final dinnerItems = container
            .read(nutritionControllerProvider)
            .dailySummary
            .mealsByCategory[MealCategory.dinner]
            ?.items;
        expect(dinnerItems, hasLength(1));
        expect(dinnerItems!.first.portionGrams, 520.0);

        // 2. Tell Kibo about workout exercises
        final workoutFuture = container
            .read(kiboChatControllerProvider.notifier)
            .sendMessage(
              'Bugün 4x10 60 kg bench press ve 3x12 alna triceps yaptım',
              appLocaleCode: 'tr',
            );
        await tester.pumpAndSettle(const Duration(milliseconds: 400));
        await workoutFuture;
        await tester.pumpAndSettle();

        final workoutMsg =
            container.read(kiboChatControllerProvider).messages.last;
        expect(workoutMsg.proposedActions, hasLength(2));
        for (final act in workoutMsg.proposedActions) {
          await container
              .read(kiboChatControllerProvider.notifier)
              .executeProposedAction(messageId: workoutMsg.id, actionId: act.id);
        }

        final activeSession =
            container.read(workoutControllerProvider).activeSession;
        expect(activeSession, isNotNull);
        expect(activeSession!.exercises, hasLength(2));
        expect(activeSession.exercises[0].exercise.id, 'ex_barbell_bench_press');
        expect(activeSession.exercises[0].sets, hasLength(4));
        expect(activeSession.exercises[0].sets.first.weightKg, 60.0);
        expect(activeSession.exercises[1].exercise.id, 'ex_skull_crusher');
        expect(activeSession.exercises[1].sets, hasLength(3));

        // 3. Tell Kibo to update water target & active day boost
        final settingsFuture = container
            .read(kiboChatControllerProvider.notifier)
            .sendMessage(
              'Günlük su hedefimi 3200 ml yap ve spor günüm +200 kcal aç',
              appLocaleCode: 'tr',
            );
        await tester.pumpAndSettle(const Duration(milliseconds: 400));
        await settingsFuture;
        final settingsMsg =
            container.read(kiboChatControllerProvider).messages.last;
        for (final act in settingsMsg.proposedActions) {
          await container
              .read(kiboChatControllerProvider.notifier)
              .executeProposedAction(
                messageId: settingsMsg.id,
                actionId: act.id,
              );
        }
        expect(
          container.read(hydrationSettingsProvider).customTargetMl,
          3200,
        );
        expect(
          container.read(customDailyTargetsProvider).isActiveDayBoost,
          isTrue,
        );
      },
    );

    test(
      'RemoteKiboConversationEngine timeout falls back gracefully without losing action cards or answers',
      () async {
        final failingRemoteEngine = _FailingRemoteKiboEngine(
          CaloriApiClient(
            config: const AppEnvironmentConfig(
              apiBaseUrl: 'http://127.0.0.1:8000',
            ),
          ),
        );

        final container = ProviderContainer(
          overrides: [
            kiboChatEngineProvider.overrideWithValue(failingRemoteEngine),
          ],
        );
        addTearDown(container.dispose);

        // 1. Action command must succeed immediately without hitting remote timeout
        await container.read(kiboChatControllerProvider.notifier).sendMessage(
              'Akşam yemeğinde 2 adet kıymalı pide yedim',
              appLocaleCode: 'tr',
            );
        final actionState = container.read(kiboChatControllerProvider);
        expect(actionState.status, KiboChatStatus.success);
        expect(actionState.hasError, isFalse);
        expect(actionState.messages.last.proposedActions, isNotEmpty);

        // 2. General question when remote engine times out must fall back to local grounded reply
        await container.read(kiboChatControllerProvider.notifier).sendMessage(
              'Bugün beslenme durumum nasıl?',
              appLocaleCode: 'tr',
            );
        final questionState = container.read(kiboChatControllerProvider);
        expect(questionState.status, KiboChatStatus.success);
        expect(questionState.hasError, isFalse);
        expect(questionState.messages.last.role, KiboChatRole.assistant);
        expect(questionState.messages.last.content.trim(), isNotEmpty);
      },
    );
  });
}

class _FailingRemoteKiboEngine extends RemoteKiboConversationEngine {
  _FailingRemoteKiboEngine(super.apiClient);

  @override
  Future<KiboEngineResponse> generateReply({
    required String userMessage,
    required KiboUserContextSnapshot context,
    required List<KiboChatMessage> history,
  }) async {
    throw const CaloriTimeoutException('Simulated Render cold-start timeout');
  }
}
