import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calori_mobile/core/localization/app_localizations.dart';
import 'package:calori_mobile/core/network/dto/nutrition_dto.dart';
import 'package:calori_mobile/features/nutrition/application/nutrition_controller.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_models.dart';
import 'package:calori_mobile/features/nutrition/domain/nutrition_repository.dart';
import 'package:calori_mobile/features/nutrition/presentation/food_search_sheet.dart';

void main() {
  group('Kayseri Pide catalog & piece-based (adet) selection', () {
    test('DTO maps Kayseri pides with piece-based serving metadata', () {
      final dto = FoodCatalogItemDto.fromJson(const {
        'id': '00000000-0000-0000-0000-000000000101',
        'code': 'out_kayseri_peynirli_sebzeli_pide',
        'name_en': 'Kayseri Style Cheese & Vegetable Pide (1 Piece)',
        'name_tr': 'Kayseri Usulü Peynirli & Sebzeli Pide (1 Adet)',
        'category': 'out_kayseri',
        'default_portion_grams': 250.0,
        'calories_per_100g': 258.0,
        'protein_per_100g': 10.4,
        'carbs_per_100g': 32.4,
        'fat_per_100g': 9.4,
      });

      final food = dto.toDomain();
      expect(food.code, 'out_kayseri_peynirli_sebzeli_pide');
      expect(food.category, 'out_kayseri');
      expect(food.isPieceBased, isTrue);
      expect(food.defaultServing.labelTr, '1 adet (250g)');
      expect(food.defaultServing.labelEn, '1 piece (250g)');
    });

    testWidgets(
      'FoodSearchSheet shows Kayseri pides in eating out tab and logs by piece count',
      (tester) async {
        final repo = LocalDevelopmentNutritionRepository(seedInitialData: false);
        final container = ProviderContainer(
          overrides: [
            nutritionRepositoryProvider.overrideWithValue(repo),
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
              home: Scaffold(
                body: FoodSearchSheet(
                  initialCategory: MealCategory.dinner,
                  initialEatingOutMode: true,
                  initialEatingOutSubFilter: 'out_kayseri',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Kayseri Usulü Peynirli & Sebzeli Pide (1 Adet)'),
          findsOneWidget,
        );
        expect(
          find.text('Kayseri Usulü Kıymalı Pide (1 Adet)'),
          findsOneWidget,
        );

        await tester.tap(
          find.text('Kayseri Usulü Peynirli & Sebzeli Pide (1 Adet)'),
        );
        await tester.pumpAndSettle();

        // Piece-based input should be active by default.
        expect(
          find.byKey(const ValueKey('food_portion_pieces_input')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('food_portion_grams_input')),
          findsNothing,
        );

        // Select 2 pieces (2 * 250g = 500g).
        await tester.ensureVisible(find.byKey(const ValueKey('piece_preset_2')));
        await tester.tap(find.byKey(const ValueKey('piece_preset_2')));
        await tester.pumpAndSettle();

        // Confirm add food.
        await tester.ensureVisible(
          find.byKey(const ValueKey('confirm_add_food_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey('confirm_add_food_button')),
        );
        await tester.pumpAndSettle();

        final summary = container.read(nutritionControllerProvider).dailySummary;
        final dinnerItems =
            summary.mealsByCategory[MealCategory.dinner]?.items ?? const [];
        expect(dinnerItems, hasLength(1));
        expect(dinnerItems.first.food.code, 'out_kayseri_peynirli_sebzeli_pide');
        expect(dinnerItems.first.portionGrams, 500.0);
      },
    );
  });
}
