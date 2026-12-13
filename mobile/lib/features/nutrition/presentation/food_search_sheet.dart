import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../application/nutrition_controller.dart';
import '../domain/nutrition_calculator.dart';
import '../domain/nutrition_models.dart';

/// Helper to localize [MealCategory] labels across nutrition widgets.
String localizedMealCategoryName(
  AppLocalizations l10n,
  MealCategory category,
) {
  switch (category) {
    case MealCategory.breakfast:
      return l10n.nutritionMealBreakfast;
    case MealCategory.lunch:
      return l10n.nutritionMealLunch;
    case MealCategory.dinner:
      return l10n.nutritionMealDinner;
    case MealCategory.snacks:
      return l10n.nutritionMealSnacks;
  }
}

/// Modal bottom sheet providing Food Search, Food Detail inspection,
/// gram-based portion input, and Add-to-Meal action.
class FoodSearchSheet extends ConsumerStatefulWidget {
  const FoodSearchSheet({
    super.key,
    this.initialCategory = MealCategory.breakfast,
    this.onFoodSelected,
  });

  final MealCategory initialCategory;
  final ValueChanged<Food>? onFoodSelected;

  @override
  ConsumerState<FoodSearchSheet> createState() => _FoodSearchSheetState();
}

class _FoodSearchSheetState extends ConsumerState<FoodSearchSheet> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _portionController = TextEditingController();
  Food? _selectedFood;
  late MealCategory _selectedCategory;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _portionController.dispose();
    super.dispose();
  }

  void _selectFood(Food food) {
    if (widget.onFoodSelected != null) {
      widget.onFoodSelected!(food);
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _selectedFood = food;
      _portionController.text = food.defaultServing.grams.toStringAsFixed(0);
      _errorText = null;
    });
  }

  Future<void> _submitAddFood(AppLocalizations l10n) async {
    final food = _selectedFood;
    if (food == null) return;

    final parsedGrams = double.tryParse(
      _portionController.text.trim().replaceAll(',', '.'),
    );
    if (!NutritionCalculator.isValidPortionGrams(parsedGrams)) {
      setState(() {
        _errorText = l10n.nutritionErrorInvalidPortion;
      });
      return;
    }

    final added = await ref.read(nutritionControllerProvider.notifier).addFoodToMeal(
          food: food,
          portionGrams: parsedGrams!,
          category: _selectedCategory,
        );
    if (added && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final languageCode = Localizations.localeOf(context).languageCode;
    final state = ref.watch(nutritionControllerProvider);
    final controller = ref.read(nutritionControllerProvider.notifier);

    final selectedFood = _selectedFood;
    final parsedGrams = double.tryParse(
          _portionController.text.trim().replaceAll(',', '.'),
        ) ??
        0.0;
    final previewMacros = selectedFood != null
        ? NutritionCalculator.calculateFoodPortion(selectedFood, parsedGrams)
        : MacronutrientValues.zero;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.nutritionSearchSheetTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: tokens?.mutedSurface ??
                      colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: tokens?.borderOutline ?? colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.nutritionSearchCatalogDisclaimer,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('food_search_input'),
                controller: _searchController,
                onChanged: controller.updateSearchQuery,
                decoration: InputDecoration(
                  hintText: l10n.nutritionSearchInputHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              if (state.searchResults.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    l10n.nutritionSearchNoResults,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: state.searchResults.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final food = state.searchResults[index];
                      final isSelected = selectedFood?.id == food.id;
                      final refMacros = food.nutritionPer100g;

                      return ListTile(
                        key: ValueKey('food_search_result_${food.id}'),
                        dense: true,
                        selected: isSelected,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        title: Text(
                          food.localizedName(languageCode),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '100g: ${refMacros.caloriesKcal.toStringAsFixed(0)} kcal • '
                          'P ${refMacros.proteinGrams.toStringAsFixed(1)}g • '
                          'C ${refMacros.carbsGrams.toStringAsFixed(1)}g • '
                          'F ${refMacros.fatGrams.toStringAsFixed(1)}g',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        trailing: Icon(
                          isSelected
                              ? Icons.check_circle_rounded
                              : Icons.chevron_right_rounded,
                          color: isSelected
                              ? colorScheme.primary
                              : colorScheme.onSurfaceVariant,
                        ),
                        onTap: () => _selectFood(food),
                      );
                    },
                  ),
                ),
              if (selectedFood != null) ...[
                const Divider(height: 24),
                Text(
                  l10n.nutritionFoodDetailTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${selectedFood.localizedName(languageCode)} — '
                  '${l10n.nutritionDefaultServingLabel}: '
                  '${selectedFood.defaultServing.localizedLabel(languageCode)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final presetGrams in <double>{
                      50,
                      selectedFood.defaultServing.grams,
                      100,
                      200,
                    })
                      ActionChip(
                        key: ValueKey(
                          'portion_preset_${presetGrams.toInt()}',
                        ),
                        label: Text('${presetGrams.toStringAsFixed(0)} g'),
                        onPressed: () {
                          setState(() {
                            _portionController.text =
                                presetGrams.toStringAsFixed(0);
                            _errorText = null;
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('food_portion_grams_input'),
                  controller: _portionController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) {
                    setState(() {
                      _errorText = null;
                    });
                  },
                  decoration: InputDecoration(
                    labelText: l10n.nutritionPortionGramsLabel,
                    suffixText: 'g',
                    errorText: _errorText,
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.nutritionTargetMealCategoryLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final category in MealCategory.values)
                      ChoiceChip(
                        key: ValueKey('search_category_${category.name}'),
                        label: Text(localizedMealCategoryName(l10n, category)),
                        selected: _selectedCategory == category,
                        onSelected: (_) {
                          setState(() {
                            _selectedCategory = category;
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens?.mutedSurface ??
                        colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.nutritionCalculatedMacrosTitle,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${previewMacros.caloriesKcal.toStringAsFixed(1)} kcal • '
                        '${l10n.homeMacroProtein}: ${previewMacros.proteinGrams.toStringAsFixed(1)} g • '
                        '${l10n.homeMacroCarbs}: ${previewMacros.carbsGrams.toStringAsFixed(1)} g • '
                        '${l10n.homeMacroFat}: ${previewMacros.fatGrams.toStringAsFixed(1)} g',
                        key: const ValueKey('food_detail_calculated_preview'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey('confirm_add_food_button'),
                    onPressed: () => _submitAddFood(l10n),
                    icon: const Icon(Icons.add_task_rounded, size: 18),
                    label: Text(l10n.nutritionConfirmAddFoodAction),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal sheet for editing an existing [MealItem]'s gram portion or moving it
/// to another [MealCategory].
class EditMealItemSheet extends ConsumerStatefulWidget {
  const EditMealItemSheet({
    super.key,
    required this.item,
  });

  final MealItem item;

  @override
  ConsumerState<EditMealItemSheet> createState() => _EditMealItemSheetState();
}

class _EditMealItemSheetState extends ConsumerState<EditMealItemSheet> {
  late final TextEditingController _portionController;
  late MealCategory _selectedCategory;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _portionController = TextEditingController(
      text: widget.item.portionGrams.toStringAsFixed(0),
    );
    _selectedCategory = widget.item.category;
  }

  @override
  void dispose() {
    _portionController.dispose();
    super.dispose();
  }

  Future<void> _saveChanges(AppLocalizations l10n) async {
    final parsedGrams = double.tryParse(
      _portionController.text.trim().replaceAll(',', '.'),
    );
    if (!NutritionCalculator.isValidPortionGrams(parsedGrams)) {
      setState(() {
        _errorText = l10n.nutritionErrorInvalidPortion;
      });
      return;
    }

    final updated = await ref
        .read(nutritionControllerProvider.notifier)
        .updateMealItem(
          itemId: widget.item.id,
          newPortionGrams: parsedGrams!,
          newCategory: _selectedCategory,
        );
    if (updated && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final languageCode = Localizations.localeOf(context).languageCode;
    final parsedGrams = double.tryParse(
          _portionController.text.trim().replaceAll(',', '.'),
        ) ??
        0.0;
    final previewMacros = NutritionCalculator.calculateFoodPortion(
      widget.item.food,
      parsedGrams,
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.nutritionEditMealItemTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.item.food.localizedName(languageCode),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('edit_meal_item_portion_input'),
                controller: _portionController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() => _errorText = null),
                decoration: InputDecoration(
                  labelText: l10n.nutritionPortionGramsLabel,
                  suffixText: 'g',
                  errorText: _errorText,
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.nutritionTargetMealCategoryLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final category in MealCategory.values)
                    ChoiceChip(
                      key: ValueKey('edit_category_${category.name}'),
                      label: Text(localizedMealCategoryName(l10n, category)),
                      selected: _selectedCategory == category,
                      onSelected: (_) {
                        setState(() {
                          _selectedCategory = category;
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${previewMacros.caloriesKcal.toStringAsFixed(1)} kcal • '
                '${l10n.homeMacroProtein}: ${previewMacros.proteinGrams.toStringAsFixed(1)} g • '
                '${l10n.homeMacroCarbs}: ${previewMacros.carbsGrams.toStringAsFixed(1)} g • '
                '${l10n.homeMacroFat}: ${previewMacros.fatGrams.toStringAsFixed(1)} g',
                key: const ValueKey('edit_meal_item_preview_macros'),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('save_edited_meal_item_button'),
                  onPressed: () => _saveChanges(l10n),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(l10n.nutritionSaveChangesAction),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
