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

/// Turkish-aware, case-insensitive alphabetical comparator so all food tabs
/// sort cleanly from A to Z (handling ç, ğ, ı, i, ö, ş, ü accurately).
int _compareTurkishAlphabetical(String a, String b) {
  const alphabetOrder = '0123456789abcçdefgğhıijklmnoöpqrsştuüvwxyz';
  String normalize(String input) {
    final buffer = StringBuffer();
    for (final rune in input.trim().runes) {
      final ch = String.fromCharCode(rune);
      switch (ch) {
        case 'I':
          buffer.write('ı');
        case 'İ':
          buffer.write('i');
        case 'Ç':
          buffer.write('ç');
        case 'Ğ':
          buffer.write('ğ');
        case 'Ö':
          buffer.write('ö');
        case 'Ş':
          buffer.write('ş');
        case 'Ü':
          buffer.write('ü');
        default:
          buffer.write(ch.toLowerCase());
      }
    }
    return buffer.toString();
  }

  final na = normalize(a);
  final nb = normalize(b);
  final minLen = na.length < nb.length ? na.length : nb.length;
  for (var i = 0; i < minLen; i++) {
    if (na[i] == nb[i]) continue;
    final idxA = alphabetOrder.indexOf(na[i]);
    final idxB = alphabetOrder.indexOf(nb[i]);
    if (idxA != -1 && idxB != -1) {
      return idxA.compareTo(idxB);
    }
    return na.codeUnitAt(i).compareTo(nb.codeUnitAt(i));
  }
  return na.length.compareTo(nb.length);
}

bool _matchesSupplementSubFilter(Food food, String? subFilter) {
  if (subFilter == null) return true;
  final text = '${food.nameTr} ${food.nameEn}'.toLowerCase();
  switch (subFilter) {
    case 'sup_protein':
      return text.contains('protein') && !text.contains('bar') ||
          text.contains('whey') ||
          text.contains('kazein') ||
          text.contains('casein') ||
          text.contains('gainer') ||
          text.contains('mass');
    case 'sup_performance':
      return text.contains('kreatin') ||
          text.contains('creatine') ||
          text.contains('bcaa') ||
          text.contains('eaa') ||
          text.contains('pre-workout') ||
          text.contains('pre workout') ||
          text.contains('glutamin') ||
          text.contains('karnitin') ||
          text.contains('carnitine') ||
          text.contains('arjinin') ||
          text.contains('arginine') ||
          text.contains('beta') ||
          text.contains('kafein') ||
          text.contains('caffeine') ||
          text.contains('kolajen') ||
          text.contains('collagen');
    case 'sup_vitamin':
      return text.contains('vitamin') ||
          text.contains('omega') ||
          text.contains('magnezyum') ||
          text.contains('magnesium') ||
          text.contains('çinko') ||
          text.contains('zinc') ||
          text.contains('zma') ||
          text.contains('demir') ||
          text.contains('iron') ||
          text.contains('elektrolit') ||
          text.contains('electrolyte');
    case 'sup_bar':
      return text.contains('bar') ||
          text.contains('shake') ||
          text.contains('içecek') ||
          text.contains('drink') ||
          text.contains('süt') ||
          text.contains('milk') ||
          text.contains('puding') ||
          text.contains('pudding');
    default:
      return true;
  }
}

/// Modal bottom sheet providing Food Search, Food Detail inspection,
/// gram-based portion input, and Add-to-Meal action.
class FoodSearchSheet extends ConsumerStatefulWidget {
  const FoodSearchSheet({
    super.key,
    this.initialCategory = MealCategory.dinner,
    this.onFoodSelected,
    this.initialQuickCalorieMode = false,
    this.initialEatingOutMode = false,
    this.initialEatingOutSubFilter,
    this.initialSupplementsMode = false,
    this.initialSupplementSubFilter,
  });

  final MealCategory initialCategory;
  final ValueChanged<Food>? onFoodSelected;
  final bool initialQuickCalorieMode;
  final bool initialEatingOutMode;
  final String? initialEatingOutSubFilter;
  final bool initialSupplementsMode;
  final String? initialSupplementSubFilter;

  @override
  ConsumerState<FoodSearchSheet> createState() => _FoodSearchSheetState();
}

class _FoodSearchSheetState extends ConsumerState<FoodSearchSheet> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _portionController = TextEditingController();
  final TextEditingController _pieceCountController = TextEditingController(
    text: '1',
  );
  final TextEditingController _quickCaloriesController = TextEditingController();
  final TextEditingController _quickLabelController = TextEditingController();
  final TextEditingController _quickProteinController = TextEditingController();
  final TextEditingController _quickCarbsController = TextEditingController();
  final TextEditingController _quickFatController = TextEditingController();
  Food? _selectedFood;
  bool _isPieceInputMode = false;
  late MealCategory _selectedCategory;
  late bool _isQuickCalorieMode;
  late bool _isEatingOutMode;
  late bool _isSupplementsMode;
  String? _selectedCatalogFilter;
  String? _selectedEatingOutSubFilter;
  String? _selectedSupplementSubFilter;
  bool _isSubmittingQuick = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    _isQuickCalorieMode =
        widget.initialQuickCalorieMode && widget.onFoodSelected == null;
    _isEatingOutMode =
        widget.initialEatingOutMode && !_isQuickCalorieMode;
    _isSupplementsMode =
        widget.initialSupplementsMode &&
        !_isQuickCalorieMode &&
        !_isEatingOutMode;
    _selectedEatingOutSubFilter = widget.initialEatingOutSubFilter;
    _selectedSupplementSubFilter = widget.initialSupplementSubFilter;
    Future.microtask(() {
      if (!mounted) return;
      final state = ref.read(nutritionControllerProvider);
      if (state.searchResults.isEmpty) {
        ref.read(nutritionControllerProvider.notifier).refreshCurrentDay();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _portionController.dispose();
    _pieceCountController.dispose();
    _quickCaloriesController.dispose();
    _quickLabelController.dispose();
    _quickProteinController.dispose();
    _quickCarbsController.dispose();
    _quickFatController.dispose();
    super.dispose();
  }

  String _formatPieceCount(double pieces) {
    if ((pieces - pieces.roundToDouble()).abs() < 0.001) {
      return pieces.round().toString();
    }
    return pieces.toStringAsFixed(1);
  }

  double? _resolveEffectiveGrams(Food? food) {
    if (food == null) return null;
    if (_isPieceInputMode) {
      final pieces = double.tryParse(
        _pieceCountController.text.trim().replaceAll(',', '.'),
      );
      if (pieces == null || pieces <= 0) return null;
      return pieces * food.defaultServing.grams;
    }
    return double.tryParse(
      _portionController.text.trim().replaceAll(',', '.'),
    );
  }

  void _setPieceCount(double pieces, Food food) {
    final clamped = pieces.clamp(0.5, 20.0).toDouble();
    setState(() {
      _pieceCountController.text = _formatPieceCount(clamped);
      _portionController.text =
          (clamped * food.defaultServing.grams).toStringAsFixed(0);
      _errorText = null;
    });
  }

  void _selectFood(Food food) {
    if (widget.onFoodSelected != null) {
      widget.onFoodSelected!(food);
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _selectedFood = food;
      _isPieceInputMode = food.isPieceBased;
      _pieceCountController.text = '1';
      _portionController.text = food.defaultServing.grams.toStringAsFixed(0);
      _errorText = null;
    });
  }

  Future<void> _submitAddFood(AppLocalizations l10n) async {
    final food = _selectedFood;
    if (food == null) return;

    final parsedGrams = _resolveEffectiveGrams(food);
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

  Future<void> _submitQuickCalorie(String languageCode) async {
    final isTr = languageCode == 'tr';
    final kcal = double.tryParse(
      _quickCaloriesController.text.trim().replaceAll(',', '.'),
    );
    if (kcal == null || kcal <= 0 || kcal > 10000) {
      setState(() {
        _errorText = isTr
            ? 'Geçerli bir kalori değeri girin (1–10000 kcal).'
            : 'Enter a valid calorie amount (1–10000 kcal).';
      });
      return;
    }

    double parseOptionalMacro(String raw) {
      final cleaned = raw.trim().replaceAll(',', '.');
      if (cleaned.isEmpty) return 0.0;
      return double.tryParse(cleaned) ?? 0.0;
    }

    setState(() {
      _isSubmittingQuick = true;
      _errorText = null;
    });

    final added =
        await ref.read(nutritionControllerProvider.notifier).addQuickCalorieEntry(
              caloriesKcal: kcal,
              category: _selectedCategory,
              label: _quickLabelController.text.trim(),
              proteinGrams: parseOptionalMacro(_quickProteinController.text),
              carbsGrams: parseOptionalMacro(_quickCarbsController.text),
              fatGrams: parseOptionalMacro(_quickFatController.text),
            );

    if (!mounted) return;
    if (added) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _isSubmittingQuick = false;
        _errorText = isTr
            ? 'Kalori kaydedilemedi. Bağlantınızı kontrol edip tekrar deneyin.'
            : 'Could not log calories. Check your connection and try again.';
      });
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
    final parsedGrams = _resolveEffectiveGrams(selectedFood) ?? 0.0;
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
              if (widget.onFoodSelected == null) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      key: const ValueKey('nutrition_catalog_search_tab'),
                      label: Text(
                        languageCode == 'tr'
                            ? 'Katalogdan Ara'
                            : 'Search Catalog',
                      ),
                      selected: !_isQuickCalorieMode &&
                          !_isEatingOutMode &&
                          !_isSupplementsMode,
                      onSelected: (_) => setState(() {
                        _isQuickCalorieMode = false;
                        _isEatingOutMode = false;
                        _isSupplementsMode = false;
                        _errorText = null;
                      }),
                    ),
                    ChoiceChip(
                      key: const ValueKey('nutrition_eating_out_tab'),
                      avatar: const Icon(
                        Icons.storefront_outlined,
                        size: 16,
                      ),
                      label: Text(
                        languageCode == 'tr' ? 'Dışarıdan' : 'Eating Out',
                      ),
                      selected: _isEatingOutMode && !_isQuickCalorieMode,
                      onSelected: (_) => setState(() {
                        _isQuickCalorieMode = false;
                        _isEatingOutMode = true;
                        _isSupplementsMode = false;
                        _errorText = null;
                      }),
                    ),
                    ChoiceChip(
                      key: const ValueKey('nutrition_supplements_tab'),
                      avatar: const Icon(
                        Icons.bolt_rounded,
                        size: 16,
                      ),
                      label: Text(
                        languageCode == 'tr' ? 'Destekler' : 'Supplements',
                      ),
                      selected: _isSupplementsMode && !_isQuickCalorieMode,
                      onSelected: (_) => setState(() {
                        _isQuickCalorieMode = false;
                        _isEatingOutMode = false;
                        _isSupplementsMode = true;
                        _errorText = null;
                      }),
                    ),
                    ChoiceChip(
                      key: const ValueKey('nutrition_quick_calorie_tab'),
                      avatar: const Icon(
                        Icons.local_fire_department_outlined,
                        size: 16,
                      ),
                      label: Text(
                        languageCode == 'tr'
                            ? 'Hızlı Kalori Ekle'
                            : 'Quick Calories',
                      ),
                      selected: _isQuickCalorieMode,
                      onSelected: (_) => setState(() {
                        _isQuickCalorieMode = true;
                        _isEatingOutMode = false;
                        _isSupplementsMode = false;
                        _errorText = null;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              if (_isQuickCalorieMode) ...[
                Text(
                  languageCode == 'tr'
                      ? 'KYK menüsü veya hazır hesaplanmış öğünler için sadece kalori (isteğe bağlı makro) girebilirsiniz.'
                      : 'Enter calories directly (with optional macros) for pre-calculated meals or cafeteria menus.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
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
                        key: ValueKey('quick_cal_category_${category.name}'),
                        label: Text(localizedMealCategoryName(l10n, category)),
                        selected: _selectedCategory == category,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = category),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('quick_calorie_kcal_input'),
                  controller: _quickCaloriesController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() => _errorText = null),
                  decoration: InputDecoration(
                    labelText: languageCode == 'tr'
                        ? 'Toplam Kalori (kcal) *'
                        : 'Total Calories (kcal) *',
                    hintText: '850',
                    suffixText: 'kcal',
                    prefixIcon: const Icon(Icons.local_fire_department_outlined),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('quick_calorie_label_input'),
                  controller: _quickLabelController,
                  decoration: InputDecoration(
                    labelText: languageCode == 'tr'
                        ? 'Öğün / Menü Adı (İsteğe bağlı)'
                        : 'Meal / Menu Name (Optional)',
                    hintText: _selectedCategory == MealCategory.snacks
                        ? (languageCode == 'tr'
                            ? 'örn. Paketli Gıda / Bisküvi / Çikolata'
                            : 'e.g. Packaged Snack / Bar / Biscuit')
                        : (languageCode == 'tr'
                            ? 'örn. KYK Akşam Menüsü'
                            : 'e.g. Cafeteria Dinner Menu'),
                    prefixIcon: const Icon(Icons.restaurant_menu_rounded),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('quick_calorie_protein_input'),
                        controller: _quickProteinController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: '${l10n.homeMacroProtein} (g)',
                          hintText: '0',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('quick_calorie_carbs_input'),
                        controller: _quickCarbsController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: languageCode == 'tr' ? 'Karb (g)' : 'Carbs (g)',
                          hintText: '0',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('quick_calorie_fat_input'),
                        controller: _quickFatController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: '${l10n.homeMacroFat} (g)',
                          hintText: '0',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _errorText!,
                    key: const ValueKey('quick_calorie_error_text'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey('quick_calorie_submit_button'),
                    onPressed: _isSubmittingQuick
                        ? null
                        : () => _submitQuickCalorie(languageCode),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      languageCode == 'tr' ? 'Kalori Ekle' : 'Log Calories',
                    ),
                  ),
                ),
              ] else ...[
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
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _isEatingOutMode
                      ? [
                          for (final entry in <(String?, String, String)>[
                            (null, 'Tümü', 'All'),
                            ('out_doner', 'Döner', 'Doner'),
                            ('out_pizza', 'Pizza', 'Pizza'),
                            ('out_burger', 'Burger', 'Burger'),
                            ('out_kayseri', 'Kayseri & Pide', 'Kayseri & Pide'),
                            ('out_tantuni', 'Tantuni & Çiğ Köfte', 'Tantuni'),
                            ('out_sandwich', 'Tost & Kumru', 'Sandwich'),
                            ('out_dessert_cafe', 'Tatlı & Kahve', 'Dessert & Cafe'),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                key: ValueKey(
                                  'eating_out_filter_${entry.$1 ?? 'all'}',
                                ),
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  languageCode == 'tr' ? entry.$2 : entry.$3,
                                ),
                                selected: _selectedEatingOutSubFilter == entry.$1,
                                onSelected: (_) => setState(
                                  () => _selectedEatingOutSubFilter = entry.$1,
                                ),
                              ),
                            ),
                        ]
                      : _isSupplementsMode
                          ? [
                              for (final entry in <(String?, String, String)>[
                                (null, 'Tümü', 'All'),
                                ('sup_protein', 'Protein Tozu', 'Protein Powder'),
                                ('sup_performance', 'Kreatin & Performans', 'Creatine & Performance'),
                                ('sup_vitamin', 'Vitamin & Mineral', 'Vitamins & Minerals'),
                                ('sup_bar', 'Bar & İçecek', 'Bars & Shakes'),
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    key: ValueKey(
                                      'supplement_filter_${entry.$1 ?? 'all'}',
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    label: Text(
                                      languageCode == 'tr' ? entry.$2 : entry.$3,
                                    ),
                                    selected:
                                        _selectedSupplementSubFilter == entry.$1,
                                    onSelected: (_) => setState(
                                      () => _selectedSupplementSubFilter = entry.$1,
                                    ),
                                  ),
                                ),
                            ]
                          : [
                              for (final entry in <(String?, String, String)>[
                                (null, 'Tümü', 'All'),
                                ('breakfast', 'Kahvaltı', 'Breakfast'),
                                ('main', 'Ana Yemek', 'Main Dishes'),
                                ('soup', 'Çorba', 'Soups'),
                                ('grain', 'Pilav & Makarna', 'Grains'),
                                ('fruit', 'Meyve', 'Fruits'),
                                ('vegetable', 'Sebze', 'Vegetables'),
                                ('dessert', 'Tatlı', 'Desserts'),
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    key: ValueKey(
                                      'food_catalog_filter_${entry.$1 ?? 'all'}',
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    label: Text(
                                      languageCode == 'tr' ? entry.$2 : entry.$3,
                                    ),
                                    selected: _selectedCatalogFilter == entry.$1,
                                    onSelected: (_) => setState(
                                      () => _selectedCatalogFilter = entry.$1,
                                    ),
                                  ),
                                ),
                            ],
                ),
              ),
              const SizedBox(height: 10),
              Builder(
                builder: (context) {
                  final filteredFoods = state.searchResults.where((f) {
                    if (_isEatingOutMode) {
                      final sub = _selectedEatingOutSubFilter;
                      if (sub == null) {
                        return f.category.startsWith('out_');
                      }
                      return f.category == sub;
                    }
                    if (_isSupplementsMode) {
                      if (f.category != 'supplement') {
                        return false;
                      }
                      return _matchesSupplementSubFilter(
                        f,
                        _selectedSupplementSubFilter,
                      );
                    }
                    final filter = _selectedCatalogFilter;
                    if (filter == null) {
                      return f.category != 'supplement';
                    }
                    if (filter == 'main') {
                      return f.category == 'main_dish' ||
                          f.category == 'protein' ||
                          f.category == 'legume';
                    }
                    return f.category == filter;
                  }).toList()
                    ..sort(
                      (a, b) => _compareTurkishAlphabetical(
                        a.localizedName(languageCode),
                        b.localizedName(languageCode),
                      ),
                    );

                  if (filteredFoods.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        l10n.nutritionSearchNoResults,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: filteredFoods.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final food = filteredFoods[index];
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
                  );
                },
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
                if (selectedFood.isPieceBased) ...[
                  Builder(
                    builder: (_) {
                      final unit = selectedFood.resolvedPortionUnit;
                      final unitLabel = unit.localizedLabel(languageCode);
                      final unitSuffix =
                          unit.localizedShortSuffix(languageCode);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              ChoiceChip(
                                key: const ValueKey('portion_unit_piece_chip'),
                                label: Text(unitLabel),
                                selected: _isPieceInputMode,
                                onSelected: (_) {
                                  if (_isPieceInputMode) return;
                                  final currentGrams = double.tryParse(
                                        _portionController.text
                                            .trim()
                                            .replaceAll(',', '.'),
                                      ) ??
                                      selectedFood.defaultServing.grams;
                                  final pieces = (currentGrams /
                                          selectedFood.defaultServing.grams)
                                      .clamp(0.5, 20.0);
                                  setState(() {
                                    _isPieceInputMode = true;
                                    _pieceCountController.text =
                                        _formatPieceCount(pieces);
                                    _errorText = null;
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                key: const ValueKey('portion_unit_gram_chip'),
                                label: const Text('Gram (g)'),
                                selected: !_isPieceInputMode,
                                onSelected: (_) {
                                  if (!_isPieceInputMode) return;
                                  final grams =
                                      _resolveEffectiveGrams(selectedFood) ??
                                          selectedFood.defaultServing.grams;
                                  setState(() {
                                    _isPieceInputMode = false;
                                    _portionController.text =
                                        grams.toStringAsFixed(0);
                                    _errorText = null;
                                  });
                                },
                              ),
                              const Spacer(),
                              Text(
                                '1 $unitSuffix ≈ ${selectedFood.defaultServing.grams.toStringAsFixed(0)} g',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                if (_isPieceInputMode && selectedFood.isPieceBased) ...[
                  Builder(
                    builder: (_) {
                      final unit = selectedFood.resolvedPortionUnit;
                      final unitLabel = unit.localizedLabel(languageCode);
                      final unitSuffix =
                          unit.localizedShortSuffix(languageCode);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final presetPieces in const <double>[
                                0.5,
                                1,
                                1.5,
                                2,
                                3,
                              ])
                                ActionChip(
                                  key: ValueKey(
                                    'piece_preset_${_formatPieceCount(presetPieces)}',
                                  ),
                                  label: Text(
                                    '${_formatPieceCount(presetPieces)} $unitLabel',
                                  ),
                                  onPressed: () =>
                                      _setPieceCount(presetPieces, selectedFood),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              IconButton.filledTonal(
                                key: const ValueKey(
                                    'food_piece_decrement_button'),
                                tooltip:
                                    languageCode == 'tr' ? 'Azalt' : 'Decrease',
                                onPressed: () {
                                  final current = double.tryParse(
                                        _pieceCountController.text
                                            .trim()
                                            .replaceAll(',', '.'),
                                      ) ??
                                      1.0;
                                  _setPieceCount(current - 0.5, selectedFood);
                                },
                                icon: const Icon(Icons.remove_rounded),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  key: const ValueKey(
                                      'food_portion_pieces_input'),
                                  controller: _pieceCountController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textAlign: TextAlign.center,
                                  onChanged: (value) {
                                    final pieces = double.tryParse(
                                      value.trim().replaceAll(',', '.'),
                                    );
                                    setState(() {
                                      if (pieces != null && pieces > 0) {
                                        _portionController.text = (pieces *
                                                selectedFood
                                                    .defaultServing.grams)
                                            .toStringAsFixed(0);
                                      }
                                      _errorText = null;
                                    });
                                  },
                                  decoration: InputDecoration(
                                    labelText: unitLabel,
                                    suffixText: unitSuffix,
                                    helperText:
                                        '≈ ${parsedGrams.toStringAsFixed(0)} g',
                                    errorText: _errorText,
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                key: const ValueKey(
                                    'food_piece_increment_button'),
                                tooltip:
                                    languageCode == 'tr' ? 'Artır' : 'Increase',
                                onPressed: () {
                                  final current = double.tryParse(
                                        _pieceCountController.text
                                            .trim()
                                            .replaceAll(',', '.'),
                                      ) ??
                                      1.0;
                                  _setPieceCount(current + 0.5, selectedFood);
                                },
                                icon: const Icon(Icons.add_rounded),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ] else ...[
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
                ],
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
  late final TextEditingController _pieceCountController;
  late bool _isPieceInputMode;
  late MealCategory _selectedCategory;
  String? _errorText;

  String _formatPieceCount(double pieces) {
    if ((pieces - pieces.roundToDouble()).abs() < 0.001) {
      return pieces.round().toString();
    }
    return pieces.toStringAsFixed(1);
  }

  @override
  void initState() {
    super.initState();
    _portionController = TextEditingController(
      text: widget.item.portionGrams.toStringAsFixed(0),
    );
    _isPieceInputMode = widget.item.food.isPieceBased;
    final defaultGrams = widget.item.food.defaultServing.grams;
    final initialPieces =
        defaultGrams > 0 ? widget.item.portionGrams / defaultGrams : 1.0;
    _pieceCountController = TextEditingController(
      text: _formatPieceCount(initialPieces),
    );
    _selectedCategory = widget.item.category;
  }

  @override
  void dispose() {
    _portionController.dispose();
    _pieceCountController.dispose();
    super.dispose();
  }

  double? _resolveEffectiveGrams() {
    if (_isPieceInputMode && widget.item.food.isPieceBased) {
      final pieces = double.tryParse(
        _pieceCountController.text.trim().replaceAll(',', '.'),
      );
      if (pieces == null || pieces <= 0) return null;
      return pieces * widget.item.food.defaultServing.grams;
    }
    return double.tryParse(
      _portionController.text.trim().replaceAll(',', '.'),
    );
  }

  Future<void> _saveChanges(AppLocalizations l10n) async {
    final parsedGrams = _resolveEffectiveGrams();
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
    final parsedGrams = _resolveEffectiveGrams() ?? 0.0;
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
              if (widget.item.food.isPieceBased) ...[
                Row(
                  children: [
                    ChoiceChip(
                      label: Text(
                        widget.item.food.resolvedPortionUnit
                            .localizedLabel(languageCode),
                      ),
                      selected: _isPieceInputMode,
                      onSelected: (_) =>
                          setState(() => _isPieceInputMode = true),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Gram (g)'),
                      selected: !_isPieceInputMode,
                      onSelected: (_) =>
                          setState(() => _isPieceInputMode = false),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              if (widget.item.food.isPieceBased && _isPieceInputMode)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton.filledTonal(
                      onPressed: () {
                        final current = double.tryParse(
                              _pieceCountController.text
                                  .trim()
                                  .replaceAll(',', '.'),
                            ) ??
                            1.0;
                        final next = (current - 0.5).clamp(0.5, 20.0);
                        setState(() {
                          _pieceCountController.text = _formatPieceCount(next);
                          _portionController.text =
                              (next * widget.item.food.defaultServing.grams)
                                  .toStringAsFixed(0);
                          _errorText = null;
                        });
                      },
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('edit_meal_item_pieces_input'),
                        controller: _pieceCountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textAlign: TextAlign.center,
                        onChanged: (_) => setState(() => _errorText = null),
                        decoration: InputDecoration(
                          labelText: widget.item.food.resolvedPortionUnit
                              .localizedLabel(languageCode),
                          suffixText: widget.item.food.resolvedPortionUnit
                              .localizedShortSuffix(languageCode),
                          helperText: '≈ ${parsedGrams.toStringAsFixed(0)} g',
                          errorText: _errorText,
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      onPressed: () {
                        final current = double.tryParse(
                              _pieceCountController.text
                                  .trim()
                                  .replaceAll(',', '.'),
                            ) ??
                            1.0;
                        final next = (current + 0.5).clamp(0.5, 20.0);
                        setState(() {
                          _pieceCountController.text = _formatPieceCount(next);
                          _portionController.text =
                              (next * widget.item.food.defaultServing.grams)
                                  .toStringAsFixed(0);
                          _errorText = null;
                        });
                      },
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                )
              else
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
